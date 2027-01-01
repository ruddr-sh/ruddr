import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/agents/compaction_log.dart';
import 'package:ruddr_server/src/chats/compactions.dart' show Compactor;
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../chats/support/compaction_world.dart' show claudeReply;
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart';
import '../../team/support/team_support.dart';
import '../../transcripts/support/fixtures.dart' show writeLines;

/// The chats' state as `run` wires it, on a chat world whose chats join
/// projects and whose coordinators start members ([teamRoles]), with a data
/// directory of its own and a clock the test sets: your questions go into
/// the chats' agents with your notes on their decisions (S893), and the
/// notes the agents left as flags are cleared from their projects with them
/// (S367), as `run` wires it.
/// Your questions' images are kept with their chat's, in the data
/// directory's `images/` (S192). Stopped after the test or group that
/// started it.
final class StateWorld {
  StateWorld._(
    this.chats,
    this.projects,
    this.directory,
    this._sessionBuilder,
    this._readAside,
  );

  /// Starts the services at [clock]'s time, local. The state writes its
  /// rows through [stateSessions] when given, as a test that stops the
  /// server mid-write does. The decisions, which the items wait on, start
  /// after it, as `run` starts them. Its chats
  /// read the time from [chatsNow] when given. The server's [home],
  /// when given, holds the folders of its chats in no project (S353), for
  /// its chats and its projects alike. What went into an agent with hc's
  /// answer lost is looked for [settleAfter] later (S750). A chat's items are
  /// read together by [readAside] (S1040).
  static Future<StateWorld> start(
    TestSessionBuilder sessionBuilder, {
    required DateTime clock,
    WithSession? stateSessions,
    DateTime Function()? chatsNow,
    String? home,
    Duration settleAfter = const Duration(seconds: 10),
    ReadAside readAside = readOnLoop,
  }) async {
    late final StateWorld world;
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      environment: scratchGit,
      now: () => world.clock,
      home: home,
    );
    final chats = await ChatWorld.start(
      sessionBuilder,
      now: chatsNow,
      roles: await teamRoles(),
      projects: projects,
      home: home,
      settleAfter: settleAfter,
    );
    final directory = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => directory.delete(recursive: true));
    world = StateWorld._(
      chats,
      projects,
      directory.path,
      sessionBuilder,
      readAside,
    )..clock = clock;
    world.images = ChatImages(
      directory: '${directory.path}/images',
      now: () => world.clock,
    );
    // As `run` wires it: a note an agent left names its chat as the rail
    // does.
    projects.chatName = ((chatId) => world._rail?.shownNameOf(chatId));
    // A server of its own: the log of the state's opens holds none of
    // another world's (S87), as its chats are its own.
    await StateOpen.db.deleteWhere(
      sessionBuilder.build(),
      where: (t) => t.id >= 0,
    );
    world.decisions = world._decisionsOn();
    world.state = await world._stateOn(
      stateSessions ?? <T>(action) => action(sessionBuilder.build()),
    );
    await world._startDecisions();
    // A new server's start clears what round 3 retired (S367) before a
    // test writes, as a server's first start does with no chats yet.
    await until(
      File('${directory.path}/state/.retired-cleared').existsSync,
      what: 'the start clearing what round 3 retired',
    );
    return world;
  }

  final ChatWorld chats;

  /// The projects and their notes.
  final ProjectService projects;

  /// The server's data directory.
  final String directory;

  /// The chats' images, in the data directory's `images/`, as `run`
  /// keeps them, named by the time the state reads ([clock]).
  late final ChatImages images;

  /// The time the state reads now: the test moves it.
  late DateTime clock;

  /// What the state and the decisions logged, across restarts.
  final logLines = <String>[];

  /// The state now: the latest [restart]'s.
  late StateService state;

  /// The decisions now, which the items wait on: the latest [restart]'s.
  late DecisionService decisions;

  final TestSessionBuilder _sessionBuilder;
  final ReadAside _readAside;

  /// The decisions on this world's chats and data directory, not started.
  DecisionService _decisionsOn() => DecisionService(
    directory: directory,
    withSession: <T>(action) => action(_sessionBuilder.build()),
    team: chats.team,
    agents: chats.agents,
    asks: chats.asks,
    environment: scratchGit,
    now: () => clock,
    log: logLines.add,
  );

  /// Starts [decisions], and what of theirs follows git, which `run` sets
  /// off once its list is ready (S545).
  Future<void> _startDecisions() async {
    final starting = decisions;
    addTearDown(starting.close);
    await starting.start();
    await starting.follow();
  }

  /// Pause all and Resume all over its chats, as `run` wires them, closed
  /// after the test or group.
  Pauses pausesNow() {
    final compactor = Compactor(
      agents: chats.agents,
      transcripts: chats.transcripts,
      list: chats.list,
      log: CompactionLog(withSession: chats.withSession),
    );
    addTearDown(compactor.close);
    final pauses = Pauses(
      agents: chats.agents,
      list: chats.list,
      compactor: compactor,
      team: chats.team,
      logLine: logLines.add,
    );
    addTearDown(pauses.close);
    return pauses;
  }

  Future<StateService> _stateOn(WithSession withSession) async {
    final state = StateService(
      directory: directory,
      withSession: withSession,
      team: chats.team,
      agents: chats.agents,
      decisions: decisions,
      // Its chats' rows, once the rail is up, as `run` reads them.
      rowOf: (chatId) => _rail?.rowOf(chatId),
      notes: projects,
      images: images,
      readAside: _readAside,
      now: () => clock,
      log: logLines.add,
    );
    await state.start();
    addTearDown(state.close);
    return state;
  }

  /// Stops the decisions and the state and starts them again on the same
  /// rows and data directory, at [at] when given, as a restart of the server
  /// does: the state first, then [beforeDecisions], as the app reconnecting
  /// meanwhile, then the decisions. [stateSessions] can hold a write made
  /// after that restart. [whileDown] runs once both stopped, before they
  /// start again.
  Future<void> restart({
    DateTime? at,
    WithSession? stateSessions,
    Future<void> Function()? beforeDecisions,
    Future<void> Function()? whileDown,
  }) async {
    await decisions.close();
    await state.close();
    await whileDown?.call();
    if (at != null) clock = at;
    decisions = _decisionsOn();
    state = await _stateOn(
      stateSessions ?? <T>(action) => action(_sessionBuilder.build()),
    );
    await beforeDecisions?.call();
    await _startDecisions();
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

  /// [caller]'s project's notes as Notes lists them, its flags' with their
  /// chats (S150).
  Future<List<NoteView>> notesOf(Teammate caller) =>
      projects.notes(projectOf(caller));

  /// [caller]'s project as the app shows it now (S150: when its flags'
  /// fold was last opened).
  Future<ProjectView> projectViewOf(Teammate caller) =>
      projects.view(projectOf(caller));

  /// What the app gets of [caller]'s chat's item [block] now, as its
  /// stream's snapshot has it: the frame the strip and the panel draw
  /// first (S154, S193).
  Future<StateBlockView> viewOf(Teammate caller, String block) async {
    final snapshot = await state.watch(caller.chatId).first;
    return snapshot.blocks!.singleWhere((view) => view.block == block);
  }

  /// [caller]'s chat's item [block] whole, as the State panel opens it
  /// (`state.block`): every line, the newest first, and its thread.
  Future<StateBlockView> wholeOf(Teammate caller, String block) async =>
      (await state.blockOf(caller.chatId, block))!;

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
  /// headlines, and the rows the state reads its chats' context from:
  /// started, and closed after the test or group.
  ChatList rail() {
    final rail = _rail = ChatList(
      agents: chats.agents,
      transcripts: chats.transcripts,
      state: state,
    )..start();
    addTearDown(() {
      if (identical(_rail, rail)) _rail = null;
      return rail.close();
    });
    return rail;
  }

  /// The rail [rail] started last, while it runs.
  ChatList? _rail;

  /// Gives [caller]'s chat [tokens] of context, as the reply in its
  /// session's transcript tells them, and waits until [rail]'s row reads
  /// them.
  Future<void> giveContext(ChatList rail, Teammate caller, int tokens) async {
    final session = 'context-${caller.chatId}';
    final path = '${await scratchFolder(session)}/$session.jsonl';
    await writeLines(path, [
      claudeReply(session, 'Ready.', clock.toUtc(), tokens: tokens),
    ]);
    await chats.labelSession(caller.agent.id, sessionId: session, path: path);
    await until(() => rail.rowOf(caller.chatId)?.contextTokens == tokens);
  }

  /// What the server typed into [agentId], in order, what hc refused
  /// included.
  List<String> typedInto(String agentId) => [
    for (final (terminal, text, _) in sends(chats.core))
      if (terminal == agentId) text! as String,
  ];

  /// Waits until the row of [caller]'s block [block] keeps [number] as the
  /// latest of your questions typed in, as 1 for q1, checking every 10 ms
  /// for up to [hangAfter].
  Future<void> typedUpTo(Teammate caller, String block, int number) async {
    final deadline = DateTime.now().add(hangAfter);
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

  /// The log of the state's opens (S87), the earliest first.
  Future<List<StateOpen>> opens() => StateOpen.db.find(
    _sessionBuilder.build(),
    orderBy: (t) => t.at,
  );

  /// [caller]'s chat's state rows, in the order they were made.
  Future<List<StateBlock>> rowsOf(Teammate caller) => StateBlock.db.find(
    _sessionBuilder.build(),
    where: (t) => t.chatId.equals(caller.chatId),
    orderBy: (t) => t.id,
  );

  /// The view of block [block] that [events] told last, by a snapshot or a
  /// change; null for none.
  static StateBlockView? lastViewOf(List<StateEvent> events, String block) {
    StateBlockView? last;
    for (final event in events) {
      for (final view in [?event.block, ...?event.blocks]) {
        if (view.block == block) last = view;
      }
    }
    return last;
  }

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
