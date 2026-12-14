// Only host-supplied callbacks can perform work. Never execute commands from a report.
import { digest, evaluate, nextAction, snapshotInputs, validateContract } from './gate.mjs';

function failed(kind, check, message) {
  return { result: 'failed', problems: [{ kind, check, message }], execution_authorized: false };
}

async function attemptCheck(root, contract, verify, attempt) {
  const contract_sha256 = digest(contract);
  const decision = contract.decisions.find(d => !d.resolved || !d.basis?.trim());
  if (decision) return failed('decision', decision.id, decision.question);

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
  const verdict = await evaluate({ root, contract, report });
  if (contract.inputs.some(path => report?.inputs?.[path] !== inputs[path])) {
    return { ...failed('stale', 'implementation', 'report did not use the pre-run inputs'), inputs };
  }
  return { ...verdict, inputs, report_sha256: digest(report) };
}

// Callers provide a trusted runner, any authorized repair handlers, and a durable
// record sink when the task must be resumable. Every action requires a fresh run.
export async function runDelivery({ root, contract, verify, actions = {}, record, history = [] }) {
  if (typeof verify !== 'function' || typeof record !== 'function') {
    throw new TypeError('verify and record callbacks are required');
  }
  contract = structuredClone(contract);
  validateContract(contract);
  const contract_sha256 = digest(contract);
  const past = structuredClone(history);
  if (!Array.isArray(past) || past.some((row, i) => !row || row.attempt !== i + 1 ||
      row.contract_sha256 !== contract_sha256 || !Array.isArray(row.problems) ||
      row.problems.some(p => !p || typeof p.kind !== 'string' || typeof p.check !== 'string'))) {
    throw new Error('history must contain ordered attempts for the same contract');
  }
  const policy = contract.repair_policy;
  while (past.length < policy.max_attempts) {
    const attempt = past.length + 1;
    const result = await attemptCheck(root, contract, verify, attempt);
    const action = nextAction(result.problems, past, policy);
    const entry = { ...result, attempt, contract_sha256, next_action: action };
    await record(structuredClone(entry));
    past.push(entry);

    if (['deliver', 'request-decision', 'stop-and-report'].includes(action)) return entry;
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
