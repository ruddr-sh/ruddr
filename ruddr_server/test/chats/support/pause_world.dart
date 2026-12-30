import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart'
    show AgentColumns, AgentMachine;
import 'package:ruddr_server/src/agents/agent_programs.dart'
    show keptTranscriptOn;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/settings_file.dart';
import 'package:ruddr_server/src/agents/settings_follow.dart';
import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/agents/version_moves.dart';
import 'package:ruddr_server/src/chats/chat_goals.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/picks.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/chats/relaunches.dart';
import 'package:ruddr_server/src/chats/skill_lines.dart';
import 'package:ruddr_server/src/claude/claude_settings.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/late_start.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/routines/routines.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show TranscriptAdapter;
import 'package:ruddr_server/src/transcripts/pager.dart' show TranscriptPager;
import 'package:ruddr_server/src/transcripts/said_files.dart';
import 'package:ruddr_server/src/transcripts/session_files.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/fleet_shows.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart' show tokenOf;
import '../../transcripts/support/fixtures.dart';
import 'chat_world.dart' show runEnvsIn, runsIn, scratchGit, scratchRules;
import 'compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd, tailReads;
import 'fake_clock.dart';

/// The services pause and resume use, on a fake core, as `run` wires them
/// (SPEC §21): agents, the team, transcripts, the chat list and streams,
/// the compactor and pauses. Stopped after the test or group that started
/// it.
final class PauseWorld {
  PauseWorld._(
    this.core,
    this.terminals,
    this.agents,
    this.team,
    this.transcripts,
    this.list,
    this.streams,
    this.compactor,
    this.pauses,
    this.relaunches,
    this.skills,
    this.decisions,
    this.picks,
    this.versionMoves,
    this.versions,
    this.routines,
    this.logLines,
    this._trusts,
  );

