// Install or remove only the named "tic-delivery" hook in Antigravity's hooks.json.
import { closeSync, fsyncSync, lstatSync, mkdirSync, openSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { isDeepStrictEqual, parseArgs } from 'node:util';

const script = fileURLToPath(new URL('./antigravity.mjs', import.meta.url));
const hookName = 'tic-delivery';

function quote(path) {
  if (/[\r\n]/.test(path)) throw Error('line break in hook path');
  return "'" + path.replaceAll("'", process.platform === 'win32' ? "''" : "'\\''") + "'";
}

function buildEntry(command) {
  const handler = { type: 'command', command, timeout: 15 };
  return {
    PreInvocation: [handler],
    Stop: [{ ...handler }],
  };
}

function readHooks(path) {
  const stat = lstatSync(path, { throwIfNoEntry: false });
  if (!stat) return;
  if (!stat.isFile()) throw Error('hooks.json must be a regular file');
  return readFileSync(path, 'utf8');
}

function isManagedEntry(entry) {
  if (!entry || Array.isArray(entry) || typeof entry !== 'object') return false;
  const cmd = entry?.PreInvocation?.[0]?.command;
  if (typeof cmd !== 'string' || !/tools[\\/]delivery-checks[\\/]antigravity\.mjs/.test(cmd)) return false;
  return isDeepStrictEqual(entry, buildEntry(cmd));
}

function update(config, remove) {
  if (!config || Array.isArray(config) || typeof config !== 'object') throw Error('invalid hooks.json');
  const prefix = process.platform === 'win32' ? '& ' : '';
  const desired = buildEntry(prefix + quote(process.execPath) + ' ' + quote(script));
  const existing = Object.hasOwn(config, hookName) ? config[hookName] : undefined;
  if (existing !== undefined && !isManagedEntry(existing)) {
    throw Error('customized TIC Antigravity hook; preserved hooks.json: ' + hookName);
  }
  if (remove) {
    if (existing === undefined) return false;
    delete config[hookName];
    return true;
  }
  if (existing !== undefined && isDeepStrictEqual(existing, desired)) return false;
  config[hookName] = desired;
  return true;
}

async function main() {
  const { values } = parseArgs({
    options: {
      'config-dir': { type: 'string' },
      'dry-run': { type: 'boolean' },
      remove: { type: 'boolean' },
    },
  });
  if (!values.remove) {
    if (Number(process.versions.node.split('.')[0]) < 20) throw Error('TIC requires Node.js 20 or later');
    readFileSync(script);
    await import('./turn-delivery.mjs');
    await import('./goals.mjs');
    try {
      await import('./gate.mjs');
    } catch {
      throw Error('Cannot load gate.mjs. Run npm ci --ignore-scripts --prefix ' + quote(fileURLToPath(new URL('.', import.meta.url))));
    }
  }
  const configDir = resolve(values['config-dir']?.trim() || join(homedir(), '.gemini', 'config'));
  const path = join(configDir, 'hooks.json');
  const before = readHooks(path);
  const config = before === undefined ? {} : JSON.parse(before.replace(/^\uFEFF/, ''));
  if (!update(config, values.remove)) return console.log('TIC Antigravity hooks unchanged');
  const temp = path + '.tic-new';
  if (lstatSync(temp, { throwIfNoEntry: false })) throw Error('another TIC hook update is pending: ' + temp);
  if (!values['dry-run']) {
    mkdirSync(configDir, { recursive: true, mode: 0o700 });
    const fd = openSync(temp, 'wx', 0o600);
    try {
      try {
        writeFileSync(fd, JSON.stringify(config, null, 2) + '\n');
        fsyncSync(fd);
      } finally {
        closeSync(fd);
      }
      if (readHooks(path) !== before) throw Error('hooks.json changed during installation; retry');
      renameSync(temp, path);
    } catch (error) {
      rmSync(temp, { force: true });
      throw error;
    }
  }
  console.log((values['dry-run'] ? 'Would ' : '') + (values.remove ? 'remove' : 'register') + ' TIC Antigravity hook: ' + hookName + ' (PreInvocation, Stop)');
}

main().catch(error => {
  console.error(error instanceof SyntaxError ? 'Invalid hooks.json; preserved original file' : error.message);
  process.exitCode = 1;
});
