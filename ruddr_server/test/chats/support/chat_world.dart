import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/approvals/pending_approvals.dart'
    show defaultDialogAfter;
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/chat_warming.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/pages/page_pictures.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/reads_aside.dart' show ReadAside, readOnLoop;
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/team/member_asks.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:ruddr_server/src/transcripts/kept_scans.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/session_files.dart';
import 'package:ruddr_server/src/transcripts/session_starts.dart';
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/fleet_shows.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'world_log.dart';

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
    this.projects,
    this.scans,
    PagePictures? pictures,
    String? artifactPictures,
    Future<void> Function()? warmingPace,
    SessionTitles? titles,
    bool keepsReads = false,
    RowReads? reads,
    Timer Function(Duration duration, void Function() callback)? keepTimer,
    Future<void>? Function(int chatId)? tailPace,
    int? startReadsAtOnce,
    Future<void> Function()? startPace,
    this.starts,
  }) : streams = ChatStreams(
         agents: agents,
         transcripts: transcripts,
         pictures: pictures,
         artifactPictures: artifactPictures,
       ),
       asks = MemberAsks(withSession: _withSession, agents: agents) {
    list = ChatList(
      agents: agents,
      transcripts: transcripts,
      asks: asks,
      titles: titles,
      reads: reads ?? (keepsReads ? DatabaseRowReads(_withSession) : null),
      keepAfter: const Duration(milliseconds: 10),
      timer: keepTimer,
      tailPace: tailPace,
      startReadsAtOnce: startReadsAtOnce,
      startPace: startPace,
    );
    warming = ChatWarming(
      list: list,
      transcripts: transcripts,
      pace: warmingPace,
    );
    transcripts
      ..keepsNewest = warming.isKept
      // A listed chat's turn keeps its fill but a member's, once a view is
      // told (A170), as `run` has it.
      ..fillsAbove = warming.fills;
  }

  /// Starts the services on a new fake core; [home] is the server's home,
  /// which a leading `~` in a launch's folder names, [roles] the roles a
  /// launch can start in, [runTimeout] how long a launch waits for hc's
  /// answer, [projects] the projects its chats join, started first, and
  /// [recordedLines] the lines its pages take from the server's records, and
  /// [saidLines] those of them that were said, looked for among them without.
  /// [hooksDirectory] is the folder whose settings and plugins launches load.
  /// A start that tells nothing, or whose answer was lost, is called after
  /// [startLimit], and an agent blocked on a dialog of its own shows it
  /// [dialogAfter] later. What went into an agent with hc's answer lost is
  /// looked for [settleAfter] later (S750).
  /// With [outside], sessions come in from its homes (§8.5). With
  /// [images], your messages' images are kept there (S72), and one with
  /// images holds its agent's lane for [pasteHold] at most (L103). With [pager],
  /// pages are read as it reads them, their lines read and parsed by
  /// [readAside], on the loop unless given (S808); with [links], what its transcripts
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
  /// `run` starts the threads there (S94); [beforeHc] runs before the agents
  /// start, whose records take up what a server left them as hc first
  /// answers, as `run` makes the pauses there (S768). On [core] and its [terminals],
  /// it is a server started again on the hc a first one left; a session
  /// coming in looks at where it runs every [sessionPoll]. The chats not
  /// archived keep their turns, as `run` has them (S151); the warming,
  /// once started, waits for [warmingPace] before each chat. A compaction
  /// line takes its cause from [compactionLine], as `run` has its
  /// transcripts read the compactions' history. A chat's model and effort
  /// read by their names in [models], as `run` reads them in its config's.
  /// The titles its agents keep beside their sessions are read from
  /// [titles] (S197), as `run` reads Codex's index. With [subscriptions],
  /// a Claude chat on one launches with its token, written to a file in
  /// [credentials], and a new one starts on the one [startsOn] names
  /// (S203). The agents' own writes run through [agentSessions] when
  /// given, as a test that holds them (S207). It returns once hc's first
  /// snapshot is in, unless [waitsForHc] is false: then at once, as the
  /// server's services start before that snapshot comes (S213). Each
  /// agent's program prepares its home in [homes] before each launch of
  /// it (L242), none without, and the agents' service logs to [log]. With
  /// [onWsl], it runs as a server in WSL does (S233). With [keepsReads],
  /// each row's read is kept in the database as it changes, and a start
  /// serves the rows from what was kept, as `run` has it (S301); with
  /// [reads], in what it keeps them in, and with [keepTimer], each row's
  /// change waits on the timer it makes before its read is kept, as a test
  /// holds one (S461); each live chat's tail waits for
  /// [tailPace] before it opens, when given. The start's reads run
  /// [startReadsAtOnce] at a time when given, as many as the machine's
  /// cores else, each taken once [startPace] says when given (S520). hc's gateway subscribes
  /// again, a snapshot squaring every record, each time nothing comes for
  /// [heartbeatTimeout], hc's own wait unless given. With [keepsScans],
  /// each transcript's scan is kept
  /// in the database as it moves, and a start reads on from what was kept
  /// (S354), as `run` has it, its whole reads and why logged to [log];
  /// [close] keeps what moved, as the server's stop does. An agent that
  /// reads its rules in a folder of its chat's own (S337) has it in
  /// [rulesFolders], else in a scratch folder of the world's; the skills
  /// its agents are taught are [taughtSkills], set before its agents load,
  /// as `run` sets them. With [keeps], the
  /// folder of a chat in no project is trusted in each agent's own files as
  /// it's made (S353), or left to its agent to ask of in your home (S612), as
  /// `run` does; with [trust], as that does it, which a test can hold. With
  /// [ranOnPace], what an agent last ran on is read from its transcript, as
  /// `run` has it, once the future it gives for that chat completes (S987);
  /// without, no transcript tells it.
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
    List<ChatItem> Function(int chatId)? saidLines,
    Duration startLimit = m.AgentMachine.noStatusAfter,
    Duration settleAfter = const Duration(seconds: 10),
    Duration dialogAfter = defaultDialogAfter,
    Duration pasteHold = const Duration(seconds: 10),
    Duration compactionLimit = m.AgentMachine.notSeenWithin,
    OutsideSessions? outside,
    ChatImages? images,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    ReadAside readAside = readOnLoop,
    int turnPages = 20,
    ChatLinkReader? links,
    ChatWorkReader? work,
    MapKeeper? maps,
    bool readsArtifacts = false,
    PagePictures? pictures,
    String? artifactPictures,
    List<Map<String, Object?>> hcTerminals = const [],
    Future<void> Function(ChatWorld world)? beforeRows,
    void Function(ChatWorld world)? beforeHc,
    bool waitsForHc = true,
    Future<void> Function()? warmingPace,
    Compaction? Function(int chatId, DateTime at)? compactionLine,
    ModelLists? models,
    SessionTitles? titles,
    Subscriptions? subscriptions,
    String? credentials,
    Future<int?> Function()? startsOn,
    WithSession? agentSessions,
    bool Function(
      int chatId,
      String words,
      DateTime at,
      TranscriptPlace place, {
      int? images,
    })?
    typedByRuddr,
    Map<AgentKind, String> homes = const {},
    bool onWsl = false,
    void Function(String message)? log,
    bool keepsReads = false,
    RowReads? reads,
    Timer Function(Duration duration, void Function() callback)? keepTimer,
    bool keepsScans = false,
    Future<void>? Function(int chatId)? tailPace,
    int? startReadsAtOnce,
    Future<void> Function()? startPace,
    Duration heartbeatTimeout = const Duration(seconds: 45),
    String? rulesFolders,
    TaughtSkills? taughtSkills,
    AgentKeeps? keeps,
    Future<void> Function(String folder, AgentKind agent)? trust,
    Future<void> Function(int chatId)? ranOnPace,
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
    // What its server did, told by a wait that runs out (S627).
    final told = WorldLog();
    tellOnTimeout(told, () => told.text);
    addTearDown(() => forgetOnTimeout(told));
    void logged(String message) {
      told.add(message);
      log?.call(message);
    }

    final gateway = HcGateway(
      socketPath: hc.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 10),
      maxBackoff: const Duration(milliseconds: 40),
      heartbeatTimeout: heartbeatTimeout,
      log: (message) => told.add('hc_client: $message'),
    );
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final agents = AgentService(
      gateway: gateway,
      hooksDirectory: hooksDirectory,
      withSession: agentSessions ?? withSession,
      home: home,
      now: now,
      roles: roles,
      compactionLimit: compactionLimit,
      runTimeout: runTimeout,
      projectOf: projects?.projectFor,
      projectHeld: projects?.projectHolding,
      projectFolder: projects?.folderOf,
      trust: trust ?? keeps?.trust,
      asksTrust: keeps?.asksIn,
      startLimit: startLimit,
      settleAfter: settleAfter,
      dialogAfter: dialogAfter,
      pasteHold: pasteHold,
      outside: outside,
      images: images,
      models: models,
      sessionPoll: sessionPoll ?? const Duration(milliseconds: 500),
      credentials: credentials,
      rulesFolders: rulesFolders ?? await scratchRules(),
      homes: homes,
      onWsl: onWsl,
      log: logged,
    );
    told.follow(gateway, agents);
    addTearDown(told.close);
    agents.subscriptions = subscriptions;
    if (startsOn != null) agents.startsOn = (_, {model}) => startsOn();
    if (taughtSkills != null) agents.taughtSkills = taughtSkills;
    final team = TeamService(
      agents: agents,
      worktrees: Worktrees(
        environment: scratchGit,
        repositoryIn: projects?.repositoryIn,
      ),
    );
    final scans = keepsScans
        ? KeptScans(
            DatabaseScanKeeps(withSession),
            keepAfter: const Duration(milliseconds: 10),
            log: logged,
          )
        : null;
    // The file each session is in, where its agents' homes are given
    // (S778), as `run` finds it.
    final files = outside == null
        ? null
        : SessionFiles(outside: outside, log: logged);
    final starts = files == null
        ? null
        : (SessionStarts(gateway: gateway, now: now, files: files, log: logged)
            ..unread = agents.restsUnread
            ..start());
    if (starts != null) addTearDown(starts.close);
    final transcripts = TranscriptService(
      gateway: gateway,
      withSession: withSession,
      files: files,
      chatOf: agents.chat,
      addressOf: agents.addressOf,
      senderChat: agents.chatAt,
      teamTarget: team.lineTarget,
      recordedLines: recordedLines,
      saidLines: saidLines,
      // The lines its usage limits' lines take the place of, as the
      // server's (S549).
      limitLines: agents.limitLinesOf,
      limitsStandFor: agents.limitsStandForItem,
      images: images,
      // Only a message Ruddr typed shows queued as yours, as the server's
      // (S220), unless the test says what Ruddr typed.
      typedByRuddr: typedByRuddr ?? agents.typedQueued,
      // Its proven sends' ids, as the server's (S307).
      withSendId: agents.sendOnce.withSendId,
      // And the late lines of those its record drew, as the server's (S805).
      drawnNow: agents.sendOnce.drawnNow,
      scans: scans,
      links: links,
      work: work,
      maps: maps,
      pager: pager,
      readAside: readAside,
      turnPages: turnPages,
      compactionLine: compactionLine,
    );
    // A restart at a limit takes Claude's queue along (S204), and what was
    // left going or typed settles, and a start proves its asks, against the
    // transcript (§21, S207), as the server has it.
    agents.letQueueGo = transcripts.letQueueGo;
    // Where each launch finds its chat's transcript ending, as the
    // server's (L274, S701).
    agents.transcriptEnd = transcripts.endOf;
    if (ranOnPace != null) {
      agents.launchInTranscript = (chatId, {after, since}) async {
        await ranOnPace(chatId);
        return transcripts.launchIn(chatId, after: after, since: since);
      };
    }
    // A session brought in shows its history from its chat's first moment
    // (S944), and none of it once it didn't come in.
    agents
      ..forgetTranscript = transcripts.forgetSession
      ..nameTranscript = (chatId, session, {required kind, required path}) =>
          transcripts.comesIn(
            chatId,
            session,
            path: path,
            agent: kind,
            at: now?.call() ?? DateTime.now().toUtc(),
          );
    // A limit met in a thread's turn is that thread's too (S549).
    agents.threadRunning = transcripts.threadRunningIn;
    final world = ChatWorld._(
      hc,
      fakes,
      agents,
      transcripts,
      team,
      withSession,
      projects: projects,
      scans: scans,
      pictures: pictures,
      artifactPictures: artifactPictures,
      warmingPace: warmingPace,
      titles: titles,
      keepsReads: keepsReads,
      reads: reads,
      keepTimer: keepTimer,
      tailPace: tailPace,
      startReadsAtOnce: startReadsAtOnce,
      startPace: startPace,
      starts: starts,
    );
    transcripts.start();
    await projects?.start();
    beforeHc?.call(world);
    // As `run` starts them: each row's last read before hc's first word.
    await agents.load();
    await world.list.restore();
    agents.connect();
    // In the background, as `run` has it (S256).
    world.namesSettled = team.settleNames();
    await world.asks.start();
    await beforeRows?.call(world);
    world.list.start();
    if (readsArtifacts) world.list.readArtifacts();
    addTearDown(world.close);
    if (waitsForHc) await until(() => gateway.connected);
    return world;
  }

  final FakeHcCore core;
  final FakeTerminals terminals;
  final AgentService agents;
  final TranscriptService transcripts;

  /// The agents' team, as the agents' CLI drives it (SPEC §20).
  final TeamService team;

  /// The team's names settling (S256; TeamService.settleNames), in the
  /// background from the agents' start, as `run` has it: each member that
  /// comes in takes its name from then. Complete once the names a team
  /// held twice are one chat's.
  late final Future<void> namesSettled;

  /// The projects its chats join, when it was started with them.
  final ProjectService? projects;

  /// The sessions its agents' hooks tell, each in the file it's in (S778),
  /// where its agents' homes are given.
  final SessionStarts? starts;

  /// Where its transcripts' scans are kept, when it keeps them (S354).
  final KeptScans? scans;
  final ChatStreams streams;
  late final ChatList list;

  /// The kept chats (S151, S154), as `run` has them.
  late ChatWarming warming;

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
        addressOf: agents.addressOf,
      ).transcriptsOf(chatId);

  /// Stops this server's services; its persisted chat rows remain.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    // What the scans read and haven't kept yet, as the server's stop keeps
    // it (S354).
    await scans?.keepNow();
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
    await holdsTranscript(agent.chatId, path);
    return path;
  }

  /// Waits until chat [chatId]'s transcripts hold the one at [path] (S130):
  /// the chat takes a session's label a moment after hc's gateway holds it
  /// ([labelSession]), and a watch opened in between finds no transcript,
  /// so its tail reads this one from its start once it comes, telling what
  /// it held before too (L508).
  Future<void> holdsTranscript(int chatId, String path) async {
    final deadline = DateTime.now().add(hangAfter);
    while (!(await transcripts.transcriptsOf(
      chatId,
    )).any((row) => row.path == path)) {
      if (DateTime.now().isAfter(deadline)) {
        throw StateError('chat $chatId never took $path');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  /// Launches [kind] in [cwd], else a scratch folder, its avatar drawn from
  /// [avatarSeed], on [model] and [effort] when given, with [task] held for
  /// its first ready when given, and waits for it in the fleet.
  /// Waits until [agent]'s transcript was read up to hc's error on it, and
  /// told no failure Ruddr resumes (S219): its error is a stop.
  Future<void> errorRead(AgentView agent) => until(
    () =>
        agents.recordOf(agent.chatId)?.terminalAt(agent.id)?.errorRead ?? false,
    what: 'its transcript read up to its error',
  );

  /// Waits until [agent]'s screen was looked at on its block, for its
  /// usage limit's question, and showed none (S219): its block is a stop.
  Future<void> blockLooked(AgentView agent) => until(
    () =>
        agents.recordOf(agent.chatId)?.terminalAt(agent.id)?.blockLooked ??
        false,
    what: 'its screen looked at on its block',
  );

  Future<AgentView> launch({
    AgentKind kind = AgentKind.claude,
    String? avatarSeed,
    String? cwd,
    String? model,
    String? effort,
    String? task,
    List<MessageChip>? chips,
  }) async {
    var folder = cwd;
    if (folder == null) {
      final scratch = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => scratch.delete(recursive: true));
      folder = scratch.path;
    }
    final agent = await agents.launch(
      LaunchRequest(
        kind: kind,
        cwd: folder,
        avatarSeed: avatarSeed,
        model: model,
        effort: effort,
        task: task,
        chips: chips,
      ),
    );
    await until(() => agents.agents.containsKey(agent.id));
    return agent;
  }

  /// The `terminal.run` calls hc was asked for [chatId]'s chat, their argv,
  /// in order ([runsIn]).
  List<List<String>> runsOf(int chatId) => runsIn(core, chatId);

  /// Waits for chat [chatId]'s transcript at [path] to be read to its end
  /// as it is now: each of its whole lines told, as its live tail reads it
  /// ([ChatList.readToEnd]), and its row's newest line at the file's last
  /// write. The date alone never says it: it comes in whole seconds, which
  /// a read earlier in the same second already bears (L342).
  Future<void> readThrough(int chatId, String path) async {
    final written = toTheSecond(File(path).lastModifiedSync().toUtc());
    await list.readToEnd(chatId);
    await until(() => list.rowOf(chatId)?.latestLineAt == written);
  }

  /// Chat [chatId]'s own folder of rules (S337; AgentService.rulesFolders).
  String rulesFolderOf(int chatId) => '${agents.rulesFolders}/$chatId';

  /// The files of chat [chatId]'s folder of rules ([rulesFolderOf]), by
  /// their paths in it, as they are now; none for no folder.
  Map<String, String> rulesOf(int chatId) {
    final folder = Directory(rulesFolderOf(chatId));
    if (!folder.existsSync()) return const {};
    return {
      for (final entry in folder.listSync(recursive: true))
        if (entry is File)
          entry.path.substring(folder.path.length + 1): entry
              .readAsStringSync(),
    };
  }

  /// What the server typed into [agentId], in order.
  List<String> typedInto(String agentId) => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.send' && params['terminal'] == agentId)
        params['text']! as String,
  ];

  /// Reports [agentId] [state] in hc, and waits for the fleet to show it.
  Future<void> report(String agentId, String state) =>
      statusShown(agents, terminals, agentId, state);

  /// Pauses chat [chatId]'s agent as Pause does once it is ready (SPEC
  /// §21), as its record's pause: its terminal labelled with its [session]
  /// and idle, each turn ended as its transcript tells it, what came for it
  /// until its pause's mark too, then paused, its terminal ended.
  Future<void> pause(int chatId, {required String session}) async {
    final agent = agents.agentOf(chatId)!;
    // Its hook names its session's transcript, which its turns' lines come
    // from, where the test wrote none: one no tail follows.
    final wrote = agents.gateway.terminals[agent.id]!.labels.containsKey(
      'ruddr.transcript',
    );
    terminals.label(agent.id, {
      'ruddr.session': session,
      if (!wrote)
        'ruddr.s.$session': jsonEncode({
          'path': '/scratch/$session.jsonl',
          'source': 'startup',
          'at': 1794034700000,
        }),
    });
    await hcHolds(
      agents.gateway,
      address: agent.id,
      shows: (terminal) => terminal.labels['ruddr.session'] == session,
    );
    // Each turn typed into it ends as soon as hc answered its typing, as
    // its transcript would tell: a task held for its first ready, or a
    // line that comes for it as it pauses, as a unit's. Its transcript
    // tells each message's line, then the turn's end after it (S207).
    bool answered(m.AgentRecord record) =>
        record.liveTurns.isNotEmpty &&
        !record.liveAsks.any((it) => it.phase == m.AskPhase.asked);
    void end(m.AgentRecord record) {
      // Each stands past every line its transcript was read to.
      var line = switch (agents.placeNow(chatId)) {
        TranscriptPlace(path: '') => TranscriptPlace(
          '/scratch/$session.jsonl',
          0,
        ),
        final read => read,
      };
      TranscriptPlace next() =>
          line = TranscriptPlace(line.path, line.offset + 1);
      DateTime? last;
      for (final it in record.liveAsks.where((it) => it.isTurn)) {
        final took = it.takenAt ?? it.at;
        if (took == null) continue;
        if (it.takenAt == null && it.form != null) {
          final taken = next();
          agents.tellTurn(
            chatId,
            (t) => m.Took(t, form: it.form!, at: took, place: taken),
          );
        }
        if (last == null || took.isAfter(last)) last = took;
      }
      final ended = next();
      agents.tellTurn(
        chatId,
        (t) => m.TurnEnded(
          t,
          at: last?.add(const Duration(milliseconds: 1)),
          place: ended,
        ),
      );
    }

    final ends = agents.moved.where((event) => event.chatId == chatId).listen((
      event,
    ) {
      if (answered(event.moved.record)) {
        scheduleMicrotask(() => end(agents.recordOf(chatId)!));
      }
    });
    try {
      terminals.status(agent.id, 'idle');
      await agents.until(
        chatId,
        (record) => record.hasSession && record.held == 0,
      );
      if (answered(agents.recordOf(chatId)!)) end(agents.recordOf(chatId)!);
      await agents.ask(chatId, const m.Pause());
      await agents.until(chatId, (record) => record.stand is m.Paused);
    } finally {
      await ends.cancel();
    }
  }

  /// Waits for the agent that came back for paused chat [chatId], reports
  /// it ready, idle, as hc does, and returns it.
  Future<AgentView> readyBack(int chatId) async {
    final agent = await cameBack(chatId);
    await statusShown(agents, terminals, agent.id, 'idle');
    return agent;
  }

  /// Waits for the agent that came back for paused chat [chatId], live in
  /// the fleet, whatever it reported, and returns it.
  Future<AgentView> cameBack(int chatId) async {
    AgentView? back() => agents.agents.values
        .where((agent) => agent.chatId == chatId && agent.live)
        .firstOrNull;
    await until(() => back() != null);
    return back()!;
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
    final labels = labelUnheard(
      agentId,
      sessionId: sessionId,
      path: path,
      source: source,
      at: at,
    );
    terminals.push(agentId, 'labels', {'labels': labels});
    await hcHolds(
      agents.gateway,
      address: agentId,
      shows: (terminal) => terminal.labels['ruddr.transcript'] == path,
    );
  }

  /// Labels [agentId]'s terminal as [labelSession] does, but tells no one,
  /// as its hook does while hc is away: hc's next snapshot tells it. Returns
  /// its labels.
  Map<String, String> labelUnheard(
    String agentId, {
    required String sessionId,
    required String path,
    required String source,
    required int at,
  }) {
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
    return labels;
  }

  /// Labels [agentId]'s terminal as [labelSession] does, but as one
  /// launched for [writer] labelled it (S648): the session of the agent
  /// its chat moved from, whose row names [writer]. Once the chat's rows
  /// hold it, its terminal is its own agent's again, as the one the chat
  /// moved to runs (mechanics only).
  Future<void> labelSessionOf(
    AgentKind writer,
    String agentId, {
    required String sessionId,
    required String path,
    String source = 'startup',
  }) async {
    final record = terminals.records[agentId]!;
    final own = (record['labels'] as Map).cast<String, String>();
    record['labels'] = {...own, 'ruddr.agent': writer.name};
    await labelSession(
      agentId,
      sessionId: sessionId,
      path: path,
      source: source,
    );
    final chatId = agents.agents[agentId]!.chatId;
    await until(
      () async => (await transcripts.transcriptsOf(
        chatId,
      )).any((row) => row.sessionId == sessionId && row.agent == writer),
      what: 'chat $chatId\'s row of $sessionId, $writer\'s',
    );
    final labels = {
      ...(record['labels'] as Map).cast<String, String>(),
      'ruddr.agent': own['ruddr.agent']!,
    };
    record['labels'] = labels;
    terminals.push(agentId, 'labels', {'labels': labels});
    await hcHolds(
      agents.gateway,
      address: agentId,
      shows: (terminal) => terminal.labels['ruddr.agent'] == own['ruddr.agent'],
    );
  }
}

