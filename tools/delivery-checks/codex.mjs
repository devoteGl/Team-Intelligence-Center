// Codex hooks collect fingerprints and check evidence. Only the explicit verify
// CLI, run as a regular Codex tool call, may execute a project test command.
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { createTurnDelivery } from './turn-delivery.mjs';

const core = createTurnDelivery({ host: 'codex', scriptPath: fileURLToPath(import.meta.url) });

async function hook(event) {
  const { hook_event_name: name, session_id: session, turn_id: turn, cwd } = event;
  if (!['UserPromptSubmit', 'Stop'].includes(name) || !session || !turn || !cwd) return {};
  const id = core.runId(session, turn, cwd);
  if (name === 'UserPromptSubmit') {
    const root = core.project(cwd);
    if (!root) return {};
    const pending = core.begin(id, session, root, event.prompt);
    return {
      hookSpecificOutput: {
        hookEventName: name,
        additionalContext: core.buildPromptContext(id, pending),
      },
    };
  }
  const verdict = await core.evaluateStop({
    id,
    lastAssistantMessage: event.last_assistant_message ?? '',
    ignoreProposedHandoff: false,
  });
  if (verdict.decision === 'block') return { decision: 'block', reason: verdict.reason };
  if (verdict.systemMessage) return { systemMessage: verdict.systemMessage };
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
    console.log(JSON.stringify({ systemMessage: 'TIC 验收不可用，需核对工作区和验收运行环境。' }));
  }
}
