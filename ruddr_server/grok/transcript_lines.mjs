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
// - `userText`: what you sent, by its message's id; on the first message
//   after a resume, the tasks Grok's reminder on it names killed as its
//   last process ended (`ends`; S541, [killedIn]).
// - `notice`: a message Grok wrote itself, by its message's id, never
//   yours (S429's probe of 2.0.15): its store marks each such message
//   `isSimulatedMsg`, and none of yours, whatever it wraps around them. Of
//   it, the title its `simulatedMessageMetadata` names (`title`), and the
//   line of the call its call id there names (`call`), where the
//   conversation holds it; then what it is: a background task's end, what
//   ended (`ended`): the task's `kind`, `shell` or `subagent`, its
//   `status`, and a command's `exitCode`, as the message's own labelled
//   lines give them; a match of a command's output, `event`; a task's
//   message that isn't an end, the reason its `<task>` gives
//   (`taskReason`), as `worker_message`; another, the reason its store
//   gives (`reason`), as `GOAL_CONTINUATION`. Its words, Grok's to its
//   model, stay out.
// - `thinking`, `assistantText`: the agent's thought and words, each by
//   its turn's message and its place in the turn; words a later call of
//   their turn follows marked a progress note (`note`), as the contract
//   draws them (other-agents.md, part 3), given again so once that call
//   comes.
// - `toolCall`: a tool the agent called, by its place: the tool, as its
//   protocol names it, as `shellToolCall`, its call's id and arguments;
//   and what its result says it left running or saw end (S453;
//   [backgroundOf]): the task it left running in the background
//   (`background`), and the tasks an await saw end (`ends`); an await
//   that saw a loop's standing task end, its stop (S541), marked
//   `stopsLoop`; and the wakes a command asked Ruddr for (`wakes`; S966,
//   [wakesIn]).
// - `turnEnded`: a turn that a later one follows, with a place for its
//   model and its tokens: null here.
// - `goal`: the session's goal as its store's root holds it, after its
//   turns, given again as it changes (S531, S530's probe;
//   session_store.mjs's goalIn): its id, objective and status, the rounds
//   in a row its goal turns called nothing (`idleRounds`), its time active
//   (`activeMs`), its goal turns (`continuations`) and its tokens.
//
// A notice of a loop's firing, a match of a command its agent set as its
// loop, the skill's `^AGENT_LOOP_TICK_` or `^AGENT_LOOP_WAKE_` pattern
// watched for (S530), is marked `loop`, with the loop's words its command
// echoes, `{"prompt":…}`, as `prompt`. The notice of that command's end,
// as a spent wake's once it echoed, is no firing (S541's probe); where it
// ends a loop that stands, one its agent killed with no await after, or
// that ended by itself, it is that loop's stop, `stopsLoop`, its task in
// `ends`, beside those a resume's reminder names killed.
//
// - `unread`: a turn or a step of a kind none of these is of (S848): what it
//   is (`reader`) and its name in Grok's protocol (`name`), never what it
//   holds, so the server's log says a new Grok writes one. A command you ran
//   in its own shell, a `shellConversationTurn`, is left out on purpose.
//
// What a call gave stays out, as what a command you ran in its own shell
// did, and its output: the contract asks for words, notes and calls
// (other-agents.md, Grok's transcript), and a result can hold whatever the
// call read. Only the ids its own labelled fields give of work left
// running go in, as `background` and `ends`, and the names of its wakes, as
// `wakes`.

// The line of [held], a [reader]'s, by [id], whose one name none here reads.
function unread(id, reader, held) {
  const name = Object.keys(held ?? {})[0] ?? '';
  // What isn't a plain name could hold anything: its transcript keeps none.
  return { type: 'unread', id, reader, name: /^[A-Za-z0-9_.:-]{1,60}$/.test(name) ? name : '' };
}

// The lines of [chat], whose turns, as the SDK reads them, are [turns]: all
// of them, or those from the [from]th on, [told] what the ones before told.
// All but the last tell it more, for the next read to go on with: the last
// may have grown by then, and is told aside.
export function linesOf(chat, turns, { from = 0, told = new Told() } = {}) {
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
  turns.forEach((turn, place) => {
    const json = typeof turn?.toJson === 'function' ? turn.toJson() : turn;
    const index = from + place;
    const last = place === turns.length - 1;
    const { calls, loops, standing } = last ? told.aside() : told;
    if (json?.agentConversationTurn) {
      lines.push(
        ...agentTurn(json.agentConversationTurn, index, last, calls, loops, standing),
      );
    } else if (json && !json.shellConversationTurn) {
      lines.push(unread(`turn-${index}`, 'turn', json));
    }
  });
  if (chat.goal) lines.push({ type: 'goal', id: 'goal', ...chat.goal });
  return lines;
}

