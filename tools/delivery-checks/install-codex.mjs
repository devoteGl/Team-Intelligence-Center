// Install only the two TIC command groups. Hook trust belongs to Codex.
import { createHash } from 'node:crypto';
import { closeSync, fsyncSync, lstatSync, mkdirSync, openSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { isDeepStrictEqual, parseArgs } from 'node:util';

const script = fileURLToPath(new URL('./codex.mjs', import.meta.url));
const events = ['UserPromptSubmit', 'Stop'];
const marker = 'TIC delivery ';

function quote(path) {
  if (/[\r\n]/.test(path)) throw Error('line break in hook path');
  return "'" + path.replaceAll("'", process.platform === 'win32' ? "''" : "'\\''") + "'";
}

function group(command) {
  // Bind the ownership marker to the original command so manual edits stay intact.
  const id = createHash('sha256').update(command).digest('hex').slice(0, 16);
  return { hooks: [{ type: 'command', command, timeout: 15, statusMessage: marker + id }] };
}

function readHooks(path) {
  const stat = lstatSync(path, { throwIfNoEntry: false });
  if (!stat) return;
  if (!stat.isFile()) throw Error('hooks.json must be a regular file');
  return readFileSync(path, 'utf8');
}

function update(config, remove) {
  if (!config || Array.isArray(config) || typeof config !== 'object') throw Error('invalid hooks.json');
  if (config.hooks === undefined) config.hooks = {};
  const hooks = config.hooks;
  if (!hooks || Array.isArray(hooks) || typeof hooks !== 'object') throw Error('invalid hooks object');
  const prefix = process.platform === 'win32' ? '& ' : '';
  const desired = group(prefix + quote(process.execPath) + ' ' + quote(script));
  let changed = false;
  for (const event of events) {
    const groups = hooks[event] === undefined ? [] : hooks[event];
    if (!Array.isArray(groups)) throw Error('invalid hook array: ' + event);
    let index = -1;
    for (const [i, entry] of groups.entries()) {
      if (!Array.isArray(entry?.hooks)) throw Error('invalid hook group: ' + event);
      for (const handler of entry.hooks) {
        const cmd = handler?.command;
        const tagged = typeof handler?.statusMessage === 'string' && handler.statusMessage.startsWith(marker);
        const matches = typeof cmd === 'string' && /tools[\\/]delivery-checks[\\/]codex\.mjs/.test(cmd);
        if (!tagged && !matches) continue;
        if (index !== -1 || !matches || !isDeepStrictEqual(entry, group(cmd))) {
          throw Error('customized or duplicate TIC hook; preserved hooks.json: ' + event);
        }
        index = i;
      }
    }
    if (remove) {
      if (index === -1) continue;
      // Trust keys include group indexes. Never renumber someone else's hook.
      if (index === groups.length - 1) groups.pop();
      else groups[index] = { hooks: [] };
      if (!groups.length) delete hooks[event];
    } else {
      if (isDeepStrictEqual(groups[index], desired)) continue;
      groups[index === -1 ? groups.length : index] = desired;
      hooks[event] = groups;
    }
    changed = true;
  }
  return changed;
}

async function main() {
  const { values } = parseArgs({ options: {
    'codex-home': { type: 'string' }, 'dry-run': { type: 'boolean' }, remove: { type: 'boolean' },
  } });
  if (!values['codex-home']?.trim()) throw Error('--codex-home PATH is required');
  if (!values.remove) {
    if (Number(process.versions.node.split('.')[0]) < 20) throw Error('TIC requires Node.js 20 or later');
    readFileSync(script);
    await import('./goals.mjs');
    try { await import('./gate.mjs'); }
    catch { throw Error('Cannot load gate.mjs. Run npm ci --ignore-scripts --prefix ' + quote(fileURLToPath(new URL('.', import.meta.url)))); }
  }
  const home = resolve(values['codex-home']);
  const path = join(home, 'hooks.json');
  const before = readHooks(path);
  const config = before === undefined ? {} : JSON.parse(before.replace(/^\uFEFF/, ''));
  if (!update(config, values.remove)) return console.log('TIC hooks unchanged');
  const temp = path + '.tic-new';
  if (lstatSync(temp, { throwIfNoEntry: false })) throw Error('another TIC hook update is pending: ' + temp);
  if (!values['dry-run']) {
    mkdirSync(home, { recursive: true, mode: 0o700 });
    const fd = openSync(temp, 'wx', 0o600);
    try {
      try {
        writeFileSync(fd, JSON.stringify(config, null, 2) + '\n');
        fsyncSync(fd);
      } finally { closeSync(fd); }
      if (readHooks(path) !== before) throw Error('hooks.json changed during installation; retry');
      renameSync(temp, path);
    } catch (error) {
      rmSync(temp, { force: true });
      throw error;
    }
  }
  console.log((values['dry-run'] ? 'Would ' : '') + (values.remove ? 'remove' : 'register') + ' TIC hooks: UserPromptSubmit, Stop');
}

main().catch(error => {
  console.error(error instanceof SyntaxError ? 'Invalid hooks.json; preserved original file' : error.message);
  process.exitCode = 1;
});
