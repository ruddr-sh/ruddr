import '../generated/protocol.dart';
import 'adapter.dart' show chatItem;

// A chat's goal and its loop as they stand (S531; goals.md, It stands on
// the box's head, Read from what each agent writes), read from what its
// agent writes, a line at a time: what each line tells is a [GoalFact],
// its program's to read (AgentProgram.goalFactsOf), and a [GoalBook]
// takes them in order, whichever agent wrote them.

/// A chat's goal and its loop as they stand: each null for none.
typedef GoalStand = ({ChatGoal? goal, ChatLoop? loop});

/// What one line of an agent's transcript tells of its goal or its loop
/// (S531), at [at], when its line was written.
sealed class GoalFact {
  const GoalFact(this.at);

  final DateTime at;
}

/// A goal was set, or set over the one before (L182, S530): Claude's
/// sentinel `goal_status` naming a condition, Grok's `/goal` and its
/// agent's CreateGoal. It stands [state] from here: Claude's before its
/// first check, Grok's working.
final class GoalSet extends GoalFact {
  const GoalSet(super.at, {required this.objective, required this.state});

  final String objective;
  final ChatGoalState state;
}

/// Claude checked its goal as it would stop, and it isn't met: why, as it
/// says ([reason]).
final class GoalChecked extends GoalFact {
  const GoalChecked(super.at, {this.reason});

  final String? reason;
}

/// The goal is met.
final class GoalMet extends GoalFact {
  const GoalMet(super.at);
}

/// The goal was cleared.
final class GoalCleared extends GoalFact {
  const GoalCleared(super.at);
}

/// The goal as its agent holds it whole (S530): Grok's, as its store
/// holds it. A null [state] is none: met, cleared, or never set.
final class GoalStands extends GoalFact {
  const GoalStands(
    super.at, {
    required this.objective,
    required this.state,
    this.pausedBy,
    this.workedMs,
    this.tokens,
  });

  final String objective;
  final ChatGoalState? state;
  final GoalActor? pausedBy;
  final int? workedMs;
  final int? tokens;
}

/// The goal, active as its agent's process ended, was paused by that end
/// (S541): Grok pauses its active goal as its process ends, as you would,
/// with nothing in its store to tell the two apart, so its mirror tells
/// the end's apart by the rest no ended process reaches (GrokMirror
/// .endedBefore). A resume puts it back as it ran.
final class GoalPausedAtEnd extends GoalFact {
  const GoalPausedAtEnd(super.at);
}

/// A turn began: a message that went in, a firing, a goal turn.
final class TurnBegins extends GoalFact {
  const TurnBegins(super.at);
}

/// A turn ended, through or by your interrupt.
final class TurnEnds extends GoalFact {
  const TurnEnds(super.at);
}

/// Claude's agent called a tool that sets or stops a loop (L461), by its
/// call's id [call]: CronCreate, its [cron], [prompt] and whether it
/// fires again ([recurring]); ScheduleWakeup, its [prompt], self-paced
/// ([selfPaced]), or the call that stops that loop ([stop]). Its result
/// says whether it took ([LoopAnswered]).
final class LoopAsked extends GoalFact {
  const LoopAsked(
    super.at, {
    required this.call,
    this.prompt,
    this.cron,
    this.recurring = false,
    this.selfPaced = false,
    this.stop = false,
  });

  final String call;
  final String? prompt;
  final String? cron;
  final bool recurring;
  final bool selfPaced;
  final bool stop;
}

/// The result of a [LoopAsked] call, by its id [call]: the loop's id its
/// job got ([task]), its agent's words for how often ([schedule]), when
/// it fires next ([nextAt]), or that the call stopped the loop
/// ([stopped]).
final class LoopAnswered extends GoalFact {
  const LoopAnswered(
    super.at, {
    required this.call,
    this.task,
    this.schedule,
    this.nextAt,
    this.stopped = false,
  });

  final String call;
  final String? task;
  final String? schedule;
  final DateTime? nextAt;
  final bool stopped;
}

/// Your `/loop` went in, with its words [prompt] (S541): Grok's, whose
/// loop its agent's command sets in that turn ([LoopSet]) with words of its
/// own, and its interval, so the loop keeps your words.
final class LoopTyped extends GoalFact {
  const LoopTyped(super.at, {required this.prompt});

