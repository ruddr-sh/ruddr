import 'dart:convert';

import '../agents/agent_programs.dart';
import '../cron.dart';
import '../generated/protocol.dart';
import 'goal_book.dart';
import 'transcript_readings.dart';

/// What [line], a whole line of a [kind] agent's transcript, tells of its
/// goal or its loop, as its program reads it (S531); none for a kind the
/// server doesn't know.
List<GoalFact> goalFactsOf(AgentKind kind, String line) =>
    programOf(kind)?.goalFactsOf(line) ?? const [];

/// What one transcript told of its goal and its loops, read up to
/// [readTo]: its book ([GoalBook]).
final class _GoalTold implements TranscriptReading {
  _GoalTold(Duration Function(DateTime at) offsetAt, this.agent)
    : book = GoalBook(offsetAt: offsetAt);

  _GoalTold._(this.book, this.agent, {required this.readTo})
    : _keptBook = jsonEncode(book.toJson()),
      _keptTo = readTo;

  /// The agent that wrote its transcript (S648), whose program says what
  /// its goal takes and what its resume drops.
  final AgentKind agent;

  /// What takes the lines of a [kind] agent's transcript into [told].
  static LineTaker takerOf(_GoalTold told, AgentKind kind) => (line) {
    for (final fact in goalFactsOf(kind, line)) {
      told.book.take(fact);
    }
  };

  @override
  var readTo = 0;

  /// Never: one kept under another [rule] is read anew.
  @override
  bool get outdated => false;

  final GoalBook book;

  /// Its book as its file last kept it, and where it had read to then;
  /// none before it was first kept.
  String? _keptBook;
  int _keptTo = 0;

  /// The reading's rule: one kept under another is read anew. 2 since a
  /// goal its process's end paused, a loop's end and your `/loop`'s words
  /// read as S541 reads them, so a Grok chat's goal and loop read before
  /// stand as its whole transcript tells them.
  static const rule = 2;

  /// The rule [agent]'s own lines are read by beside it: one kept under
  /// another is read anew, no other agent's with it (S534;
  /// AgentProgram.goalFactsRule).
  static int _linesRule(AgentKind agent) =>
      programOf(agent)?.goalFactsRule ?? 0;

  /// How far it reads on before its file keeps where it read to, though
  /// its book holds what its file kept: a start reads on from there.
  static const _keptEvery = 1024 * 1024;

  /// Whether its file is written again (TranscriptReadings.keeps): its
  /// first read, its book changed since it was kept, or it read on past
  /// [_keptEvery]; it marks itself kept so.
  static bool keeps(_GoalTold told) {
    final book = jsonEncode(told.book.toJson());
    if (told._keptBook == book && told.readTo - told._keptTo < _keptEvery) {
      return false;
    }
    told
      .._keptBook = book
      .._keptTo = told.readTo;
    return true;
  }

  static _GoalTold? fromJson(
    Object? json,
    Duration Function(DateTime at) offsetAt,
    AgentKind agent,
  ) => switch (json) {
    {'rule': rule, 'readTo': final int readTo, 'book': final Object? book}
        when (json['lines'] ?? 0) == _linesRule(agent) =>
      _GoalTold._(
        GoalBook.fromJson(book, offsetAt: offsetAt),
        agent,
        readTo: readTo,
      ),
    _ => null,
  };

  @override
  Map<String, Object?> toJson() => {
    'rule': rule,
    if (_linesRule(agent) case final lines when lines > 0) 'lines': lines,
    'readTo': readTo,
    'book': book.toJson(),
  };
}

/// Every chat's goal and loop (S531), read from its agent's records as its
/// requests' tokens are (ChatTokensReader), through [TranscriptReadings]:
/// each transcript read once, what was added to it read the next time, and
/// what each chat's transcripts told kept in [directory], `<chat>.json`,
/// across restarts too, written again only once what it holds changed, or
/// it read on far. A cron's hours are read at the offset from UTC
/// [offsetAt] gives: the machine's, as its agent reads them (GoalBook).
final class ChatGoalReader {
  ChatGoalReader({
    String? directory,
    Duration? keepAfter,
    void Function(String message)? log,
    Duration Function(DateTime at) offsetAt = localOffsetAt,
  }) : _readings = TranscriptReadings(
         what: 'goals',
         fresh: (agent) => _GoalTold(offsetAt, agent),
         fromJson: (json, agent) => _GoalTold.fromJson(json, offsetAt, agent),
         takerOf: _GoalTold.takerOf,
         directory: directory,
         keepAfter: keepAfter,
         keeps: _GoalTold.keeps,
         log: log,
       );

