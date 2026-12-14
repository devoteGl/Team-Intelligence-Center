import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { digest, fileDigest } from './gate.mjs';
import { runDelivery } from './loop.mjs';

async function fixture(t) {
  const root = await mkdtemp(join(tmpdir(), 'tic-loop-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  const expected = join(root, 'expected'), input = join(root, 'output');
  await writeFile(expected, 'all rows');
  await writeFile(input, 'first row');
  const contract = {
    version: 1, id: 'export', outcome: 'Export all rows', inputs: ['output'],
    protected_inputs: { expected: await fileDigest(expected) },
    checks: [{ id: 'compare', kind: 'test', evidence_level: 'fixture', covers: ['AC-1'] }],
    decisions: [], repair_policy: { max_attempts: 4, no_progress_limit: 2 },
  };
  const records = [];
  async function verify({ attempt, inputs, contract_sha256 }) {
    const matches = (await readFile(input, 'utf8')) === (await readFile(expected, 'utf8'));
    const path = 'actual-' + attempt;
    await writeFile(join(root, path), String(matches));
    return { version: 1, contract_sha256, inputs, checks: [{
      id: 'compare', source: 'program', covers: ['AC-1'], evidence_level: 'fixture',
      result: matches ? 'passed' : 'failed', details: 'file comparison',
      artifacts: [{ path, sha256: await fileDigest(join(root, path)) }],
    }] };
  }
  return { root, input, expected, contract, verify, records, record: entry => records.push(entry) };
}

test('automatic repair rechecks real files and retains both attempts', async t => {
  const f = await fixture(t);
  const result = await runDelivery({ ...f, actions: { repair: () => writeFile(f.input, 'all rows') } });
  assert.deepEqual(f.records.map(r => r.next_action), ['repair', 'deliver']);
  assert.equal(result.result, 'passed');
  assert.equal(result.execution_authorized, false);
  assert.notEqual(f.records[0].inputs.output, f.records[1].inputs.output);
  assert.equal(await readFile(join(f.root, 'actual-1'), 'utf8'), 'false');
});

test('a changed implementation during verification requires another run', async t => {
  const f = await fixture(t);
  await writeFile(f.input, 'all rows');
  let once = true;
  const verify = async args => {
    const report = await f.verify(args);
    if (once) { once = false; await writeFile(f.input, 'first row'); }
    return report;
  };
  const result = await runDelivery({ ...f, verify });
  assert.deepEqual(f.records.map(r => r.next_action), ['reverify', 'repair']);
  assert.equal(result.result, 'failed');
});

test('a changed acceptance baseline never passes even after a repair', async t => {
  const f = await fixture(t);
  const result = await runDelivery({ ...f, actions: { repair: () => writeFile(f.expected, 'first row') } });
  assert.equal(result.result, 'failed');
  assert(f.records.at(-1).problems.some(p => p.check === 'acceptance'));
});

test('resume preserves budget and diagnoses instead of repeating repairs', async t => {
  const f = await fixture(t);
  const first = await runDelivery(f);
  assert.equal(first.next_action, 'repair');
  const calls = [];
  const result = await runDelivery({ ...f, history: [first], actions: {
    repair: () => calls.push('repair'), diagnose: () => calls.push('diagnose'),
  } });
  assert.equal(result.next_action, 'stop-and-report');
  assert.deepEqual(calls, ['diagnose', 'diagnose']);
  assert.equal(f.records.length, 4);
  assert.equal((await runDelivery({ ...f, history: f.records })).next_action, 'stop-and-report');
  assert.equal(f.records.length, 4);
});

test('a decision, missing handler or different contract cannot trigger side effects', async t => {
  const f = await fixture(t);
  f.contract.decisions.push({ id: 'permission', question: 'Can staff export?', resolved: false });
  const result = await runDelivery({ ...f, actions: { 'request-decision': () => assert.fail() } });
  assert.equal(result.next_action, 'request-decision');
  assert.equal(result.contract_sha256, digest(f.contract));
  f.contract.outcome = 'another job';
  await assert.rejects(runDelivery({ ...f, history: [result] }), /history/);
});

test('environment recovery is scoped and cross-service evidence cannot be simulated', async t => {
  const f = await fixture(t);
  f.contract.checks[0].evidence_level = 'cross-service';
  await writeFile(f.input, 'all rows');
  let unavailable = true;
  const verify = async args => {
    const report = await f.verify(args);
    if (unavailable) report.checks[0].result = 'blocked';
    return report;
  };
  const result = await runDelivery({ ...f, verify, actions: {
    'resolve-environment': () => { unavailable = false; },
  } });
  assert.equal(unavailable, false);
  assert.equal(result.result, 'failed');
  assert.notEqual(result.next_action, 'deliver');
});

test('resume does not trust stale success', async t => {
  const f = await fixture(t);
  await writeFile(f.input, 'all rows');
  const result = await runDelivery(f);
  await writeFile(f.input, 'first row');
  assert.equal((await runDelivery({ ...f, history: [result] })).next_action, 'repair');
});

test('a runner launch error is recorded, recovered and verified without leaking stderr', async t => {
  const f = await fixture(t);
  await writeFile(f.input, 'all rows');
  let online = false;
  const verify = async args => {
    if (!online) throw new Error('sensitive runner stderr');
    return f.verify(args);
  };
  const result = await runDelivery({ ...f, verify, actions: {
    'resolve-environment': () => { online = true; },
  } });
  assert.deepEqual(f.records.map(entry => entry.next_action), ['resolve-environment', 'deliver']);
  assert.equal(result.result, 'passed');
  assert(!JSON.stringify(f.records).includes('sensitive'));
});

test('changes to a second consumer reopen its requirement even after a successful run', async t => {
  const f = await fixture(t);
  const client = join(f.root, 'consumer.txt');
  await writeFile(f.input, 'all rows');
  await writeFile(client, 'all rows');
  f.contract.inputs.push('consumer.txt');
  f.contract.checks.push({ id: 'consumer', kind: 'test', evidence_level: 'fixture', covers: ['AC-2'] });
  const verify = async args => {
    const report = await f.verify(args);
    const ok = (await readFile(client, 'utf8')) === (await readFile(f.input, 'utf8'));
    const path = 'client-' + args.attempt;
    await writeFile(join(f.root, path), String(ok));
    report.checks.push({ id: 'consumer', source: 'program', covers: ['AC-2'], evidence_level: 'fixture',
      result: ok ? 'passed' : 'failed', details: 'compare client result',
      artifacts: [{ path, sha256: await fileDigest(join(f.root, path)) }] });
    return report;
  };
  const initial = await runDelivery({ ...f, verify });
  assert.equal(initial.next_action, 'deliver');
  await writeFile(client, 'first row');
  const result = await runDelivery({ ...f, verify, history: [initial], actions: {
    repair: async entry => {
      assert.deepEqual(entry.problems.map(p => p.check), ['consumer']);
      await writeFile(client, 'all rows');
    },
  } });
  assert.equal(result.result, 'passed');
  assert.deepEqual(f.records.map(entry => entry.next_action), ['deliver', 'repair', 'deliver']);
});