// The words of the loop a [tool]'s call, its arguments [args], sets (S530):
// a shell's background command watched for the loop skill's pattern,
// `^AGENT_LOOP_TICK_` or `^AGENT_LOOP_WAKE_`, the prompt its echo carries,
// `{"prompt":…}`, else its description, else none; undefined for a call
// that sets no loop.
function loopOf(tool, args) {
  const pattern = args?.outputNotification?.pattern;
  if (tool !== 'shellToolCall' || typeof pattern !== 'string') return undefined;
  if (!/^\^AGENT_LOOP_(TICK|WAKE)_/.test(pattern)) return undefined;
  const echoed = /AGENT_LOOP_(?:TICK|WAKE)_\S* (\{.*\})'/.exec(String(args.command ?? ''));
  try {
    const prompt = echoed ? JSON.parse(echoed[1]).prompt : undefined;
    if (typeof prompt === 'string') return prompt;
  } catch {
    // An echo it can't read names none.
  }
  return typeof args.description === 'string' ? args.description : null;
}

// What a conversation's turns told so far that later ones are read by: each
// call's line, by the call's id in the store, each loop's words, by its
// command's call's id, and the loops standing ([Standing]).
export class Told {
  constructor(before) {
    this.calls = new Over(before?.calls);
    this.loops = new Over(before?.loops);
    this.standing = new Standing(before?.standing);
  }

  // What was told so far, to go on from with nothing of it changed.
  aside() {
    return new Told(this);
  }
}

// Values by their keys, over those [before] it holds, which stay as they are.
class Over {
  constructor(before) {
    this.before = before;
    this.own = new Map();
  }

  get(key) {
    return this.own.has(key) ? this.own.get(key) : this.before?.get(key);
  }

  set(key, value) {
    this.own.set(key, value);
  }
}

// The loops standing as a conversation's turns are read (S541): each by
// the task its command left running, from that call until an await saw
// it end, or the notice of its end, or the reminder that names it killed
// as its process ended; a wake's until the next wake is set, as each
// self-paced wake's turn sets the next.
class Standing {
  constructor(before) {
    this.tasks = new Map(before?.tasks);
  }

  // [task], a loop's, at an interval or a wake ([wake]), stands.
  set(task, wake) {
    if (wake) {
      for (const [held, isWake] of this.tasks) if (isWake) this.tasks.delete(held);
    }
    this.tasks.set(task, wake);
  }

  // Ends [tasks]: whether one of them was a loop's standing.
  end(tasks) {
    let stood = false;
    for (const task of tasks) stood = this.tasks.delete(task) || stood;
    return stood;
  }
}

// [turn]'s lines, the [index]th of its conversation; its end too when
// it isn't the [last]. Each call's line it gives goes in [calls], by the
// call's id in the store, which a notice of its task's names; each loop's
// words in [loops], by its command's call's id; and the loops it sets and
// ends in [standing].
function agentTurn(turn, index, last, calls, loops, standing) {
  const user = turn.userMessage ?? {};
  const base = user.messageId ?? `turn-${index}`;
  const lines = [];
  const killed = killedIn(user);
  standing.end(killed);
  const ends = killed.length > 0 ? { ends: killed } : {};
  if (user.isSimulatedMsg === true) {
    const notice = noticeOf(user, base, calls, loops, standing);
    const ended = [...killed, ...(notice.ends ?? [])];
    lines.push({ ...notice, ...(ended.length > 0 ? { ends: ended } : {}) });
  } else if (user.text !== undefined) {
    lines.push({
      type: 'userText',
      id: base,
      at: timeOf(user.startedAtMs),
      text: user.text,
      ...ends,
    });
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
      if (call.toolCallId) calls.set(call.toolCallId, id);
      const [tool, value] = Object.entries(call).find(
        ([key, held]) => key.endsWith('ToolCall') && held && typeof held === 'object',
      ) ?? ['unknownToolCall', {}];
      const loop = loopOf(tool, value.args);
      if (loop !== undefined && call.toolCallId) loops.set(call.toolCallId, loop);
      const left = backgroundOf(tool, value.result);
      if (loop !== undefined && left.background) {
        standing.set(left.background, wakePattern.test(value.args.outputNotification.pattern));
      }
      const stops = left.ends && standing.end(left.ends) ? { stopsLoop: true } : {};
      lines.push({
        type: 'toolCall',
        id,
        callId: call.toolCallId ?? null,
        at: timeOf(call.startedAtMs),
        tool,
        description: value.description ?? null,
        args: value.args ?? {},
        ...left,
        ...stops,
        ...wakesIn(tool, value.result),
      });
    } else {
      lines.push(unread(id, 'turn step', step));
    }
  });
  if (!last) lines.push({ type: 'turnEnded', id: `${base}:end`, model: null, tokens: null });
  return lines;
}