  final TranscriptReadings<_GoalTold> _readings;

  /// What [of] makes of the newest of chat [chatId]'s transcripts that's
  /// there, those at [paths], the oldest first, each the agent [agents] names
  /// for it wrote (S648), else its own, of [kind]; of null for none. A goal and
  /// a loop stand in their session alone, so none before it is looked at: a
  /// chat a year old has hundreds, and each line its agent writes is read so
  /// (S913).
  Future<R> _ofNewest<R>(
    int chatId,
    AgentKind kind,
    List<String> paths,
    R Function(_GoalTold? newest) of, {
    required Map<String, AgentKind> agents,
  }) async {
    for (final path in paths.reversed) {
      final read = await _readings.read(
        chatId,
        kind,
        [path],
        (readings) => readings.isEmpty ? null : (of: of(readings.last)),
        agents: agents,
      );
      if (read != null) return read.of;
    }
    return of(null);
  }

  /// The goal and the loop of chat [chatId], whose transcripts at [paths],
  /// the oldest first, each the agent [agents] names for it wrote (S648),
  /// else its own, of [kind], as its newest transcript tells them: a goal
  /// stands in its session alone, and a loop a `/clear` carried, its new
  /// session's transcript tells (L461); the goal with what it takes from
  /// the strip as it stands, its agent's, that transcript's
  /// (AgentProgram.goalActionsOf). Where that agent's own store tells its goal
  /// too, [held] reads it, once its lines are read (S534; GoalBook.standOver).
  /// A chat's readings run one at a time.
  Future<GoalStand> read(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, AgentKind> agents = const {},
    GoalStands? Function(AgentProgram program)? held,
    String Function(String told, {String? yours})? words,
  }) => _ofNewest(chatId, kind, paths, agents: agents, (newest) {
    final program = newest == null ? null : programOf(newest.agent);
    final stand =
        newest?.book.standOver(program == null ? null : held?.call(program)) ??
        noGoalStand;
    final goal = stand.goal;
    return (
      goal: goal?.copyWith(
        objective:
            words?.call(goal.objective, yours: newest?.book.yours) ??
            goal.objective,
        actions: program?.goalActionsOf(goal.state) ?? const [],
      ),
      loop: switch (stand.loop) {
        final loop? when words != null => loop.copyWith(
          prompt: words(loop.prompt),
        ),
        final loop => loop,
      },
      heldAt: stand.heldAt,
      met: stand.met,
    );
  });

  /// Chat [chatId]'s newest loop standing that its agent's resume drops,
  /// whose transcripts at [paths], the oldest first, each the agent
  /// [agents] names for it wrote (S648), else its own, of [kind], as its
  /// newest transcript tells it ([GoalBook.droppedOnResume]): what a
  /// resume sets again with its words (S532), and its interval where that
  /// transcript's agent drops those too (S541;
  /// AgentProgram.resumeDropsTimedLoops). Null for none.
  Future<ChatLoop?> droppedOnResume(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, AgentKind> agents = const {},
  }) => _ofNewest(
    chatId,
    kind,
    paths,
    (newest) => switch (newest) {
      final newest? => newest.book.droppedOnResume(
        timed: programOf(newest.agent)?.resumeDropsTimedLoops ?? false,
      ),
      null => null,
    },
    agents: agents,
  );

  /// Chat [chatId]'s goal that stood active as its agent's process ended,
  /// whose transcripts at [paths], the oldest first, each the agent
  /// [agents] names for it wrote (S648), else its own, of [kind], as its
  /// newest transcript tells it ([GoalBook.activeAtEnd]): what a resume
  /// puts back going (S541). Null for none.
  Future<ChatGoal?> activeAtEnd(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, AgentKind> agents = const {},
  }) => _ofNewest(
    chatId,
    kind,
    paths,
    (newest) => newest?.book.activeAtEnd,
    agents: agents,
  );

  /// Chat [chatId]'s goal that nothing works toward, read as [activeAtEnd]
  /// reads its own (S787; [GoalBook.stopped]). Null for none.
  Future<StoppedGoal?> stopped(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    Map<String, AgentKind> agents = const {},
  }) => _ofNewest(
    chatId,
    kind,
    paths,
    (newest) => newest?.book.stopped,
    agents: agents,
  );

  /// Forgets what chat [chatId]'s readings kept, its file too (S101;
  /// Delete).
  Future<void> forget(int chatId) => _readings.forget(chatId);

  /// Keeps what waits to be kept ([TranscriptReadings.keepAfter]): a stop's
  /// last.
  Future<void> close() => _readings.close();
}
