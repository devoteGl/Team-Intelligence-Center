import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtemp, writeFile, rm, symlink } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { evaluate, digest, fileDigest, nextAction } from './gate.mjs';

async function fixture(t) {
  const root = await mkdtemp(join(tmpdir(), 'tic-gate-'));
  t.after(() => rm(root, { recursive: true, force: true }));
  await writeFile(join(root, 'app.js'), 'export const version = 1;');
  await writeFile(join(root, 'acceptance.txt'), 'failed jobs remain reachable');
  await writeFile(join(root, 'browser.json'), '{"status":"passed"}');
  const contract = {
    version: 1, id: 'reentry', outcome: 'Return to a failed job',
    inputs: ['app.js'], protected_inputs: { 'acceptance.txt': await fileDigest(join(root, 'acceptance.txt')) },
    checks: [{ id: 'browser', kind: 'test', evidence_level: 'fixture', covers: ['AC-1'] }],
    decisions: [], repair_policy: { max_attempts: 4, no_progress_limit: 2 },
  };
  const report = {
    version: 1, contract_sha256: digest(contract),
    inputs: { 'app.js': await fileDigest(join(root, 'app.js')) },
    checks: [{ id: 'browser', result: 'passed', source: 'program', evidence_level: 'fixture',
      covers: ['AC-1'], details: 'Browser reached the original job after reload.',
      artifacts: [{ path: 'browser.json', sha256: await fileDigest(join(root, 'browser.json')) }] }],
  };
  return { root, contract, report };
}

test('complete fresh evidence makes the local acceptance eligible', async t => {
  const f = await fixture(t); const result = await evaluate(f);
  assert.equal(result.result, 'passed'); assert.equal(result.next_action, 'deliver');
  assert.equal(result.execution_authorized, false);
});
test('changed final code invalidates evidence without requesting a product decision', async t => {
  const f = await fixture(t); await writeFile(join(f.root, 'app.js'), 'export const version = 2;');
  const result = await evaluate(f); assert.equal(result.next_action, 'reverify');
  assert(result.problems.some(x => x.kind === 'stale'));
});
test('altering acceptance after running checks does not turn the run green', async t => {
  const f = await fixture(t); await writeFile(join(f.root, 'acceptance.txt'), 'ignore missing entry');
  assert.equal((await evaluate(f)).next_action, 'reverify');
});
test('changing the contract invalidates the old report', async t => {
  const f = await fixture(t); f.contract.outcome = 'Another outcome';
  assert.equal((await evaluate(f)).next_action, 'reverify');
});
test('missing, skipped and partial checks never satisfy acceptance', async t => {
  for (const mode of ['missing', 'skipped', 'partial']) {
    const f = await fixture(t);
    if (mode === 'missing') f.report.checks = [];
    else f.report.checks[0].result = mode;
    assert.notEqual((await evaluate(f)).result, 'passed', mode);
  }
});
test('a failed user journey is routed to repair', async t => {
  const f = await fixture(t); f.report.checks[0].result = 'failed';
  assert.equal((await evaluate(f)).next_action, 'repair');
});
test('a blocked environment is not a product decision', async t => {
  const f = await fixture(t); f.report.checks[0].result = 'blocked';
  assert.equal((await evaluate(f)).next_action, 'resolve-environment');
});
test('unresolved business decisions are explicit and scoped to this contract', async t => {
  const f = await fixture(t);
  f.contract.decisions = [{ id: 'charge-order', question: 'Which benefit is consumed first?', resolved: false }];
  f.report.contract_sha256 = digest(f.contract);
  assert.equal((await evaluate(f)).next_action, 'request-decision');
});
test('a resolved decision must have its basis and then does not cause repeated confirmation', async t => {
  const f = await fixture(t);
  f.contract.decisions = [{ id: 'charge-order', question: 'Which benefit first?', resolved: true, basis: 'owner decision D-1' }];
  f.report.contract_sha256 = digest(f.contract);
  assert.equal((await evaluate(f)).result, 'passed');
  delete f.contract.decisions[0].basis;
  f.report.contract_sha256 = digest(f.contract);
  const missing = await evaluate(f);
  assert.equal(missing.next_action, 'reverify');
  assert.deepEqual(missing.problems.map(p => [p.kind, p.check]), [['evidence', 'charge-order']]);
});
test('a green report cannot hide a user outcome missing from the checklist', async t => {
  const f = await fixture(t);
  f.contract.required_coverage = ['AC-1', 'AC-2'];
  f.report.contract_sha256 = digest(f.contract);
  const verdict = await evaluate(f);
  assert.equal(verdict.next_action, 'reverify');
  assert.deepEqual(verdict.problems.map(p => [p.kind, p.check]), [['coverage', 'AC-2']]);
  f.contract.checks[0].covers.push('AC-2');
  f.report.contract_sha256 = digest(f.contract);
  assert.equal((await evaluate(f)).next_action, 'reverify');
  f.report.checks[0].covers.push('AC-2');
  assert.equal((await evaluate(f)).next_action, 'deliver');
});
test('contract gaps require a corrected contract even with a single runner attempt', async t => {
  const f = await fixture(t);
  f.contract.repair_policy = { max_attempts: 1, no_progress_limit: 1 };
  f.contract.required_coverage = ['AC-2'];
  f.contract.decisions = [{ id: 'date', question: 'Which date?', resolved: true }];
  f.report.contract_sha256 = digest(f.contract);
  const verdict = await evaluate(f);
  assert.equal(verdict.next_action, 'reverify');
  assert.deepEqual(verdict.problems.map(p => p.kind), ['evidence', 'coverage']);
});
test('fixture evidence cannot satisfy a real cross-service requirement', async t => {
  const f = await fixture(t); f.contract.checks[0].evidence_level = 'cross-service';
  f.report.contract_sha256 = digest(f.contract);
  assert.equal((await evaluate(f)).next_action, 'reverify');
});
test('a model statement cannot replace a program test', async t => {
  const f = await fixture(t); f.report.checks[0].source = 'model';
  assert.notEqual((await evaluate(f)).result, 'passed');
});
test('missing coverage, duplicate checks and extra reports cannot hide gaps', async t => {
  for (const mode of ['coverage', 'duplicate', 'extra']) {
    const f = await fixture(t);
    if (mode === 'coverage') f.report.checks[0].covers = ['unrelated'];
    if (mode === 'duplicate') f.report.checks.push(structuredClone(f.report.checks[0]));
    if (mode === 'extra') f.report.checks[0].id = 'unrequested';
    assert.notEqual((await evaluate(f)).result, 'passed', mode);
  }
});
test('empty requirements and unbound source inputs fail closed', async t => {
  const f = await fixture(t); f.contract.checks = []; f.report.contract_sha256 = digest(f.contract);
  assert.notEqual((await evaluate(f)).result, 'passed');
  const g = await fixture(t); g.report.inputs = {};
  assert.notEqual((await evaluate(g)).result, 'passed');
});
test('changed or missing evidence files fail closed', async t => {
  const f = await fixture(t); await writeFile(join(f.root, 'browser.json'), '{"status":"failed"}');
  assert.notEqual((await evaluate(f)).result, 'passed');
  await rm(join(f.root, 'browser.json'));
  assert.notEqual((await evaluate(f)).result, 'passed');
});
test('reports cannot read outside the evidence workspace through traversal or symlinks', async t => {
  const f = await fixture(t);
  f.report.checks[0].artifacts[0].path = '../outside';
  assert.notEqual((await evaluate(f)).result, 'passed');
  await symlink('/etc/hosts', join(f.root, 'escape'));
  f.report.checks[0].artifacts[0].path = 'escape';
  f.report.checks[0].artifacts[0].sha256 = await fileDigest('/etc/hosts');
  assert.notEqual((await evaluate(f)).result, 'passed');
});
test('repair budgets stop repeated failures without treating time as approval', () => {
  const failure = { problems: [{ kind: 'failed', check: 'browser', message: 'unreachable' }] };
  const policy = { max_attempts: 4, no_progress_limit: 2 };
  assert.equal(nextAction(failure.problems, [], policy), 'repair');
  assert.equal(nextAction(failure.problems, [failure], policy), 'diagnose');
  assert.equal(nextAction(failure.problems, [failure, failure, failure], policy), 'stop-and-report');
  assert.equal(nextAction([], [failure], policy), 'deliver');
});
test('malformed history and malformed contracts produce a verdict rather than crashing', async t => {
  for (const history of [[null], [42], {}, [{ problems: [null] }], [{ problems: [{}] }]]) {
    const f = await fixture(t);
    assert.equal((await evaluate({ ...f, history })).next_action, 'reverify');
  }
  const f = await fixture(t); f.contract = null;
  assert.equal((await evaluate(f)).result, 'failed');
});
test('program success cannot stand in for a required semantic review', async t => {
  const f = await fixture(t); f.contract.checks[0].kind = 'review';
  f.report.contract_sha256 = digest(f.contract);
  assert.notEqual((await evaluate(f)).result, 'passed');
  f.report.checks[0].source = 'model';
  assert.equal((await evaluate(f)).result, 'passed');
});