// What [result], a [tool]'s call's, says it left running or saw end, by
// its own labelled fields alone, never its output (S453's probe of
// 2.0.15): the task it left running in the background (`background`), a
// shell's by its `shellId` beside a `backgroundReason`, asked for
// (`SHELL_BACKGROUND_REASON_USER_REQUEST`) or past its `block_until_ms`
// (`…_TIMEOUT`, which marks the result no `isBackground`), and a
// subagent's by its `agentId` where the result marks it `isBackground`;
// and the task an await saw end (`ends`), its `complete`'s `taskId`, as
// Grok takes the end of one it awaited there, with no notice after. An
// await that returned while it ran says `stillRunning`, which ends none.
// None for any other.
function backgroundOf(tool, result) {
  const success = result?.success;
  if (!success || typeof success !== 'object') return {};
  const idOf = (value) =>
    (typeof value === 'string' && value !== '') || Number.isFinite(value)
      ? String(value)
      : undefined;
  switch (tool) {
    case 'shellToolCall': {
      const task = idOf(success.shellId);
      const reason = success.backgroundReason;
      return task && typeof reason === 'string' && reason.startsWith(shellBackground)
        ? { background: task }
        : {};
    }
    case 'taskToolCall': {
      const task = idOf(success.agentId);
      return task && success.isBackground === true ? { background: task } : {};
    }
    case 'awaitToolCall': {
      const task = idOf(success.complete?.taskId);
      return task ? { ends: [task] } : {};
    }
    default:
      return {};
  }
}

// The wakes that [result], a [tool]'s call's, says its agent asked Ruddr for
// (S966), by the names their lines come back with, and nothing else it printed
// (adapter.dart's wakesSetIn): `w5` of `w5 · wakes you at 11:00`, and `try 12`
// of `try 12 · on GitHub · wakes you once it ends`. None for any other.
function wakesIn(tool, result) {
  const printed = tool === 'shellToolCall' ? result?.success?.stdout : undefined;
  if (typeof printed !== 'string') return {};
  const wakes = [...printed.matchAll(/^(w\d+|try \d+) · (?:.* · )?wakes you /gm)];
  return wakes.length > 0 ? { wakes: wakes.map((each) => each[1]) } : {};
}

// The loop skill's pattern of a wake at its own pace (S530).
const wakePattern = /^\^AGENT_LOOP_WAKE_/;

// The tasks [user], a message's, names killed as its session's last
// process ended (S541's probe of 2.0.25): the reminder Grok puts on the
// first message after a resume, its `subagentSystemReminder`, whose
// `## Monitors` part lists them by their ids, `- "26025": Loop every 1m:
// …`, after "These monitors were killed when the session stopped:". None
// for a message that has none.
function killedIn(user) {
  const reminder = user.subagentSystemReminder;
  if (typeof reminder !== 'string') return [];
  const part = /These monitors were killed when the session stopped:\n((?:- "[^"\n]+":[^\n]*\n?)+)/.exec(
    reminder,
  );
  if (!part) return [];
  return [...part[1].matchAll(/^- "([^"\n]+)":/gm)].map((each) => each[1]);
}

// The prefix of the reasons a shell's result gives a command that went on
// in the background (S453's probe).
const shellBackground = 'SHELL_BACKGROUND_REASON_';

