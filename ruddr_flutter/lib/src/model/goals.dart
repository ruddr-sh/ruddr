import 'package:flutter/foundation.dart';

/// Where a chat's goal stands (S531; goals.md, *It stands on the box's
/// head*), as its agent writes it.
enum GoalState {
  /// Claude's, set, before its first check: "Set".
  unchecked,

  /// Claude's, checked as it would stop, and not met.
  checking,

  /// Claude's, set, but its last turn ended without its check: it goes on
  /// only within a turn something else starts, "Waits for your message".
  waiting,

  /// Grok's and Codex's: active, its agent taking turns toward it.
  working,

  /// Grok's and Codex's: paused, by you or by itself ([ChatGoal.pausedBy]).
  paused,

  /// Codex's: stopped short of its end (S534), as its agent can't go on, or
  /// its account ran out of usage. It resumes as a paused one does.
  blocked,

  /// Codex's: ended there, its tokens past its budget (S534;
  /// [ChatGoal.budget]).
  overBudget,
}

/// Who took a step of a goal's or a loop's (S531): you, with its command;
/// its agent, with a tool of its own; or its agent's program on its own,
/// as Grok pausing a goal after three rounds without progress.
enum GoalActor { you, agent, program }

/// What a chat's goal takes from its strip (S531; goals.md), each its
/// agent's own `/goal`'s: `/goal pause`, `/goal resume`, `/goal clear`.
enum GoalAction { pause, resume, clear }

/// A chat's goal as it stands (S531; goals.md, *It stands on the box's
/// head*): its words, where it stands, and what its strip offers. None
/// once it's met or cleared.
@immutable
class ChatGoal {
  const ChatGoal({
    required this.objective,
    this.state,
    this.since,
    this.checks,
    this.reason,
    this.pausedBy,
    this.workedMs,
    this.tokens,
    this.budget,
    this.actions = const [],
  });

  /// Its words: Claude's condition, Grok's and Codex's objective.
  final String objective;

  /// Where it stands; null for a state this app doesn't know, from a later
  /// server, which its strip leaves unsaid.
  final GoalState? state;

  /// When it was set, where its agent tells.
  final DateTime? since;

  /// Claude's: the checks not met since it was set.
  final int? checks;

  /// Claude's: why its last check wasn't met.
  final String? reason;

  /// Paused: who paused it, where its agent tells.
  final GoalActor? pausedBy;

  /// The time its agent has worked toward it, and the tokens it took, as
  /// Grok's and Codex's goals count them; null where its agent counts none.
  final int? workedMs;
  final int? tokens;

  /// The tokens it may take, where it was given a budget, as Codex's may be
  /// (S534); null for none.
  final int? budget;

  /// What its strip offers, in order, as its agent takes them now.
  final List<GoalAction> actions;

  /// Told again as it stands, as when a chat comes back held (A460), it
  /// draws nothing again.
  @override
  bool operator ==(Object other) =>
      other is ChatGoal &&
      other.objective == objective &&
      other.state == state &&
      other.since == since &&
      other.checks == checks &&
      other.reason == reason &&
      other.pausedBy == pausedBy &&
      other.workedMs == workedMs &&
      other.tokens == tokens &&
      other.budget == budget &&
      listEquals(other.actions, actions);

  @override
  int get hashCode => Object.hash(
    objective,
    state,
    since,
    checks,
    reason,
    pausedBy,
    workedMs,
    tokens,
    budget,
    Object.hashAll(actions),
  );
}

/// A chat's loop as it stands (S531; goals.md, *It stands on the box's
/// head*): its words, how often it runs, and when it fires next. None once
/// it stops.
@immutable
class ChatLoop {
  const ChatLoop({
    required this.prompt,
    required this.since,
    this.everySeconds,
    this.schedule,
    this.nextAt,
    this.taskId,
  });

  /// Its words, the prompt each firing runs.
  final String prompt;

  /// How often it runs, in seconds; null for one at its agent's own pace,
  /// "When it sees fit".
  final int? everySeconds;

  /// Its agent's own words for how often, where it gives them.
  final String? schedule;

  /// When it fires next, where its agent tells or its interval gives it.
  final DateTime? nextAt;

  /// When it was set.
  final DateTime since;

  /// Its agent's id of it, where it has one.
  final String? taskId;

  /// As [ChatGoal]'s.
  @override
  bool operator ==(Object other) =>
      other is ChatLoop &&
      other.prompt == prompt &&
      other.since == since &&
      other.everySeconds == everySeconds &&
      other.schedule == schedule &&
      other.nextAt == nextAt &&
      other.taskId == taskId;

  @override
  int get hashCode =>
      Object.hash(prompt, since, everySeconds, schedule, nextAt, taskId);
}