  final String prompt;
}

/// A loop was set whole, as one line tells it: Grok's loop command (S530),
/// by its task's id [task] and the line of its call [callLine]; and each
/// loop a Claude session carried over a `/clear` (L461). [everySeconds]
/// null for one at its own pace ([selfPaced]).
final class LoopSet extends GoalFact {
  const LoopSet(
    super.at, {
    required this.task,
    required this.prompt,
    this.callLine,
    this.everySeconds,
    this.cron,
    this.nextAt,
    this.selfPaced = false,
  });

  final String task;
  final String prompt;
  final String? callLine;
  final int? everySeconds;
  final String? cron;
  final DateTime? nextAt;
  final bool selfPaced;
}

/// A loop fired: Claude's by its job's id [task] ([selfPaced] for a wake
/// of a loop at its own pace), Grok's by the line of the call that set it
/// ([callLine]).
final class LoopFired extends GoalFact {
  const LoopFired(
    super.at, {
    this.task,
    this.callLine,
    this.selfPaced = false,
  });

  final String? task;
  final String? callLine;
  final bool selfPaced;
}

/// The loops of tasks [tasks] stopped: Claude's CronDelete, Grok's await
/// of its loop's task.
final class LoopEnded extends GoalFact {
  const LoopEnded(super.at, {required this.tasks});

  final List<String> tasks;
}

/// A loop as a [GoalBook] holds it.
final class _Loop {
  _Loop({
    required this.prompt,
    required this.since,
    this.task,
    this.callLine,
    this.everySeconds,
    this.schedule,
    this.cron,
    this.nextAt,
    this.offsetMs,
    this.selfPaced = false,
  });

  final String prompt;
  final DateTime since;
  final String? task;
  final String? callLine;
  final int? everySeconds;
  final String? schedule;
  final String? cron;
  DateTime? nextAt;

  /// The milliseconds past its minute a Claude cron job fires at: its
  /// scheduler's own offset, as its first fire time tells it (L461).
  final int? offsetMs;
  final bool selfPaced;

  ChatLoop get stand => ChatLoop(
    prompt: prompt,
    everySeconds: everySeconds,
    schedule: schedule,
    nextAt: nextAt,
    since: since,
    taskId: task,
  );

  Map<String, Object?> toJson() => {
    'prompt': prompt,
    'since': since.toIso8601String(),
    'task': ?task,
    'callLine': ?callLine,
    'everySeconds': ?everySeconds,
    'schedule': ?schedule,
    'cron': ?cron,
    'nextAt': ?nextAt?.toIso8601String(),
    'offsetMs': ?offsetMs,
    if (selfPaced) 'selfPaced': true,
  };

  static _Loop? fromJson(Object? json) => switch (json) {
    {'prompt': final String prompt, 'since': final String since} => _Loop(
      prompt: prompt,
      since: DateTime.parse(since),
      task: json['task'] as String?,
      callLine: json['callLine'] as String?,
      everySeconds: json['everySeconds'] as int?,
      schedule: json['schedule'] as String?,
      cron: json['cron'] as String?,
      nextAt: switch (json['nextAt']) {
        final String at => DateTime.parse(at),
        _ => null,
      },
      offsetMs: json['offsetMs'] as int?,
      selfPaced: json['selfPaced'] == true,
    ),
    _ => null,
  };
}

/// A chat's goal and its loops as the facts taken so far leave them, in
/// order (S531): one fold for every agent, each fact as its line tells it.
///
/// A goal is set by its [GoalSet] and stands until it's met or cleared;
/// Grok's whole goal ([GoalStands]) stands for it at each change.
/// Claude's checks count, and its goal waits for your message once a turn
/// ends without its check, until a turn begins (L182).
///
/// A loop stands from its set until its stop. Claude's cron job is set by
/// its CronCreate's result, its next firing the next match of its cron, at
/// its job's own offset, after each; Grok's by its command, its next
/// firing its interval after the last. A loop at its own pace stands for
/// its next wake: once a wake fired, the turn it starts sets the next, or
/// the loop ends with it (L461, S530). The newest loop standing is the
/// chat's.
final class GoalBook {
  /// A book that reads a cron at the offset from UTC [offsetAt] gives,
  /// the machine's own unless a test names its zone ([localOffsetAt]).
  GoalBook({this.offsetAt = localOffsetAt});

