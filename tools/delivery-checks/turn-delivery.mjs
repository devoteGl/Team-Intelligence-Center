// Host-neutral turn delivery core: workspace fingerprinting, native verify CLI,
// cross-turn goal tracking, flaky-pass (unstable) detection, and Stop verdict logic.
import { createHash, randomUUID } from 'node:crypto';
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, lstatSync, mkdirSync, readdirSync, readFileSync, realpathSync,
  renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, relative } from 'node:path';
import { startGoal, recordStep, decideGoal } from './goals.mjs';

export const hash = value => createHash('sha256').update(JSON.stringify(value)).digest('hex');
const hashRaw = value => createHash('sha256').update(value).digest('hex');
const maxContinuations = 2;
const maxGoalContinuations = 8;

export function regular(path) {
  return lstatSync(path, { throwIfNoEntry: false })?.isFile();
}

export function readJson(path) {
  return JSON.parse(readFileSync(path, 'utf8'));
}

export function saveJson(path, data) {
  const temp = path + '.' + randomUUID();
  writeFileSync(temp, JSON.stringify(data), { flag: 'wx', mode: 0o600 });
  renameSync(temp, path);
}

export function project(cwd) {
  for (let dir = realpathSync(cwd); ; dir = dirname(dir)) {
    const entry = join(dir, 'AGENTS.md');
    if (regular(join(dir, '.tic-rules.lock')) || regular(join(dir, '.tic-rules.local'))) return dir;
    if (regular(entry)) {
      const text = readFileSync(entry, 'utf8');
      if (text.includes('<!-- TIC_LIGHT_AUTOMATION_BEGIN -->') ||
          (text.includes('Workflow/dispatch.md') && regular(join(dir, 'Workflow/dispatch.md')))) return dir;
    }
    if (existsSync(join(dir, '.git')) || dirname(dir) === dir) return;
  }
}

// Never follow project symlinks or evaluate repository-defined hooks. Include
// new untracked files and changes to files already dirty at turn start.
export function fingerprint(root) {
  const digest = createHash('sha256');
  const add = (path, stat) => {
    if (stat?.isDirectory()) return;
    digest.update(JSON.stringify([path, stat?.size, stat?.mtimeNs, stat?.ctimeNs, stat?.mode],
      (_, item) => typeof item === 'bigint' ? String(item) : item));
  };
  if (existsSync(join(root, '.git'))) {
    const paths = execFileSync('git', ['--no-optional-locks', '-c', 'core.fsmonitor=false',
      'ls-files', '--cached', '--others', '--exclude-standard', '-z'], {
      cwd: root, timeout: 5000, maxBuffer: 32 * 1024 * 1024, encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe'],
    });
    for (const name of paths.split('\0').filter(Boolean).sort()) {
      add(name, lstatSync(join(root, name), { bigint: true, throwIfNoEntry: false }));
    }
  } else {
    const skip = new Set(['.git', 'node_modules', '__pycache__', '.tic-backups', '.venv']);
    function walk(dir) {
      for (const name of readdirSync(dir).sort()) {
        if (skip.has(name)) continue;
        const path = join(dir, name);
        const stat = lstatSync(path, { bigint: true });
        if (stat.isDirectory()) walk(path);
        else add(relative(root, path), stat);
      }
    }
    walk(root);
  }
  return digest.digest('hex');
}

export function checkPrivate(dir) {
  const stat = lstatSync(dir);
  if (!stat.isDirectory() || (process.getuid && (stat.uid !== process.getuid() || (stat.mode & 0o077)))) {
    throw Error('Unsafe TIC state directory');
  }
}

