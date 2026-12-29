// Only host-supplied callbacks can perform work. Never execute commands from a report.
import { contractGaps, digest, evaluate, nextAction, snapshotInputs, validateContract } from './gate.mjs';

function failed(kind, check, message) {
  return { result: 'failed', problems: [{ kind, check, message }], execution_authorized: false };
}

function verifiedFiles(report) {
  return Object.fromEntries(report.checks.flatMap(c => c.artifacts.map(a => [a.path, a.sha256])));
}

async function attemptCheck(root, contract, verify, attempt, history = []) {
  const contract_sha256 = digest(contract);

  let inputs;
  try {
    const baseline = await snapshotInputs(root, Object.keys(contract.protected_inputs));
    if (digest(baseline) !== digest(contract.protected_inputs)) {
      return failed('stale', 'acceptance', 'restore or independently reapprove the changed baseline');
    }
    inputs = await snapshotInputs(root, contract.inputs);
  } catch {
    return failed('environment', 'workspace', 'required input unavailable or outside workspace');
  }

  let report;
  try {
    report = await verify({ attempt, inputs: structuredClone(inputs), contract_sha256 });
  } catch {
    // Native test failures belong in the report. Never log raw runner exceptions.
    return { ...failed('environment', 'runner', 'runner did not produce a report'), inputs };
  }
  const verdict = await evaluate({ root, contract, report, history });
  if (contract.inputs.some(path => report?.inputs?.[path] !== inputs[path])) {
    return { ...failed('stale', 'implementation', 'report did not use the pre-run inputs'), inputs };
  }
  const artifacts = verdict.result === 'passed' ? verifiedFiles(report) : {};
  return { ...verdict, inputs, artifacts, report_sha256: digest(report) };
}

function preflight({ contract, verify, record, history = [] }) {
  if (typeof verify !== 'function' || typeof record !== 'function') {
    throw new TypeError('verify and record callbacks are required');
  }

  validateContract(contract);
  const contract_sha256 = digest(contract);
  const past = structuredClone(history);
  if (!Array.isArray(past) || past.some((row, i) => !row || row.attempt !== i + 1 ||
      row.contract_sha256 !== contract_sha256 || !Array.isArray(row.problems) ||
      row.problems.some(p => !p || typeof p.kind !== 'string' || typeof p.check !== 'string'))) {
    throw new Error('history must contain ordered attempts for the same contract');
  }
  return { past, contract_sha256 };
}

// Callers provide a trusted runner, any authorized repair handlers, and a durable
// record sink when the task must be resumable. Every action requires a fresh run.
export async function runDelivery({ root, contract, verify, actions = {}, record, history = [] }) {
  contract = structuredClone(contract);
  const { past, contract_sha256 } = preflight({ contract, verify, record, history });
  const gaps = contractGaps(contract);
  const policy = contract.repair_policy;
  while (past.length < policy.max_attempts) {
    const attempt = past.length + 1;
    const result = gaps.length
      ? { result: 'failed', problems: gaps, execution_authorized: false }
      : await attemptCheck(root, contract, verify, attempt, past);
    const action = gaps.length ? nextAction(gaps) : nextAction(result.problems, past, policy);
    const entry = { ...result, attempt, contract_sha256, next_action: action };
    await record(structuredClone(entry));
    past.push(entry);

    // A retry with the same frozen contract cannot supply missing decisions or checks.
    if (gaps.length || ['deliver', 'request-decision', 'stop-and-report'].includes(action)) return entry;
    // Retrying a changed test oracle cannot resolve the missing independent basis.
    if (result.problems.some(p => p.check === 'acceptance' && p.kind === 'stale')) return entry;
    if (typeof actions[action] === 'function') {
      await actions[action](structuredClone(entry));
    } else if (action !== 'reverify') {
      return entry;
    }
  }
  return { ...failed('budget', 'history', 'attempt budget exhausted'), next_action: 'stop-and-report' };
}

// Reuse only local, independent evidence the host explicitly supplies on resume.
// A previous generation of a dependency or a live service needs a fresh check.
async function reusableResult({ root, contract, history, previousReport, requires }) {
  const last = history.at(-1);
  if (!previousReport || requires.length || last?.next_action !== 'deliver' ||
      last.result !== 'passed' || last.problems.length ||
      contract.checks.some(check => check.evidence_level !== 'fixture')) return;
  let report;
  try {
    report = structuredClone(previousReport);
    if (digest(report) !== last.report_sha256) return;
  } catch {
    // Unreadable cached data is a cache miss, not a failure of other tasks.
    return;
  }
  const verdict = await evaluate({ root, contract, report, history });
  if (verdict.result !== 'passed') return;
  return { ...verdict, inputs: report.inputs, artifacts: verifiedFiles(report) };
}