  /// Starts the services on a new fake core, or on [core] and its
  /// Starts the services on a new fake core, or on [core] and its
  /// [terminals] as another server left them. [now] is the agents' clock,
  /// [pausesNow] the pauses'; [settleAfter] how long after the server came back
  /// a message left going settles; [sessionWithin] how long after its
  /// terminal started an agent may report its session; [autoAfter] how
  /// long without a turn a chat's agents pause on their own, looked at
  /// every [autoEvery]; [roles] the roles a team starts members in;
  /// [outside] the sessions that ran outside the app; [recordedLines] the
  /// extra records merged into the chat's history, such as decisions. A
  /// session coming in looks at where it runs every [sessionPoll]. With
  /// [relaunching], agents launched under an older launch follow the
  /// launch now with their next work (SPEC §8.6, S782), as the server's do,
  /// and so do agents whose role's keys changed (S121), looked at as [roles]
  /// writes them, at a turn's end, and at each of [roleLooks], none unless
  /// given; and a Claude whose session holds a skill of [hooksDirectory]'s
  /// that changed since it loaded it is told so ahead of that work (S289;
  /// [skills]); with [decisions], the decisions' service types what each
  /// agent is owed, as the server's does. With [waitForCore] false, startup
  /// can finish while hc is
  /// unavailable, or before the server's state is whole, as the real
  /// server's can: its pauses, relaunches and version moves start once it
  /// is ([AgentService.ready], S216), as the server starts them.
  /// [hooksDirectory] is the folder whose settings and plugins launches load.
  /// [allMoved] is told Pause all's moves ([Pauses.allMoves]) from before
  /// its pauses start, as the server's language servers are (S161).
  /// [models] are the lists a chat's agent can be picked to run on (S85);
  /// with [picking], your picks go into the agents as the server types them
  /// (Picks), a compaction's proof waited for its [compactionLimit] at most,
  /// as every compaction's (S190), and each command's take for its
  /// [takeWithin]. With [projects], each chat
  /// joins its folder's project, as the server's do. With [subscriptions],
  /// Claude's besides Main (S203), a chat on one launches with its token's
  /// file in [credentials], and a new one starts on the one [startsOn]
  /// names, Main unless given. With [versions], the versions of Claude
  /// Code and Codex installed (S147), each launch labels its terminal with
  /// its program's, and an agent on an older one moves onto it at its rest
  /// (VersionMoves), the moves a minute apart by [moveClock]; else none
  /// apart, by the clock's own, so the moves a world before it left in the
  /// database its file's worlds share don't hold its own. Each read of a
  /// chat's choices from its transcript waits for [launchReadWait] first,
  /// when given, as a slow read does (S216). [homes] are the agents' own
  /// homes, which each launch reads what it's given from (S189;
  /// AgentProgram.homeMark); with [logins], the subscriptions' own folders,
  /// each transcript a session's hook names is kept where the server keeps
  /// it (keptTranscriptOn; S572's round 1), and what a Codex home of theirs
  /// keeps of a goal is found there (S786). Each live chat's tail waits for
  /// [tailPace]
  /// before it opens, when given (S301; ChatList.tailPace). With
  /// [lateStart], the reach for hc waits for it, as `run`'s does after a
  /// boot (S278): the gateway's connection, and all that follows hc's first
  /// snapshot; and its pauses read the machine's restart from it (S700),
  /// once [beforePauses] has run, as what the server does meanwhile (S761).
  /// Without, it reaches at once. An agent that reads its rules
  /// in a folder of its chat's own (S337) has it in [rulesFolders], else in
  /// a scratch folder of the world's. [home] is the server's home, where a
  /// chat in no project has its folder (S353), the user's unless given.
  /// hc's gateway subscribes again, a snapshot squaring every record, each
  /// time nothing comes for [heartbeatTimeout], hc's own wait unless given
  /// (S474). A start that tells nothing is called after [startLimit], one
  /// whose session is in is looked at every [muteAfter], hc's answer awaited
  /// for [lookWithin] (S763), and an ended terminal hc kept is let go of again
  /// after [stopWait] (S753). With [routines], what makes them of the world's
  /// team, the routines its agents set run as the server's do (S682), the
  /// decisions' service with them, which types them in. Its chats' pages are
  /// read by [pager] when given. A pull's minute ends as [pullClock] says when
  /// given, which its agents' records tell the time by too, unless [now] does;
  /// else by the machine's clock (S699): that minute is [stopWithin] when
  /// given, and a message holds its agent's lane for [pasteHold] at most
  /// (L103). With [said], a move to another agent
  /// writes what was said in its chat, a file in a scratch folder
  /// ([saidFiles]), and its next agent is told where it is, as the server's is
  /// (S656); without, as a server that couldn't write it, the note names the
  /// transcripts alone. Its messages' images are kept in [images], when given
  /// (S72).
  static Future<PauseWorld> start(
    TestSessionBuilder sessionBuilder, {
    FakeHcCore? core,
    FakeTerminals? terminals,
    String hooksDirectory = '/srv/ruddr/hooks',
    DateTime Function()? now,
    DateTime Function()? pausesNow,
    FakeClock? pullClock,
    void Function(bool held)? allMoved,
    Duration settleAfter = const Duration(seconds: 10),
    Duration muteAfter = const Duration(seconds: 10),
    Duration lookWithin = const Duration(seconds: 10),
    Duration sessionWithin = const Duration(minutes: 1),
    Duration stopWithin = const Duration(minutes: 1),
    Duration pasteHold = const Duration(seconds: 10),
    Duration autoAfter = const Duration(days: 7),
    Duration autoEvery = const Duration(hours: 1),
    Roles? roles,
    OutsideSessions? outside,
    Duration sessionPoll = const Duration(milliseconds: 500),
    WithSession? agentSessions,
    FutureOr<List<ChatItem>> Function(int chatId)? recordedLines,
    bool relaunching = false,
    Stream<Object?> roleLooks = const Stream.empty(),
    bool waitForCore = true,
    ModelLists? models,
    ({Duration compactionLimit, Duration takeWithin})? picking,
    ProjectService? projects,
    Subscriptions? subscriptions,
    String? credentials,
    Future<int?> Function()? startsOn,
    AgentVersions? versions,
    FakeClock? moveClock,
    Future<void> Function()? launchReadWait,
    Map<AgentKind, String> homes = const {},
    LoginFolders? logins,
    LaunchPaths launchPaths = const LaunchPaths(),
    Future<void>? Function(int chatId)? tailPace,
    bool decisions = false,
    LateStart? lateStart,
    String? rulesFolders,
    String? home,
    Duration? heartbeatTimeout,
    Duration startLimit = AgentMachine.noStatusAfter,
    Duration stopWait = const Duration(seconds: 10),
    String? claudeSettings,
    Map<AgentKind, AgentSettings> agentSettings = const {},
    Routines Function(TeamService team, WithSession withSession)? routines,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    bool said = false,
    ChatImages? images,
    Future<void> Function(PauseWorld world)? beforePauses,
  }) async {
    now ??= pullClock?.now;
    final hc = core ?? await FakeHcCore.start();
    if (core == null) addTearDown(hc.stop);
    final fakes = terminals ?? FakeTerminals(hc);
    final files = outside == null ? null : SessionFiles(outside: outside);
    // hc as the server follows it, the sessions each SessionStart hook
    // tells included (S268, S364).
    final serverGateway = ServerGateway.follow(
      hc.socketPath,
      backoff: (
        min: const Duration(milliseconds: 10),
        max: const Duration(milliseconds: 40),
      ),
      heartbeatTimeout: heartbeatTimeout,
      now: now,
      // Each transcript where the server keeps it, with the subscriptions'
      // own folders in [logins] (S572's round 1).
      keptTranscriptOf: logins == null
          ? null
          : (terminal, path) => keptTranscriptOn(
              terminal.labels,
              path,
              loginsOf: logins.of,
              homes: homes,
            ),
      // The file each session is in, where its agents' homes are given
      // (S778).
      files: files,
    );
    addTearDown(serverGateway.close);
    final gateway = serverGateway.gateway;
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());
    final logLines = <String>[];
    final trusts = _Trusts();
    final agents = AgentService(
      gateway: gateway,
      hooksDirectory: hooksDirectory,
      withSession: agentSessions ?? withSession,
      images: images,
      settleAfter: settleAfter,
      pasteHold: pasteHold,
      muteAfter: muteAfter,
      lookWithin: lookWithin,
      startLimit: startLimit,
      stopWait: stopWait,
      compactionLimit: picking?.compactionLimit ?? AgentMachine.notSeenWithin,
      roles: roles,
      outside: outside,
      sessionPoll: sessionPoll,
      models: models,
      now: now,
      projectOf: projects?.projectFor,
      projectHeld: projects?.projectHolding,
      projectFolder: projects?.folderOf,
      credentials: credentials,
      rulesFolders: rulesFolders ?? await scratchRules(),
      homes: homes,
      launchPaths: launchPaths,
      home: home,
      // The folder trusted as a launch runs in it, which a test can hold
      // ([stopBeforeLaunch]).
      trust: (folder, _) async => trusts.trust?.call(folder),
      log: logLines.add,
    );
    serverGateway.sessionStarts.unread = agents.restsUnread;
    agents.subscriptions = subscriptions;
    // Each agent's own settings, which say what it starts on (S743), and
    // Claude's own at [claudeSettings], whose auto-compact windows each
    // running Claude chat takes at its rest, as the server reads them (S596).
    final settings = {
      ...agentSettings,
      if (claudeSettings != null)
        AgentKind.claude: ClaudeSettings(claudeSettingsFile(claudeSettings)),
    };
    agents.settings = settings;
    if (startsOn != null) agents.startsOn = (_, {model}) => startsOn();
    final team = TeamService(
      agents: agents,
      worktrees: Worktrees(
        environment: scratchGit,
        repositoryIn: projects?.repositoryIn,
      ),
    );
    final itsRoutines = routines?.call(team, withSession);
    final log = CompactionLog(withSession: withSession);
    final transcripts = TranscriptService(
      gateway: gateway,
      withSession: withSession,
      files: files,
      chatOf: agents.chat,
      addressOf: agents.addressOf,
      senderChat: agents.chatAt,
      teamTarget: team.lineTarget,
      compactionLine: log.lineAt,
      recordedLines: (chatId) async => [
        ...agents.pauseLinesOf(chatId),
        ...agents.freshLinesOf(chatId),
        // Its moves to another agent (S650).
        ...agents.handoverLinesOf(chatId),
        ...agents.pickLinesOf(chatId),
        ...agents.moveLinesOf(chatId),
        ...agents.unknownFeatureLinesOf(chatId),
        // Its agent's stops that are over (S747).
        ...agents.stopLinesOf(chatId),
        // Your housekeeping's, as the server's (S358).
        ...agents.houseLinesOf(chatId),
        // Its routines', as the server's (S682).
        ...?itsRoutines?.linesOf(chatId),
        ...await recordedLines?.call(chatId) ?? <ChatItem>[],
      ],
      // Only a message Ruddr typed shows queued as yours (S220).
      typedByRuddr: agents.typedQueued,
      // Its proven sends' ids, as the server's (S307).
      withSendId: agents.sendOnce.withSendId,
      // And the late lines of those its record drew, as the server's (S805).
      drawnNow: agents.sendOnce.drawnNow,
      homes: homes,
      images: images,
      loginsOf: logins?.of,
      pager: pager,
    );
    agents.launchInTranscript = switch (launchReadWait) {
      null => transcripts.launchIn,
      final wait => (chatId, {after, since}) async {
        await wait();
        return transcripts.launchIn(chatId, after: after, since: since);
      },
    };
    agents.transcriptEnd = transcripts.endOf;
    agents.forgetTranscript = transcripts.forgetSession;
    // A session brought in shows its history from its chat's first moment
    // (S944).
    agents.nameTranscript = (chatId, session, {required kind, required path}) =>
        transcripts.comesIn(
          chatId,
          session,
          path: path,
          agent: kind,
          at: now?.call() ?? DateTime.now().toUtc(),
        );
    // The note of a move to another agent names each agent's own (S650).
    agents.chatTranscripts = transcripts.transcriptsOf;
    // A move back goes on in its agent's session, after the others' (S656).
    agents.transcriptGoesOn = transcripts.goesOn;
    agents.nameWriter = transcripts.nameWriter;
    final saidFolder = said
        ? await Directory.systemTemp.createTemp('said.')
        : null;
    if (saidFolder != null) {
      addTearDown(() => saidFolder.delete(recursive: true));
    }
    final saidFiles = saidFolder == null
        ? null
        : SaidFiles(directory: saidFolder.path, transcripts: transcripts);
    if (saidFiles != null) agents.said = saidFiles.write;
    agents.installedVersion = versions?.installed;
    final list = ChatList(
      agents: agents,
      transcripts: transcripts,
      settings: settings,
      tailPace: tailPace,
    )..routines = itsRoutines;
    // Each chat's goal and loop, read as its tail reads on, as `run` has them.
    final goalsWait = <Future<void>>[];
    final goalsTell = <Future<void>>[];
    final goals = ChatGoals(
      read: (chatId) async {
        await Future.wait(goalsWait);
        final stand = await transcripts.goals(chatId);
        if (goalsTell.isNotEmpty) await goalsTell.removeAt(0);
        return stand;
      },
      log: logLines.add,
    )..follow(list.tailEvents);
    addTearDown(goals.close);
    agents.goalOf = (chatId) => goals.standOf(chatId)?.goal;
    agents.goalWasRead = (chatId) => goals.standOf(chatId) != null;
    agents.goalRead = goals.readNow;
    agents.goalReading = goals.reading;
    goals.moved.listen(agents.goalMoved);
    final compactor = Compactor(
      agents: agents,
      transcripts: transcripts,
      list: list,
      log: log,
      logLine: logLines.add,
    );
    final pauses = Pauses(
      agents: agents,
      list: list,
      compactor: compactor,
      team: team,
      restart: lateStart,
      sessionWithin: sessionWithin,
      stopWithin: stopWithin,
      autoAfter: autoAfter,
      autoEvery: autoEvery,
      now: pullClock?.now ?? pausesNow,
      timer: pullClock?.timer,
      logLine: logLines.add,
    );
    final skills = relaunching
        ? (SkillLines(hooksDirectory: hooksDirectory, log: logLines.add)
            ..held = transcripts.skillsHeld
            ..nameOf = transcripts.skillNameOf)
        : null;
    agents.changedSkills = skills;
    final decisionsFolder = decisions || itsRoutines != null
        ? await Directory.systemTemp.createTemp('decisions.')
        : null;
    if (decisionsFolder != null) {
      addTearDown(() => decisionsFolder.delete(recursive: true));
    }
    final world = PauseWorld._(
      hc,
      fakes,
      agents,
      team,
      transcripts,
      list,
      ChatStreams(agents: agents, transcripts: transcripts, list: list),
      compactor,
      pauses,
      relaunching
          ? Relaunches(
              agents: agents,
              compactor: compactor,
              rolesWritten: roles?.written,
              roleLooks: roleLooks,
              skills: skills,
              logLine: logLines.add,
            )
          : null,
      skills,
      decisionsFolder == null
          ? null
          : DecisionService(
              directory: decisionsFolder.path,
              withSession: withSession,
              team: team,
              agents: agents,
              runs: itsRoutines,
              log: logLines.add,
            ),
      picking == null
          ? null
          : Picks(
              agents: agents,
              compactor: compactor,
              takeWithin: picking.takeWithin,
              screenEvery: const Duration(milliseconds: 20),
              logLine: logLines.add,
            ),
      versions == null
          ? null
          : VersionMoves(
              agents: agents,
              versions: versions,
              apart: moveClock == null
                  ? Duration.zero
                  : const Duration(minutes: 1),
              now: moveClock?.now,
              timer: moveClock?.timer,
              log: logLines.add,
            ),
      versions,
      itsRoutines,
      logLines,
      trusts,
    );
    world.saidFiles = saidFiles;
    world.goalsWait = goalsWait;
    world.goalsTell = goalsTell;
    // A coordinator's picks for its members go through the same (L213).
    team.picks = world.picks;
    transcripts.start();
    await log.start();
    // Before the agents, as the server starts them.
    await itsRoutines?.start();
    await world.decisions?.start();
    await agents.load();
    if (lateStart == null) {
      agents.connect();
    } else {
      // Its core is the fake's, which answers.
      await lateStart.reachHc(startCore: () async {}, connect: agents.connect);
    }
    // In the background, as `run` has it (S256).
    unawaited(team.settleNames());
    list.start();
    compactor.start();
    addTearDown(world.close);
    // Its agents' settings followed as their files are written, as the server
    // follows them (S596, S743), read once each has been still for a moment.
    if (settings.isNotEmpty) {
      final follow = SettingsFollow(
        agents: agents,
        list: list,
        settings: settings,
        settle: const Duration(milliseconds: 20),
        log: logLines.add,
      );
      await follow.start();
      addTearDown(follow.stop);
    }
    if (waitForCore) await until(() => gateway.connected);
    if (allMoved != null) {
      final moves = pauses.allMoves.listen(allMoved);
      addTearDown(moves.cancel);
    }
    Future<void> following() async {
      await beforePauses?.call(world);
      await pauses.start();
      await world.relaunches?.start();
      await world.versionMoves?.start();
      await itsRoutines?.follow();
    }

