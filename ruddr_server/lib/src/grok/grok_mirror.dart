import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../agents/no_effort.dart';
import '../generated/protocol.dart' show GoalActor;
import '../transcripts/adapter.dart' show jsonObject;
import '../transcripts/transcript_mirror.dart';
import 'grok_goals.dart' show grokPausedBy, pausedAtEnd;
import 'grok_models.dart';
import 'grok_reader.dart';
import 'grok_sessions.dart';

/// Grok's transcript, which the server writes itself (S317; grok/p2 B):
/// Grok writes its conversation into its session's store, Cursor's blob
/// store, whose turns Ruddr's reader gives as transcript lines as they
/// come ([follow]; [GrokReader]); what the store doesn't give, its
/// session's own files tell, read at each rest hc reports ([read]), the
/// lines they add ([rests]) taken in by the reader where their times
/// fall among the store's, which [GrokAdapter] reads:
///
/// - its turn's end (`turn`), at hc's `done` or `idle`, once a message
///   went in since the last, the end of the turn that rest ends (S435):
///   the newest its `usage.json` ended by the rest, where that end came
///   after the newest message that went in by then, by its time, else the
///   rest's own time, so it never ends before the messages it follows;
///   with what
///   the `usage.json` turns that ended since the last line ran: the model
///   of the newest that names one, their tokens, their model calls' input
///   tokens, cached ones included, and those calls' count, as Grok's own
///   messages begin turns of its own (S429), several of which may fall
///   between two rests. Before it, where the line ends at a turn of one
///   call of its model's, its context (`context`), that call's input
///   tokens: a turn of more calls gives their sum, which tells no
///   request's;
/// - each compaction its `grok-compactions` lists (`compaction`), by its
///   id;
/// - what its session runs on (`runs_on`), its `grok-session-model` and
///   `grok-session-effort`, as each changes, a pick too: its effort file
///   names a model, then that model's effort, none for a model that takes
///   none, as Composer 2.5 (`composer-2.5\n`; S318's probe), whose effort
///   is [noEffort]. Its model by its context where its session names one,
///   `grok-4.7[context=500k]`, as its model lists name a model of more
///   than one (GrokModels; S499's probe of 2.0.21): neither file names it,
///   so it's the context its next turn takes, `grok-asked-model`'s
///   variant, `grok-4.7[context=500k,reasoning_effort=low,fast=false]`,
///   which Grok writes at a launch or a `/model` and drops once a turn took
///   it, where it names one, else the one its turns took, as its reader's
///   `runsOn` line names it from its store's `agentHost:turnModel`
///   (MirrorRest.runsOn, [ranOn]);
/// - its login refused (`stop`, its `cause` `login`), at each rest hc
///   reports it blocked on a sign-in, `auth` (S318's probe): logged out, it
///   stays on its sign-in screen, "Sign in to Grok", writing nothing, and
///   a relaunch that comes back to it stops again.
///
/// Each line has an id, by which the reader gives it once, and the time
/// it falls at.
final class GrokMirror implements TranscriptMirror {
  const GrokMirror();

  /// The files of its session's folder [read] gives.
  static const sessionFiles = [
    'usage.json',
    'grok-compactions',
    'grok-session-model',
    'grok-session-effort',
    'grok-asked-model',
  ];

  /// Its session's store through the reader, on Grok's own Node in [home]
  /// ([GrokReader.nodeOf]), looked for afresh at each follow, as an update
  /// moves it.
  @override
  MirrorFollow follow(
    String home,
    String session, {
    required String restLines,
  }) {
    final node = GrokReader.nodeOf(home);
    if (node == null) {
      return MirrorFollow(
        lines: Stream.error(
          MirrorException('Grok\'s own Node isn\'t in $home/runtime'),
        ),
        caughtUp: () async {},
      );
    }
    final following = GrokReader(
      node: node,
      sessions: grokSessionsFolder(home),
    ).follow(session, restLines: restLines);
    return MirrorFollow(
      lines: following.lines.handleError(
        (Object error) => throw switch (error) {
          GrokReaderWaits(:final failure) => MirrorWaits(
            '$error',
            failed: failure != null,
          ),
          _ => MirrorException('$error'),
        },
        test: (error) => error is GrokReaderException,
      ),
      caughtUp: following.caughtUp,
    );
  }