/// What step of a goal's or a loop's a line of the thread tells (S531;
/// goals.md, *The thread tells each step*).
enum GoalStep {
  /// You set it: your message, its words.
  started,

  /// Claude checked the goal as it would stop, and it isn't met yet.
  notMet,

  /// A turn its agent started toward the goal by itself.
  goalTurn,

  /// A loop fired: the turn the firing starts.
  fired,

  /// The goal was paused, by you or by its agent's program.
  paused,

  /// You resumed the goal.
  resumed,

  /// The goal was cleared.
  cleared,

  /// A loop stopped.
  stopped,

  /// Ruddr set the loop again with its words, on a resume (S532; goals.md,
  /// *A resume brings each back as it ran*): Ruddr's line, never your
  /// message.
  setAgain,

  /// The goal is met: it closes it.
  met,

  /// A step this app doesn't know, from a later server: its line reads its
  /// notice's own words, in a goal's line's form, by the goal's or the
  /// loop's icon.
  other,
}

/// A line of a goal's or a loop's in its chat's thread (S531; goals.md,
/// *The thread tells each step*): on your message that set one, its kind
/// and a loop's interval, for its time line, "Goal · 14:30", "Every 5
/// minutes · 14:30"; on an information line, the step it tells and who
/// took it.
@immutable
class GoalLine {
  const GoalLine({
    required this.step,
    this.loop = false,
    this.by,
    this.everySeconds,
    this.reason,
    this.checks,
    this.durationMs,
    this.tokens,
  });

  final GoalStep step;

  /// A loop's line; false for a goal's.
  final bool loop;

  /// Who took it, where its agent's record tells.
  final GoalActor? by;

  /// Your loop's: how often you set it to run, in seconds; null for one at
  /// its agent's own pace, "When it sees fit".
  final int? everySeconds;

  /// A check not met: why, as Claude's check says it.
  final String? reason;

  /// Met: the checks it took, its time and its tokens, as its agent tells
  /// them.
  final int? checks;
  final int? durationMs;
  final int? tokens;
}

/// How often a loop runs, [everySeconds], as its chip, its strip and your
/// message's time line say it: "Every 5 minutes", "Every hour"; "When it
/// sees fit" for none, a loop at its agent's own pace.
String everyLabel(int? everySeconds) {
  if (everySeconds == null || everySeconds <= 0) return 'When it sees fit';
  String every(int count, String unit) =>
      count == 1 ? 'Every $unit' : 'Every $count ${unit}s';
  if (everySeconds % 86400 == 0) return every(everySeconds ~/ 86400, 'day');
  if (everySeconds % 3600 == 0) return every(everySeconds ~/ 3600, 'hour');
  if (everySeconds % 60 == 0) return every(everySeconds ~/ 60, 'minute');
  return every(everySeconds, 'second');
}

/// The intervals the box's ◎ offers a loop (goals.md, *The box's ◎ sets
/// one*), in seconds, in order: every 1, 5, 15 or 30 minutes, every hour,
/// and null, "When it sees fit", at the agent's own pace.
const loopIntervals = <int?>[60, 300, 900, 1800, 3600, null];

/// The command the box types for a goal of [words]: the agent's own
/// `/goal` (goals.md, *Send sets it as the agent's own*).
String goalCommand(String words) => '$goalLead${words.trim()}';

/// What leads a goal's words in its command: the agent's own `/goal`.
const goalLead = '/goal ';

/// The command the box types for a loop of [words] at [everySeconds]: the
/// agent's own `/loop`, its interval leading its words, `/loop 5m …`, or
/// none for one at its own pace, `/loop …` (S531's `loopWordsOf`).
String loopCommand(String words, int? everySeconds) =>
    '${loopLead(everySeconds)}${words.trim()}';

/// What leads a loop's words in its command at [everySeconds]: the
/// agent's own `/loop`, then its interval, as `/loop 5m `; `/loop ` alone
/// for one at its own pace.
String loopLead(int? everySeconds) => switch (everySeconds) {
  null || <= 0 => '/loop ',
  final seconds when seconds % 3600 == 0 => '/loop ${seconds ~/ 3600}h ',
  final seconds when seconds % 60 == 0 => '/loop ${seconds ~/ 60}m ',
  final seconds => '/loop ${seconds}s ',
};

/// The command each of a goal's actions types (goals.md): its agent's own.
String goalActionCommand(GoalAction action) => switch (action) {
  GoalAction.pause => '/goal pause',
  GoalAction.resume => '/goal resume',
  GoalAction.clear => '/goal clear',
};

/// The words Stop sends for a loop of [prompt] (goals.md, *Stop for
/// Claude's loop asks the agent*), which has no command of its own: they
/// name the loop by its words.
String stopLoopWords(String prompt) => 'Stop the loop "${prompt.trim()}".';
