import { test } from 'node:test';
import assert from 'node:assert/strict';
import { startGoal, recordStep, decideGoal } from './goals.mjs';

const input = {
  outcome: 'Make the published result usable', scope: 'isolated experiments',
  checks: ['accept'], budget: { unit: 'cents', limit: 500, spent: 150 },
  targets: { accept: { recall: { min: 90 }, falseAlarm: { max: 10 } } },
};
const step = {
  method: 'whole batch', finding: 'correctly detected only 7/28', spent: 200,
  routes: [
    { name: 'outside scope', allowed: false, cost: 0 },
    { name: 'too expensive', allowed: true, cost: 301 },
    { name: 'offline', allowed: true, cost: 0 },
  ],
};
const proof = (revision, recall, falseAlarm) => ({
  accept: { revision, exit: 0, metrics: { recall, falseAlarm } },
});

test('intermediate success and wrong, missing or stale metrics never close the goal', () => {
  const goal = startGoal(input);
  assert.equal(decideGoal(goal, {}).action, 'continue');
  assert.equal(decideGoal(goal, proof(0, 90, 11)).action, 'replan');
  assert.equal(decideGoal(goal, proof(0, 89, 10)).action, 'replan');
  assert.equal(decideGoal(goal, proof(0, 95, '1')).action, 'reverify');
  assert.equal(decideGoal(goal, proof(0, 90, 10)).action, 'deliver');
  const advanced = recordStep(goal, step);
  assert.equal(advanced.next.name, 'offline');
  assert.equal(decideGoal(advanced, proof(0, 90, 10)).action, 'continue');
  assert.equal(decideGoal(advanced, proof(1, 90, 10)).action, 'deliver');
});

test('honor the cumulative cap, unknown cost, denied actions and independent work', () => {
  const goal = startGoal(input);
  const one = route => recordStep(goal, { ...step, routes: [route] });
  assert.equal(one({ name: 'at cap', allowed: true, cost: 300 }).next.cost, 300);
  for (const route of [step.routes[0], step.routes[1], { name: 'unknown cost', allowed: true }]) {
    const paused = one(route);
    assert.equal(decideGoal(paused, proof(1, 99, 1)).action, 'paused');
  }
  const exhausted = recordStep(goal, { ...step, spent: 500 });
  assert.equal(exhausted.next.name, 'offline');
  assert.throws(() => recordStep(exhausted, step));
  assert.throws(() => recordStep(goal, { ...step, spent: -1 }));
  assert.throws(() => recordStep(goal, { ...step, budget: { limit: 9000 } }));
  assert.throws(() => recordStep(goal, { ...step, routes: [] }));
  assert.throws(() => startGoal({ ...input, checks: [] }));
  assert.throws(() => startGoal({ ...input, targets: { other: {} } }));
  assert.equal(recordStep(startGoal({ ...input, budget: undefined }), {
    ...step, spent: 0, routes: [step.routes[1]],
  }).pause.kind, 'budget');
});

test('no progress requires an alternative, stopping requires a concrete reason', () => {
  const first = recordStep(startGoal(input), step);
  const repeated = recordStep(first, { ...step, routes: [{name: step.method, allowed:true, cost:1}] });
  assert.equal(decideGoal(repeated, {}).action, 'replan');
  const end = { ...step, routes: [], stop: {kind:'exhausted', reason:'tested every combination', evidence:'report.csv', check:'limit'} };
  assert.throws(() => recordStep(first, { ...end, stop: {kind:'done'} }));
  const paused = recordStep(first, end);
  assert.equal(decideGoal(paused, {}).action, 'reverify');
  assert.equal(decideGoal(paused, { limit: {exit:0,revision:2} }).action, 'paused');
  assert.equal(paused.pause.kind, 'exhausted');
});

test('overspend and unresolved blockers survive a passing local command', () => {
  assert.throws(() => startGoal({ ...input, budget: { ...input.budget, spent: 501 } }));
  const goal = startGoal(input);
  const over = recordStep(goal, { ...step, spent: 501 });
  assert.equal(over.budget.spent, 501);
  assert.equal(decideGoal(over, proof(1, 99, 1)).action, 'paused');
  const stop = { kind: 'external', reason: 'awaiting availability', evidence: 'status failed' };
  const local = recordStep(goal, { ...step, stop });
  assert.equal(decideGoal(local, {}).action, 'continue');
  assert.equal(decideGoal(local, proof(1, 99, 1)).action, 'paused');
  const resumed = recordStep(local, { ...step, resolvedBy: 'verified available' });
  assert.equal(decideGoal(resumed, proof(2, 99, 1)).action, 'deliver');
});