  /// Its reader's read of the store once, on Grok's own Node in [home], as
  /// [follow]'s first; null for a session it keeps no folder of.
  @override
  Future<List<Map<String, Object?>>?> readOnce(
    String home,
    String session, {
    required String restLines,
  }) async {
    if (!Directory(grokSessionFolder(home, session)).existsSync()) {
      return null;
    }
    final node = GrokReader.nodeOf(home);
    if (node == null) {
      throw MirrorException('Grok\'s own Node isn\'t in $home/runtime');
    }
    try {
      return await GrokReader(
        node: node,
        sessions: grokSessionsFolder(home),
      ).read(session, restLines: restLines);
    } on GrokReaderException catch (error) {
      throw MirrorException('$error');
    }
  }

  /// 2 since its reader's `runsOn` names the window its session runs with
  /// (S348); 3 since a call's line names the task its result left running,
  /// and an await's the tasks it saw end (S453), so that a restart reads
  /// what a chat stopped before them left running; 4 since its reader
  /// gives the session's goal and marks a loop's notices (S531), so a
  /// chat stopped before reads its goal and its loop; 5 since it gives the
  /// loops a resume's reminder names killed, marks the await that ends a
  /// loop as its stop, and marks a loop's command's end no firing (S541),
  /// so a chat stopped before reads its loop gone, stopped, or standing; 6
  /// since a call's line names the wakes its agent asked Ruddr for (S966), so
  /// one set before tells whose turn its line begins.
  @override
  int get linesVersion => 6;

  /// Its goal paused, resumed or met (S531; S530's probe), which Grok
  /// writes no line of: the reader's `goal` line given again, the same
  /// goal, from active to paused, a pause, by Grok itself or by you
  /// ([grokPausedBy]); from paused to active, a resume, by you, your
  /// `/goal resume` or your message; to complete, met, by its agent, with
  /// its time active and its tokens as its store holds them then. A
  /// `goalStep` line, its id its goal's and its time.
  @override
  List<Map<String, Object?>> stepsOver(
    String held,
    Map<String, Object?> line,
    DateTime at,
  ) {
    if (line case {
      'type': 'goal',
      'goalId': final String goal,
      'status': final String status,
    }) {
      if (jsonObject(held) case {
        'type': 'goal',
        'goalId': final String was,
        'status': final String before,
      } when was == goal) {
        final step = switch ((before, status)) {
          ('active', 'paused') => (step: 'paused', by: grokPausedBy(line)),
          ('paused', 'active') => (step: 'resumed', by: GoalActor.you),
          ('active' || 'paused', 'complete') => (
            step: 'met',
            by: GoalActor.agent,
          ),
          _ => null,
        };
        if (step == null) return const [];
        return [
          {
            'type': 'goalStep',
            'id': 'goal:$goal:${at.millisecondsSinceEpoch}',
            'at': at.toIso8601String(),
            'step': step.step,
            'by': step.by.name,
            if (step.step == 'met') ...{
              'activeMs': ?line['activeMs'],
              'tokens': ?line['tokens'],
            },
          },
        ];
      }
    }
    return const [];
  }