  /// The offset from UTC a cron's hours are read at, at a moment: the
  /// machine's, as Claude reads its own (L461).
  final Duration Function(DateTime at) offsetAt;

  ChatGoal? _goal;

  /// Whether the goal's last check, or its set, came in a turn that ended
  /// since, with no turn begun after: Claude's waits for your message.
  var _waiting = false;

  /// Whether its agent's process's end paused the goal, active until then
  /// (S541; [GoalPausedAtEnd]), and nothing changed it since.
  var _endedActive = false;

  /// Claude's calls that set or stop a loop, whose result hasn't come, by
  /// their ids.
  final _asked = <String, LoopAsked>{};

  /// The loops standing, oldest first.
  final _loops = <_Loop>[];

  /// Whether a loop at its own pace fired in the turn under way, and no
  /// next wake was set since.
  var _woke = false;

  /// The words of your `/loop` in the turn under way, which the loop its
  /// agent sets in it keeps (S541; [LoopTyped]).
  String? _typed;

  /// The goal and the newest loop, as they stand.
  GoalStand get stand => (
    goal: switch (_goal) {
      final goal? when _waiting => goal.copyWith(
        state: ChatGoalState.waiting,
      ),
      final goal => goal,
    },
    loop: _loops.lastOrNull?.stand,
  );

  /// The newest loop standing that a resume drops, which it sets again
  /// with its words (S532, S541; goals.md, A resume brings each back as it
  /// ran): one at its own pace, as Claude drops its own on a resume while
  /// its cron jobs come back by themselves (L461); with [timed], one at an
  /// interval too, as every loop of Grok's runs as a command of its process,
  /// which ends with it (S530). Null for none.
  ChatLoop? droppedOnResume({required bool timed}) =>
      _loops.where((loop) => timed || loop.selfPaced).lastOrNull?.stand;

  /// The goal that stood active as its agent's process ended, which a
  /// resume puts back going (S541; the coordinator's answer 3): one that
  /// end paused ([GoalPausedAtEnd]), as it stands, paused, read once its
  /// transcript holds what its agent's store holds (AgentService
  /// .mirrorCaughtUp). Null for none: no goal, one that goes on, as one you
  /// set since, or one you or its agent's program paused.
  ChatGoal? get activeAtEnd => switch (_goal) {
    final goal? when _endedActive && goal.state == ChatGoalState.paused => goal,
    _ => null,
  };

  /// Takes [fact], the next line's.
  void take(GoalFact fact) {
    switch (fact) {
      case GoalSet(:final at, :final objective, :final state):
        // Set again as it stands, as Grok's agent's CreateGoal after your
        // `/goal`, it stands from when it was first set.
        final same = _goal?.objective == objective;
        _goal = ChatGoal(
          objective: objective,
          state: state,
          since: same ? _goal?.since ?? at : at,
        );
        _waiting = false;
        _endedActive = false;
      case GoalChecked(:final reason):
        if (_goal case final goal?) {
          _goal = goal.copyWith(
            state: ChatGoalState.checking,
            checks: (goal.checks ?? 0) + 1,
            reason: reason,
          );
          _waiting = false;
        }
      case GoalMet() || GoalCleared():
        _goal = null;
        _waiting = false;
        _endedActive = false;
      case GoalStands():
        _stands(fact);
      case GoalPausedAtEnd():
        _endedActive = true;
        if (_goal case final goal? when goal.state == ChatGoalState.paused) {
          _goal = goal.copyWith(pausedBy: null);
        }
      case TurnBegins():
        _waiting = false;
        _typed = null;
      case LoopTyped(:final prompt):
        _typed = prompt;
      case TurnEnds():
        _turnEnded();
      case LoopAsked(:final call):
        _asked[call] = fact;
      case LoopAnswered():
        _answered(fact);
      case LoopSet():
        _set(fact);
      case LoopFired():
        _fired(fact);
      case LoopEnded(:final tasks):
        _loops.removeWhere((loop) => tasks.contains(loop.task));
    }
  }

