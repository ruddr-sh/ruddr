import 'dart:convert';

import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/goal_book.dart';

// Grok's goal and its loop (S531; S530's probe of Grok 2.0.25), as its
// transcript, the server's mirror of its session's store, tells them: its
// goal as the store's root holds it, the reader's `goal` line, given again
// as it changes, and the pause its process's end made, which its mirror
// marks (S541); `/goal` and its agent's CreateGoal and UpdateGoal; and a
// loop, the loop skill's background command, its firings, the notices of
// its output's matches, and the await that ends it, or the reminder on the
// first message after a resume that names it killed (S541).

/// What a line of Grok's transcript tells of its goal or its loop (S531;
/// GoalBook): its store's goal whole, and the pause its process's end made
/// (S541; GrokMirror.endedBefore); your `/goal`; its agent's CreateGoal
/// and UpdateGoal; a loop's command, a firing, and an await that ends its
/// task, or a message whose reminder names it killed with its process
/// (S541); and its turns' starts, a message that went in or one Grok wrote
/// itself, and their ends, the server's `turn` line at a rest.
List<GoalFact> grokGoalFacts(String line) {
  if (!_needles.any(line.contains)) return const [];
  final json = jsonObject(line);
  if (json == null) return const [];
  if (json['grok'] == 'turn') {
    return switch (stringOf(json['at'])) {
      final at? => [TurnEnds(entryTime(at))],
      null => const [],
    };
  }
  final at = entryTime(json['at']);
  return switch (json['type']) {
    'goal' => [_goalOf(json, at)],
    'goalStep' when json['step'] == pausedAtEnd => [GoalPausedAtEnd(at)],
    'userText' => [
      ..._ended(json, at),
      TurnBegins(at),
      if (_objectiveOf(stringOf(json['text']) ?? '') case final objective?)
        GoalSet(
          at,
          objective: objective,
          state: ChatGoalState.working,
          yours: true,
        ),
      if (typedGoalOf(stringOf(json['text']) ?? '', ownWords: _goalWords) case (
        :final words,
        line: GoalLine(loop: true),
      ))
        LoopTyped(at, prompt: words),
    ],
    'notice' => [
      ..._ended(json, at),
      TurnBegins(at),
      if (json['loop'] == true)
        if (stringOf(json['call']) case final call?)
          LoopFired(at, callLine: call),
    ],
    'toolCall' => _callFacts(json, at),
    _ => const [],
  };
}

/// The step of a `goalStep` line Grok's mirror writes for the pause its
/// process's end made of its active goal (S541; GrokMirror.endedBefore),
/// which draws nothing.
const pausedAtEnd = 'pausedAtEnd';

/// The loops a message's line, [json], ends (S541's probe of 2.0.25), as
/// its reader gives them (`ends`): the tasks the reminder on the first
/// message after a resume names killed as the session's last process
/// ended, and the task whose end a notice tells, a loop's that stood.
List<GoalFact> _ended(Map<String, Object?> json, DateTime at) => [
  if (json['ends'] case final List<Object?> ends when ends.isNotEmpty)
    LoopEnded(at, tasks: [...ends.whereType<String>()]),
];

const _needles = [
  '"goal"',
  '"goalStep"',
  '"userText"',
  '"notice"',
  'GoalToolCall',
  'AGENT_LOOP_',
  '"ends"',
  '"grok":"turn"',
];

/// The objective `/goal` [text] sets (S530), or null for none: `/goal`
/// alone, or one of its own words.
String? _objectiveOf(String text) {
  final goal = RegExp(r'^/goal\s+([\s\S]+)$').firstMatch(text.trim());
  final objective = goal?[1]!.trim();
  if (objective == null || _goalWords.contains(objective)) return null;
  return objective;
}

const _goalWords = {'pause', 'resume', 'status', 'clear'};

/// The goal rounds in a row with no call after which Grok pauses its goal
/// itself (S530's probe of 2.0.25, its `idleRounds`): a goal paused with
/// fewer, you paused, with your `/goal pause` or your interrupt.
const grokPausesAfter = 3;

/// Who paused Grok's goal, its reader's `goal` [json] line, paused
/// (S531): Grok itself after [grokPausesAfter] rounds with no call, else
/// you.
GoalActor grokPausedBy(Map<String, Object?> json) =>
    switch (json['idleRounds']) {
      final int rounds when rounds >= grokPausesAfter => GoalActor.program,
      _ => GoalActor.you,
    };

