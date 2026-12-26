// Codex hooks collect fingerprints and check evidence. Only the explicit verify
// CLI, run as a regular Codex tool call, may execute a project test command.
import { createHash, randomUUID } from 'node:crypto';
import { execFileSync, spawnSync } from 'node:child_process';
import { existsSync, lstatSync, mkdirSync, readdirSync, readFileSync, realpathSync,
  renameSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, relative } from 'node:path';
import { fileURLToPath } from 'node:url';

const hash = value => createHash('sha256').update(value).digest('hex');
const script = fileURLToPath(import.meta.url);
const maxContinuations = 2;
const storage = join(tmpdir(), 'tic-codex-' + (process.getuid?.() ?? 'user'));
const cache = id => join(storage, id);
const read = path => JSON.parse(readFileSync(path, 'utf8'));

function save(path, data) {
  const temp = path + '.' + randomUUID();
  writeFileSync(temp, JSON.stringify(data), { flag: 'wx', mode: 0o600 });
  renameSync(temp, path);
}

function regular(path) {
  return lstatSync(path, { throwIfNoEntry: false })?.isFile();
}

function project(cwd) {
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
function fingerprint(root) {
  const digest = createHash('sha256');
  const add = (path, stat) => {
    if (stat?.isDirectory()) return;
    digest.update(JSON.stringify([path, stat?.size, stat?.mtimeNs, stat?.ctimeNs, stat?.mode],
      (_, item) => typeof item === 'bigint' ? String(item) : item));
  };
  if (existsSync(join(root, '.git'))) {
    const paths = execFileSync('git', ['--no-optional-locks', '-c', 'core.fsmonitor=false',
      'ls-files', '--cached', '--others', '--exclude-standard', '-z'], {
      cwd: root, timeout: 5000, maxBuffer: 32 * 1024 * 1024, encoding: 'utf8', stdio: ['ignore','pipe','pipe'],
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

function checkPrivate(dir) {
  const stat = lstatSync(dir);
  if (!stat.isDirectory() || (process.getuid && (stat.uid !== process.getuid() || (stat.mode & 0o077)))) {
    throw Error('Unsafe TIC state directory');
  }
}

function stateDir(id) {
  if (!/^[a-f0-9]{64}$/.test(id)) throw Error('Invalid TIC run ID');
  checkPrivate(storage);
  const dir = cache(id);
  checkPrivate(dir);
  return dir;
}

// Other Stop hooks may continue the same turn. Retain the last verdict until
// the next prompt in this session, without deleting active concurrent runs.
function begin(id, session, root) {
  if (!existsSync(storage)) mkdirSync(storage, { mode: 0o700 });
  checkPrivate(storage);
  const latest = join(storage, hash(session) + '.last');
  if (regular(latest)) {
    const prior = read(latest);
    if (prior !== id && /^[a-f0-9]{64}$/.test(prior) && existsSync(cache(prior))) {
      const dir = stateDir(prior);
      if (regular(join(dir, 'verdict.json'))) rmSync(dir, { recursive: true });
    }
  }
  const dir = cache(id);
  if (!existsSync(dir)) mkdirSync(dir, { mode: 0o700 });
  stateDir(id);
  const start = join(dir, 'start.json');
  if (!regular(start)) save(start, { root, baseline: fingerprint(root) });
  save(latest, id);
}

function command(id) {
  const win = process.platform === 'win32';
  const quote = path => "'" + path.replaceAll("'", win ? "''" : "'\\''") + "'";
  return (win ? '& ' : '') + quote(process.execPath) + ' ' + quote(script) + ' verify ' + id;
}

function verify([id, ...args]) {
  const label = args[0] === '--' ? 'main' : args.shift();
  if (!/^[A-Za-z0-9_-]{1,60}$/.test(label) || args.shift() !== '--' || !args[0]) {
    throw Error('Usage: verify RUN_ID [CHECK_NAME] -- PROGRAM [ARGS...]');
  }
  const dir = stateDir(id);
  const { root } = read(join(dir, 'start.json'));
  if (project(process.cwd()) !== root) throw Error('Run the check in the original TIC project');
  const file = join(dir, 'check-' + label + '.json');
  const identity = hash(JSON.stringify([realpathSync(process.cwd()), args]));
  const existing = regular(file);
  if (existing && read(file).command !== identity) {
    throw Error('TIC: reuse the original command for this check, or give an additional check a different name');
  }
  if (['true', 'echo', 'printf', 'sleep', ':'].includes(basename(args[0]))) {
    throw Error('TIC: a native check is required');
  }
  const entry = { before: fingerprint(root), command: identity, exit: null };
  save(file, entry);
  const output = join(dir, 'output');
  mkdirSync(output, { recursive: true, mode: 0o700 });
  checkPrivate(output);
  const result = spawnSync(args[0], args.slice(1), {
    stdio: 'inherit', shell: false, env: { ...process.env, TIC_EVIDENCE_DIR: output },
  });
  entry.exit = result.status;
  entry.after = fingerprint(root);
  save(file, entry);
  if (result.error) {
    console.error('TIC: check could not start', result.error.code);
    if (!existing && result.error.code === 'ENOENT') rmSync(file);
  }
  if (entry.before !== entry.after) console.error('TIC: inputs changed. Direct generated reports to TIC_EVIDENCE_DIR and rerun.');
  process.exitCode = entry.exit ?? 1;
}

async function checkReceipts(dir, id, current) {
  const { evaluate, digest, fileDigest } = await import('./gate.mjs');
  const files = readdirSync(dir).filter(name => /^check-[A-Za-z0-9_-]+\.json$/.test(name)).sort();
  if (!files.length) return 'missing';
  save(join(dir, 'workspace.json'), { current });
  const contract = {
    version: 1, id, outcome: 'Native checks on this turn’s workspace',
    inputs: ['workspace.json'], protected_inputs: { 'start.json': await fileDigest(join(dir, 'start.json')) },
    checks: files.map(name => ({ id: name, kind: 'test', evidence_level: 'fixture', covers: [name] })),
    decisions: [], repair_policy: { max_attempts: maxContinuations + 1, no_progress_limit: 2 },
  };
  const checks = [];
  for (const file of files) {
    const path = join(dir, file);
    if (!regular(path)) return 'reverify';
    const raw = readFileSync(path);
    const receipt = JSON.parse(raw);
    if (receipt.before !== current || receipt.after !== current) return 'reverify';
    checks.push({ id: file, result: receipt.exit === 0 ? 'passed' : 'failed', source: 'program',
      covers: [file], evidence_level: 'fixture', details: 'exit ' + receipt.exit,
      artifacts: [{ path: file, sha256: hash(raw) }] });
  }
  const report = { version: 1, checks, contract_sha256: digest(contract), inputs: { 'workspace.json': digest({ current }) } };
  return (await evaluate({ root: dir, contract, report })).next_action;
}

async function hook(event) {
  const { hook_event_name: name, session_id: session, turn_id: turn, cwd } = event;
  if (!['UserPromptSubmit', 'Stop'].includes(name) || !session || !turn || !cwd) return {};
  const id = hash(JSON.stringify([session, turn, realpathSync(cwd)]));
  const dir = cache(id);
  const start = join(dir, 'start.json');
  if (name === 'UserPromptSubmit') {
    const root = project(cwd);
    if (!root) return {};
    begin(id, session, root);
    return { hookSpecificOutput: { hookEventName: name, additionalContext:
      'TIC 验收已启用。本轮改动文件后，在项目内用以下前缀运行与结果直接相关的原生检查：' +
      command(id) + ' [检查名] -- 程序 参数。单项省略检查名，多项用不同英文名，修复后原样重跑各检查。' +
      '先核对命令，临时报告用子进程的 TIC_EVIDENCE_DIR 或已忽略的目录。只读无需执行。沿用现有授权，不能用空操作代替检查。' } };
  }
  if (!existsSync(dir)) return {};
  stateDir(id);
  const { root, baseline } = read(start);
  const stamp = join(dir, 'verdict.json');
  const previous = regular(stamp) ? read(stamp) : { continuations: 0 };
  const current = fingerprint(root);
  const checked = readdirSync(dir).some(file => file.startsWith('check-'));
  const action = current === baseline && !checked ? 'unchanged' : await checkReceipts(dir, id, current);
  if (action === 'deliver' || action === 'unchanged') {
    save(stamp, { action, continuations: previous.continuations });
    return {};
  }
  if (previous.continuations >= maxContinuations) {
    save(stamp, { action: 'stop-and-report', continuations: previous.continuations });
    return { systemMessage: 'TIC 验收未通过，已达到本轮自动续做上限。' };
  }
  save(stamp, { action, continuations: previous.continuations + 1 });
  const reason = { missing: '缺少本轮验证记录', repair: '原生检查失败', reverify: '检查未覆盖最终状态' }[action];
  return { decision: 'block', reason: 'TIC 验收：' + (reason || '证据不完整') +
    '。继续原任务，按已有授权自行修复，并在项目内运行 ' + command(id) +
    ' [检查名] -- 程序 参数。不得扩大授权或重放外部写入。确实受阻时如实说明未通过项。' };
}

if (process.argv[2] === 'verify') {
  try { verify(process.argv.slice(3)); }
  catch (error) { console.error(error.message); process.exitCode = 1; }
} else {
  try {
    console.log(JSON.stringify(await hook(JSON.parse(readFileSync(0, 'utf8')))));
  } catch {
    console.log(JSON.stringify({ systemMessage: 'TIC 验收不可用，需核对工作区和验收运行环境。' }));
  }
}