  /// Grok's goal whole: none, or the one it holds, kept as it stood where
  /// it's the same goal, its pause's actor too. A pause its process's end
  /// made, told before its goal's line or after it ([GoalPausedAtEnd]),
  /// has no actor: it stands while the same goal stays paused.
  void _stands(GoalStands fact) {
    final state = fact.state;
    if (state == null) {
      _goal = null;
      _endedActive = false;
      return;
    }
    final before = _goal;
    final same = before != null && before.objective == fact.objective;
    if (!same || state != ChatGoalState.paused) _endedActive = false;
    _goal = ChatGoal(
      objective: fact.objective,
      state: state,
      // A line that tells no time, as Grok's goal's, tells none.
      since: same
          ? before.since
          : fact.at.millisecondsSinceEpoch == 0
          ? null
          : fact.at,
      pausedBy: state == ChatGoalState.paused && !_endedActive
          ? fact.pausedBy ?? (same ? before.pausedBy : null)
          : null,
      workedMs: fact.workedMs,
      tokens: fact.tokens,
    );
  }

  void _turnEnded() {
    // Claude goes on only within a turn something else starts.
    if (_goal?.state case ChatGoalState.unchecked || ChatGoalState.checking) {
      _waiting = true;
    }
    // A wake's turn that set no next ends its loop.
    if (_woke) _loops.removeWhere((loop) => loop.selfPaced);
    _woke = false;
  }

  void _answered(LoopAnswered fact) {
    final asked = _asked.remove(fact.call);
    if (asked == null) return;
    if (asked.stop || fact.stopped) {
      _loops.removeWhere((loop) => loop.selfPaced);
      _woke = false;
      return;
    }
    final prompt = asked.prompt;
    if (prompt == null) return;
    if (asked.selfPaced) {
      _loops
        ..removeWhere((loop) => loop.selfPaced)
        ..add(
          _Loop(
            prompt: loopPromptOf(prompt),
            since: fact.at,
            nextAt: fact.nextAt,
            selfPaced: true,
          ),
        );
      _woke = false;
      return;
    }
    // A job that fires once is no loop.
    final task = fact.task;
    if (!asked.recurring || task == null) return;
    _loops
      ..removeWhere((loop) => loop.task == task)
      ..add(
        _Loop(
          prompt: prompt,
          since: fact.at,
          task: task,
          everySeconds: everySecondsOfCron(asked.cron),
          schedule: fact.schedule,
          cron: asked.cron,
          nextAt: fact.nextAt,
          offsetMs: switch (fact.nextAt) {
            final next? => next.millisecondsSinceEpoch % 60000,
            null => null,
          },
        ),
      );
  }

  /// A loop set whole: in place of the one of its task, or the one at its
  /// own pace for one at its own pace. Its words your `/loop`'s in the turn
  /// that set it, where you typed one; else, a wake its firing's turn armed
  /// again, those of the loop it replaces; else its own (S541).
  void _set(LoopSet fact) {
    final replaced = _loops
        .where(
          (loop) =>
              loop.task == fact.task || (fact.selfPaced && loop.selfPaced),
        )
        .lastOrNull;
    _loops.removeWhere(
      (loop) => loop.task == fact.task || (fact.selfPaced && loop.selfPaced),
    );
    if (fact.selfPaced) _woke = false;
    _loops.add(
      _Loop(
        prompt: _typed ?? replaced?.prompt ?? fact.prompt,
        since: fact.at,
        task: fact.task,
        callLine: fact.callLine,
        everySeconds: fact.everySeconds,
        cron: fact.cron,
        nextAt:
            fact.nextAt ??
            switch ((fact.cron, fact.everySeconds)) {
              (final cron?, _) => nextOfCron(
                cron,
                after: fact.at,
                offsetAt: offsetAt,
              ),
              (null, final every?) => fact.at.add(Duration(seconds: every)),
              _ => null,
            },
        selfPaced: fact.selfPaced,
      ),
    );
  }

