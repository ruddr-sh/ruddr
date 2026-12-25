import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/routines/routines.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show routineRunIn;
import 'package:test/test.dart' show addTearDown;

import '../../agents/support/fake_terminals.dart';
import '../../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd,
        claudeWakeSet;
import '../../chats/support/pause_world.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart' show tokenOf;
import '../../transcripts/support/fixtures.dart';

/// The routines' times as a test's clock tells them, in place of
/// Serverpod's Future Calls: each asked for, told once the clock, moved by
/// hand, reaches it.
final class ClockTimes implements RoutineTimes {
  /// What was asked for, by routine.
  final asked = <int, DateTime>{};

  @override
  Future<void> ask(int routineId, DateTime at) async => asked[routineId] = at;

  @override
  Future<void> cancel(int routineId) async => asked.remove(routineId);
}

/// The routines on the chats' services, on a fake core, as `run` wires them
/// (S682), by a clock set by hand, UTC's unless given its offset. Stopped
/// after the test or group that started it.
final class RoutineWorld {
  RoutineWorld._(this.chats, this.times, this._clock);

  /// Starts the services at [now], the routines' times kept by [times], a
  /// [ClockTimes] unless given, on a new fake core, or on [after]'s, as
  /// the server starts again. The weekly pause reads its own clock,
  /// [pausesNow], this PC's unless given.
  static Future<RoutineWorld> start(
    TestSessionBuilder builder, {
    required DateTime now,
    RoutineWorld? after,
    Duration Function(DateTime at)? offsetAt,
    DateTime Function()? pausesNow,
    RoutineTimes? times,
    ProjectService? projects,
    Roles? roles,
  }) async {
    // The routines of the chats before it are none of its own.
    if (after == null) {
      await Routine.db.deleteWhere(
        builder.build(),
        where: (t) => t.id.notEquals(null),
      );
    }
    final clock = _Clock(now);
    final byClock = ClockTimes();
    final FakeHcCore? core = after?.chats.core;
    final FakeTerminals? terminals = after?.chats.terminals;
    final chats = await PauseWorld.start(
      builder,
      core: core,
      terminals: terminals,
      pausesNow: pausesNow,
      projects: projects,
      roles: roles,
      routines: (team, withSession) => Routines(
        withSession: withSession,
        team: team,
        times: times ?? byClock,
        now: () => clock.now,
        offsetAt: offsetAt ?? (_) => Duration.zero,
      ),
    );
    return RoutineWorld._(chats, byClock, clock);
  }

  final PauseWorld chats;
  final ClockTimes times;
  final _Clock _clock;

  Routines get routines => chats.routines!;

  /// Moves the clock to [now] and tells no time yet, as Serverpod tells one
  /// up to 5 seconds after it came.
  void clockTo(DateTime now) => _clock.now = now;

  /// Moves the clock to [now], on or back, and tells each time asked for
  /// that it reaches, the soonest first, as Serverpod does.
  Future<void> clockAt(DateTime now) async {
    _clock.now = now;
    while (true) {
      final due = [
        for (final entry in times.asked.entries)
          if (!entry.value.isAfter(now)) entry,
      ]..sort((a, b) => a.value.compareTo(b.value));
      if (due.isEmpty) return;
      final MapEntry(key: id, value: at) = due.first;
      times.asked.remove(id);
      await routines.timeCame(id, at);
    }
  }

