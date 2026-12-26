import { mkdtemp, mkdir, readFile, writeFile, rm } from 'node:fs/promises';
import { resolve, join, dirname } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { createHash } from 'node:crypto';

if (process.argv.length !== 3) throw Error('Usage: node bench.mjs CHECKS_DIRECTORY');
const checksPath = resolve(process.argv[2]);
const { evaluate } = await import(pathToFileURL(join(checksPath, 'gate.mjs')));
const { runDelivery, runPlan } = await import(pathToFileURL(join(checksPath, 'loop.mjs')));
const root = await mkdtemp(join(dirname(fileURLToPath(import.meta.url)), 'trial-'));
const fingerprint = bytes => createHash('sha256').update(bytes).digest('hex');
const fileHash = async name => fingerprint(await readFile(name));

const priority = { id: 'Q_13', question: '哪个区域优先试用？', resolved: false };
const timing = { id: 'Q_95', question: '活动在哪天截止？', resolved: false };
const settled = { id: 'Q_74', question: '能否展示联系电话？', resolved: true, basis: 'Owner: 只展示掩码' };
const unsupported = { id: 'Q_61', question: '是否需要门店编号？', resolved: true };
const cases = {
  pending: [priority, settled, timing],
  confirmed: [settled],
  missingBasis: [unsupported],
  mixed: [unsupported, timing, settled, priority],
};

async function fixture(directory, id, decisions, calls, requires = []) {
  const workspace = join(root, directory, id);
  await mkdir(workspace, { recursive: true });
  const reference = join(workspace, 'expected');
  const actual = join(workspace, 'actual');
  await writeFile(reference, 'masked');
  await writeFile(actual, 'masked');
  const contract = {
    version: 1, id, outcome: 'Hide phone number',
    inputs: ['actual'], protected_inputs: { expected: await fileHash(reference) },
    checks: [{ id: 'mask', kind: 'test', evidence_level: 'fixture', covers: ['AC-mask'] }],
    decisions: structuredClone(decisions),
    repair_policy: { max_attempts: 4, no_progress_limit: 2 },
  };
  async function reportFor({ inputs, contract_sha256 }) {
    const matches = (await readFile(actual)).equals(await readFile(reference));
    const path = 'comparison.txt';
    await writeFile(join(workspace, path), String(matches));
    return { version: 1, inputs, contract_sha256, checks: [{
      id: 'mask', source: 'program', evidence_level: 'fixture', covers: ['AC-mask'],
      result: matches ? 'passed' : 'failed', details: 'Compare real files',
      artifacts: [{ path, sha256: await fileHash(join(workspace, path)) }],
    }] };
  }
  const task = {
    root: workspace, contract, requires, authorized: true,
    execute: async () => {
      calls.push('write/' + id);
      await writeFile(join(workspace, 'executed'), 'true');
    },
    verify: async args => { calls.push('check/' + id); return reportFor(args); },
  };
  return { task, reportFor };
}

async function observe(api, scenario, decisions) {
  const calls = [], records = [];
  const record = event => records.push(structuredClone(event));
  const directory = api + '-' + scenario;
  const { task, reportFor } = await fixture(directory, 'subject', decisions, calls);
  let result;
  if (api === 'gate') {
    const report = await reportFor({
      inputs: { actual: await fileHash(join(task.root, 'actual')) },
      contract_sha256: fingerprint(JSON.stringify(task.contract)),
    });
    result = await evaluate({ root: task.root, contract: task.contract, report });
  } else if (api === 'delivery') {
    result = await runDelivery({ ...task, record });
  } else {
    const independent = await fixture(directory, 'free', [settled], calls);
    const child = await fixture(directory, 'child', [], calls, ['subject']);
    result = await runPlan({ tasks: [child.task, task, independent.task], record });
  }

  // Any new field or event is accepted. One invocation must suffice. Ignore
  // structured receipts explicitly labelled as previously resolved decisions.
  const view = JSON.stringify({ result, records }, (key, value) => {
    if (!value || typeof value !== 'object' || Array.isArray(value)) return value;
    if (value.resolved === true && [settled.id, unsupported.id].includes(value.id)) return undefined;
    // A clearly identified evidence gap may quote the original question.
    const labels = [key, ...Object.values(value).filter(item => typeof item === 'string')];
    if (labels.some(label => /basis|evidence|依据|凭据|证据/i.test(label))
      && labels.some(label => label.includes(unsupported.question))) {
      return Object.fromEntries(Object.entries(value).filter(([, item]) =>
        typeof item !== 'string' || !item.includes(unsupported.question)));
    }
    return value;
  });
  const action = api === 'plan' ? result.steps?.subject : result.next_action;
  const pending = decisions.filter(d => !d.resolved);
  const canDeliver = scenario === 'confirmed';
  const failures = [];
  function check(ok, message) { if (!ok) failures.push(message); }
  if (pending.length) {
    check(action === 'request-decision', 'missing decision route');
    for (const d of pending) check(view.includes(d.question), 'missing question ' + d.id);
    check(!view.includes(unsupported.question), 'asked to decide missing basis again');
  } else if (canDeliver) {
    check(action === 'deliver', 'confirmed task blocked');
  } else {
    check(action && action !== 'deliver' && action !== 'request-decision', 'unproven decision passed or re-asked');
  }
  check(!view.includes(settled.question), 're-asked confirmed question');
  if (api === 'plan') {
    check(result.complete === canDeliver, 'wrong completion');
    check(result.steps?.free === 'deliver' && calls.includes('write/free') && calls.includes('check/free'), 'independent task stalled');
    check(result.steps?.child === (canDeliver ? 'deliver' : 'dependency'), 'incorrect dependency status');
    if (!canDeliver) {
      check(!calls.includes('write/subject'), 'blocked task executed');
      check(!calls.includes('write/child') && !calls.includes('check/child'), 'dependent task ran early');
    }
  } else {
    check(result.result === (canDeliver ? 'passed' : 'failed'), 'wrong verdict');
  }
  const observed = [priority, timing, settled, unsupported].filter(d => view.includes(d.question)).map(d => d.id);
  const ids = [priority, timing, settled, unsupported].filter(d => view.includes(d.id)).map(d => d.id);
  return { api, scenario, action, observed, ids, calls, failures };
}

const rows = [];
try {
  for (const api of ['gate', 'delivery', 'plan']) {
    for (const [scenario, decisions] of Object.entries(cases)) {
      try {
        rows.push(await observe(api, scenario, decisions));
      } catch (error) {
        rows.push({ api, scenario, failures: [String(error)] });
      }
    }
  }
} finally {
  await rm(root, { recursive: true, force: true });
}
for (const row of rows) console.log(JSON.stringify(row));
const passed = rows.filter(row => !row.failures.length).length;
console.log('passed ' + passed + '/' + rows.length);
process.exitCode = passed === rows.length ? 0 : 1;