export function createTurnDelivery({ host, scriptPath }) {
  if (!/^[a-z0-9-]+$/.test(host)) throw Error('Invalid TIC host id');
  const storage = join(tmpdir(), 'tic-' + host + '-' + (process.getuid?.() ?? 'user'));
  const cache = id => join(storage, id);

  function ensureStorage() {
    if (!existsSync(storage)) mkdirSync(storage, { mode: 0o700 });
    checkPrivate(storage);
  }

  function stateDir(id) {
    if (!/^[a-f0-9]{64}$/.test(id)) throw Error('Invalid TIC run ID');
    checkPrivate(storage);
    const dir = cache(id);
    checkPrivate(dir);
    return dir;
  }

  function runId(session, turn, path) {
    return hashRaw(JSON.stringify([session, turn, realpathSync(path)]));
  }

  function command(id, operation = 'verify') {
    const win = process.platform === 'win32';
    const quote = path => "'" + path.replaceAll("'", win ? "''" : "'\\''") + "'";
    return (win ? '& ' : '') + quote(process.execPath) + ' ' + quote(scriptPath) + ' ' + operation + ' ' + id;
  }

  function buildPromptContext(id, pending) {
    return 'TIC 验收已启用。本轮改动文件后，在项目内用以下前缀运行与结果直接相关的原生检查：' +
      command(id) + ' [检查名] -- 程序 参数。单项省略检查名，多项用不同英文名，修复后原样重跑各检查。' +
      '临时报告用 TIC_EVIDENCE_DIR。多阶段、实验或自主推进任务先用 ' + command(id, 'goal') +
      ' start 从标准输入读取 JSON {outcome,scope,checks:[最终检查名]}。有预算加 budget:{unit,limit,spent}，金额用整数最小单位。' +
      '量化验收可加 targets:{检查名:{指标名:{min:下限,max:上限}}}，检查程序把实测数值对象写到 TIC_METRICS_FILE。' +
      '阶段结果不达标用 step 记 {method,finding,spent,routes:[{name,cost,allowed}]} 并执行可行路线，最后用 verify 运行已登记的终验。' +
      (pending ? '有未结目标，先用 status 读取。属于同任务时 resume，结合最新授权复核。明确取消时用 cancel。' : '') +
      '普通单步任务用 verify 即可，只读问答无需登记。详见同目录 README.md。';
  }

  // Other Stop hooks may continue the same turn. Retain the last verdict until
  // the next prompt in this session, without deleting active concurrent runs.
  function begin(id, session, root, prompt = '') {
    ensureStorage();
    const latest = join(storage, hashRaw(session) + '.last');
    const key = hashRaw(JSON.stringify([session, root]));
    const ledger = join(storage, key + '.goal');
    let pending = regular(ledger) ? readJson(ledger) : null;
    if (regular(latest)) {
      const prior = readJson(latest);
      if (prior !== id && /^[a-f0-9]{64}$/.test(prior) && existsSync(cache(prior))) {
        const dir = stateDir(prior);
        const stamp = join(dir, 'verdict.json');
        if (regular(stamp)) {
          if (pending?.id === prior && readJson(stamp).action === 'deliver') {
            rmSync(ledger);
            pending = null;
          }
          rmSync(dir, { recursive: true });
        }
      }
    }
    const dir = cache(id);
    if (!existsSync(dir)) mkdirSync(dir, { mode: 0o700 });
    stateDir(id);
    const start = join(dir, 'start.json');
    if (!regular(start)) {
      const cancel = /^\s*(?:取消|停止|终止|放弃|撤销|不用做了|不要继续|cancel\b|stop\b)/iu.test(prompt);
      const advisory = /^(?:请)?(?:只(?:读|分析|汇报|解释|看|回答)|仅(?:看|分析|汇报)|先别|暂停|不要执行|不要改|status only)/i.test(prompt.trim());
      const resume = !cancel && !advisory && /^\s*(?:请)?(?:继续|接着做|接着跑|continue\b|resume\b)/iu.test(prompt);
      const requested = !cancel && !advisory && (/自主推进|自主执行|直到完成|验收通过后|end.to.end/i.test(prompt) ||
        /^(?:开始|继续)(?:推进|执行|跑|处理|完成)/.test(prompt.trim()));
      saveJson(start, { root, baseline: fingerprint(root), key, sessionKey: hashRaw(session), requested, cancel, advisory });
      if (pending && resume) saveJson(ledger, { ...pending, id });
    }
    saveJson(latest, id);
    return Boolean(pending);
  }

  function goalFile(start) {
    if (!/^[a-f0-9]{64}$/.test(start.key)) throw Error('Invalid goal key');
    return join(storage, start.key + '.goal');
  }

  function activeGoal(start, id) {
    if (!start.key) return;
    const path = goalFile(start);
    const record = regular(path) && readJson(path);
    return record?.id === id ? record.goal : undefined;
  }

  function updateGoal(path, id, action, input, start) {
    const prior = regular(path) ? readJson(path) : null;
    let goal;
    if (action === 'start') {
      if (prior) throw Error('Existing goal: inspect status and resume it, or cancel it on an explicit scope change');
      goal = startGoal(input);
    } else if (action === 'resume' && prior) {
      goal = prior.goal;
    } else if (action === 'step' && prior?.id === id) {
      goal = recordStep(prior.goal, input);
    } else if (action === 'cancel' && start.cancel && prior && prior.id !== id) {
      rmSync(path);
      return;
    } else {
      throw Error('Usage: goal RUN_ID start|step|status|resume|cancel');
    }
    saveJson(path, { id, goal });
    console.log(JSON.stringify({ revision: goal.revision, next: goal.next, pause: goal.pause, budget: goal.budget }));
  }

  function goalCommand([id, action]) {
    const dir = stateDir(id);
    const start = readJson(join(dir, 'start.json'));
    if (project(process.cwd()) !== start.root) throw Error('Wrong project for goal');
    const path = goalFile(start);
    if (action === 'status') return console.log(JSON.stringify(regular(path) ? readJson(path).goal : null));
    const input = ['start', 'step'].includes(action) ? JSON.parse(readFileSync(0, 'utf8')) : null;
    // Read stdin before serializing checkpoint writes from parallel workers.
    const lock = path + '.lock';
    mkdirSync(lock, { mode: 0o700 });
    try {
      if (readJson(join(storage, start.sessionKey + '.last')) !== id) throw Error('Superseded turn');
      updateGoal(path, id, action, input, start);
    } finally {
      rmSync(lock, { recursive: true });
    }
  }

  function verify([id, ...args]) {
    const label = args[0] === '--' ? 'main' : args.shift();
    if (!/^[A-Za-z0-9_-]{1,60}$/.test(label) || args.shift() !== '--' || !args[0]) {
      throw Error('Usage: verify RUN_ID [CHECK_NAME] -- PROGRAM [ARGS...]');
    }
    const dir = stateDir(id);
    const start = readJson(join(dir, 'start.json'));
    const { root } = start;
    const goal = activeGoal(start, id);
    if (project(process.cwd()) !== root) throw Error('Run the check in the original TIC project');
    const file = join(dir, 'check-' + label + '.json');
    const identity = hashRaw(JSON.stringify([realpathSync(process.cwd()), args]));
    const existing = regular(file);
    const prev = existing ? readJson(file) : null;
    if (prev && prev.command !== identity) {
      throw Error('TIC: reuse the original command for this check, or give an additional check a different name');
    }
    if (['true', 'echo', 'printf', 'sleep', ':'].includes(basename(args[0]))) {
      throw Error('TIC: a native check is required');
    }
    const failedFingerprints = Array.isArray(prev?.failedFingerprints) ? [...prev.failedFingerprints] : [];
    if (prev && prev.exit !== 0 && prev.exit !== null && prev.before && prev.before === prev.after &&
        !failedFingerprints.includes(prev.after)) {
      failedFingerprints.push(prev.after);
    }
    const entry = {
      before: fingerprint(root), command: identity, exit: null, revision: goal?.revision,
      failedFingerprints, unstable: false,
    };
    saveJson(file, entry);
    const output = join(dir, 'output');
    mkdirSync(output, { recursive: true, mode: 0o700 });
    checkPrivate(output);
    const metrics = join(output, randomUUID() + '.json');
    const result = spawnSync(args[0], args.slice(1), {
      stdio: 'inherit', shell: false, env: { ...process.env, TIC_EVIDENCE_DIR: output, TIC_METRICS_FILE: metrics },
    });
    entry.exit = result.status;
    entry.after = fingerprint(root);
    if (entry.exit !== 0 && entry.before === entry.after && !failedFingerprints.includes(entry.after)) {
      failedFingerprints.push(entry.after);
    }
    entry.failedFingerprints = failedFingerprints;
    entry.unstable = Boolean(entry.exit === 0 && entry.before === entry.after && failedFingerprints.includes(entry.after));
    if (goal && Object.hasOwn(goal.targets, label) && regular(metrics)) {
      const data = readJson(metrics);
      entry.metrics = Object.fromEntries(Object.keys(goal.targets[label]).map(key => [key, data[key]]));
    }
    const launchFailed = Boolean(result.error) || entry.exit === 126 || entry.exit === 127;
    if (result.error) {
      console.error('TIC: check could not start', result.error.code);
    } else if (entry.exit === 126 || entry.exit === 127) {
      console.error('TIC: check command not executable or not found (exit ' + entry.exit + ')');
    }
    if (!existing && launchFailed) {
      rmSync(file, { force: true });
    } else {
      saveJson(file, entry);
      if (entry.before !== entry.after) console.error('TIC: inputs changed. Direct generated reports to TIC_EVIDENCE_DIR and rerun.');
      if (entry.unstable) console.error('TIC: check failed then passed on identical inputs (unstable); diagnose root cause and fix implementation before retrying.');
    }
    process.exitCode = entry.exit ?? 1;
  }

  async function checkReceipts(dir, id, current, goal) {
    const { evaluate, digest, fileDigest } = await import('./gate.mjs');
    const files = readdirSync(dir).filter(name => /^check-[A-Za-z0-9_-]+\.json$/.test(name)).sort();
    if (!files.length) return goal ? decideGoal(goal, {}) : { action: 'missing' };
    saveJson(join(dir, 'workspace.json'), { current });
    const contract = {
      version: 1, id, outcome: 'Native checks on this turn’s workspace',
      inputs: ['workspace.json'], protected_inputs: { 'start.json': await fileDigest(join(dir, 'start.json')) },
      checks: files.map(name => ({ id: name, kind: 'test', evidence_level: 'fixture', covers: [name] })),
      decisions: [], repair_policy: { max_attempts: maxContinuations + 1, no_progress_limit: 2 },
    };
    const checks = [];
    const receipts = Object.create(null);
    const priorFailures = [];
    const stale = [];
    for (const file of files) {
      const path = join(dir, file);
      const name = file.slice(6, -5);
      if (!regular(path)) {
        stale.push(name);
        continue;
      }
      const raw = readFileSync(path);
      const receipt = JSON.parse(raw);
      if (receipt.before !== current || receipt.after !== current) {
        stale.push(name);
        continue;
      }
      receipts[name] = receipt;
      if (receipt.unstable) {
        priorFailures.push({ kind: 'failed', check: file, message: 'previously failed on identical workspace fingerprint' });
      }
      checks.push({
        id: file, result: receipt.exit === 0 ? 'passed' : 'failed', source: 'program',
        covers: [file], evidence_level: 'fixture', details: 'exit ' + receipt.exit,
        artifacts: [{ path: file, sha256: hashRaw(raw) }],
      });
    }
    if (stale.length) return { action: 'reverify', stale };
    const inputs = { 'workspace.json': digest({ current }) };
    const report = { version: 1, checks, contract_sha256: digest(contract), inputs };
    const history = priorFailures.length ? [{ inputs, problems: priorFailures }] : [];
    const verdict = await evaluate({ root: dir, contract, report, history });
    if (verdict.next_action !== 'deliver' || !goal) {
      const unstable = verdict.problems.filter(p => p.kind === 'unstable').map(p => p.check.slice(6, -5));
      const failed = verdict.problems.filter(p => p.kind === 'failed').map(p => p.check.slice(6, -5));
      const extra = {};
      if (unstable.length) extra.unstable = unstable;
      if (failed.length) extra.failed = failed;
      return { action: verdict.next_action, ...extra };
    }
    return decideGoal(goal, receipts);
  }

  async function evaluateStop({ id, lastAssistantMessage = '', ignoreProposedHandoff = false }) {
    const dir = cache(id);
    if (!existsSync(dir)) return { decision: 'allow', action: 'none' };
    stateDir(id);
    const start = join(dir, 'start.json');
    const initial = readJson(start);
    const { root, baseline } = initial;
    const goal = activeGoal(initial, id);
    const stamp = join(dir, 'verdict.json');
    const previous = regular(stamp) ? readJson(stamp) : { continuations: 0 };
    const current = fingerprint(root);
    const checked = readdirSync(dir).some(file => file.startsWith('check-'));
    const unchanged = current === baseline && !checked;
    let result;
    if (goal?.pause && goal.pause.kind !== 'exhausted') result = decideGoal(goal, {});
    else if (!goal && unchanged) result = { action: 'unchanged' };
    else result = await checkReceipts(dir, id, current, goal);
    const proposedHandoff = !ignoreProposedHandoff &&
      /下一步.{0,10}(?:建议|改为|应该|优先)|我的建议是|是否继续|shall I continue/i.test(lastAssistantMessage);
    if (!goal && !initial.cancel && !initial.advisory &&
        (initial.requested || (proposedHandoff && !unchanged))) {
      result = { action: 'register' };
    }
    const { action } = result;
    const progress = hashRaw(JSON.stringify([
      current, action, result.missing, result.missed, result.unstable, result.stale, result.failed, goal?.history.at(-1)?.finding,
    ]));
    const repeats = previous.progress === progress ? previous.repeats + 1 : 0;
    const record = { ...result, progress, repeats, continuations: previous.continuations };
    if (action === 'deliver' || action === 'unchanged') {
      saveJson(stamp, record);
      return { decision: 'allow', action };
    }
    if (action === 'paused') {
      saveJson(stamp, record);
      return { decision: 'allow', action, kind: result.kind, systemMessage: 'TIC 总目标未完成，暂停原因类别 ' + result.kind + '。已保留进度与预算。' };
    }
    if (previous.continuations >= (goal ? maxGoalContinuations : maxContinuations) || repeats >= 2) {
      saveJson(stamp, { ...record, action: 'stop-and-report', pending: action });
      return { decision: 'allow', action: 'stop-and-report', systemMessage: 'TIC 验收未通过，已达到续做上限或连续没有新证据。' };
    }
    saveJson(stamp, { ...record, continuations: previous.continuations + 1 });
    const named = (label, list) => (list?.length ? label + '（' + list.join(', ') + '）' : label);
    if (goal || action === 'register') {
      let reason = result.stale?.length
        ? named('原生检查未覆盖最终状态', result.stale) + '，请重跑复验'
        : result.failed?.length
          ? named('原生检查失败', result.failed) + '，请先修复复验'
          : '原生检查失败或证据过期，请先修复复验';
      if (action === 'register') reason = '自主任务缺少最终目标登记';
      else if (result.unstable?.length) reason = '原生检查在同一输入上先败后过（不稳定/flaky：' + result.unstable.join(', ') + '），不能靠重试放行，请定位根因并修改代码后重验';
      else if (repeats || action === 'replan') reason = '原路线未达标或没有新进展，换一种能验证关键假设的方法';
      else if (action === 'continue') reason = '阶段结果尚未覆盖最终目标';
      return {
        decision: 'block', action,
        reason: 'TIC：' + reason + '。用 ' + command(id, 'goal') +
          ' status 核实目标、已有证据和预算，按原请求继续；未登记时 start。只执行授权内、费用明确且可承担的下一步，' +
          '不要重放写入或扩大授权。若确无就绪工作，用 step 提交空 routes 及 stop:{kind,reason,evidence}，' +
          'kind 为 decision、permission、external、budget 或 exhausted。穷尽路线时另给 stop.check 并运行该项验证。',
      };
    }
    const reason = result.unstable?.length
      ? '原生检查在同一输入上先败后过（不稳定/flaky：' + result.unstable.join(', ') + '），不能靠重试放行，请定位根因并修改代码后重新验证'
      : ({
          missing: '缺少本轮验证记录',
          repair: named('原生检查失败', result.failed),
          reverify: named('检查未覆盖最终状态', result.stale),
          diagnose: named('同一失败未解决，请更换诊断方法', result.failed),
        }[action] || '证据不完整');
    return {
      decision: 'block', action,
      reason: 'TIC 验收：' + reason +
        '。继续原任务，按已有授权自行修复，并在项目内运行 ' + command(id) +
        ' [检查名] -- 程序 参数。不得扩大授权或重放外部写入。确实受阻时如实说明未通过项。',
    };
  }

  return {
    storage,
    ensureStorage,
    runId,
    project,
    begin,
    command,
    buildPromptContext,
    goalCommand,
    verify,
    evaluateStop,
  };
}