  /// What its pause by you, [step] ([stepsOver]), stands for once its
  /// process ended before it rested (S541's probe of 2.0.25): Grok pauses
  /// its active goal as its process ends, writing it as your `/goal pause`
  /// or your interrupt writes it, and the follow under way reads it then,
  /// though your pause always rests on its terminal after it and its end
  /// never does. That pause is no line: a mark of its own (`pausedAtEnd`),
  /// which draws nothing and tells its goal paused by none, active as its
  /// process ended, so a resume puts it back going (GoalBook.activeAtEnd).
  /// Null for any other step, which goes as it came: Grok's own pause,
  /// after its rounds with no call, a resume, met.
  @override
  Map<String, Object?>? endedBefore(Map<String, Object?> step) =>
      switch (step) {
        {
          'type': 'goalStep',
          'step': 'paused',
          'by': 'you',
          'id': final String id,
          'at': final String at,
        } =>
          {'type': 'goalStep', 'id': '$id:end', 'at': at, 'step': pausedAtEnd},
        _ => null,
      };

  /// Nothing for a session it keeps no folder of yet, as before its first
  /// turn.
  @override
  Future<Map<String, String>> read(String home, String session) async {
    final folder = grokSessionFolder(home, session);
    final files = <String, String>{};
    for (final name in sessionFiles) {
      final file = File('$folder/$name');
      try {
        files[name] = await file.readAsString();
      } on FileSystemException {
        // One it keeps none of yet.
      }
    }
    return files;
  }

  /// The time of a `userText` line, a message of yours, or of a `notice`
  /// line, one of Grok's own (S429), each of which begins a turn of its
  /// store's.
  @override
  DateTime? sentAt(String line) {
    if (!line.contains('"userText"') && !line.contains('"notice"')) return null;
    return switch (_json(line)) {
      {'type': 'userText' || 'notice', 'at': final String at} =>
        DateTime.tryParse(at)?.toUtc(),
      _ => null,
    };
  }

  /// A turn's end follows as many messages as it says, `sent`: written once
  /// more have come, as Ruddr types the next at the rest it's read at, it
  /// says how many it stands before, `before`, as it did when first written.
  @override
  Map<String, Object?> placed(
    Map<String, Object?> line, {
    required String? held,
    required int sent,
  }) {
    if (line case {'grok': 'turn', 'sent': final int ended}) {
      final before = held == null
          ? sent - ended
          : switch (_json(held)) {
              {'before': final int before} => before,
              _ => 0,
            };
      if (before > 0) return {...line, 'before': before};
    }
    return line;
  }

  /// By its `usage.json`, which it writes a turn's end in as it ends, before it
  /// rests; none before a `notice`, its own message.
  @override
  DateTime? endBefore(
    String message,
    Map<String, String> files, {
    required List<DateTime> sent,
  }) {
    if (sent.isEmpty) return null;
    final before = switch (_json(message)) {
      {'type': 'userText'} => sentAt(message),
      _ => null,
    };
    if (before == null) return null;
    DateTime? newest;
    for (final (:ended, model: _, calls: _, input: _) in _usageOf(
      files['usage.json'],
    )) {
      // Its messages are dated by the millisecond.
      final by = ended.millisecondsSinceEpoch <= before.millisecondsSinceEpoch;
      if (!by || sent.any(ended.isBefore)) continue;
      if (newest == null || ended.isAfter(newest)) newest = ended;
    }
    return newest;
  }

  /// Its reader's `runsOn` line's model and context: the model its turns
  /// take, as its store's `agentHost:turnModel` names it, and the value of its
  /// `context` setting there (S348).
  @override
  MirrorRunsOn? ranOn(String line) {
    if (!line.contains('"runsOn"')) return null;
    return switch (_json(line)) {
      {'type': 'runsOn', 'model': final String model} && final json => (
        model: model,
        context: switch (json['context']) {
          final String context => context,
          _ => null,
        },
      ),
      _ => null,
    };
  }

  @override
  MirrorRests rests() => _Wrote();

