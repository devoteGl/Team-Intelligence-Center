import { mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { tmpdir } from 'node:os';
import { pathToFileURL } from 'node:url';
import { createHash } from 'node:crypto';
import assert from 'node:assert/strict';

const { runPlan } = await import(pathToFileURL(resolve(process.argv[2], 'loop.mjs')));
const root = await mkdtemp(join(tmpdir(), 'tic-dependency-'));
const hash = text => createHash('sha256').update(text).digest('hex');
const runs = ['stable', 'withdrawn', 'lost', 'final-only', 'resumed'];
async function run(scenario) {
  const writes = [];
  const external = join(root, 'external');
  await writeFile(external, 'confirmed');
  function task(id, execute, requires = []) {
    const check = { id: 'contents', covers: ['valid'], evidence_level: 'fixture' };
    return {
      root, requires, authorized: true, execute: async () => {
        writes.push(id);
        if (execute) await execute();
      },
      contract: {
        id, version: 1, outcome: 'Read export', decisions: [],
        checks: [{ ...check, kind: 'test' }], inputs: ['output'],
        protected_inputs: { expected: hash('ready') },
        repair_policy: { max_attempts: 3, no_progress_limit: 2 },
      },
      verify: async ({ contract_sha256, inputs }) => {
        const contents = await readFile(join(root, 'output'), 'utf8');
        const path = id + '.txt';
        await writeFile(join(root, path), contents);
        return { version: 1, contract_sha256, inputs, checks: [{
          ...check, source: 'program', result: contents === 'ready' ? 'passed' : 'failed',
          details: 'compare output', artifacts: [{ path, sha256: hash(contents) }],
        }] };
      },
    };
  }
  const publish = task('export');
  publish.readback = () => readFile(external, 'utf8');
  const independent = task('other', async () => {
    if (scenario === 'lost') await rm(external);
    else if (scenario !== 'stable') await writeFile(external, 'withdrawn');
  });
  const tasks = [publish, independent];
  if (scenario !== 'final-only') tasks.push(task('notify', undefined, ['export']));
  const plan = await runPlan({
    tasks, record: () => {}, started: scenario === 'resumed' ? ['export'] : [],
  });
  const expected = scenario === 'resumed' ? ['other'] : ['export', 'other'];
  if (scenario === 'stable') expected.push('notify');
  assert.deepEqual(writes, expected);
  assert.equal(plan.complete, scenario === 'stable');
  assert.equal(plan.steps.other, 'deliver');
  if (scenario !== 'stable') assert.notEqual(plan.steps.export, 'deliver');
}
try {
  for (const name of ['expected','output']) await writeFile(join(root, name), 'ready');
  for (const scenario of runs) {
    try { await run(scenario); console.log(scenario, 'PASS'); }
    catch (error) { console.log(scenario, 'FAIL', error.message); process.exitCode = 1; }
  }
} finally {
  await rm(root, { recursive: true, force: true });
}
