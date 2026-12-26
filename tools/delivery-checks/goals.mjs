// The host chooses the next *kind* of work. It never executes a proposed action
// or grants permissions. Amounts use one integer unit chosen for the task.
function requireValue(valid, message) {
  if (!valid) throw new Error('TIC goal: ' + message);
}

function note(value) {
  return typeof value === 'string' && value.trim() && value.length <= 1500;
}

function amount(value) {
  return Number.isSafeInteger(value) && value >= 0;
}

const checkName = value => typeof value === 'string' && /^[A-Za-z0-9_-]{1,60}$/.test(value);

export function startGoal({ outcome, scope, checks, budget, targets = {} }) {
  requireValue(note(outcome) && note(scope), 'describe the final outcome and authorized scope');
  requireValue(Array.isArray(checks) && checks.length && new Set(checks).size === checks.length &&
    checks.every(checkName), 'name the final checks');
  if (budget !== undefined) {
    requireValue(note(budget?.unit) && amount(budget.limit) && amount(budget.spent) &&
      budget.spent <= budget.limit, 'invalid or overdrawn budget');
  }
  for (const [id, metrics] of Object.entries(targets)) {
    requireValue(checks.includes(id) && Object.keys(metrics).length, 'unknown or empty metric check');
    for (const range of Object.values(metrics)) {
      const keys = Object.keys(range);
      requireValue(keys.length && keys.every(k => ['min', 'max'].includes(k) && Number.isFinite(range[k])) &&
        !(range.min > range.max), 'invalid metric bounds');
    }
  }
  return { outcome, scope, checks, budget, targets, revision: 0, history: [] };
}

export function recordStep(goal, input) {
  const { method, finding, routes, stop, spent, resolvedBy } = input;
  requireValue(Object.keys(input).every(k => ['method','finding','routes','stop','spent','resolvedBy'].includes(k)),
    'cannot change the outcome, scope, checks or cap at a checkpoint');
  requireValue(note(method) && note(finding) && Array.isArray(routes), 'record the method, observed result and routes');
  const budget = goal.budget;
  if (budget) requireValue(amount(spent) && spent >= budget.spent, 'provide nondecreasing cumulative spend including commitments');
  else requireValue(spent === undefined || spent === 0, 'no paid budget registered');
  if (stop) {
    requireValue(['decision','permission','external','budget','exhausted'].includes(stop.kind) &&
      note(stop.reason) && note(stop.evidence), 'explain the remaining blocker with evidence');
    if (stop.kind === 'exhausted') requireValue(checkName(stop.check), 'name the check proving this route is exhausted');
  }
  requireValue(routes.length || stop, 'give remaining routes or a documented blocker');
  for (const route of routes) {
    requireValue(note(route.name) && typeof route.allowed === 'boolean' &&
      (route.cost == null || amount(route.cost)), 'each route needs a name, allowed flag and optional integer cost');
  }
  if (resolvedBy !== undefined) requireValue(note(resolvedBy), 'record the evidence resolving the blocker');
  const remaining = budget ? budget.limit - spent : 0;
  const possible = routes.filter(r => r.allowed && amount(r.cost) && r.cost <= remaining);
  const tried = new Set([...goal.history.map(h => h.method), method]);
  const next = possible.find(r => !tried.has(r.name));
  const result = {
    ...goal, revision: goal.revision + 1, next, pause: undefined,
    blocker: stop || (resolvedBy ? undefined : goal.blocker),
    budget: budget && { ...budget, spent },
    history: [...goal.history, { method, finding, spent, resolvedBy }],
  };
  if (!possible.length) {
    const costBlocked = routes.some(r => r.allowed);
    result.pause = result.blocker || {
      kind: costBlocked ? 'budget' : 'permission',
      reason: costBlocked ? 'No affordable route with known cost' : 'No authorized route',
      evidence: { routes, remaining },
    };
  }
  return result;
}

export function decideGoal(goal, receipts) {
  if (goal.pause?.kind === 'exhausted') {
    const proof = receipts[goal.pause.check];
    if (!proof || proof.exit !== 0 || proof.revision !== goal.revision) {
      return { action: 'reverify', missing: [goal.pause.check] };
    }
  }
  if (goal.pause) return { action: 'paused', kind: goal.pause.kind };
  const missing = [];
  const missed = [];
  for (const id of goal.checks) {
    const receipt = Object.hasOwn(receipts, id) && receipts[id];
    if (!receipt || receipt.revision !== goal.revision || receipt.exit !== 0) {
      missing.push(id);
      continue;
    }
    if (!Object.hasOwn(goal.targets, id)) continue;
    for (const [name, range] of Object.entries(goal.targets[id])) {
      const value = receipt.metrics?.[name];
      if (!Number.isFinite(value)) return { action: 'reverify', missing: [id] };
      if (value < range.min || value > range.max) missed.push(id);
    }
  }
  if (missed.length) return { action: 'replan', missed: [...new Set(missed)] };
  if (missing.length) {
    return { action: goal.history.length && !goal.next ? 'replan' : 'continue', missing };
  }
  if (goal.blocker) return { action: 'paused', kind: goal.blocker.kind };
  return { action: 'deliver' };
}