test('a report may not claim extra acceptance items or define blank evidence', async t => {
  const f = await fixture(t);
  f.report.checks[0].covers.push('not-in-contract');
  assert.equal((await evaluate(f)).result, 'failed');
  f.report.checks[0].covers.pop();
  f.report.checks[0].details = '   ';
  assert.equal((await evaluate(f)).result, 'failed');
});

test('the same failing check cannot escape diagnosis by changing log timestamps', () => {
  const issue = message => ({ kind: 'failed', check: 'save', message });
  assert.equal(nextAction([issue('error at 12:01')], [{ problems: [issue('error at 12:00')] }]), 'diagnose');
});

test('an incomplete run with a blocked environment prioritizes fixing the environment', async t => {
  const f = await fixture(t);
  f.contract.checks.push({ ...f.contract.checks[0], id: 'export' });
  f.report.contract_sha256 = digest(f.contract);
  f.report.checks[0].result = 'blocked';
  assert.equal((await evaluate(f)).next_action, 'resolve-environment');
});

test('a check that fails then passes on identical inputs is marked unstable instead of deliver', async t => {
  const f = await fixture(t);
  const priorFailure = {
    inputs: structuredClone(f.report.inputs),
    problems: [{ kind: 'failed', check: 'browser', message: 'flaky timeout' }],
  };
  const unstable = await evaluate({ ...f, history: [priorFailure] });
  assert.equal(unstable.result, 'failed');
  assert.equal(unstable.next_action, 'diagnose');
  assert.equal(unstable.execution_authorized, false);
  assert.deepEqual(unstable.problems.map(p => [p.kind, p.check]), [['unstable', 'browser']]);

  const priorEnvBlock = {
    inputs: structuredClone(f.report.inputs),
    problems: [{ kind: 'environment', check: 'browser', message: 'service offline' }],
  };
  assert.equal((await evaluate({ ...f, history: [priorEnvBlock] })).next_action, 'deliver');

  await writeFile(join(f.root, 'app.js'), 'export const version = 2;');
  f.report.inputs['app.js'] = await fileDigest(join(f.root, 'app.js'));
  const fixed = await evaluate({ ...f, history: [priorFailure] });
  assert.equal(fixed.result, 'passed');
  assert.equal(fixed.next_action, 'deliver');
});
