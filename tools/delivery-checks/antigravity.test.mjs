import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { mkdtempSync, realpathSync, mkdirSync, rmSync, writeFileSync } from 'node:fs';
import { devNull, tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const entry = fileURLToPath(new URL('./antigravity.mjs', import.meta.url));

function project(t, connected = true) {
  const root = realpathSync(mkdtempSync(join(tmpdir(), 'tic-agy-hook-')));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const cwd = join(root, 'sample project');
  mkdirSync(cwd);
  const options = {
    cwd, encoding: 'utf8', timeout: 15000,
    env: { ...process.env, TMPDIR: root, TMP: root, TEMP: root, GIT_CONFIG_GLOBAL: devNull },
  };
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
  const conversationId = randomUUID();
  function hook(hookEventName, extra = {}) {
    const input = JSON.stringify({
      conversationId, cwd, workspacePaths: [cwd], hookEventName, ...extra,
    });
    const run = spawnSync(process.execPath, [entry], { ...options, input });
    assert.equal(run.status, 0, run.stderr);
    return JSON.parse(run.stdout);
  }
  function startTurn(lastUserInput = 'Correct the result.', invocationNum = 0) {
    const response = hook('PreInvocation', { invocationNum, initialNumSteps: 1, lastUserInput });
    if (invocationNum !== 0) return response;
    const text = response?.injectSteps?.[0]?.systemMessage?.systemMessage;
    assert.ok(text, JSON.stringify(response));
    assert.deepEqual(Object.keys(response), ['injectSteps']);
    const match = text.match(/verify ([a-f0-9]{64})/);
    assert.ok(match, text);
    return match[1];
  }
  function stop(terminationReason = 'NO_TOOL_CALL', extra = {}) {
    return hook('Stop', { executionNum: 1, terminationReason, fullyIdle: true, continuationActive: false, ...extra });
  }
  function verify(id, expectedExit = 0, label, file = 'check.test.mjs') {
    const args = [entry, 'verify', id];
    if (label) args.push(label);
    args.push('--', process.execPath, '--test', file);
    const run = spawnSync(process.execPath, args, options);
    assert.equal(run.status, expectedExit, run.stderr + run.stdout);
  }
  function goal(id, action, data, exit = 0) {
    const input = data === undefined ? '' : JSON.stringify(data);
    const run = spawnSync(process.execPath, [entry, 'goal', id, action], { ...options, input });
    assert.equal(run.status, exit, run.stderr + run.stdout);
    if (run.stdout) return JSON.parse(run.stdout);
  }
  return { cwd, hook, startTurn, change, stop, verify, goal };
}

test('unconnected projects emit empty protojson objects on PreInvocation and Stop', t => {
  const p = project(t, false);
  assert.deepEqual(p.hook('PreInvocation', { invocationNum: 0, lastUserInput: 'Inspect' }), {});
  p.change(42);
  assert.deepEqual(p.stop(), {});
});

test('PreInvocation only injects on invocationNum 0 and never repeats during tool loops', t => {
  const p = project(t);
  const id = p.startTurn('Fix result');
  assert.ok(id);
  assert.deepEqual(p.startTurn('Fix result', 1), {});
  assert.deepEqual(p.startTurn('Fix result', 2), {});
  assert.deepEqual(p.stop(), {});
});

test('Stop returns continue when edits lack verification, preserves turn across continuation, then allows stop after passing', t => {
  const p = project(t);
  const id = p.startTurn('Fix result');
  p.change(41);
  const blocked = p.stop();
  assert.equal(blocked.decision, 'continue');
  assert.deepEqual(Object.keys(blocked).sort(), ['decision', 'reason']);
  // Even if the host emits invocationNum 0 on a Stop continuation, baseline and run ID stay intact.
  assert.deepEqual(p.hook('PreInvocation', { invocationNum: 0, lastUserInput: 'Fix result' }), {});
  p.verify(id, 1);
  assert.equal(p.stop('NO_TOOL_CALL', { continuationActive: true }).decision, 'continue');
  p.change(42);
  p.verify(id, 0);
  assert.deepEqual(p.stop('NO_TOOL_CALL', { continuationActive: true }), {});
});

test('Stop never blocks user cancellation, errors, or invocation limits', t => {
  const p = project(t);
  p.startTurn('Fix result');
  p.change(42);
  for (const reason of ['USER_CANCELED', 'ERROR', 'MAX_INVOCATIONS', 'MAX_FORCED_INVOCATIONS', 'MAX_TOKEN_BUDGET_EXCEEDED']) {
    assert.deepEqual(p.stop(reason), {});
  }
});

test('Antigravity shares goal tracking and flaky-pass unstable blocking with the turn-delivery core', t => {
  const p = project(t);
  const counterFile = join(tmpdir(), 'tic-agy-flaky-' + randomUUID() + '.txt');
  t.after(() => rmSync(counterFile, { force: true }));
  writeFileSync(join(p.cwd, 'flaky.test.mjs'), [
    "import { existsSync, writeFileSync } from 'node:fs';",
    `const marker = ${JSON.stringify(counterFile)};`,
    "if (!existsSync(marker)) { writeFileSync(marker, '1'); process.exit(1); }",
  ].join('\n'));
  const id = p.startTurn('自主推进直到完成');
  assert.equal(p.stop().decision, 'continue');
  p.goal(id, 'start', { outcome: '修复不稳定检查', scope: '本地', checks: ['flaky'] });
  p.change(41);
  p.verify(id, 1, 'flaky', 'flaky.test.mjs');
  p.verify(id, 0, 'flaky', 'flaky.test.mjs');
  const blocked = p.stop('NO_TOOL_CALL', { continuationActive: true });
  assert.equal(blocked.decision, 'continue');
  assert.match(blocked.reason, /不稳定|flaky/i);
  p.change(42);
  p.verify(id, 0, 'flaky', 'flaky.test.mjs');
  assert.deepEqual(p.stop('NO_TOOL_CALL', { continuationActive: true }), {});
});

test('a brand-new check that fails to launch (ENOENT or exit 126/127) does not wedge Stop, while Stop names stale/failed checks', t => {
  const p = project(t);
  const id = p.startTurn('Fix result');
  p.change(42);
  // 1. Unexecutable / command-not-found (exit 127) on a brand-new check name cleans up its receipt
  const missing = spawnSync(process.execPath, [
    entry, 'verify', id, 'bad_interp', '--', process.execPath, '-e', 'process.exit(127)',
  ], { cwd: p.cwd, encoding: 'utf8', env: { ...process.env, TMPDIR: join(p.cwd, '..'), TMP: join(p.cwd, '..'), TEMP: join(p.cwd, '..') } });
  assert.equal(missing.status, 127);
  // 2. Running the working check cleanly passes Stop without being wedged by bad_interp
  p.verify(id, 0, 'real_check');
  assert.deepEqual(p.stop(), {});
  // 3. After another edit, Stop explicitly names the stale check
  p.change(41);
  const stale = p.stop();
  assert.equal(stale.decision, 'continue');
  assert.match(stale.reason, /real_check/);
  // 4. After running real_check and failing with exit 1, Stop explicitly names the failed check
  p.verify(id, 1, 'real_check');
  const failed = p.stop('NO_TOOL_CALL', { continuationActive: true });
  assert.equal(failed.decision, 'continue');
  assert.match(failed.reason, /real_check/);
});
