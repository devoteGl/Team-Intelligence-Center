import test from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, symlinkSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';

const events = ['UserPromptSubmit', 'Stop'];
const other = { hooks: [{ type: 'command', command: 'other-hook', timeout: 6 }] };

function fixture(t) {
  const root = mkdtempSync(join(tmpdir(), "tic install 'test' $-"));
  t.after(() => rmSync(root, { recursive: true, force: true }));
  const home = join(root, 'user');
  const path = join(home, 'hooks.json');
  function install(version, ...options) {
    const dir = join(root, version, 'tools', 'delivery-checks');
    mkdirSync(dir, { recursive: true });
    const program = join(dir, 'install-codex.mjs');
    copyFileSync(new URL('./install-codex.mjs', import.meta.url), program);
    writeFileSync(join(dir, 'codex.mjs'), 'console.log(JSON.stringify(process.argv[1]))');
    writeFileSync(join(dir, 'gate.mjs'), version === 'broken' ? 'throw Error("missing Ajv");' : '');
    if (version !== 'missing-goals') writeFileSync(join(dir, 'goals.mjs'), '');
    return spawnSync(process.execPath, [program, '--codex-home', home, ...options], { encoding: 'utf8' });
  }
  function save(data) {
    mkdirSync(home, { recursive: true });
    writeFileSync(path, JSON.stringify(data));
  }
  return { root, home, path, install, save, read: () => JSON.parse(readFileSync(path, 'utf8')) };
}

test('a missing gate fails before writes and does not prevent removal', t => {
  const f = fixture(t);
  assert.notEqual(f.install('missing-goals', '--dry-run').status, 0);
  const dry = f.install('broken', '--dry-run');
  assert.notEqual(dry.status, 0);
  assert.match(dry.stderr, /npm ci --ignore-scripts/);
  assert(!existsSync(f.home));
  assert.equal(f.install('1').status, 0);
  assert.equal(f.install('broken', '--remove').status, 0);
  assert.deepEqual(f.read().hooks, {});
});

test('dry run and removing absent hooks create no home, install works from a quoted path', t => {
  const f = fixture(t);
  for (const flag of ['--dry-run', '--remove']) {
    assert.equal(f.install('1', flag).status, 0);
    assert(!existsSync(f.home));
  }
  const installed = f.install('1');
  assert.equal(installed.status, 0, installed.stderr);
  const config = f.read();
  assert.deepEqual(Object.keys(config.hooks).sort(), [...events].sort());
  for (const event of events) {
    const [{ hooks: [handler], matcher }] = config.hooks[event];
    assert.equal(handler.type, 'command');
    assert(!matcher && !handler.async);
    const run = process.platform === 'win32'
      ? spawnSync('powershell.exe', ['-NoProfile', '-Command', handler.command])
      : spawnSync('/bin/sh', ['-c', handler.command]);
    assert.equal(run.status, 0, run.stderr.toString());
    assert.equal(JSON.parse(run.stdout), realpathSync(join(f.root, '1', 'tools', 'delivery-checks', 'codex.mjs')));
  }
});

test('reinstall, upgrade and remove preserve foreign hooks and their group positions', t => {
  const f = fixture(t);
  f.save({ description: 'mine', hooks: { Stop: [other], SessionStart: [other] } });
  assert.equal(f.install('1').status, 0);
  const first = readFileSync(f.path);
  assert.equal(f.install('1').status, 0);
  assert.deepEqual(readFileSync(f.path), first);
  const config = f.read();
  config.hooks.Stop.push(other);
  f.save(config);
  assert.equal(f.install('2').status, 0);
  const updated = f.read();
  assert.deepEqual(updated.hooks.Stop[0], other);
  assert.deepEqual(updated.hooks.Stop[2], other);
  assert.equal(updated.hooks.Stop.length, 3);
  assert(updated.hooks.Stop[1].hooks[0].command.includes(join('2', 'tools')));
  assert.equal(updated.hooks.UserPromptSubmit.length, 1);
  assert.equal(f.install('2', '--remove').status, 0);
  assert.equal(f.install('2', '--remove').status, 0);
  const removed = f.read();
  assert.equal(removed.description, 'mine');
  assert.deepEqual(removed.hooks.SessionStart, [other]);
  assert.deepEqual(removed.hooks.Stop, [other, { hooks: [] }, other]);
  assert.equal(removed.hooks.UserPromptSubmit?.length ?? 0, 0);
});

test('preflight and install respect an in-progress update', t => {
  const f = fixture(t);
  f.save({ hooks: { Stop: [other] } });
  writeFileSync(f.path + '.tic-new', 'another writer');
  for (const flags of [['--dry-run'], []]) {
    assert.notEqual(f.install('1', ...flags).status, 0);
    assert.deepEqual(f.read(), { hooks: { Stop: [other] } });
    assert.equal(readFileSync(f.path + '.tic-new', 'utf8'), 'another writer');
  }
});

test('customized or ambiguous groups, bad JSON and symlinks never cause partial updates', t => {
  const f = fixture(t);
  assert.equal(f.install('1').status, 0);
  const original = f.read();
  for (const change of [
    groups => { groups[0].hooks[0].timeout++; },
    groups => { groups[0].hooks[0].command += ' --my-option'; },
    groups => { groups.push(groups[0]); },
    groups => { groups[0].hooks.push(other.hooks[0]); },
  ]) {
    const config = structuredClone(original);
    change(config.hooks.Stop);
    f.save(config);
    assert.notEqual(f.install('2').status, 0);
    assert.notEqual(f.install('2', '--remove').status, 0);
    assert.deepEqual(f.read(), config);
  }
  for (const contents of ['{', '[]', '{"hooks":{"Stop":"invalid"}}']) {
    writeFileSync(f.path, contents);
    assert.notEqual(f.install('2').status, 0);
    assert.equal(readFileSync(f.path, 'utf8'), contents);
  }
  if (process.platform !== 'win32') {
    const target = join(f.home, 'my-hooks');
    writeFileSync(target, '{}');
    rmSync(f.path);
    symlinkSync(target, f.path);
    assert.notEqual(f.install('2').status, 0);
    assert.equal(readFileSync(target, 'utf8'), '{}');
  }
});
