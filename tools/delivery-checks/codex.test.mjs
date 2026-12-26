import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdtempSync, realpathSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { devNull, tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const entry = fileURLToPath(new URL('./codex.mjs', import.meta.url));

function project(t, connected = true) {
  const root = realpathSync(mkdtempSync(join(tmpdir(), 'tic-hook-')));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const cwd = join(root, 'sample project');
  mkdirSync(cwd);
  const options = {
    cwd, encoding: 'utf8', timeout: 15000,
    env: { ...process.env, TMPDIR: root, TMP: root, TEMP: root, GIT_CONFIG_GLOBAL: devNull },
  };
  // The native test command must launch its own runner, even inside node --test.
  for (const key of ['NODE_TEST_CONTEXT', 'GIT_DIR', 'GIT_WORK_TREE', 'GIT_INDEX_FILE', 'GIT_COMMON_DIR']) {
    delete options.env[key];
  }
  const init = spawnSync('git', ['init', '-q'], options);
  assert.equal(init.status, 0, init.stderr);
  if (connected) writeFileSync(join(cwd, '.tic-rules.lock'), 'managed_by=team-intelligence-center\n');
  writeFileSync(join(cwd, 'check.test.mjs'), [
    "import assert from 'node:assert/strict';",
    "import result from './result.mjs';",
    "assert.equal(result, 42);",
  ].join('\n'));
  const change = value => writeFileSync(join(cwd, 'result.mjs'), 'export default ' + value + ';\n');
  change(0);
  const session_id = randomUUID();
  function hook(hook_event_name, turn_id, extra = {}) {
    const input = JSON.stringify({ cwd, session_id, turn_id, hook_event_name, ...extra });
    const run = spawnSync(process.execPath, [entry], { ...options, input });
    assert.equal(run.status, 0, run.stderr);
    return JSON.parse(run.stdout);
  }
  function submit(turn) {
    const response = hook('UserPromptSubmit', turn, { prompt: 'Correct the result.' });
    const output = response.hookSpecificOutput;
    assert.equal(output?.hookEventName, 'UserPromptSubmit', JSON.stringify(response));
    const match = output.additionalContext.match(/verify ([a-f0-9]{64})/);
    assert.ok(match, output.additionalContext);
    return match[1];
  }
  function stop(turn, continued = false) {
    return hook('Stop', turn, { stop_hook_active: continued, last_assistant_message: 'Done' });
  }
  function verify(id, expectedExit = 0, label, file = 'check.test.mjs') {
    const args = [entry, 'verify', id];
    if (label) args.push(label);
    args.push('--', process.execPath, '--test', file);
    const run = spawnSync(process.execPath, args, options);
    assert.equal(run.status, expectedExit, run.stderr + run.stdout);
  }
  return { cwd, hook, submit, change, stop, verify };
}

test('unconnected projects receive no instructions or continuation', t => {
  const p = project(t, false);
  const turn = randomUUID();
  assert.deepEqual(p.hook('UserPromptSubmit', turn, { prompt: 'Inspect' }), {});
  p.change(42);
  assert.deepEqual(p.stop(turn), {});
});

test('a read-only turn ignores edits already present when it started', t => {
  const p = project(t);
  const turn = randomUUID();
  p.submit(turn);
  assert.deepEqual(p.stop(turn), {});
});

test('a repeated submit cannot reset the baseline or the continuation budget', t => {
  const p = project(t);
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(42);
  assert.equal(p.stop(turn).decision, 'block');
  assert.equal(p.submit(turn), id);
  assert.equal(p.stop(turn, true).decision, 'block');
  const limit = p.stop(turn, true);
  assert.ok(limit.systemMessage);
  assert.notEqual(limit.decision, 'block');
});

test('a failed native check continues until the corrected code passes', t => {
  const p = project(t);
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(41);
  p.verify(id, 1);
  assert.equal(p.stop(turn).decision, 'block');
  p.change(42);
  p.verify(id);
  assert.deepEqual(p.stop(turn, true), {});
});

test('verification expires after editing the checked source', t => {
  const p = project(t);
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(42);
  p.verify(id);
  p.change(43);
  assert.equal(p.stop(turn).decision, 'block');
});

test('another turn cannot claim the same passing receipt', t => {
  const p = project(t);
  const first = randomUUID();
  const other = randomUUID();
  const firstId = p.submit(first);
  assert.notEqual(p.submit(other), firstId);
  p.change(42);
  p.verify(firstId);
  assert.deepEqual(p.stop(first), {});
  assert.equal(p.stop(other).decision, 'block');
});

test('a later continuation by a different hook still needs current evidence', t => {
  const p = project(t);
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(42);
  p.verify(id);
  assert.deepEqual(p.stop(turn), {});
  p.change(41);
  assert.equal(p.stop(turn, true).decision, 'block');
});

test('the native runner can write a report without making its own source stale', t => {
  const p = project(t);
  writeFileSync(join(p.cwd, 'report.test.mjs'), [
    "import './check.test.mjs';",
    "import { writeFileSync } from 'node:fs';",
    "import { join } from 'node:path';",
    "writeFileSync(join(process.env.TIC_EVIDENCE_DIR, 'result.txt'), 'checked');",
  ].join('\n'));
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(42);
  p.verify(id, 0, 'report', 'report.test.mjs');
  assert.deepEqual(p.stop(turn), {});
});

test('a passing check cannot replace a failed check with another name', t => {
  const p = project(t);
  writeFileSync(join(p.cwd, 'type.test.mjs'), [
    "import assert from 'node:assert/strict';",
    "import result from './result.mjs';",
    "assert.equal(typeof result, 'number');",
  ].join('\n'));
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(41);
  p.verify(id, 1, 'value');
  p.verify(id, 0, 'type', 'type.test.mjs');
  assert.equal(p.stop(turn).decision, 'block');
  p.change(42);
  p.verify(id, 0, 'value');
  p.verify(id, 0, 'type', 'type.test.mjs');
  assert.deepEqual(p.stop(turn, true), {});
});

test('a successful process that edits its own inputs must be verified again', t => {
  const p = project(t);
  writeFileSync(join(p.cwd, 'mutating.test.mjs'), [
    "import './check.test.mjs';",
    "import { appendFileSync } from 'node:fs';",
    "appendFileSync('result.mjs', ' // changed during the test');",
  ].join('\n'));
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(42);
  p.verify(id, 0, 'value', 'mutating.test.mjs');
  assert.equal(p.stop(turn).decision, 'block');
});

test('changing the command under a failing check cannot mask the failure', t => {
  const p = project(t);
  writeFileSync(join(p.cwd, 'other.test.mjs'), 'export default true;');
  const turn = randomUUID();
  const id = p.submit(turn);
  p.change(41);
  p.verify(id, 1, 'value');
  p.verify(id, 1, 'value', 'other.test.mjs');
  assert.equal(p.stop(turn).decision, 'block');
  p.change(42);
  p.verify(id, 0, 'value');
  assert.deepEqual(p.stop(turn, true), {});
});
