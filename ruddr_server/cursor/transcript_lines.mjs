// A Cursor conversation's turns as Ruddr's transcript lines (S186): one
// JSON object a line, each one of the transcript part's entries (SPEC
// §9.4; lib/src/transcripts/entry.dart), each by an id that the same
// turn's same step always gives, so a turn read again, as a live
// conversation grows or a resume writes the store anew, gives the same
// lines, and a step that grew gives its line again, by its id, as it is
// now. The turns are the SDK's, as Agent.messages.list reads them, each
// in its protocol's JSON (`toJson()`): the names of its schema, never the
// SDK's objects.
//
// - `title`: the chat's title, as the CLI names it.
// - `runsOn`: the model the chat last used, the stand-in for each turn's
//   own until Cursor's hooks tell it (S187).
// - `userText`: what you sent, by its message's id.
// - `thinking`, `assistantText`: the agent's thought and words, each by
//   its turn's message and its place in the turn.
// - `toolCall`: a tool the agent called, by its place: the tool, as its
//   protocol names it, as `shellToolCall`, its call's id and arguments.
// - `toolResult`: what it gave, once it has: `success` or `error`, as the
//   protocol says, and its value.
// - `turnEnded`: a turn that a later one follows, with a place for its
//   model and its tokens, which Cursor's hooks carry (S187): null here.
// - `shellCommand`, `shellOutput`: a command you ran in Cursor's own
//   shell, and its output.

// The lines of [chat], whose turns, as the SDK reads them, are [turns].
export function linesOf(chat, turns) {
  const lines = [];
  if (chat.title) lines.push({ type: 'title', id: 'title', title: chat.title });
  if (chat.model) lines.push({ type: 'runsOn', id: 'runsOn', model: chat.model });
  turns.forEach((turn, index) => {
    const json = typeof turn?.toJson === 'function' ? turn.toJson() : turn;
    const last = index === turns.length - 1;
    if (json?.agentConversationTurn) {
      lines.push(...agentTurn(json.agentConversationTurn, index, last));
    } else if (json?.shellConversationTurn) {
      lines.push(...shellTurn(json.shellConversationTurn, index));
    }
  });
  return lines;
}

// [turn]'s lines, the [index]th of its conversation; its end too when
// it isn't the [last].
function agentTurn(turn, index, last) {
  const user = turn.userMessage ?? {};
  const base = user.messageId ?? `turn-${index}`;
  const lines = [];
  if (user.text !== undefined) {
    lines.push({ type: 'userText', id: base, at: timeOf(user.startedAtMs), text: user.text });
  }
  (turn.steps ?? []).forEach((step, place) => {
    const id = `${base}:${place}`;
    if (step.assistantMessage) {
      lines.push({
        type: 'assistantText',
        id,
        at: timeOf(step.assistantMessage.startedAtMs),
        text: step.assistantMessage.text ?? '',
      });
    } else if (step.thinkingMessage) {
      lines.push({
        type: 'thinking',
        id,
        at: timeOf(step.thinkingMessage.startedAtMs),
        text: step.thinkingMessage.text ?? '',
      });
    } else if (step.toolCall) {
      const call = step.toolCall;
      const [tool, value] = Object.entries(call).find(
        ([key, held]) => key.endsWith('ToolCall') && held && typeof held === 'object',
      ) ?? ['unknownToolCall', {}];
      lines.push({
        type: 'toolCall',
        id,
        callId: call.toolCallId ?? null,
        at: timeOf(call.startedAtMs),
        tool,
        description: value.description ?? null,
        args: value.args ?? {},
      });
      const result = value.result ?? {};
      const [status, given] = Object.entries(result).find(
        ([key]) => key !== 'isBackground',
      ) ?? [];
      if (status) {
        lines.push({
          type: 'toolResult',
          id: `${id}:result`,
          callId: call.toolCallId ?? null,
          at: timeOf(call.completedAtMs),
          status,
          result: given ?? null,
        });
      }
    }
  });
  if (!last) lines.push({ type: 'turnEnded', id: `${base}:end`, model: null, tokens: null });
  return lines;
}

// A command you ran in Cursor's shell, the [index]th turn, and its output.
function shellTurn(turn, index) {
  const lines = [];
  if (turn.shellCommand) {
    lines.push({
      type: 'shellCommand',
      id: `turn-${index}`,
      command: turn.shellCommand.command ?? '',
      workingDirectory: turn.shellCommand.workingDirectory ?? null,
    });
  }
  if (turn.shellOutput) {
    lines.push({
      type: 'shellOutput',
      id: `turn-${index}:output`,
      stdout: turn.shellOutput.stdout ?? '',
      stderr: turn.shellOutput.stderr ?? '',
      exitCode: turn.shellOutput.exitCode ?? null,
    });
  }
  return lines;
}

// [ms], the protocol's milliseconds since the epoch as a string, as ISO
// 8601 in UTC; null for none.
function timeOf(ms) {
  const at = Number(ms);
  return ms === undefined || !Number.isFinite(at) || at <= 0
    ? null
    : new Date(at).toISOString();
}