    if (waitForCore) {
      await following();
    } else {
      unawaited(following());
    }
    return world;
  }

  final FakeHcCore core;
  final FakeTerminals terminals;

  /// What was said in each chat, the files a move tells its next agent of
  /// (S656), when it was started [said].
  SaidFiles? saidFiles;

  final AgentService agents;
  final TeamService team;
  final TranscriptService transcripts;
  final ChatList list;
  final ChatStreams streams;
  final Compactor compactor;
  final Pauses pauses;

  /// What each read of a chat's goal waits for, as one that takes long.
  late final List<Future<void>> goalsWait;

  /// What the next reads of a chat's goal wait for, one each, in their order,
  /// once they have read it and before they tell it: taken as each waits.
  late final List<Future<void>> goalsTell;

  /// The relaunches, when the world was started with them.
  final Relaunches? relaunches;

  /// The lines owed to sessions whose skills changed since they loaded
  /// them (S289), looked at with the relaunches, when the world was
  /// started with them.
  final SkillLines? skills;

  /// The decisions' service, which types into each agent the lines it is
  /// owed, when the world was started with it.
  final DecisionService? decisions;

  /// Your picks typed in, when the world was started with them (S85).
  final Picks? picks;

  /// The moves onto a newer Claude Code or Codex, when the world was
  /// started with the versions installed (S147).
  final VersionMoves? versionMoves;

  /// The versions of Claude Code and Codex installed, when the world was
  /// started with them (S147).
  final AgentVersions? versions;

  /// The routines its agents set, when the world was started with them
  /// (S682).
  final Routines? routines;

  /// What the services logged.
  final List<String> logLines;

  /// What a launch does as it trusts its folder, none unless a test holds
  /// it ([stopBeforeLaunch]).
  final _Trusts _trusts;

  var _closed = false;

  /// Stops this server's services; its rows, the core and its terminals
  /// remain.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await versionMoves?.close();
    await relaunches?.close();
    await routines?.close();
    await decisions?.close();
    await pauses.close();
    await compactor.close();
    await list.close();
    await transcripts.close();
    await agents.close();
  }

  /// Stops this server between the move [move] asks of chat [chatId] and
  /// that move's launch in hc, as an update's restart can (S662): the
  /// launch is held as it trusts the chat's folder, once its old agent
  /// ended, then goes on once the agents' close has stopped their
  /// connection to hc. Returns once the stopping server left the launch to
  /// the next start, as its log says, and all its services are closed.
  Future<void> stopBeforeLaunch(
    int chatId,
    Future<void> Function() move,
  ) async {
    final folder = chatOf(chatId).cwd;
    final reached = Completer<void>();
    final release = Completer<void>();
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    _trusts.trust = (trusted) async {
      if (trusted != folder || reached.isCompleted) return;
      reached.complete();
      await release.future;
    };
    await move();
    await reached.future;
    final closing = agents.close();
    await until(
      () => !agents.gateway.connected,
      what: 'the agents\' connection to hc stopped',
    );
    release.complete();
    await until(
      () => logLines.contains(
        'chat $chatId\'s launch waits for the next start: the server is '
        'stopping',
      ),
      what: 'chat $chatId\'s launch left to the next start',
    );
    await closing;
    await close();
  }

  /// Holds the launches in chat [chatId]'s folder, before hc is asked to
  /// run them, until what it returns is called: [reached] completes as the
  /// first comes (mechanics only).
  void Function() holdLaunchOf(int chatId, {required Completer<void> reached}) {
    final folder = chatOf(chatId).cwd;
    final released = Completer<void>();
    void release() {
      if (!released.isCompleted) released.complete();
    }

    addTearDown(release);
    _trusts.trust = (trusted) async {
      if (trusted != folder) return;
      if (!reached.isCompleted) reached.complete();
      await released.future;
    };
    return release;
  }

  /// Launches [kind] in [cwd], else a scratch folder, with [task] as its
  /// first message
  /// if given, on [model] when given, as its card names it, and waits for
  /// it in the fleet.
  Future<AgentView> launch({
    AgentKind kind = AgentKind.claude,
    String? task,
    List<MessageChip>? chips,
    String? model,
    String? cwd,
  }) async {
    if (cwd == null) {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      cwd = folder.path;
    }
    final agent = await agents.launch(
      LaunchRequest(
        kind: kind,
        cwd: cwd,
        task: task,
        chips: chips,
        model: model,
      ),
    );
    await until(() => agents.agents.containsKey(agent.id));
    return agent;
  }

  /// Labels [agentId]'s terminal as its SessionStart hook does: [sessionId]
  /// is its current session, at [path], and every earlier label stays, the
  /// hook's time [at], else one fixed day for each. Waits for the gateway
  /// to show it.
  Future<void> labelSession(
    String agentId, {
    required String sessionId,
    required String path,
    String source = 'startup',
    DateTime? at,
  }) async {
    reportSession(
      agentId,
      sessionId: sessionId,
      path: path,
      source: source,
      at: at,
    );
    await hcHolds(
      agents.gateway,
      address: agentId,
      shows: (terminal) => terminal.labels['ruddr.transcript'] == path,
    );
  }

  /// Waits until [chatId]'s live tail reads [path], its agent's
  /// transcript, as [tailReads] does.
  Future<void> untilTailReads(int chatId, String path) =>
      tailReads(list, chatId, path);

  /// Labels [agentId]'s terminal as [labelSession] does, waiting for
  /// nothing: what the label sets off may end the terminal at once.
  void reportSession(
    String agentId, {
    required String sessionId,
    required String path,
    String source = 'startup',
    DateTime? at,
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
        'at': at?.millisecondsSinceEpoch ?? 1794034700000,
      }),
    };
    record['labels'] = labels;
    terminals.push(agentId, 'labels', {'labels': labels});
  }

  /// Sets [agentId]'s status to [state], as hc tells it, and waits for the
  /// fleet to show it, even for a moment, as [statusShown] does. A test
  /// whose rest relaunches the agent waits on the relaunch, what the rest
  /// causes, rather than on its old terminal (L229, L230).
  Future<void> status(String agentId, String state, {String? words}) async {
    final shown = await statusShown(
      agents,
      terminals,
      agentId,
      state,
      msg: words,
    );
    // Its record takes hc's word after the fleet shows it (S168), when the
    // terminal is its record's.
    await agents.until(
      shown.chatId,
      (record) =>
          record.liveTerminal?.address != agentId ||
          record.liveTerminal?.status.name == state,
    );
  }

  /// What the server typed into [agentId], in order.
  List<String> typedInto(String agentId) => [
    for (final (method, params) in core.calls)
      if (method == 'terminal.send' && params['terminal'] == agentId)
        params['text']! as String,
  ];

  /// What hc was asked to do to [agentId], by method, in order.
  List<String> callsTo(String agentId) => [
    for (final (method, params) in core.calls)
      if (params['terminal'] == agentId) method,
  ];

  /// The `terminal.run` calls hc was asked for [chatId]'s chat, their argv,
  /// in order ([runsIn]).
  List<List<String>> runsOf(int chatId) => runsIn(core, chatId);

  /// The `terminal.run` calls hc was asked for [chatId]'s chat, their
  /// environments, in order ([runEnvsIn]).
  List<Map<String, String>> runEnvsOf(int chatId) => runEnvsIn(core, chatId);

  /// Launches Claude reporting [session], with a transcript of one turn
  /// that ended 5 seconds ago, idle, and pauses it (SPEC §21). Returns its
  /// agent as it was before the pause, and its transcript's path. It runs in
  /// [cwd], else in a folder of its own.
  Future<(AgentView, String)> pausedChat(String session, {String? cwd}) async {
    final agent = await launch(cwd: cwd);
    final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, [
      claudeReply('reply', 'Ready.', at, tokens: 40000),
      claudeTurnEnd('end', at),
    ]);
    await labelSession(agent.id, sessionId: session, path: path);
    await status(agent.id, 'idle');
    await pauses.pause(agent.chatId);
    return (agent, path);
  }

  /// Starts [name], a member of [coordinator]'s team, reporting [session]
  /// with a transcript of one turn, idle, and pauses it (SPEC §21), its
  /// session titled [title] when given, in [worktree]'s when given. Returns
  /// its chat as it was before the pause.
  Future<Chat> pausedMember(
    AgentView coordinator, {
    required String name,
    required String session,
    String? title,
    String? worktree,
  }) async {
    final started = await team.start(
      tokenOf(core, coordinator.chatId),
      role: 'implementer',
      name: name,
      task: 'Review the change',
      worktree: worktree,
    );
    final member = agents.chats.values.singleWhere(
      (chat) =>
          chat.coordinatorChatId == coordinator.chatId &&
          chat.memberName == started,
    );
    await until(() => agentOf(member.id!) != null);
    final agent = agentOf(member.id!)!;
    await status(agent.id, 'idle');
    await until(() => agents.waitingCount(member.id!) == 0);
    final path = '${(await scratchFolder()).path}/$session.jsonl';
    await writeLines(path, []);
    await labelSession(agent.id, sessionId: session, path: path);
    final ended = DateTime.now().toUtc();
    await appendLines(path, [
      if (title != null) jsonEncode({'type': 'ai-title', 'aiTitle': title}),
      claudePrompt('task', 'Review the change', ended),
      claudeReply('reviewed', 'Reviewed.', ended, tokens: 40000),
      claudeTurnEnd('reviewed-end', ended),
    ]);
    await rowRead(list, member.id!, (row) => row.lastTurnEndedAt == ended);
    await until(() => agents.heldOf(member.id!).isEmpty);
    await pauses.pause(member.id!);
    return member;
  }

  /// Waits for the agent that came back for [paused]'s chat, reports it
  /// ready, and returns it.
  Future<AgentView> readyResumed(AgentView paused) async {
    await until(() => resumedAgentOf(paused) != null);
    final resumed = resumedAgentOf(paused)!;
    await status(resumed.id, 'idle');
    return resumed;
  }

  /// [chatId]'s live agent now, or null.
  AgentView? agentOf(int chatId) => agents.agentOf(chatId);

  /// The live agent that came back for [paused]'s chat in another
  /// terminal, or null.
  AgentView? resumedAgentOf(AgentView paused) => agents.agents.values
      .where(
        (agent) =>
            agent.chatId == paused.chatId &&
            agent.live &&
            agent.id != paused.id,
      )
      .firstOrNull;

  /// [chatId]'s row now.
  Chat chatOf(int chatId) => agents.chat(chatId)!;

  /// [chatId]'s agent's state now, its record's projection (S170).
  AgentColumns stateOf(int chatId) => agents.rowOf(chatId)!;
}

/// What a world's launches do as they trust their folder: nothing, unless
/// a test holds it.
final class _Trusts {
  Future<void> Function(String folder)? trust;
}