/// The goal as the store's root holds it, the reader's `goal` [json] line
/// (S530): active working; paused, by Grok itself once it went
/// [grokPausesAfter] rounds in a row with no call, else by you; met or
/// cleared none.
GoalStands _goalOf(Map<String, Object?> json, DateTime at) {
  int? count(String field) => switch (json[field]) {
    final int value when value >= 0 => value,
    _ => null,
  };
  final state = switch (json['status']) {
    'active' => ChatGoalState.working,
    'paused' => ChatGoalState.paused,
    _ => null,
  };
  return GoalStands(
    at,
    objective: stringOf(json['objective']) ?? '',
    state: state,
    pausedBy: state == ChatGoalState.paused ? grokPausedBy(json) : null,
    workedMs: count('activeMs'),
    tokens: count('tokens'),
  );
}

List<GoalFact> _callFacts(Map<String, Object?> json, DateTime at) {
  final args = json['args'];
  return [
    ?switch ((json['tool'], args)) {
      ('createGoalToolCall', {'objective': final String objective}) => GoalSet(
        at,
        objective: objective,
        state: ChatGoalState.working,
      ),
      ('updateGoalToolCall', {'status': 'GOAL_STATUS_COMPLETE'}) => GoalMet(
        at,
      ),
      ('shellToolCall', final Map args) => _loopOf(json, args, at),
      _ => null,
    },
    if (json['ends'] case final List<Object?> ends)
      LoopEnded(at, tasks: [...ends.whereType<String>()]),
  ];
}

/// The loop a shell's call [json], its arguments [args], sets (S530): a
/// command left running in the background, watched for the loop skill's
/// pattern, `^AGENT_LOOP_TICK_` for one at an interval, the `sleep` its
/// command runs each time, or `^AGENT_LOOP_WAKE_` for one at its own
/// pace, whose one wake comes once that `sleep` is done; its words the
/// prompt its echo carries, `{"prompt":…}`, else its description. Null for
/// any other call.
LoopSet? _loopOf(
  Map<String, Object?> json,
  Map<dynamic, dynamic> args,
  DateTime at,
) {
  final task = stringOf(json['background']);
  final loop = grokLoopCommandOf(args);
  if (task == null || loop == null) return null;
  final (:wake, :seconds) = loop;
  final command = stringOf(args['command']) ?? '';
  final prompt =
      _echoed(command) ?? stringOf(args['description']) ?? command.trim();
  return LoopSet(
    at,
    task: task,
    callLine: stringOf(json['id']),
    prompt: prompt,
    everySeconds: wake ? null : seconds,
    nextAt: wake && seconds != null ? at.add(Duration(seconds: seconds)) : null,
    selfPaced: wake,
  );
}

/// What a shell's call's arguments, [args], run, as the loop skill's
/// command (S530): one left in the background, watched for its pattern,
/// `^AGENT_LOOP_TICK_` for one at an interval, or `^AGENT_LOOP_WAKE_` for
/// one at its own pace, its one [wake]; and the `sleep` it runs before each
/// echo, in [seconds], where it names one. Null for any other command.
({bool wake, int? seconds})? grokLoopCommandOf(Map<dynamic, dynamic> args) {
  final pattern = switch (args['outputNotification']) {
    {'pattern': final String pattern} => pattern,
    _ => null,
  };
  final kind = pattern == null ? null : _loopPattern.firstMatch(pattern)?[1];
  if (kind == null) return null;
  return (
    wake: kind == 'WAKE',
    seconds: switch (_sleep.firstMatch(stringOf(args['command']) ?? '')) {
      final sleep? => int.tryParse(sleep[1]!),
      null => null,
    },
  );
}

final _loopPattern = RegExp(r'^\^AGENT_LOOP_(TICK|WAKE)_');
final _sleep = RegExp(r'\bsleep\s+(\d+)\b');
final _echo = RegExp(r"AGENT_LOOP_(?:TICK|WAKE)_\S* (\{.*\})'");

/// The prompt a loop's [command] echoes, `{"prompt":…}`; null for none.
String? _echoed(String command) {
  final echoed = _echo.firstMatch(command)?[1];
  if (echoed == null) return null;
  try {
    return switch (jsonDecode(echoed)) {
      {'prompt': final String prompt} => prompt,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}