  /// The lines [session]'s rest lines, which told what it [wrote] so far, gain
  /// from [rest].
  static List<String> _linesFor(
    String session,
    MirrorRest rest,
    _Wrote wrote,
  ) {
    final lines = <Map<String, Object?>>[];
    final sent = [
      for (final at in rest.sent)
        if (!at.isAfter(rest.at)) at,
    ];
    if (rest.endsTurn && sent.length > wrote.sent) {
      final turn = wrote.turns + 1;
      // The newest message by its time, whatever order their lines came
      // in: the follow appends a line it reads late after those it wrote.
      final newestSent = sent.reduce((a, b) => b.isAfter(a) ? b : a);
      // The turns its `usage.json` ended by the rest, one that ended after
      // it a later turn's; and of those, the ones since the last line.
      final byRest = [
        for (final usage in _usageOf(rest.files['usage.json']))
          if (!usage.ended.isAfter(rest.at)) usage,
      ];
      final ended = [
        for (final usage in byRest)
          if (wrote.endedAt == null || usage.ended.isAfter(wrote.endedAt!))
            usage,
      ];
      final newest = byRest.isEmpty
          ? null
          : byRest.reduce((a, b) => b.ended.isAfter(a.ended) ? b : a);
      // The turn the line ends at: none where the newest came before the
      // newest message, a turn its `usage.json` holds none of yet.
      final ends = newest != null && newest.ended.isAfter(newestSent)
          ? newest
          : null;
      final at = _iso(ends?.ended ?? rest.at);
      if (ends case (calls: 1, :final input, :final model, ended: _)) {
        lines.add({
          'grok': 'context',
          'id': 'grok:$session:context:$turn',
          'at': at,
          'tokens': input,
          'model': ?model,
        });
      }
      lines.add({
        'grok': 'turn',
        'id': 'grok:$session:turn:$turn',
        'turn': turn,
        'sent': sent.length,
        'at': at,
        'model': ?ended.map((usage) => usage.model).nonNulls.lastOrNull,
        if (ended.isNotEmpty) ...{
          'tokens': ended.fold<int>(0, (sum, usage) => sum + usage.input),
          'calls': ended.fold<int>(0, (sum, usage) => sum + usage.calls),
        },
      });
    }
    for (final id in LineSplitter.split(rest.files['grok-compactions'] ?? '')) {
      final compaction = id.trim();
      if (compaction.isEmpty || wrote.compactions.contains(compaction)) {
        continue;
      }
      lines.add({
        'grok': 'compaction',
        'id': 'grok:$session:compaction:$compaction',
        'at': _iso(rest.at),
      });
    }
    final named = _firstLine(rest.files['grok-session-model']);
    final effort = _effortOf(named, rest.files['grok-session-effort']);
    final model = switch ((named, _contextOf(named, rest))) {
      (final named?, final context?) => '$named[context=$context]',
      (final named, _) => named,
    };
    if (model != null && (model, effort) != wrote.runsOn) {
      lines.add({
        'grok': 'runs_on',
        'id': 'grok:$session:runs_on:${wrote.picks + 1}',
        'model': model,
        'effort': effort,
        'at': _iso(rest.at),
      });
    }
    if (rest.state == 'blocked' &&
        rest.kind == 'auth' &&
        wrote.stoppedAt != _iso(rest.at)) {
      lines.add({
        'grok': 'stop',
        'id': 'grok:$session:stop:${wrote.stops + 1}',
        'cause': 'login',
        'at': _iso(rest.at),
      });
    }
    return [for (final line in lines) jsonEncode(line)];
  }

