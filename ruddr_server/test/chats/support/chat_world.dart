import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/chat_warming.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/pages/page_pictures.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/team/member_asks.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// The chat services on a fake core, as `run` wires them: agents,
/// transcripts, chat streams and the chat list. Stopped after the test or
/// group that started it.
final class ChatWorld {
  ChatWorld._(
    this.core,
    this.terminals,
    this.agents,
    this.transcripts,
    this.team,
    this._withSession, {
    PagePictures? pictures,
    String? artifactPictures,
    DateTime Function()? now,
    Future<void> Function()? warmingPace,
  }) : _now = now,
       _warmingPace = warmingPace,
       streams = ChatStreams(
         agents: agents,
         transcripts: transcripts,
         pictures: pictures,
         artifactPictures: artifactPictures,
       ),
       asks = MemberAsks(withSession: _withSession, agents: agents) {
    list = ChatList(agents: agents, transcripts: transcripts, asks: asks);
    warming = ChatWarming(
      list: list,
      transcripts: transcripts,
      now: now,
      pace: warmingPace,
    );
    transcripts.keepsNewest = warming.isKept;
  }

  /// Starts the services on a new fake core; [home] is the server's home,
  /// which a leading `~` in a launch's folder names, [roles] the roles a
  /// launch can start in, [runTimeout] how long a launch waits for hc's
  /// answer, [projects] the projects its chats join, started first, and
  /// [recordedLines] the lines its pages take from the server's records.
  /// [hooksDirectory] is the folder whose settings and plugins launches load.
  /// An agent with no status [attentionAfter] after its launch has stopped.
  /// With [outside], sessions come in from its homes (§8.5). With
  /// [images], your messages' images are kept there (S72), and one with
  /// images holds its agent's lane for [pasteHold] at most (L103). With [pager],
  /// pages are read as it reads them; with [links], what its transcripts
  /// told of links is kept as it keeps it (S103), with [work], what they
  /// told of its work (S130), and with [maps], each chat's map (S119).
  /// With [readsArtifacts],
  /// the rail reads each chat's record for its artifacts once its rows
  /// start, as `run` has it (S113); with [pictures] and
  /// [artifactPictures], an artifact is pictured by them and kept in that
  /// folder. [hcTerminals] are the
  /// terminals hc holds as the server starts, as hc sends their records.
  /// [beforeRows]
  /// runs once the agents start, before the rail's rows and their tails, as
  /// `run` starts the threads there (S94). On [core] and its [terminals],
  /// it is a server started again on the hc a first one left; a session
  /// coming in looks at where it runs every [sessionPoll]. The active
  /// chats keep their newest pages, as `run` has them (S140); the
  /// warming, once started, waits for [warmingPace] before each chat.
  static Future<ChatWorld> start(
    TestSessionBuilder sessionBuilder, {
    FakeHcCore? core,
    FakeTerminals? terminals,
    Duration? sessionPoll,
    DateTime Function()? now,
    String? home,
    String hooksDirectory = '/srv/ruddr/hooks',
    Roles? roles,
    Duration runTimeout = const Duration(seconds: 60),
    ProjectService? projects,
    FutureOr<List<ChatItem>> Function(int chatId)? recordedLines,
    Duration attentionAfter = const Duration(seconds: 20),
    Duration pasteHold = const Duration(seconds: 10),
    OutsideSessions? outside,
    ChatImages? images,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    int turnPages = 20,
    ChatLinkReader? links,
    ChatWorkReader? work,
    MapKeeper? maps,
    bool readsArtifacts = false,
    PagePictures? pictures,
    String? artifactPictures,
    List<Map<String, Object?>> hcTerminals = const [],
    Future<void> Function(ChatWorld world)? beforeRows,
    Future<void> Function()? warmingPace,
  }) async {
    final hc = core ?? await FakeHcCore.start();
    if (core == null) addTearDown(hc.stop);
    final fakes = terminals ?? FakeTerminals(hc, outside: outside);
    if (hcTerminals.isNotEmpty) {
      for (final record in hcTerminals) {
        fakes.records[record['address']! as String] = record;
      }
      hc.terminals = fakes.records.values.toList();
    }
    final gateway = HcGateway(
      socketPath: hc.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
    );
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final agents = AgentService(
      gateway: gateway,
      hooksDirectory: hooksDirectory,
      withSession: withSession,
      home: home,
      now: now,
      roles: roles,
      runTimeout: runTimeout,
      projectOf: projects?.projectFor,
      projectHeld: projects?.projectHolding,
      projectFolder: projects?.folderOf,
      attentionAfter: attentionAfter,
      pasteHold: pasteHold,
      outside: outside,
      images: images,
      sessionPoll: sessionPoll ?? const Duration(milliseconds: 500),
    );
    final team = TeamService(
      agents: agents,
      worktrees: Worktrees(environment: scratchGit),
    );
    final transcripts = TranscriptService(
      gateway: gateway,
      withSession: withSession,
      chatOf: agents.chat,
      senderChat: agents.chatAt,
      teamTarget: team.lineTarget,
      recordedLines: recordedLines,
      images: images,
      links: links,
      work: work,
      maps: maps,
      pager: pager,
      turnPages: turnPages,
    );
    final world = ChatWorld._(
      hc,
      fakes,
      agents,
      transcripts,
      team,
      withSession,
      pictures: pictures,
      artifactPictures: artifactPictures,
      now: now,
      warmingPace: warmingPace,
    );
    transcripts.start();
    await projects?.start();
    await agents.start();
    await world.asks.start();
    await beforeRows?.call(world);
    world.list.start();
    if (readsArtifacts) world.list.readArtifacts();
    addTearDown(world.close);
    await until(() => gateway.connected);
    return world;
  }

