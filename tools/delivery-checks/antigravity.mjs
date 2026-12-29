// Antigravity hooks collect fingerprints and check evidence via the shared
// turn-delivery core. Only the explicit verify CLI executes project checks.
import { createHash, randomUUID } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { createTurnDelivery, readJson, regular, saveJson } from './turn-delivery.mjs';

const core = createTurnDelivery({ host: 'antigravity', scriptPath: fileURLToPath(import.meta.url) });
const hashText = value => createHash('sha256').update(value).digest('hex');

function turnFile(conversationId) {
  return join(core.storage, hashText(conversationId) + '.turn');
}

function readTurn(conversationId) {
  const path = turnFile(conversationId);
  return regular(path) ? readJson(path) : null;
}

function saveTurn(conversationId, record) {
  core.ensureStorage();
  saveJson(turnFile(conversationId), record);
}

async function hook(event) {
  const name = event?.hookEventName;
  const conversationId = event?.conversationId;
  const cwd = event?.cwd || event?.workspacePaths?.[0];
  if (!['PreInvocation', 'Stop'].includes(name) || !conversationId || !cwd) return {};

  if (name === 'PreInvocation') {
    if (event.invocationNum !== 0) return {};
    const root = core.project(cwd);
    if (!root) return {};
    const prompt = typeof event.lastUserInput === 'string' ? event.lastUserInput : '';
    const prior = readTurn(conversationId);
    if (prior?.afterStop && prior.root === root && prior.prompt === prompt) {
      saveTurn(conversationId, { ...prior, afterStop: false });
      return {};
    }
    const turnId = randomUUID();
    const id = core.runId(conversationId, turnId, root);
    const pending = core.begin(id, conversationId, root, prompt);
    saveTurn(conversationId, { turnId, root, prompt, afterStop: false });
    return {
      injectSteps: [
        {
          systemMessage: {
            systemMessage: core.buildPromptContext(id, pending),
          },
        },
      ],
    };
  }

  const turn = readTurn(conversationId);
  if (!turn) return {};
  if (event.terminationReason && event.terminationReason !== 'NO_TOOL_CALL') {
    if (turn.afterStop) saveTurn(conversationId, { ...turn, afterStop: false });
    return {};
  }
  const currentRoot = core.project(cwd);
  if (!currentRoot || currentRoot !== turn.root) return {};

  const id = core.runId(conversationId, turn.turnId, turn.root);
  const verdict = await core.evaluateStop({
    id,
    lastAssistantMessage: '',
    ignoreProposedHandoff: true,
  });
  if (verdict.decision === 'block') {
    saveTurn(conversationId, { ...turn, afterStop: true });
    return { decision: 'continue', reason: verdict.reason };
  }
  if (turn.afterStop) saveTurn(conversationId, { ...turn, afterStop: false });
  return {};
}

if (['verify', 'goal'].includes(process.argv[2])) {
  try {
    if (process.argv[2] === 'goal') core.goalCommand(process.argv.slice(3));
    else core.verify(process.argv.slice(3));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
} else {
  try {
    console.log(JSON.stringify(await hook(JSON.parse(readFileSync(0, 'utf8')))));
  } catch {
    // Antigravity hooks parse strict protojson; return empty object to fail open safely.
    console.log('{}');
  }
}