  /// Each turn's end in [text], a `usage.json`, in order, those that
  /// called its model alone: the last entry's time and model of a number,
  /// and its model's calls and their input tokens over all of its entries,
  /// as a turn a dialog splits has two. A number whose entries called no
  /// model is no turn: `/compact` writes one (S317's probe).
  static List<_TurnUsage> _usageOf(String? text) {
    final turns = <int, _TurnUsage>{};
    final json = _json(text);
    if (json case {'turns': final List<Object?> entries}) {
      for (final entry in entries) {
        if (entry case {
          'turnNumber': final int turn,
          'endedAt': final String ended,
        }) {
          final at = DateTime.tryParse(ended)?.toUtc();
          if (at == null) continue;
          int count(String key) => switch (entry[key]) {
            final int count => count,
            _ => 0,
          };
          turns[turn] = (
            ended: at,
            model: switch (entry['primaryModelId']) {
              final String model when model.isNotEmpty => model,
              _ => turns[turn]?.model,
            },
            calls: (turns[turn]?.calls ?? 0) + count('modelCalls'),
            input: (turns[turn]?.input ?? 0) + count('inputTokens'),
          );
        }
      }
    }
    return [
      for (final turn in turns.values)
        if (turn.calls > 0) turn,
    ];
  }

  static Object? _json(String? text) {
    if (text == null) return null;
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  static String? _firstLine(String? text) => _lineAt(text, 0);

  /// The effort of [model] its effort file's [text] names: its second
  /// line, or [noEffort] where the file names [model] alone; null for no
  /// file, or one of another model's.
  static String? _effortOf(String? model, String? text) {
    if (model == null || _firstLine(text) != model) return null;
    return _lineAt(text, 1) ?? noEffort;
  }

  /// The context [model]'s session runs on at [rest]: the one its next
  /// turn takes, as `grok-asked-model`'s variant of [model] names it, else
  /// the one its turns took, as its transcript's `runsOn` names it of
  /// [model] (MirrorRest.runsOn), as a bare `/model` keeps it; null where
  /// neither names one, as for Composer 2.5, which takes none.
  static String? _contextOf(String? model, MirrorRest rest) {
    if (model == null) return null;
    final asked = _firstLine(rest.files['grok-asked-model']);
    if (asked != null && GrokModels.idIn(asked) == model) {
      if (GrokModels.contextIn(asked) case final context?) return context;
    }
    return switch (rest.runsOn) {
      (model: final ran, :final context) when ran == model => context,
      _ => null,
    };
  }

  static String? _lineAt(String? text, int index) {
    if (text == null) return null;
    final lines = LineSplitter.split(text).toList();
    if (index >= lines.length) return null;
    final line = lines[index].trim();
    return line.isEmpty ? null : line;
  }

  static String _iso(DateTime at) => at.toUtc().toIso8601String();
}

/// A turn's end as `usage.json` tells it.
typedef _TurnUsage = ({DateTime ended, String? model, int calls, int input});

/// What a session's rest lines hold already: its turns ended, how many of
/// its messages they ended, and the newest end among them; its compactions;
/// what it runs on, and how many times it was told; how many times it
/// stopped, and the time of its last stop.
final class _Wrote implements MirrorRests {
  var turns = 0;
  var sent = 0;

  /// The newest of its turns' ends: the `usage.json` turns that ended by
  /// it are those its lines took.
  DateTime? endedAt;
  final compactions = <String>{};
  (String, String?)? runsOn;
  var picks = 0;
  var stops = 0;
  String? stoppedAt;

  @override
  void take(String line) {
    switch (GrokMirror._json(line)) {
      case {'grok': 'turn', 'turn': final int turn} && final json:
        if (turn > turns) turns = turn;
        if (json['sent'] case final int ended when ended > sent) {
          sent = ended;
        }
        if (json['at'] case final String at) {
          if (DateTime.tryParse(at)?.toUtc() case final at?
              when endedAt == null || at.isAfter(endedAt!)) {
            endedAt = at;
          }
        }
      case {'grok': 'compaction', 'id': final String id}:
        compactions.add(id.substring(id.lastIndexOf(':') + 1));
      case {'grok': 'runs_on', 'model': final String model} && final json:
        runsOn = (model, json['effort'] as String?);
        picks++;
      case {'grok': 'stop'} && final json:
        stops++;
        stoppedAt = json['at'] as String?;
    }
  }

  @override
  List<String> linesFor(String session, MirrorRest rest) =>
      GrokMirror._linesFor(session, rest, this);
}