// The prefix of the reasons Grok's store gives a message it wrote itself
// (`simulatedMsgReason`), and the one of a background task's, its end's,
// its output's match's or a worker's message (S429's probe).
const reasonPrefix = 'SIMULATED_MSG_REASON_';
const taskReason = `${reasonPrefix}BACKGROUND_TASK_COMPLETION`;

// What Grok's own ids of a command's output matches hold, its
// TASK_PROGRESS_MARKER: the command still runs.
const progressMark = ':task_progress:';

// [user], a message Grok wrote itself, as a `notice` line by [id], with
// what its kind is worded by: the title its task's metadata names; the
// line of the call that metadata names among [calls], where the
// conversation holds it, as `call`; and one of, for a background task's
// end, what ended (`ended`); for a match of a command's output, `event`;
// for a task's message that isn't an end, its `<task>`'s reason
// (`taskReason`), as `worker_message`; and for a message of another
// reason, that reason (`reason`), as `GOAL_CONTINUATION`. A loop's firing,
// a match of the output of the call [loops] names a loop's, is marked
// `loop`, with the loop's words, `prompt`, where its command gave some
// (S531); the end of that call's task is no firing (S541). An end that
// ends a loop [standing], one its agent killed with no await after, or
// that ended by itself, is that loop's stop, `stopsLoop`, and names its
// task in `ends`; a spent wake's, whose next one stands, is neither.
function noticeOf(user, id, calls, loops, standing) {
  const metadata = user.simulatedMessageMetadata ?? {};
  const call = metadata.toolCallId ? calls.get(metadata.toolCallId) : undefined;
  const loop = metadata.toolCallId ? loops.get(metadata.toolCallId) : undefined;
  const kind = kindOf(user, metadata);
  const task = String(metadata.taskId ?? '');
  const stops =
    kind.ended && loop !== undefined && task && standing.end([task])
      ? { ends: [task], stopsLoop: true }
      : {};
  return {
    type: 'notice',
    id,
    at: timeOf(user.startedAtMs),
    ...(metadata.title ? { title: metadata.title } : {}),
    ...(call ? { call } : {}),
    ...kind,
    ...stops,
    ...(loop === undefined || !kind.event
      ? {}
      : { loop: true, ...(loop ? { prompt: loop } : {}) }),
  };
}

// What [user], a message Grok wrote itself, is, as [metadata], its
// store's, names its task: of a background task's, its end (`ended`), its
// output's match (`event`), or the reason its `<task>` gives for a message
// that isn't an end (`taskReason`); of another, the reason its store gives
// (`reason`). A task's text tells what ended in one of two forms, by
// Grok's own labelled lines (S429's probe): a `<system_notification>`
// whose `<task>` begins with its `kind:` and `status:` lines, then a
// `reason:` line for what isn't an end, as a worker's message; or a
// command's `<system-reminder>`, whose first line reads `Background task
// "<id>" completed (exit code: <n>).`. None for one that tells neither.
function kindOf(user, metadata) {
  const reason = typeof user.simulatedMsgReason === 'string' ? user.simulatedMsgReason : '';
  if (reason !== taskReason) {
    return reason.startsWith(reasonPrefix) ? { reason: reason.slice(reasonPrefix.length) } : {};
  }
  if (String(metadata.taskId ?? '').includes(progressMark)) return { event: true };
  const text = typeof user.text === 'string' ? user.text : '';
  const task = /<task>\nkind: ([^\n]*)\nstatus: ([^\n]*)\n(?:reason: ([^\n]*)\n)?/.exec(text);
  if (task) {
    return task[3] ? { taskReason: task[3] } : { ended: { kind: task[1], status: task[2] } };
  }
  const reminder = /^Background task "[^"\n]*" ([a-z]+)(?: \(([^)\n]*)\))?\.$/m.exec(text);
  if (!reminder) return {};
  const code = /^exit code: (-?\d+)$/.exec(reminder[2] ?? '');
  return {
    ended: {
      kind: 'shell',
      status: reminder[1],
      ...(code ? { exitCode: Number(code[1]) } : {}),
    },
  };
}

// [ms], the protocol's milliseconds since the epoch as a string, as ISO
// 8601 in UTC; null for none.
function timeOf(ms) {
  const at = Number(ms);
  return ms === undefined || !Number.isFinite(at) || at <= 0
    ? null
    : new Date(at).toISOString();
}
