import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const otherHook = {
  PostToolUse: [{ matcher: 'run_command', hooks: [{ type: 'command', command: './lint.sh', timeout: 10 }] }],
};

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), "tic agy install 'test' $-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const configDir = join(root, 'gemini-config');
  const path = join(configDir, 'hooks.json');
  function install(version, ...options) {
    const dir = join(root, version, 'tools', 'delivery-checks');
    mkdirSync(dir, { recursive: true });
    const program = join(dir, 'install-antigravity.mjs');
    copyFileSync(new URL('./install-antigravity.mjs', import.meta.url), program);
    writeFileSync(join(dir, 'antigravity.mjs'), 'console.log(JSON.stringify(process.argv[1]))');
    writeFileSync(join(dir, 'gate.mjs'), version === 'broken' ? 'throw Error("missing Ajv");' : '');
    if (version !== 'missing-goals') writeFileSync(join(dir, 'goals.mjs'), '');
    if (version !== 'missing-core') writeFileSync(join(dir, 'turn-delivery.mjs'), '');
    return spawnSync(process.execPath, [program, '--config-dir', configDir, ...options], { encoding: 'utf8' });
  }
  function save(data) {
    mkdirSync(configDir, { recursive: true });
    writeFileSync(path, JSON.stringify(data));
  }
  return { root, configDir, path, install, save, read: () => JSON.parse(readFileSync(path, 'utf8')) };
}

test('missing dependencies fail before writes and do not block removal', t => {
  const f = fixture(t);
  assert.notEqual(f.install('missing-core', '--dry-run').status, 0);
  assert.notEqual(f.install('missing-goals', '--dry-run').status, 0);
  const broken = f.install('broken', '--dry-run');
  assert.notEqual(broken.status, 0);
  assert.match(broken.stderr, /npm ci --ignore-scripts/);
  assert(!existsSync(f.configDir));
  assert.equal(f.install('1').status, 0);
  assert.equal(f.install('broken', '--remove').status, 0);
  assert.deepEqual(f.read(), {});
});

test('dry run and removing absent hook create no directory, installed command runs from quoted path', t => {
  const f = fixture(t);
  for (const flag of ['--dry-run', '--remove']) {
    assert.equal(f.install('1', flag).status, 0);
    assert(!existsSync(f.configDir));
  }
  const installed = f.install('1');
  assert.equal(installed.status, 0, installed.stderr);
  const config = f.read();
  assert.deepEqual(Object.keys(config), ['tic-delivery']);
  assert.deepEqual(Object.keys(config['tic-delivery']).sort(), ['PreInvocation', 'Stop']);
  for (const event of ['PreInvocation', 'Stop']) {
    const [handler] = config['tic-delivery'][event];
    assert.equal(handler.type, 'command');
    assert.equal(handler.timeout, 15);
    const run = process.platform === 'win32'
      ? spawnSync('powershell.exe', ['-NoProfile', '-Command', handler.command])
      : spawnSync('/bin/sh', ['-c', handler.command]);
    assert.equal(run.status, 0, run.stderr.toString());
    assert.equal(JSON.parse(run.stdout), realpathSync(join(f.root, '1', 'tools', 'delivery-checks', 'antigravity.mjs')));
  }
});

test('reinstall, upgrade, and remove preserve other named hooks', t => {
  const f = fixture(t);
  f.save({ 'lint-checker': otherHook });
  assert.equal(f.install('1').status, 0);
  const first = readFileSync(f.path);
  assert.equal(f.install('1').status, 0);
  assert.deepEqual(readFileSync(f.path), first);
  assert.equal(f.install('2').status, 0);
  const upgraded = f.read();
  assert.deepEqual(upgraded['lint-checker'], otherHook);
  assert(upgraded['tic-delivery'].PreInvocation[0].command.includes(join('2', 'tools')));
  assert.equal(f.install('2', '--remove').status, 0);
  assert.equal(f.install('2', '--remove').status, 0);
  assert.deepEqual(f.read(), { 'lint-checker': otherHook });
});

test('customized tic-delivery entry, bad JSON, pending temp file, and symlinks are never overwritten', t => {
  const f = fixture(t);
  assert.equal(f.install('1').status, 0);
  const original = f.read();
  for (const mutate of [
    cfg => { cfg['tic-delivery'].Stop[0].timeout = 30; },
    cfg => { cfg['tic-delivery'].enabled = false; },
    cfg => { cfg['tic-delivery'].PreInvocation[0].command += ' --extra'; },
  ]) {
    const cfg = structuredClone(original);
    mutate(cfg);
    f.save(cfg);
    assert.notEqual(f.install('2').status, 0);
    assert.notEqual(f.install('2', '--remove').status, 0);
    assert.deepEqual(f.read(), cfg);
  }
  f.save(original);
  writeFileSync(f.path + '.tic-new', 'pending');
  assert.notEqual(f.install('2').status, 0);
  rmSync(f.path + '.tic-new');
  for (const bad of ['{', '[]', '"text"']) {
    writeFileSync(f.path, bad);
    assert.notEqual(f.install('2').status, 0);
    assert.equal(readFileSync(f.path, 'utf8'), bad);
  }
  if (process.platform !== 'win32') {
    const target = join(f.configDir, 'external-hooks.json');
    writeFileSync(target, '{}');
    rmSync(f.path);
    symlinkSync(target, f.path);
    assert.notEqual(f.install('2').status, 0);
    assert.equal(readFileSync(target, 'utf8'), '{}');
  }
});
