// A Grok conversation's turns as Ruddr's transcript lines (S317, as
// S186's Cursor reader gave Cursor's): one JSON object a line, each by an
// id that the same turn's same step always gives, so a turn read again,
// as a live conversation grows, gives the same lines, and a step that
// grew gives its line again, by its id, as it is now. The turns are the
// SDK's, as Agent.messages.list reads them, each in its protocol's JSON
// (`toJson()`): the names of its schema, never the SDK's objects.
//
// - `title`: the session's title, as Grok names it.
// - `runsOn`: the model its turns take, as its store names it, and the
//   context it gives them, as its `context` setting names it, `272k`,
//   where it does (S348).
// - `userText`: what you sent, by its message's id.
// - `thinking`, `assistantText`: the agent's thought and words, each by
//   its turn's message and its place in the turn; words a later call of
//   their turn follows marked a progress note (`note`), as the contract
//   draws them (other-agents.md, part 3), given again so once that call
//   comes.
// - `toolCall`: a tool the agent called, by its place: the tool, as its
//   protocol names it, as `shellToolCall`, its call's id and arguments.
// - `turnEnded`: a turn that a later one follows, with a place for its
//   model and its tokens: null here.
//
// What a call gave stays out, as what a command you ran in its own shell
// did, and its output: the contract asks for words, notes and calls
// (other-agents.md, Grok's transcript), and a result can hold whatever the
// call read.

// The lines of [chat], whose turns, as the SDK reads them, are [turns].
export function linesOf(chat, turns) {
  const lines = [];
  if (chat.title) lines.push({ type: 'title', id: 'title', title: chat.title });
  if (chat.model) {
    lines.push({
      type: 'runsOn',
      id: 'runsOn',
      model: chat.model,
      ...(chat.context ? { context: chat.context } : {}),
    });
  }
  turns.forEach((turn, index) => {
    const json = typeof turn?.toJson === 'function' ? turn.toJson() : turn;
    const last = index === turns.length - 1;
    if (json?.agentConversationTurn) {
      lines.push(...agentTurn(json.agentConversationTurn, index, last));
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
  const steps = turn.steps ?? [];
  steps.forEach((step, place) => {
    const id = `${base}:${place}`;
    if (step.assistantMessage) {
      const note = steps.slice(place + 1).some((later) => later.toolCall);
      lines.push({
        type: 'assistantText',
        id,
        at: timeOf(step.assistantMessage.startedAtMs),
        text: step.assistantMessage.text ?? '',
        ...(note ? { note: true } : {}),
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
    }
  });
  if (!last) lines.push({ type: 'turnEnded', id: `${base}:end`, model: null, tokens: null });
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
