import { mkdtemp, mkdir, copyFile, readFile, writeFile, symlink } from 'node:fs/promises';
import { resolve, join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { spawn } from 'node:child_process';
import { evaluate, fileDigest } from './gate.mjs';
import { runDelivery } from './loop.mjs';
import { chromium } from '@playwright/test';

const here = dirname(fileURLToPath(import.meta.url));
// If the runner itself cannot start, none of the negative controls are product evidence.
try {
  const browser = await chromium.launch({ headless:true, executablePath: process.env.TIC_CHROMIUM_PATH || undefined });
  await browser.close();
} catch {
  console.error('Chromium preflight failed. Check TIC_CHROMIUM_PATH or the Playwright browser installation.');
  process.exit(2);
}

const parent = resolve(process.argv[2] || join(here, '../../.tic/local/delivery-replays'));
await mkdir(parent, { recursive: true });
const root = await mkdtemp(join(parent, 'run-'));
for (const name of ['fixture.mjs', 'journey.spec.mjs', 'playwright.config.mjs', 'package-lock.json']) await copyFile(join(here, name), join(root, name));
await symlink(join(here, 'node_modules'), join(root, 'node_modules'), 'dir');
const cases = [
  { id: 'H1', source: 'historical-reconstruction', expectation: 'Reenter a failed case from the user entry and retain the draft.' },
  { id: 'H2', source: 'historical-reconstruction', expectation: 'Preserve existing search, preview and download capabilities.' },
  { id: 'H3', source: 'historical-reconstruction', expectation: 'List and detail agree on package eligibility.' },
  { id: 'S1', source: 'synthetic-neighbor', expectation: 'Save is durable, not merely a success message.' },
  { id: 'S2', source: 'synthetic-neighbor', expectation: 'The downloaded artifact contains expected output.' },
  { id: 'S3', source: 'synthetic-neighbor', expectation: 'Interactive control has an accessible name.' },
  { id: 'C1', source: 'positive-control', expectation: 'Unchanged read-only behavior remains available.' },
  { id: 'C2', source: 'positive-control', expectation: 'A complete package is eligible in both views.' },
];
await writeFile(join(root, 'requirements.json'), JSON.stringify(cases, null, 2));
const contract = {
  version: 1, id: 'historical-rework-reconstruction', outcome: 'Detect reconstructed defects and verify repaired fixtures.',
  inputs: ['fixture.mjs', 'variant.txt'], protected_inputs: {},
  checks: cases.map(c => ({ id: c.id, kind: 'test', evidence_level: 'fixture', covers: [c.id] })),
  decisions: [], repair_policy: { max_attempts: 2, no_progress_limit: 2 },
};
for (const name of ['requirements.json', 'journey.spec.mjs', 'playwright.config.mjs', 'package-lock.json']) contract.protected_inputs[name] = await fileDigest(join(root, name));
const variant = join(root, 'variant.txt');
await writeFile(variant, 'historical');
await writeFile(join(root, 'contract.json'), JSON.stringify(contract, null, 2));
const attempts = [];
const versions = {};

async function runBrowser({ attempt, inputs, contract_sha256 }) {
  const name = await readFile(variant, 'utf8');
  const dir = join(root, 'attempt-' + attempt);
  await mkdir(dir);
  const exitCode = await new Promise((done, reject) => {
    const child = spawn(process.execPath, [join(here, 'node_modules/@playwright/test/cli.js'),
      'test', '--config=playwright.config.mjs', '--project=' + name], {
      cwd: root, env: { ...process.env, TIC_ATTEMPT_DIR: dir },
      timeout: 120000, stdio: ['ignore', 'pipe', 'pipe'],
    });
    let output = '';
    child.stdout.on('data', chunk => { output += chunk; });
    child.stderr.on('data', chunk => { output += chunk; });
    child.on('error', reject);
    child.on('close', code => writeFile(join(dir, 'runner.log'), output).then(() => done(code), reject));
  });
  const path = 'attempt-' + attempt + '/native-report.json';
  const native = JSON.parse(await readFile(join(root, path), 'utf8'));
  if (native.errors?.length || ![0, 1].includes(exitCode)) throw Error('Invalid runner result');
  const artifact = { path, sha256: await fileDigest(join(root, path)) };
  const checks = [];
  function collect(suite) {
    for (const spec of suite.specs || []) for (const run of spec.tests) {
      if (run.projectName !== name) continue;
      const id = spec.title.split(' ')[0];
      const passed = run.status === 'expected' && run.results.length > 0 && run.results.every(r => r.status === 'passed');
      checks.push({ id, result: passed ? 'passed' : 'failed', source: 'program', evidence_level: 'fixture',
        covers: [id], details: spec.title, artifacts: [artifact] });
    }
    for (const nested of suite.suites || []) collect(nested);
  }
  for (const suite of native.suites) collect(suite);
  if ((exitCode === 0) !== checks.every(c => c.result === 'passed')) throw Error('Exit/report mismatch');
  const report = { version: 1, contract_sha256, inputs, checks };
  versions[name] = { exitCode, checks: checks.map(({ id, result }) => ({ id, result })) };
  await writeFile(join(dir, 'report.json'), JSON.stringify(report, null, 2));
  return report;
}

const final = await runDelivery({
  root, contract, verify: runBrowser,
  record: async verdict => {
    attempts.push(verdict);
    await writeFile(join(root, 'verdict-' + verdict.attempt + '.json'), JSON.stringify(verdict, null, 2));
  },
  // This handler swaps a prepared fixture only after the expected defects are observed.
  actions: { repair: async () => {
    const initial = versions.historical;
    if (!initial || initial.exitCode !== 1 || !cases.every(c =>
      initial.checks.find(x => x.id === c.id)?.result === (c.id.startsWith('C') ? 'passed' : 'failed'))) {
      throw Error('Unexpected controls or failure pattern. Inspect ' + root);
    }
    await writeFile(variant, 'repaired');
  } },
});
if (final.result !== 'passed' || attempts.length !== 2 || attempts[0].next_action !== 'repair' ||
    attempts[0].inputs['variant.txt'] === final.inputs['variant.txt']) {
  throw Error('Browser repair loop did not complete. Inspect ' + root);
}
const report = JSON.parse(await readFile(join(root, 'attempt-2/report.json'), 'utf8'));
const source = join(root, 'fixture.mjs');
const original = await readFile(source, 'utf8');
let stale;
try {
  await writeFile(source, original + '\n// unverified mutation\n');
  stale = await evaluate({ root, contract, report });
} finally {
  await writeFile(source, original);
}
const summary = {
  verification_kind: 'local browser fixtures with a prewritten repair handler',
  attempts, versions, post_verification_mutation: stale.next_action,
  harness_result: stale.next_action === 'reverify' && stale.result === 'failed' ? 'passed' : 'failed',
};
await writeFile(join(root, 'stale-verdict.json'), JSON.stringify(stale, null, 2));
await writeFile(join(root, 'summary.json'), JSON.stringify(summary, null, 2));
console.log(JSON.stringify({ root, result: summary.harness_result, versions, actions: attempts.map(x => x.next_action),
  post_verification_mutation: stale.next_action }, null, 2));
process.exitCode = summary.harness_result === 'passed' ? 0 : 1;