  void _fired(LoopFired fact) {
    final loop = _loops
        .where(
          (loop) =>
              (fact.task != null && loop.task == fact.task) ||
              (fact.callLine != null && loop.callLine == fact.callLine) ||
              (fact.selfPaced && loop.selfPaced),
        )
        .lastOrNull;
    if (loop == null) return;
    if (loop.selfPaced) {
      loop.nextAt = null;
      _woke = true;
      return;
    }
    loop.nextAt = switch ((loop.cron, loop.everySeconds)) {
      (final cron?, _) => switch (nextOfCron(
        cron,
        after: fact.at,
        offsetAt: offsetAt,
      )) {
        final next? => next.add(Duration(milliseconds: loop.offsetMs ?? 0)),
        null => null,
      },
      (null, final every?) => fact.at.add(Duration(seconds: every)),
      _ => null,
    };
  }

  /// What it holds, as a reading keeps it.
  Map<String, Object?> toJson() => {
    'goal': ?_goal?.toJson(),
    if (_waiting) 'waiting': true,
    if (_endedActive) 'endedActive': true,
    if (_asked.isNotEmpty)
      'asked': {
        for (final MapEntry(key: call, value: asked) in _asked.entries)
          call: {
            'at': asked.at.toIso8601String(),
            'prompt': ?asked.prompt,
            'cron': ?asked.cron,
            if (asked.recurring) 'recurring': true,
            if (asked.selfPaced) 'selfPaced': true,
            if (asked.stop) 'stop': true,
          },
      },
    if (_loops.isNotEmpty) 'loops': [for (final loop in _loops) loop.toJson()],
    if (_woke) 'woke': true,
    'typed': ?_typed,
  };

  /// A book as [toJson] kept it, reading its crons at [offsetAt]; an
  /// empty one for what it can't read.
  static GoalBook fromJson(
    Object? json, {
    Duration Function(DateTime at) offsetAt = localOffsetAt,
  }) {
    final book = GoalBook(offsetAt: offsetAt);
    if (json is! Map<String, Object?>) return book;
    try {
      if (json['goal'] case final Map<String, dynamic> goal) {
        book._goal = ChatGoal.fromJson(goal);
      }
      book
        .._waiting = json['waiting'] == true
        .._endedActive = json['endedActive'] == true
        .._woke = json['woke'] == true
        .._typed = json['typed'] as String?;
      if (json['asked'] case final Map<String, Object?> asked) {
        for (final MapEntry(key: call, :value) in asked.entries) {
          if (value case {'at': final String at}) {
            book._asked[call] = LoopAsked(
              DateTime.parse(at),
              call: call,
              prompt: value['prompt'] as String?,
              cron: value['cron'] as String?,
              recurring: value['recurring'] == true,
              selfPaced: value['selfPaced'] == true,
              stop: value['stop'] == true,
            );
          }
        }
      }
      if (json['loops'] case final List<Object?> loops) {
        book._loops.addAll([
          for (final loop in loops) ?_Loop.fromJson(loop),
        ]);
      }
    } on Object {
      return GoalBook(offsetAt: offsetAt);
    }
    return book;
  }
}

/// The command a resume types to set [loop] again (S532, S541): `/loop`,
/// its interval where it has one, as `/loop` leads its words with one,
/// `30s`, `5m`, `1h` or `1d`, the largest unit that tells it whole
/// ([loopWordsOf] reads it back), then its words; `/loop <its words>`
/// for one at its agent's own pace.
String loopCommandOf(ChatLoop loop) {
  final every = loop.everySeconds;
  if (every == null || every <= 0) return '/loop ${loop.prompt}';
  final (count, unit) = switch (every) {
    _ when every % 86400 == 0 => (every ~/ 86400, 'd'),
    _ when every % 3600 == 0 => (every ~/ 3600, 'h'),
    _ when every % 60 == 0 => (every ~/ 60, 'm'),
    _ => (every, 's'),
  };
  return '/loop $count$unit ${loop.prompt}';
}

/// The command a resume types to put its goal back going (S541): Grok's,
/// which its goal's step resumed proves typed (S529, D2).
const goalResumeCommand = '/goal resume';

