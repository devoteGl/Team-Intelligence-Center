import { createHash } from 'node:crypto';
import { readFile, realpath } from 'node:fs/promises';
import { resolve, relative, isAbsolute, sep } from 'node:path';
import { pathToFileURL } from 'node:url';
import Ajv from 'ajv';

export const digest = value => createHash('sha256').update(JSON.stringify(value)).digest('hex');
export const fileDigest = async path => createHash('sha256').update(await readFile(path)).digest('hex');
const schema = JSON.parse(await readFile(new URL('./schemas.json', import.meta.url), 'utf8'));
const ajv = new Ajv({ allErrors: true, strict: true });
ajv.addSchema(schema, 'delivery');
const validators = Object.fromEntries(['contract', 'report'].map(name =>
  [name, ajv.compile({ $ref: `delivery#/definitions/${name}` })]));

// Volatile runner prose (timestamps, retry ids) is not a change in failed coverage.
const signature = problems => digest(problems.map(({ kind, check }) => JSON.stringify([kind, check])).sort());
export function nextAction(problems, history = [], policy = { max_attempts: 4, no_progress_limit: 2 }) {
  if (!problems.length) return 'deliver';
  if (problems.some(p => p.kind === 'decision')) return 'request-decision';
  if (history.length + 1 >= policy.max_attempts) return 'stop-and-report';
  const current = signature(problems);
  let repeated = 1;
  for (const previous of [...history].reverse()) {
    if (!Array.isArray(previous.problems) || signature(previous.problems) !== current) break;
    repeated++;
  }
  if (repeated >= policy.no_progress_limit) return 'diagnose';
  if (problems.some(p => p.kind === 'environment')) return 'resolve-environment';
  if (problems.some(p => p.kind === 'unstable')) return 'diagnose';
  if (problems.some(p => p.kind === 'schema' || p.kind === 'stale' || p.kind === 'coverage' || p.kind === 'evidence')) return 'reverify';
  return 'repair';
}

async function confinedFile(root, path) {
  if (!path || isAbsolute(path) || path.includes('\\') || path.split('/').includes('..')) throw new Error('path must stay inside workspace');
  const actual = await realpath(resolve(root, path));
  const rel = relative(root, actual);
  if (rel === '..' || rel.startsWith(`..${sep}`) || isAbsolute(rel)) throw new Error('symlink leaves workspace');
  return actual;
}

export function validateContract(contract) {
  if (!validators.contract(contract)) throw new Error(ajv.errorsText(validators.contract.errors));
  for (const items of [contract.checks, contract.decisions]) {
    if (new Set(items.map(item => item.id)).size !== items.length) throw new Error('duplicate contract id');
  }
}

// Check the caller's original goals before a runner or a write can start.
export function contractGaps(contract) {
  const problems = [];
  for (const decision of contract.decisions) {
    if (!decision.resolved) {
      problems.push({ kind: 'decision', check: decision.id, message: decision.question });
    } else if (!decision.basis?.trim()) {
      problems.push({ kind: 'evidence', check: decision.id, message: 'recover the basis of the existing decision' });
    }
  }
  if (contract.required_coverage) {
    const covered = new Set(contract.checks.flatMap(check => check.covers));
    for (const id of contract.required_coverage) {
      if (!covered.has(id)) problems.push({ kind: 'coverage', check: id, message: 'no check covers this requirement' });
    }
  }
  return problems;
}

export async function snapshotInputs(root, paths) {
  const workspace = await realpath(root);
  const pairs = [];
  for (const path of paths) pairs.push([path, await fileDigest(await confinedFile(workspace, path))]);
  return Object.fromEntries(pairs);
}