// An opt-in host adapter. Only functions supplied by the caller can do work.
// Re-enter a started task through readback, never by replaying an uncertain write.
export async function runPlan({ tasks, record, started = [] }) {
  if (!Array.isArray(tasks) || !tasks.length || typeof record !== 'function') throw new TypeError('tasks and record required');
  const pending = new Map();
  const gaps = new Map();
  if (!Array.isArray(started)) throw new TypeError('prior task IDs required');
  const dispatched = new Set(started);
  tasks = tasks.map(t => ({
    ...t, contract: structuredClone(t.contract), requires: structuredClone(t.requires ?? []),
    history: structuredClone(t.history ?? []),
  }));
  for (const task of tasks) {
    preflight({ ...task, record });
    if (task.execute != null && typeof task.execute !== 'function') throw new TypeError('invalid executor');
    if (task.readback != null && typeof task.readback !== 'function') throw new TypeError('invalid readback');
    const id = task.contract.id;
    const problems = contractGaps(task.contract);
    if (problems.length) gaps.set(id, problems);
    if (pending.has(id) || !Array.isArray(task.requires ?? [])) throw new Error('invalid plan or duplicate task');
    pending.set(id, task);
  }
  const order = [];
  while (pending.size) {
    const available = [...pending].filter(([, t]) => (t.requires ?? []).every(id => order.includes(id)));
    if (!available.length) throw new Error('missing dependency or cyclic plan');
    for (const [id] of available) { order.push(id); pending.delete(id); }
  }
  if (started.some(id => !order.includes(id))) throw new Error('unknown prior task');
  const outcomes = new Map(), byId = new Map(tasks.map(t => [t.contract.id, t]));
  async function confirmed(task) {
    try { return typeof task.readback === 'function' && await task.readback() === 'confirmed'; }
    catch { return false; }
  }
  const generations = new Map(), verifiedAgainst = new Map();
  async function current(id) {
    const task = byId.get(id), row = outcomes.get(id);
    if (row?.next_action !== 'deliver') return false;
    if (task.requires.some(dep => generations.get(dep) !== verifiedAgainst.get(id).get(dep))) return false;
    try {
      const expected = { ...task.contract.protected_inputs, ...row.inputs, ...row.artifacts };
      const inputs = await snapshotInputs(task.root, Object.keys(expected));
      return Object.entries(expected).every(([path, hash]) => inputs[path] === hash);
    } catch { return false; }
  }

  async function check(id) {
    const task = byId.get(id);
    if (task.history.length >= task.contract.repair_policy.max_attempts) {
      outcomes.set(id, { next_action: 'stop-and-report' });
      await record({ id, state: 'stop-and-report', reason: 'budget' });
      return;
    }
    const basis = new Map(task.requires.map(dep => [dep, generations.get(dep)]));
    let recordingFailed = false;
    try {
      const result = await runDelivery({ ...task, record: async attempt => {
        const snapshot = structuredClone(attempt);
        try { await record({ id, state:'checked', attempt }); }
        catch (error) { recordingFailed = true; throw error; }
        task.history.push(snapshot);
      } });
      outcomes.set(id, result);
      generations.set(id, task.history.length);
      verifiedAgainst.set(id, basis);
    } catch (error) {
      if (recordingFailed) throw error;
      outcomes.set(id, { next_action: 'reconcile' });
      await record({ id, state:'reconcile' });
    }
  }

  // Recheck passed tasks inside the original budget. A repair may invalidate
  // an earlier task; a new generation invalidates consumers even if its files
  // happen to have the same bytes. Never repeat execute during this loop.
  async function settle(ids) {
    let changed;
    do {
      changed = false;
      for (const id of ids) {
        if (outcomes.get(id)?.next_action !== 'deliver') continue;
        const task = byId.get(id);
        const blocked = task.requires.filter(dep => outcomes.get(dep)?.next_action !== 'deliver');
        if (blocked.length) {
          outcomes.set(id, { next_action:'dependency', blocked });
          await record({ id, state:'dependency', blocked });
        } else if (task.readback && (task.execute || dispatched.has(id)) && !await confirmed(task)) {
          // A valid file fingerprint cannot attest to a changed external result.
          outcomes.set(id, { next_action: 'reconcile' });
          await record({ id, state: 'reconcile' });
        } else if (!await current(id)) {
          await record({ id, state:'reverify' });
          await check(id);
          changed = true;
        }
      }
    } while (changed);
  }

  const ancestors = new Map();
  for (const id of order) {
    const task = byId.get(id);
    const deps = new Set(task.requires.flatMap(dep => [...ancestors.get(dep), dep]));
    ancestors.set(id, deps);
    await settle(deps);
    const blocked = task.requires.filter(dep => outcomes.get(dep)?.next_action !== 'deliver');
    const event = async (state, details = {}) => record({ id, state, ...details });
    let next;
    if (blocked.length) next = 'dependency';
    else if (gaps.has(id)) next = nextAction(gaps.get(id));
    else if (dispatched.has(id) || task.history?.length) {
      if ((dispatched.has(id) || task.execute) && !await confirmed(task)) next = 'reconcile';
    } else if (task.execute) {
      if (task.authorized !== true) next = 'authorization';
      else {
        const expected = task.contract.protected_inputs;
        let intact = false;
        try {
          intact = digest(await snapshotInputs(task.root, Object.keys(expected))) === digest(expected);
        } catch { /* Missing baselines must not permit a write. */ }
        if (!intact) next = 'reverify';
        else {
          await event('started', { contract_sha256: digest(task.contract) });
          let uncertain = false;
          try { await task.execute(); }
          catch { uncertain = true; }
          if ((uncertain || task.readback) && !await confirmed(task)) next = 'reconcile';
        }
      }
    }
    if (next) {
      outcomes.set(id, { next_action: next, blocked });
      const details = { blocked };
      if (gaps.has(id)) details.problems = structuredClone(gaps.get(id));
      await event(next, details);
      continue;
    }
    const reused = await reusableResult(task);
    if (reused) {
      outcomes.set(id, reused);
      generations.set(id, task.history.length);
      verifiedAgainst.set(id, new Map());
      await event('reused', { report_sha256: task.history.at(-1).report_sha256 });
      continue;
    }
    await check(id);
  }
  await settle(order);
  const steps = Object.fromEntries([...outcomes].map(([id, value]) => [id, value.next_action]));
  return { order, steps, complete: order.every(id => steps[id] === 'deliver'), gaps: Object.fromEntries(gaps) };
}
