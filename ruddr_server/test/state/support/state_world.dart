import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart';
import '../../team/support/team_support.dart';

/// The chats' state as `run` wires it, on a chat world whose chats join
/// projects and whose coordinators start members ([teamRoles]), with a data
/// directory of its own, a clock the test sets, and the morning's timers
/// held for the test to ring: your questions are typed into the chats'
/// agents. Stopped after the test or group that started it.
final class StateWorld {
  StateWorld._(this.chats, this.directory, this._sessionBuilder);

  /// Starts the services at [clock]'s time, local. The state writes its
  /// rows through [stateSessions] when given, as a test that stops the
  /// server mid-write does. With [withDecisions], the decisions start
  /// first, as `run` starts them, and the items wait on theirs.
  static Future<StateWorld> start(
    TestSessionBuilder sessionBuilder, {
    required DateTime clock,
    WithSession? stateSessions,
    bool withDecisions = false,
  }) async {
    final chats = await ChatWorld.start(
      sessionBuilder,
      roles: await teamRoles(),
      projects: ProjectService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        environment: scratchGit,
      ),
    );
    final directory = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => directory.delete(recursive: true));
    final world = StateWorld._(chats, directory.path, sessionBuilder)
      ..clock = clock;
    if (withDecisions) {
      final decisions = world.decisions = DecisionService(
        directory: directory.path,
        withSession: <T>(action) => action(sessionBuilder.build()),
        team: chats.team,
        asks: chats.asks,
        environment: scratchGit,
      );
      await decisions.start();
      addTearDown(decisions.close);
    }
    world.state = await world._stateOn(
      stateSessions ?? <T>(action) => action(sessionBuilder.build()),
    );
    return world;
  }

  final ChatWorld chats;

  /// The server's data directory.
  final String directory;

  /// The time the state reads now: the test moves it.
  late DateTime clock;

  /// What the state logged, across restarts.
  final logLines = <String>[];

  /// The state now: the latest [restart]'s.
  late StateService state;

  /// The decisions the items wait on, when the world started with them.
  DecisionService? decisions;

  /// The morning's timers the state set.
  final _timers = <({void Function() fire, _HeldTimer timer})>[];

  final TestSessionBuilder _sessionBuilder;

  Future<StateService> _stateOn(WithSession withSession) async {
    final state = StateService(
      directory: directory,
      withSession: withSession,
      team: chats.team,
      agents: chats.agents,
      decisions: decisions,
      now: () => clock,
      timer: (wait, fire) {
        final timer = _HeldTimer(clock.add(wait));
        _timers.add((fire: fire, timer: timer));
        return timer;
      },
      log: logLines.add,
    );
    await state.start();
    addTearDown(state.close);
    return state;
  }

  /// Stops the state and starts it again on the same rows and data
  /// directory, at [at] when given, as a restart of the server does.
  /// [stateSessions] can hold a write made after that restart.
  Future<void> restart({DateTime? at, WithSession? stateSessions}) async {
    await state.close();
    if (at != null) clock = at;
    state = await _stateOn(
      stateSessions ?? <T>(action) => action(_sessionBuilder.build()),
    );
  }

  /// Moves the clock to [at] and fires only the timers due by then.
  /// A timer scheduled too late must not make an on-time removal pass.
  void ringAt(DateTime at) {
    clock = at;
    final due = [
      for (final timer in _timers)
        if (timer.timer.isActive && !timer.timer.due.isAfter(at)) timer,
    ];
    for (final timer in due) {
      timer.timer.isActive = false;
      timer.fire();
    }
  }

  /// A coordinator in a folder named [name] of its own, outside git, so
  /// its chat is in a project of that folder's.
  Future<Teammate> coordinatorOf(String name) async =>
      coordinatorIn(chats, cwd: await scratchFolder(name));

  /// [coordinator]'s member in [role], named [name].
  Future<Teammate> memberOf(
    Teammate coordinator,
    String role, {
    required String name,
  }) => startIn(chats, coordinator, role, name: name);

  /// [caller]'s project.
  int projectOf(Teammate caller) =>
      chats.agents.chat(caller.chatId)!.projectId!;

  /// What the app gets of [caller]'s chat's item [block] now, as its
  /// stream's snapshot has it.
  Future<StateBlockView> viewOf(Teammate caller, String block) async {
    final snapshot = await state.watch(caller.chatId).first;
    return snapshot.blocks!.singleWhere((view) => view.block == block);
  }

  /// The folder of [caller]'s chat's block [block].
  String folderOf(Teammate caller, String block) =>
      '$directory/state/${projectOf(caller)}/${caller.chatId}/$block';

  /// The names in the folder of [caller]'s chat's block [block], in name
  /// order; none when it's gone.
  List<String> filesOf(Teammate caller, String block) {
    final folder = Directory(folderOf(caller, block));
    if (!folder.existsSync()) return [];
    return [
      for (final entry in folder.listSync())
        entry.path.substring(entry.path.lastIndexOf('/') + 1),
    ]..sort();
  }

  /// The rail's rows on the state now, as `run` builds them, with their
  /// headlines: started, and closed after the test or group.
  ChatList rail() {
    final rail = ChatList(
      agents: chats.agents,
      transcripts: chats.transcripts,
      state: state,
    )..start();
    addTearDown(rail.close);
    return rail;
  }

  /// What the server typed into [agentId], in order, what hc refused
  /// included.
  List<String> typedInto(String agentId) => [
    for (final (terminal, text, _) in sends(chats.core))
      if (terminal == agentId) text! as String,
  ];

  /// Waits until the row of [caller]'s block [block] keeps [number] as the
  /// latest of your questions typed in, as 1 for q1, checking every 10 ms
  /// for up to 5 s.
  Future<void> typedUpTo(Teammate caller, String block, int number) async {
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while ((await rowsOf(
          caller,
        )).where((row) => row.block == block).single.typedUpTo !=
        number) {
      if (DateTime.now().isAfter(deadline)) {
        throw TimeoutException('$block never kept q$number as typed');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  /// [caller]'s chat's state rows, in the order they were made.
  Future<List<StateBlock>> rowsOf(Teammate caller) => StateBlock.db.find(
    _sessionBuilder.build(),
    where: (t) => t.chatId.equals(caller.chatId),
    orderBy: (t) => t.id,
  );

  /// What the app gets of chat [chatId]'s state, as it comes: the stream's
  /// snapshot first, waited for, then each change. Followed until the test
  /// ends.
  Future<List<StateEvent>> watching(int chatId) async {
    final events = <StateEvent>[];
    final subscription = state.watch(chatId).listen(events.add);
    addTearDown(subscription.cancel);
    await until(() => events.isNotEmpty);
    return events;
  }
}

/// A morning's timer the test fires itself.
final class _HeldTimer implements Timer {
  _HeldTimer(this.due);

  final DateTime due;

  @override
  bool isActive = true;

  @override
  int get tick => 0;

  @override
  void cancel() => isActive = false;
}