// This verifies coverage and freshness, not the truth of a model-written assertion.
// CI/host must supply the trusted contract and native reports independently of the builder.
export async function evaluate({ root, contract, report, history = [] }) {
  const problems = [];
  const add = (kind, check, message) => problems.push({ kind, check, message });
  for (const [name, value] of Object.entries({ contract, report })) {
    if (!validators[name](value)) add('schema', name, ajv.errorsText(validators[name].errors));
  }
  if (!Array.isArray(history) || history.some(h => !h || !Array.isArray(h.problems)
      || h.problems.some(p => !p || ['kind', 'check', 'message'].some(key => typeof p[key] !== 'string')))) {
    add('schema', 'history', 'history must contain previous verdicts');
  }
  if (problems.length) return { result: 'failed', next_action: 'reverify', problems, execution_authorized: false };
  const gaps = contractGaps(contract);
  problems.push(...gaps);
  const finish = () => ({
    result: problems.length ? 'failed' : 'passed',
    next_action: gaps.length ? nextAction(gaps) : nextAction(problems, history, contract.repair_policy),
    problems, execution_authorized: false,
  });
  try { root = await realpath(root); } catch { add('environment', 'workspace', 'workspace unavailable'); return finish(); }
  if (digest(contract) !== report.contract_sha256) add('stale', 'contract', 'report belongs to a different contract');
  for (const [label, entries] of [['contract', contract.checks], ['report', report.checks], ['decisions', contract.decisions]]) {
    const seen = new Set();
    for (const item of entries) {
      if (seen.has(item.id)) add('schema', item.id, `duplicate ${label} id`);
      seen.add(item.id);
    }
  }
  const verifyFile = async (path, expected, label) => {
    try {
      if (await fileDigest(await confinedFile(root, path)) !== expected) add('stale', label, `fingerprint changed: ${path}`);
    } catch (error) { add('evidence', label, `file unavailable or unsafe: ${path}`); }
  };
  for (const [path, sha] of Object.entries(contract.protected_inputs)) await verifyFile(path, sha, 'acceptance');
  const expectedInputs = new Set(contract.inputs);
  for (const path of contract.inputs) {
    if (!report.inputs[path]) add('coverage', path, 'input fingerprint missing');
    else await verifyFile(path, report.inputs[path], 'implementation');
  }
  for (const path of Object.keys(report.inputs)) if (!expectedInputs.has(path)) add('schema', path, 'unexpected input');
  const currentInputsDigest = digest(report.inputs);
  const failedOnSameInputs = new Set();
  for (const previous of history) {
    if (!previous.inputs || typeof previous.inputs !== 'object' || Array.isArray(previous.inputs)) continue;
    if (digest(previous.inputs) !== currentInputsDigest) continue;
    for (const p of previous.problems) {
      if (p.kind === 'failed' || p.kind === 'unstable') failedOnSameInputs.add(p.check);
    }
  }
  const actual = new Map(report.checks.map(c => [c.id, c]));
  const expectedChecks = new Set(contract.checks.map(c => c.id));
  for (const check of contract.checks) {
    const run = actual.get(check.id);
    if (!run) { add('coverage', check.id, 'required check missing'); continue; }
    if (run.result !== 'passed') add(run.result === 'blocked' ? 'environment' : run.result === 'partial' ? 'coverage' : 'failed', check.id, run.details);
    else if (failedOnSameInputs.has(check.id)) add('unstable', check.id, 'check failed then passed on identical inputs without a verified fix');
    if (check.kind === 'test' && run.source !== 'program') add('evidence', check.id, 'program test requires program evidence');
    if (check.kind === 'review' && run.source === 'program') add('evidence', check.id, 'semantic review requires a model or human assessment');
    if (run.evidence_level !== check.evidence_level) add('evidence', check.id, 'evidence boundary differs from contract');
    for (const claim of check.covers) if (!run.covers.includes(claim)) add('coverage', check.id, `unverified claim: ${claim}`);
    for (const claim of run.covers) if (!check.covers.includes(claim)) add('coverage', check.id, `undeclared claim: ${claim}`);
    for (const artifact of run.artifacts) await verifyFile(artifact.path, artifact.sha256, check.id);
  }
  for (const id of actual.keys()) if (!expectedChecks.has(id)) add('schema', id, 'unrequested check');
  return finish();
}

if (process.argv[1] && import.meta.url === pathToFileURL(resolve(process.argv[1])).href) {
  const [contractPath, reportPath, root, historyPath] = process.argv.slice(2);
  try {
    if (!contractPath || !reportPath || !root) throw new Error('usage: node gate.mjs CONTRACT REPORT WORKSPACE [HISTORY]');
    const read = async path => JSON.parse(await readFile(path, 'utf8'));
    const result = await evaluate({ root, contract: await read(contractPath), report: await read(reportPath), history: historyPath ? await read(historyPath) : [] });
    process.stdout.write(JSON.stringify(result, null, 2) + '\n');
    process.exitCode = result.result === 'passed' ? 0 : 1;
  } catch (error) {
    process.stderr.write(error.message + '\n'); process.exitCode = 2;
  }
}