/// What you typed, [text], as its agent's own line draws it once it goes
/// in (S531; S530's probe): `/goal` and its objective, as its words, the
/// goal set; `/loop` and its arguments, also as Grok's TUI writes it,
/// `/builtin:loop`, as their words without the interval they lead with,
/// the loop set at that interval ([loopWordsOf]); each line marked typed
/// as its command (S529, D2). Null for any other text: `/goal` with no
/// objective, or with one of the words its agent's `/goal` takes for
/// itself, [ownWords], as `clear`, which sets no goal.
({String words, GoalLine line})? typedGoalOf(
  String text, {
  required Set<String> ownWords,
}) {
  final words = text.trim();
  final goal = _typedGoal.firstMatch(words);
  if (goal != null) {
    final objective = goal[1]!.trim();
    if (ownWords.contains(objective)) return null;
    return (
      words: objective,
      line: GoalLine(
        step: GoalStep.started,
        loop: false,
        typedAs: '/goal $objective',
      ),
    );
  }
  final loop = _typedLoop.firstMatch(words);
  if (loop == null) return null;
  final args = loop[1]!.trim();
  final (:prompt, :everySeconds) = loopWordsOf(args);
  return (
    words: prompt,
    line: GoalLine(
      step: GoalStep.started,
      loop: true,
      everySeconds: everySeconds,
      typedAs: '/loop $args',
    ),
  );
}

final _typedGoal = RegExp(r'^/goal\s+([\s\S]+)$');
final _typedLoop = RegExp(r'^/(?:builtin:)?loop\s+([\s\S]+)$');

/// A loop's prompt as a ScheduleWakeup carries it, `/loop <its words>`
/// (L461): its words alone, as you set them, past any interval before
/// them ([loopWordsOf]).
String loopPromptOf(String prompt) {
  final words = prompt.trimLeft();
  return words.startsWith('/loop ') || words == '/loop'
      ? loopWordsOf(words.substring('/loop'.length)).prompt
      : prompt;
}

/// The words of a `/loop` command's arguments [args], and the interval
/// they lead with, in seconds (L461, S530): `5m <prompt>` every five
/// minutes, a number and one of `s`, `m`, `h` or `d`; none for words that
/// lead with none, a loop at its agent's own pace, nor for a number too
/// large to read, which stays in the words as typed.
({String prompt, int? everySeconds}) loopWordsOf(String args) {
  final words = args.trim();
  final lead = _interval.firstMatch(words);
  final count = lead == null ? null : int.tryParse(lead[1]!);
  if (lead == null || count == null) {
    return (prompt: words, everySeconds: null);
  }
  final unit = switch (lead[2]) {
    's' => 1,
    'm' => 60,
    'h' => 3600,
    _ => 86400,
  };
  return (
    prompt: words.substring(lead.end).trim(),
    everySeconds: count * unit,
  );
}

final _interval = RegExp(r'^(\d+)([smhd])(?:\s+|$)');

/// How often a five-field [cron] fires, in seconds, when it's at a fixed
/// interval Claude's /loop gives one (L461): `*/5 * * * *` every five
/// minutes, `7 * * * *` every hour, `0 */2 * * *` every two hours; null
/// for any other, whose agent's own words say how often.
int? everySecondsOfCron(String? cron) {
  final fields = cron?.trim().split(RegExp(r'\s+'));
  if (fields == null || fields.length != 5) return null;
  if (fields.skip(2).any((field) => field != '*')) return null;
  final [minute, hour, ...] = fields;
  final everyMinutes = RegExp(r'^\*/(\d+)$').firstMatch(minute);
  if (hour == '*') {
    if (minute == '*') return 60;
    if (everyMinutes != null) return int.parse(everyMinutes[1]!) * 60;
    if (int.tryParse(minute) != null) return 3600;
    return null;
  }
  final everyHours = RegExp(r'^\*/(\d+)$').firstMatch(hour);
  if (everyHours != null && int.tryParse(minute) != null) {
    return int.parse(everyHours[1]!) * 3600;
  }
  return null;
}

/// The machine's own offset from UTC at [at]: Claude reads a cron's hours
/// in its machine's local time (L461's `3 9 * * *` fired at 12:03Z at
/// -03).
Duration localOffsetAt(DateTime at) => at.toLocal().timeZoneOffset;