  /// A chat of [kind] whose agent reports [session] and rests, its last
  /// turn ended.
  Future<RoutineChat> chat(
    String session, {
    AgentKind kind = AgentKind.claude,
  }) async {
    final agent = await chats.launch(kind: kind);
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, []);
    await chats.labelSession(agent.id, sessionId: session, path: path);
    await chats.status(agent.id, 'idle');
    return RoutineChat(
      chatId: agent.chatId,
      agentId: agent.id,
      token: tokenOf(chats.core, agent.chatId),
      session: session,
      path: path,
    );
  }

  /// The token of the implementer [name] that [coordinator] starts.
  Future<String> memberOf(
    RoutineChat coordinator, {
    required String name,
  }) async {
    final started = await chats.team.start(
      coordinator.token,
      role: 'implementer',
      name: name,
      task: 'Review the change',
    );
    final member = chats.agents.chats.values.singleWhere(
      (it) =>
          it.coordinatorChatId == coordinator.chatId &&
          it.memberName == started,
    );
    await until(
      () => chats.agentOf(member.id!) != null,
      what: 'member $name running',
    );
    return tokenOf(chats.core, member.id!);
  }

  /// [chat] once its agent came back in another terminal, reports its
  /// session and rests.
  Future<RoutineChat> back(RoutineChat chat) async {
    bool isBack() => switch (chats.agentOf(chat.chatId)) {
      final agent? => agent.live && agent.id != chat.agentId,
      null => false,
    };
    await until(isBack, what: 'chat ${chat.chatId} back in another terminal');
    final agent = chats.agentOf(chat.chatId)!;
    await chats.labelSession(
      agent.id,
      sessionId: chat.session,
      path: chat.path,
    );
    await chats.status(agent.id, 'idle');
    return chat.as(agent.id);
  }

  /// [chat] once it started fresh (S705): its agent in another terminal
  /// than [chat]'s, reporting [session], a new one with nothing said in it,
  /// at rest.
  Future<RoutineChat> fresh(RoutineChat chat, String session) async {
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, []);
    return back(chat.on(session, path));
  }

  /// How many times [chat] started fresh, by the lines in its thread.
  int freshesOf(RoutineChat chat) =>
      chats.agents.freshLinesOf(chat.chatId).length;

  /// The runs typed into [agentId], in order, as its agent reads each.
  List<({String name, String instructions, DateTime? dueAt})> runsInto(
    String agentId,
  ) => [
    for (final text in chats.typedInto(agentId)) ?routineRunIn(text),
  ];

  /// Waits for the run numbered [count] typed into [agentId].
  Future<void> runsCome(String agentId, int count) => until(
    () => runsInto(agentId).length >= count,
    what: 'run $count typed into $agentId',
  );

  /// Waits until the last run typed into [chat]'s agent is no more owed.
  Future<void> given(RoutineChat chat) => until(
    () => chats.decisions?.typingInto(chat.chatId) == false,
    what: 'the run kept as given',
  );

  /// [chat]'s agent takes [text], as its transcript records it at a
  /// prompt, and works.
  Future<void> works(RoutineChat chat, String text) async {
    final at = DateTime.now().toUtc();
    await appendLines(chat.path, [
      claudePrompt('took-${at.microsecondsSinceEpoch}', text, at),
    ]);
    await chats.status(chat.agentId, 'working');
  }

  /// [chat]'s agent says [text] and ends its turn.
  Future<void> rests(RoutineChat chat, String text) async {
    final at = DateTime.now().toUtc();
    final id = '${at.microsecondsSinceEpoch}';
    await appendLines(chat.path, [
      claudeReply('said-$id', text, at, tokens: 1000),
      claudeTurnEnd('ended-$id', at),
    ]);
    await chats.status(chat.agentId, 'idle');
  }

  /// [chat]'s agent runs [command] in the background as task [id], says so
  /// and ends its turn, the command running on past it. Waits for its
  /// record to read that.
  Future<void> leavesRunning(
    RoutineChat chat,
    String id, {
    required String command,
  }) async {
    final at = DateTime.now().toUtc();
    await works(chat, 'Run $command.');
    await appendLines(chat.path, [
      claudeBackgroundCall(id, command, at),
      claudeTaskStarted(id, at),
    ]);
    await rests(chat, 'It runs.');
    await chats.agents.until(
      chat.chatId,
      (record) => record.settled && (record.liveTerminal?.holdsLaunch ?? false),
      timeout: const Duration(seconds: 30),
    );
  }

  /// [chat]'s agent set a wake of its own with ScheduleWakeup, its call
  /// [id]. Waits for its record to read that.
  Future<void> setsWake(RoutineChat chat, String id) async {
    final at = DateTime.now().toUtc();
    await appendLines(chat.path, [claudeWakeSet(id, at, at)]);
    await chats.agents.until(
      chat.chatId,
      (record) => record.liveTerminal?.wakes.isNotEmpty ?? false,
      timeout: const Duration(seconds: 30),
    );
  }

  /// Writes [lines] in [chat]'s transcript as its agent's kit recorded
  /// them, each dated now.
  Future<void> recordedLines(RoutineChat chat, List<String> lines) {
    final at = DateTime.now().toUtc().toIso8601String();
    return appendLines(chat.path, [
      for (final line in lines)
        jsonEncode({
          ...jsonDecode(line) as Map<String, Object?>,
          'timestamp': at,
        }),
    ]);
  }

  /// [chat]'s command [id] ends ([leavesRunning]): its notice begins a turn
  /// of its agent's, which says so and ends it.
  Future<void> commandEnds(RoutineChat chat, String id) async {
    final at = DateTime.now().toUtc();
    await chats.status(chat.agentId, 'working');
    await appendLines(chat.path, [claudeTaskNotice(id, 'It completed', at)]);
    await rests(chat, 'It is done.');
  }

  /// [chat]'s agent takes the last thing typed into it, says [text] and
  /// ends that turn.
  Future<void> answers(RoutineChat chat, String text) async {
    await works(chat, chats.typedInto(chat.agentId).last);
    await rests(chat, text);
  }

  /// The routines told of project [projectId], none for the chats in no
  /// project, from now on, their first event in.
  Future<List<RoutinesEvent>> watched(int? projectId) =>
      _told(routines.watch(projectId));

  /// The routines told to go with chat [chatId] as it's deleted (S745),
  /// from now on, their first event in.
  Future<List<RoutinesEvent>> watchedWith(int chatId) =>
      _told(routines.watchWith(chatId));

  /// What [events] tell from now on, their first in.
  Future<List<RoutinesEvent>> _told(Stream<RoutinesEvent> events) async {
    final told = <RoutinesEvent>[];
    final watch = events.listen(told.add);
    addTearDown(watch.cancel);
    await until(() => told.isNotEmpty, what: 'the routines\' snapshot');
    return told;
  }

  /// The lines of the routines in [chat]'s thread.
  Future<List<({String? name, RoutineStep? step, GoalActor? by, String? runs})>>
  linesOf(RoutineChat chat) async => [
    for (final item in (await chats.transcripts.page(chat.chatId)).items)
      if (item.routine case final line? when item.kind == ChatItemKind.routine)
        (name: line.name, step: line.step, by: line.by, runs: line.runs),
  ];

  /// Waits until [chatId]'s agent is paused.
  Future<void> paused(int chatId) => chats.agents.until(
    chatId,
    (record) => record.stand is m.Paused,
  );
}

/// What [call] was refused with, as its agent reads it; null when it went
/// through.
Future<String?> refusalOf(Future<void> Function() call) async {
  try {
    await call();
  } on AgentException catch (refused) {
    return refused.message;
  }
  return null;
}

/// A chat a test set routines in: its agent's address in hc and its token,
/// and its transcript.
final class RoutineChat {
  const RoutineChat({
    required this.chatId,
    required this.agentId,
    required this.token,
    required this.session,
    required this.path,
  });

  final int chatId;
  final String agentId;
  final String token;
  final String session;
  final String path;

  /// It as [agentId] came back for it.
  RoutineChat as(String agentId) => RoutineChat(
    chatId: chatId,
    agentId: agentId,
    token: token,
    session: session,
    path: path,
  );

  /// It on [session], whose transcript is at [path].
  RoutineChat on(String session, String path) => RoutineChat(
    chatId: chatId,
    agentId: agentId,
    token: token,
    session: session,
    path: path,
  );
}

final class _Clock {
  _Clock(this.now);

  DateTime now;
}