  final FakeHcCore core;
  final FakeTerminals terminals;
  final AgentService agents;
  final TranscriptService transcripts;

  /// The agents' team, as the agents' CLI drives it (SPEC §20).
  final TeamService team;
  final ChatStreams streams;
  late final ChatList list;

  /// The active chats (S140), as `run` has them.
  late ChatWarming warming;
  final DateTime Function()? _now;
  final Future<void> Function()? _warmingPace;

  /// Has the active chats read [decisions] (S140), as `run` wires them: a
  /// chat a decision of whose waits on you is active. Before the warming
  /// starts.
  void warmsWith(DecisionService decisions) {
    unawaited(warming.close());
    warming = ChatWarming(
      list: list,
      transcripts: transcripts,
      decisions: decisions,
      now: _now,
      pace: _warmingPace,
    );
    transcripts.keepsNewest = warming.isKept;
  }

  /// The members' asks (S55), which the rail's rows carry the forwards of.
  final MemberAsks asks;
  final WithSession _withSession;

  /// Runs an action with a database session, as the services do.
  WithSession get withSession => _withSession;

  var _closed = false;

  /// Chat [chatId]'s transcripts from the database, oldest first, without
  /// reusing this service's cached rows.
  Future<List<ChatTranscript>> persistedTranscriptsOf(int chatId) =>
      TranscriptService(
        gateway: agents.gateway,
        withSession: _withSession,
        chatOf: agents.chat,
      ).transcriptsOf(chatId);

  /// Stops this server's services; its persisted chat rows remain.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await warming.close();
    await list.close();
    await asks.close();
    await transcripts.close();
    await agents.close();
  }

  /// Gives [agent] a record holding [lines], as its SessionStart hook
  /// labels its session [session], and waits until its chat's transcripts
  /// hold it (S130): what a chat's review and Files read its work from.
  /// Returns the record's path, gone after the test or group that made it.
  Future<String> recordFor(
    AgentView agent,
    List<String> lines, {
    required String session,
  }) async {
    final folder = await Directory.systemTemp.createTemp('record.');
    addTearDown(() => folder.delete(recursive: true));
    final path = '${folder.path}/$session.jsonl';
    await File(path).writeAsString(lines.map((line) => '$line\n').join());
    await labelSession(agent.id, sessionId: session, path: path);
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (!(await transcripts.transcriptsOf(
      agent.chatId,
    )).any((row) => row.path == path)) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('chat ${agent.chatId} never took $session');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return path;
  }

  /// Launches [kind] in [cwd], else a scratch folder, its avatar drawn from
  /// [avatarSeed], and waits for it in the fleet.
  Future<AgentView> launch({
    AgentKind kind = AgentKind.claude,
    String? avatarSeed,
    String? cwd,
  }) async {
    var folder = cwd;
    if (folder == null) {
      final scratch = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => scratch.delete(recursive: true));
      folder = scratch.path;
    }
    final agent = await agents.launch(
      LaunchRequest(kind: kind, cwd: folder, avatarSeed: avatarSeed),
    );
    await until(() => agents.agents.containsKey(agent.id));
    return agent;
  }

  /// Pauses chat [chatId]'s agent as Pause does once it is ready (SPEC
  /// §21): its chat marked pausing with its [session], then its terminal
  /// ended.
  Future<void> pause(int chatId, {required String session}) async {
    await agents.markPausing(chatId, session, ready: () => true);
    await agents.endForPause(chatId);
  }

  /// Waits for the agent that came back for paused chat [chatId], reports
  /// it ready, idle, as hc does, and returns it.
  Future<AgentView> readyBack(int chatId) async {
    AgentView? back() => agents.agents.values
        .where((agent) => agent.chatId == chatId && agent.live)
        .firstOrNull;
    await until(() => back() != null);
    final agent = back()!;
    terminals.status(agent.id, 'idle');
    await until(
      () => agents.agents[agent.id]?.status?.state == AgentState.idle,
    );
    return agent;
  }

  /// Labels [agentId]'s terminal as its SessionStart hook does: [sessionId]
  /// is its current session, at [path], and every earlier label stays.
  Future<void> labelSession(
    String agentId, {
    required String sessionId,
    required String path,
    String source = 'startup',
    int at = 1794034700000,
  }) async {
    final record = terminals.records[agentId]!;
    final labels = {
      ...(record['labels'] as Map).cast<String, String>(),
      'ruddr.session': sessionId,
      'ruddr.transcript': path,
      'ruddr.source': source,
      'ruddr.s.$sessionId': jsonEncode({
        'path': path,
        'source': source,
        'at': at,
      }),
    };
    record['labels'] = labels;
    terminals.push(agentId, 'labels', {'labels': labels});
    await until(
      () =>
          agents.gateway.terminals[agentId]?.labels['ruddr.transcript'] == path,
    );
  }
}

/// A git that reads no configuration of yours or the machine's, for tests.
const scratchGit = {
  'GIT_CONFIG_GLOBAL': '/dev/null',
  'GIT_CONFIG_NOSYSTEM': '1',
};