/// The next minute after [after] that the five-field [cron] matches, read
/// at the offset from UTC [offsetAt] gives, as a moment in UTC, its
/// seconds none (L461: a cron loop fires at each match, at its job's
/// offset past the minute); null for a cron it can't read, or one that
/// matches nothing within a month.
DateTime? nextOfCron(
  String cron, {
  required DateTime after,
  Duration Function(DateTime at) offsetAt = localOffsetAt,
}) {
  final fields = cron.trim().split(RegExp(r'\s+'));
  if (fields.length != 5) return null;
  final sets = [
    _cronField(fields[0], 0, 59),
    _cronField(fields[1], 0, 23),
    _cronField(fields[2], 1, 31),
    _cronField(fields[3], 1, 12),
    _cronField(fields[4], 0, 7),
  ];
  if (sets.any((set) => set == null)) return null;
  final [minutes!, hours!, days!, months!, weekdays!] = sets;
  // The cron's fields are read on the clock its zone shows, held as UTC's
  // fields; the match goes back by that zone's offset then.
  final from = after.toUtc();
  final offset = offsetAt(from);
  final shown = from.add(offset);
  var at = DateTime.utc(
    shown.year,
    shown.month,
    shown.day,
    shown.hour,
    shown.minute,
  ).add(const Duration(minutes: 1));
  // A day of the month and of the week both given match either, as
  // cron's do.
  final anyDay = fields[2] == '*' || fields[4] == '*';
  for (var tries = 0; tries < 31 * 24 * 60; tries++) {
    final weekday = at.weekday % 7;
    final dayMatches = anyDay
        ? days.contains(at.day) &&
              (weekdays.contains(weekday) ||
                  (weekday == 0 && weekdays.contains(7)))
        : days.contains(at.day) ||
              weekdays.contains(weekday) ||
              (weekday == 0 && weekdays.contains(7));
    if (minutes.contains(at.minute) &&
        hours.contains(at.hour) &&
        months.contains(at.month) &&
        dayMatches) {
      return at.subtract(offsetAt(at.subtract(offset)));
    }
    at = at.add(const Duration(minutes: 1));
  }
  return null;
}

/// The values a cron [field] matches, from [low] to [high]: `*`, a number,
/// a range `a-b`, each with a step `/n`, and lists of them; null for one
/// it can't read.
Set<int>? _cronField(String field, int low, int high) {
  final values = <int>{};
  for (final part in field.split(',')) {
    final match = RegExp(r'^(\*|\d+)(?:-(\d+))?(?:/(\d+))?$').firstMatch(part);
    if (match == null) return null;
    final step = int.tryParse(match[3] ?? '1') ?? 1;
    final (from, to) = match[1] == '*'
        ? (low, high)
        : (
            int.parse(match[1]!),
            match[2] == null
                ? (match[3] == null ? int.parse(match[1]!) : high)
                : int.parse(match[2]!),
          );
    if (step < 1 || from < low || to > high || from > to) return null;
    for (var value = from; value <= to; value += step) {
      values.add(value);
    }
  }
  return values;
}

/// A goal's or a loop's information line (S531; goals.md, The thread tells
/// each step): [line]'s step, by [id], written [at], with the words its
/// agent's line gives, [words], else its step's own, which an app from
/// before S531 draws alone.
ChatItem goalNotice({
  required String id,
  required DateTime at,
  required GoalLine line,
  String? words,
  String? messageId,
}) => chatItem(
  id: id,
  kind: ChatItemKind.notice,
  at: at,
  messageId: messageId,
  text: switch (words?.trim()) {
    final words? when words.isNotEmpty => words,
    _ => _wordsOf(line),
  },
).copyWith(goalLine: line);

/// What a goal's or a loop's line with no words of its agent's reads, as
/// an app from before S531 draws it.
String _wordsOf(GoalLine line) => switch (line.step) {
  GoalStep.notMet => 'Goal not met yet',
  GoalStep.goalTurn => 'Goes on toward its goal',
  GoalStep.fired => 'Loop fired',
  GoalStep.paused => 'Goal paused',
  GoalStep.resumed => 'Goal resumed',
  GoalStep.cleared => 'Goal cleared',
  GoalStep.stopped => 'Loop stopped',
  GoalStep.setAgain => 'Loop set again',
  GoalStep.met => 'Goal met',
  GoalStep.started || GoalStep.unknown => line.loop ? 'Loop set' : 'Goal set',
};