/// A git that reads no configuration of yours or the machine's, for tests.
const scratchGit = {
  'GIT_CONFIG_GLOBAL': '/dev/null',
  'GIT_CONFIG_NOSYSTEM': '1',
};

/// [at], when a chat's transcript was last written, as the chat's row tells it:
/// to the second.
DateTime toTheSecond(DateTime at) =>
    at.copyWith(millisecond: 0, microsecond: 0);

/// The rows [list] tells of chat [chatId] from now on, in the order it
/// tells them, until the test ends: a [ChatWorld]'s or a pause world's.
List<ChatListRow> rowsTold(ChatList list, int chatId) {
  final rows = <ChatListRow>[];
  final told = list.changes.listen((event) {
    if (event.row case final row? when row.chatId == chatId) rows.add(row);
  });
  addTearDown(told.cancel);
  return rows;
}

/// The `terminal.run` calls [core] was asked for [chatId]'s chat, their
/// argv, in order. Only that chat's: a server that starts resumes every
/// paused chat its database holds a waking message for (§21), earlier
/// tests' too.
List<List<String>> runsIn(FakeHcCore core, int chatId) => [
  for (final (method, params) in core.calls)
    if (method == 'terminal.run' &&
        (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
      (params['argv']! as List).cast<String>(),
];

/// The `terminal.run` calls hc was asked for [chatId]'s chat, their
/// environments, in order.
List<Map<String, String>> runEnvsIn(FakeHcCore core, int chatId) => [
  for (final (method, params) in core.calls)
    if (method == 'terminal.run' &&
        (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
      ((params['env'] as Map?) ?? const {}).cast<String, String>(),
];

/// A scratch folder for a world's chats' folders of rules (S337), gone
/// after its test or group.
Future<String> scratchRules() async {
  final folder = await Directory.systemTemp.createTemp('rules.');
  addTearDown(() async {
    if (folder.existsSync()) await folder.delete(recursive: true);
  });
  return folder.path;
}
