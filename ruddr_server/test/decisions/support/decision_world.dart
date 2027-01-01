import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:pool/pool.dart';
import 'package:ruddr_client/page_kit.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/agents/outside_sessions.dart'
    show OutsideSessions;
import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/row_reads.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/decisions/ref_follow.dart' show FolderWatch;
import 'package:ruddr_server/src/decisions/topic_rows.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/github/github_pictures.dart';
import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/language_servers.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/machine/libc.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/pages/page_pictures.dart';
import 'package:ruddr_server/src/pages/save_lines.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_addresses.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/units/team_settings.dart';
import 'package:ruddr_server/src/units/team_units.dart';
import 'package:ruddr_server/src/units/unit_files.dart';
import 'package:ruddr_server/src/units/units.dart';
import 'package:ruddr_server/src/units/wakes.dart';
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../chats/support/chat_world.dart';
import '../../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../../chats/support/noting_git.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart';
import '../../support/tools_here.dart';
import '../../team/support/team_support.dart';
import '../../transcripts/support/fixtures.dart' show appendLines, writeLines;
import '../../support/picture_ids.dart';

/// The decisions as `run` wires them, on a chat world whose chats join
/// projects, with a data directory of their own: the chats' pages take
/// their pauses' lines and their decisions' cards and lines. Stopped after
/// the test or group that started it.
final class DecisionWorld {
  DecisionWorld._(
    this.chats,
    this.projects,
    this.directory,
    this.images,
    this._sessionBuilder,
    this._now,
    this._typesNotes,
    this._mainEvery,
    this._github,
    this._pullEvery,
    this._packageWithin,
    this._quietWatch,
    this._languages,
    this._git,
    this._gitEnvironment,
    this._watch,
  );

  /// Starts the services; the decisions write their rows through
  /// [decisionSessions] when given, as a test that stops the server
  /// mid-write does, read the time from [now], as the images they keep
  /// name theirs by (S84), and read a main they can't watch every
  /// [mainEvery] when given, else as the server does. With [typesNotes],
  /// they type your notes into the agents, and tell the chats their news
  /// (S89), as the server does ([nextWatch] reads what they typed); else
  /// none is typed, and none is told. Its chats start in [roles], read the
  /// time from [chatsNow] when given, and a start that tells nothing is
  /// called after [startLimit]; what went into an agent with hc's answer
  /// lost is looked for [settleAfter] later (S750). The pages are pictured by
  /// what [pictures] makes at each start (S93); with none, as by default,
  /// a page has no pictures. A PR's review reads [github] (S115), its PR
  /// read again every [pullEvery] when given; with none, there are no PR
  /// reviews. A review's code is read in [languages] (S116), none by
  /// default, by servers [serve] makes when given (S172), what it asks of
  /// them waiting for its package no longer than [packageWithin] (S875), as
  /// the server does unless given, and how long a package's download says
  /// nothing timed by [quietWatch] (L725). The decisions run [git], with [gitEnvironment] beside the
  /// scratch git's, as a test's that holds a read (S117), and their
  /// reviews' follows watch folders with [watch] when given (S130). The
  /// chats keep what their records told of links and work as [links] and
  /// [work] keep it, when given, else in memory alone; their pages are read
  /// by what [pager] makes, their maps kept by [maps] and their rows' reads
  /// by [reads], when given; with [keepsScans], their transcripts' scans
  /// are kept in the database, as `run` keeps them (S354); their start's
  /// reads run [startReadsAtOnce] at a time, each taken once [startPace]
  /// says, as [ChatWorld.start]'s (S520).
  /// [beforeRows] runs once the agents start, before the rail's rows, as
  /// [ChatWorld.start]'s does, and [waitsForHc] as its own. On [core] and
  /// its [terminals], with the data
  /// [directory] a first one left, it is a server started again (S154).
  /// Each read of a chat's recorded lines waits for [recordedLinesWait],
  /// given that chat's id, first, when given, then runs through
  /// [recordedLinesRead], given that chat's id and the read, when given
  /// (S522). Each agent's home is in
  /// [homes], none without. With [subscriptions], the agents' besides Main
  /// (S203, S319), a chat on a token's launches with its file in
  /// [credentials], and a new one starts on the one [startsOn] names, as
  /// [ChatWorld.start]'s do. The decisions read their files within
  /// [files], the server's bound on what its chats' models read at once
  /// (S352), when given, and name the units a team's land made of a
  /// commit as [teamUnits] tell them (S374), none without. Its chats'
  /// warming, once started, waits for [warmingPace] before each chat, as
  /// [ChatWorld.start]'s does. Its decisions follow git once started, as
  /// `run` sets them off once its list is ready (S545); with [follows]
  /// false, they wait for the test to ([DecisionService.follow]). With
  /// [wakes], the lines the server writes for an agent as a wake's are kept
  /// and typed in as `run` has them (S712); none without. Its pages' files
  /// are linked by [linkFile] (S788), as the disk does unless given, and the
  /// making of a chat's lines waits for [linesPace] between two records, when
  /// given (S1008). Its
  /// decisions hold their rows in [held]'s, and its pages theirs in
  /// [heldPages]', each made at each start of them, when given (S859). With
  /// [chatsBegin], what stood in a folder before a chat began isn't its work,
  /// as `run` has it (S1001); without it, all that changed there is, whenever
  /// it did, as before S1001: most scenarios commit their work, dated, before
  /// their chats are made.
  static Future<DecisionWorld> start(
    TestSessionBuilder sessionBuilder, {
    WithSession? decisionSessions,
    DateTime Function()? now,
    bool typesNotes = false,
    Duration? mainEvery,
    Roles? roles,
    Duration startLimit = m.AgentMachine.noStatusAfter,
    Duration settleAfter = const Duration(seconds: 10),
    DateTime Function()? chatsNow,
    PagePictures Function()? pictures,
    GitHubClient? github,
    Duration? pullEvery,
    Duration? packageWithin,
    Stopwatch Function() quietWatch = Stopwatch.new,
    Languages languages = Languages.none,
    String git = 'git',
    Map<String, String> gitEnvironment = const {},
    Pool? files,
    ChatLinkReader? links,
    ChatWorkReader? work,
    FolderWatch? watch,
    TranscriptPager Function(TranscriptAdapter adapter)? pager,
    MapKeeper? maps,
    Future<void> Function(ChatWorld world)? beforeRows,
    bool waitsForHc = true,
    FakeHcCore? core,
    FakeTerminals? terminals,
    String? directory,
    Future<void> Function(int chatId)? recordedLinesWait,
    Future<List<ChatItem>> Function(
      int chatId,
      Future<List<ChatItem>> Function() read,
    )?
    recordedLinesRead,
    LanguageServer Function(Language language, String root)? serve,
    String? wslDistro,
    Future<void>? Function(int chatId)? tailPace,
    int? startReadsAtOnce,
    Future<void> Function()? startPace,
    RowReads? reads,
    bool keepsScans = false,
    Map<AgentKind, String> homes = const {},
    Subscriptions? subscriptions,
    String? credentials,
    Future<int?> Function()? startsOn,
    String? home,
    OutsideSessions? outside,
    TeamUnits? teamUnits,
    Future<void> Function()? warmingPace,
    bool follows = true,
    bool wakes = false,
    LinkFile linkFile = hardLink,
    Future<void> Function()? linesPace,
    TopicRows<Decision> Function()? held,
    TopicRows<Page> Function()? heldPages,
    bool chatsBegin = false,
  }) async {
    late final DecisionWorld world;
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      environment: scratchGit,
      home: home,
      gitHub: github,
    );
    final data = directory ?? await _dataFolder();
    final images = ChatImages(directory: '$data/images', now: now);
    final chats = await ChatWorld.start(
      sessionBuilder,
      core: core,
      terminals: terminals,
      beforeRows: beforeRows,
      waitsForHc: waitsForHc,
      now: chatsNow,
      projects: projects,
      outside: outside,
      roles: roles,
      startLimit: startLimit,
      settleAfter: settleAfter,
      images: images,
      links: links,
      work: work,
      pager: pager,
      maps: maps,
      tailPace: tailPace,
      startReadsAtOnce: startReadsAtOnce,
      startPace: startPace,
      reads: reads,
      keepsScans: keepsScans,
      homes: homes,
      subscriptions: subscriptions,
      credentials: credentials,
      startsOn: startsOn,
      home: home,
      warmingPace: warmingPace,
      recordedLines: (chatId) async {
        await recordedLinesWait?.call(chatId);
        Future<List<ChatItem>> read() async {
          final records = await world.decisions.chatLinesOf(chatId);
          return [...world.chats.agents.pauseLinesOf(chatId), ...records];
        }

        return recordedLinesRead?.call(chatId, read) ?? read();
      },
      saidLines: (chatId) => world.chats.agents.sentLinesOf(chatId),
    );
    world =
        DecisionWorld._(
            chats,
            projects,
            data,
            images,
            sessionBuilder,
            now,
            typesNotes,
            mainEvery,
            github,
            pullEvery,
            packageWithin,
            quietWatch,
            languages,
            git,
            gitEnvironment,
            watch,
          )
          .._pictures = pictures
          .._files = files
          .._serve = serve
          .._wslDistro = wslDistro
          .._teamUnits = teamUnits
          .._follows = follows
          .._wakes = wakes
          .._linkFile = linkFile
          .._linesPace = linesPace
          .._held = held
          .._heldPages = heldPages
          .._chatsBegin = chatsBegin;
    world.decisions = await world._decisionsOn(
      decisionSessions ?? <T>(action) => action(sessionBuilder.build()),
    );
    return world;
  }

  /// A data directory of its own, gone after the test or group that made
  /// it.
  static Future<String> _dataFolder() async {
    final folder = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => folder.delete(recursive: true));
    return folder.path;
  }

  final ChatWorld chats;

  /// The projects the chats join.
  final ProjectService projects;

  /// The server's data directory.
  final String directory;

  /// The chats' images, in the data directory's `images/`, as `run` keeps
  /// them: your messages' (S72), and your notes', answers' and writes'
  /// (S84).
  final ChatImages images;

  /// What the decisions logged, across restarts.
  final logLines = <String>[];

  /// The decisions now: the latest [restart]'s.
  late DecisionService decisions;

  /// The lines your saves of a Markdown file owe their chats (S408), typed
  /// in as the decisions type a wake's, read again at each [restart].
  late SaveLines saves;

  final TestSessionBuilder _sessionBuilder;
  final DateTime Function()? _now;
  final bool _typesNotes;
  final Duration? _mainEvery;
  GitHubClient? _github;
  final Duration? _pullEvery;
  final Duration? _packageWithin;
  final Stopwatch Function() _quietWatch;
  final Languages _languages;

  /// What makes its language servers, when given (S172).
  LanguageServer Function(Language language, String root)? _serve;

  /// The WSL distro its server runs in, as the reviews name it (S184).
  String? _wslDistro;

  /// What names the units a land of a team made of a commit, when given
  /// (S374); none without.
  TeamUnits? _teamUnits;

  /// Whether its decisions follow git once started ([start]'s `follows`).
  var _follows = true;
  final String _git;
  final Map<String, String> _gitEnvironment;
  final FolderWatch? _watch;

  /// What gives a file of its pages one more name.
  LinkFile _linkFile = hardLink;
  Future<void> Function()? _linesPace;

  /// Whether its decisions type the server's wakes into the agents
  /// ([start]'s `wakes`), and what closes those of the latest start.
  var _wakes = false;
  Future<void> Function()? _wakesClosed;

  /// What makes the pages' pictures at each start; none without it.
  PagePictures Function()? _pictures;

  /// What makes the decisions' rows at each start, when given.
  TopicRows<Decision> Function()? _held;

  /// What makes the pages' rows at each start, when given.
  TopicRows<Page> Function()? _heldPages;

  /// Whether what stood in a folder before a chat began isn't its work, from
  /// the next start on (S1001).
  var _chatsBegin = false;

  /// The server's bound on the files its chats' models read at once
  /// (S352), when given; else the decisions' own.
  Pool? _files;

  /// The chats' streams, as `run` wires them, with the decisions now.
  ChatStreams get streams => ChatStreams(
    agents: chats.agents,
    transcripts: chats.transcripts,
    decisions: decisions,
  );

  /// The agents' wakes on units of their own, as `run` wires them, until
  /// the next start of the decisions or the test's end.
  Future<Wakes> _wakesOn(WithSession withSession) async {
    final units = Units(
      withSession: withSession,
      team: chats.team,
      files: UnitFiles(directory: directory),
      settings: TeamSettings(
        path: '$directory/team.yaml',
        log: logLines.add,
      ),
      now: _now,
      log: logLines.add,
    );
    final wakes = units.wakes = Wakes(
      withSession: withSession,
      team: chats.team,
      units: units,
      now: _now,
      log: logLines.add,
    );
    await units.start();
    await wakes.start();
    addTearDown(
      _wakesClosed = () async {
        await wakes.close();
        await units.close();
      },
    );
    await wakes.follow();
    return wakes;
  }

  /// Stops the decisions, as the server's stop does, what a test still holds
  /// of their git going on as they do ([NotingGit.letGoAs]).
  Future<void> stopDecisions() => _stop(decisions);

  Future<void> _stop(DecisionService stopped) =>
      NotingGit.letGoAs(stopped.close(), git: _git);

  Future<DecisionService> _decisionsOn(WithSession withSession) async {
    final saves = this.saves = SaveLines(
      withSession: withSession,
      agents: chats.agents,
      now: _now,
    );
    await saves.start();
    unawaited(saves.follow());
    addTearDown(saves.close);
    final wakes = _wakes ? await _wakesOn(withSession) : null;
    final decisions = DecisionService(
      directory: directory,
      withSession: withSession,
      team: chats.team,
      agents: _typesNotes ? chats.agents : null,
      asks: chats.asks,
      saves: saves,
      wakes: wakes,
      notStarted: chats.team.notStarted,
      images: images,
      pictures: _pictures?.call(),
      teamUnits: _teamUnits,
      git: _git,
      environment: {...scratchGit, ..._gitEnvironment},
      mainEvery: _mainEvery,
      github: _github,
      gitHubPictures: switch (_github) {
        final github? => GitHubPictures(
          directory: '$directory/github-pictures',
          github: github,
          now: _now,
          log: logLines.add,
        ),
        null => null,
      },
      pullEvery: _pullEvery,
      packageWithin: _packageWithin,
      quietWatch: _quietWatch,
      languages: _languages,
      servers: switch (_serve) {
        final serve? => LanguageServers(languages: _languages, serve: serve),
        null => null,
      },
      folderWatch: _watch,
      wslDistro: _wslDistro,
      files: _files,
      // Work's read adopts a folder that became a repository (S212).
      projects: projects,
      now: _now,
      log: logLines.add,
      linkFile: _linkFile,
      linesPace: _linesPace,
      held: _held?.call(),
      heldPages: _heldPages?.call(),
    );
    // A chat's review reads its folders from its work, as `run` wires it
    // (S130).
    decisions.chatWork = chats.transcripts.work;
    if (_chatsBegin) decisions.chatBegan = chats.transcripts.beganAt;
    // What a chat is on takes the addresses its words name, as `run` wires it
    // (S1027).
    decisions.chatAddresses = chats.transcripts.addresses;
    final named = chats.transcripts.newestItems.listen((told) {
      if (told.event.items.any(mayName)) decisions.chatNamed(told.chatId);
    });
    addTearDown(named.cancel);
    // Undo of New reviewer deletes the chat it started, as `run` wires it
    // (S567).
    decisions.deleteChat = ChatDeletes(
      agents: chats.agents,
      list: chats.list,
      decisions: decisions,
    ).delete;
    // A project's kept list sends its pages beside its artifacts, as `run`
    // wires it (S173).
    chats.list.artifacts
      ..pages = decisions.projectPages
      ..wholePages = decisions.wholeProjectPages;
    // Each row names the threads where its agent answered you, as `run`
    // wires it (S356).
    chats.list.followAnswers(decisions);
    // Each chat's row names the issues started in it (S579), as `run`
    // wires it.
    chats.list.issuesOf = decisions.reviews.issuesOfChat;
    chats.list.givenOf = decisions.reviews.givenTo;
    decisions.chatIssuesMoved = chats.list.issuesMoved;
    // The cards of the PRs in the chats the devices show are kept up from
    // GitHub, as `run` wires it (S1022).
    decisions.chatsShown = () => chats.list.startReads.shown;
    chats.list.startReads.showed = decisions.chatShown;
    await decisions.start();
    addTearDown(() => _stop(decisions));
    // What follows git, which `run` sets off once its list is ready (S545).
    if (_follows) await decisions.follow();
    return decisions;
  }

  /// Stops the decisions and starts them again on the same rows and data
  /// directory, as a restart of the server does; with [pictures], the
  /// pages pictured by what it makes from then on, with [github], on that
  /// client of GitHub's from then on, and with [linkFile], its pages' files
  /// linked by it from then on; with [chatsBegin], as an update to S1001
  /// starts on what a server before it kept.
  Future<void> restart({
    PagePictures Function()? pictures,
    GitHubClient? github,
    LinkFile? linkFile,
    bool? chatsBegin,
  }) async {
    await _stop(decisions);
    await _wakesClosed?.call();
    if (pictures != null) _pictures = pictures;
    if (github != null) _github = github;
    if (linkFile != null) _linkFile = linkFile;
    if (chatsBegin != null) _chatsBegin = chatsBegin;
    decisions = await _decisionsOn(
      <T>(action) => action(_sessionBuilder.build()),
    );
  }

  /// Has [chat]'s agent rest, as Claude does once its turn ends: its
  /// transcript, a scratch file of its session [session], holds one turn
  /// ended now, and hc says it's idle; waits for its record to read rest
  /// ([m.AgentRecord.rests]). Returns the transcript's path (mechanics
  /// only).
  Future<String> resting(Teammate chat, {required String session}) async {
    final path = '${await scratchFolder('record')}/$session.jsonl';
    final at = DateTime.now().toUtc();
    await writeLines(path, [
      claudeReply('reply-$session', 'Ready.', at, tokens: 20000),
      claudeTurnEnd('end-$session', at),
    ]);
    await chats.labelSession(chat.agent.id, sessionId: session, path: path);
    await chats.report(chat.agent.id, 'idle');
    await until(
      () => _rests(chat),
      what: 'chat ${chat.chatId}\'s agent at rest',
    );
    return path;
  }

  /// Has [chat]'s agent take [text] into a turn, as Claude does: its line
  /// in its transcript at [path], and hc says it works; waits for its
  /// record to read it at work (mechanics only).
  Future<void> working(Teammate chat, String path, String text) async {
    await appendLines(path, [
      claudePrompt('prompt-${path.hashCode}', text, DateTime.now().toUtc()),
    ]);
    await chats.report(chat.agent.id, 'working');
    await until(() => !_rests(chat), what: 'chat ${chat.chatId} at work');
  }

  /// Ends [chat]'s turn as Claude does, its transcript at [path] marking it
  /// after all it was typed, and hc saying it's idle; waits for its record
  /// to read rest, followed from before the turn ends ([restsFrom])
  /// (mechanics only).
  Future<void> turnEnds(Teammate chat, String path) async {
    final rested = restsFrom(chat);
    await _turnEndIn(path);
    await chats.report(chat.agent.id, 'idle');
    await rested();
  }

  /// The wait for [chat]'s record to read rest from now on, which its call
  /// awaits: at the move that reaches it, followed from now, so a rest
  /// that came and went before the call counts, as what the server owes
  /// the chat goes in at that rest and its typing leaves it at once
  /// (S561). Fails naming [chat] when no move reached rest within
  /// [hangAfter] (mechanics only).
  Future<void> Function() restsFrom(Teammate chat) {
    final rested = chats.agents.until(
      chat.chatId,
      (record) => record.rests(m.StillRuns.untold),
      timeout: hangAfter,
    );
    return () async {
      if (await rested == null) {
        throw TimeoutException(
          'waited for chat ${chat.chatId} at rest',
          hangAfter,
        );
      }
    };
  }

  /// Marks [chat]'s turn's end in its transcript at [path], as Claude does
  /// after all it was typed, and waits for its record to read it, hc not
  /// told yet (S561; mechanics only).
  Future<void> transcriptEnds(Teammate chat, String path) async {
    final before = _newestEnd(chats.agents.recordOf(chat.chatId));
    final read = chats.agents.until(
      chat.chatId,
      (record) => _newestEnd(record) != before,
      timeout: hangAfter,
    );
    await _turnEndIn(path);
    if (await read == null) {
      throw TimeoutException(
        'waited for chat ${chat.chatId}\'s turn end read',
        hangAfter,
      );
    }
  }

  /// Waits for a `<ruddr-watch>` message typed into [chat]'s agent, its
  /// record at work after it, as the turn its typing begins (S561;
  /// mechanics only).
  Future<void> noteStartsTurn(Teammate chat) => until(
    () => typedInto(chat.agent.id).any(isTypedNote) && !_rests(chat),
    what: 'a <ruddr-watch> message starting chat ${chat.chatId}\'s turn',
  );

  /// Appends a turn's reply and its end, Claude's, to the transcript at
  /// [path], dated now.
  Future<void> _turnEndIn(String path) async {
    final at = DateTime.now().toUtc();
    await appendLines(path, [
      claudeReply(
        'reply-${at.microsecondsSinceEpoch}',
        'Done.',
        at,
        tokens: 20000,
      ),
      claudeTurnEnd('end-${at.microsecondsSinceEpoch}', at),
    ]);
  }

  /// The newest turn's end [record]'s terminals read in their transcripts.
  static DateTime? _newestEnd(m.AgentRecord? record) {
    DateTime? newest;
    for (final terminal in record?.terminals ?? const <m.TerminalRec>[]) {
      if (terminal.endedAt case final at?
          when newest == null || at.isAfter(newest)) {
        newest = at;
      }
    }
    return newest;
  }

  /// Whether [chat]'s agent rests, as its record reads it.
  bool _rests(Teammate chat) =>
      chats.agents.rests(chat.chatId, m.StillRuns.untold);

  /// A coordinator in a folder named [name] of its own, outside git, so
  /// its chat is in a project of that folder's.
  Future<Teammate> coordinatorOf(String name) async =>
      coordinatorIn(chats, cwd: await scratchFolder(name));

  /// A second coordinator in [caller]'s folder, so its chat is in
  /// [caller]'s project.
  Future<Teammate> coordinatorBeside(Teammate caller) =>
      coordinatorIn(chats, cwd: chats.agents.chat(caller.chatId)!.cwd);

  /// A coordinator in the git repository [repository], so its chat is in
  /// that repository's project.
  Future<Teammate> coordinatorInRepository(String repository) =>
      coordinatorIn(chats, cwd: repository);

  /// A coordinator in no project (S353), in its own folder in the
  /// server's home, which [start] was given.
  Future<Teammate> coordinatorInNoProject() => coordinatorOfNoProject(chats);

  /// A member of [coordinator]'s team named [name], its agent running in
  /// [folder], which may be another repository's than its project's.
  Future<Teammate> memberIn(
    Teammate coordinator,
    String folder, {
    required String name,
  }) async {
    final agent = await chats.agents.launchMember(
      LaunchRequest(kind: AgentKind.claude, cwd: folder),
      coordinatorChatId: coordinator.chatId,
      name: name,
      parent: coordinator.agent.id,
    );
    await until(
      () => chats.agents.agents.containsKey(agent.id),
      what: 'the member $name in the fleet',
    );
    return (
      agent: agent,
      chatId: agent.chatId,
      token: tokenOf(chats.core, agent.chatId),
    );
  }

  /// Opens [markdown] for [caller] in [topic], waited for, and settles it
  /// on A.
  Future<void> settledOnA(
    Teammate caller,
    String topic,
    String markdown,
  ) async {
    final line = await decisions.open(
      caller.token,
      topic: topic,
      kind: DecisionKind.one,
      waits: true,
      markdown: markdown,
    );
    await decisions.settle(caller.token, line.split(' ').first, ['A']);
  }

  /// What the app watching the decisions gets, as it comes, its snapshot
  /// waited for. Followed until the test or group ends.
  Future<List<DecisionEvent>> watching() async {
    final events = <DecisionEvent>[];
    final subscription = decisions.watch().listen(events.add);
    addTearDown(subscription.cancel);
    await until(() => events.isNotEmpty, what: 'the decisions\' snapshot');
    return events;
  }

  /// Gives [caller]'s agent a record holding [lines], as its SessionStart
  /// hook labels its session [session], and waits until its chat's
  /// transcripts hold it (S130): what its review reads its work from.
  /// Returns the record's path, gone after the test or group that made it.
  Future<String> recordFor(
    Teammate caller,
    List<String> lines, {
    required String session,
  }) => chats.recordFor(caller.agent, lines, session: session);

  /// [caller]'s project.
  int projectOf(Teammate caller) =>
      chats.agents.chat(caller.chatId)!.projectId!;

  /// The folder of [caller]'s project's decision [topic]/[code].
  String folderOf(Teammate caller, String topic, String code) =>
      '$directory/decisions/${projectOf(caller)}/$topic/$code';

  /// The names in the captures folder of [caller]'s project's decision
  /// [topic]/[code], in name order.
  List<String> capturesIn(Teammate caller, String topic, String code) {
    final folder = Directory('${folderOf(caller, topic, code)}/captures');
    if (!folder.existsSync()) return [];
    return [
      for (final entry in folder.listSync())
        entry.path.substring(entry.path.lastIndexOf('/') + 1),
    ]..sort();
  }

  /// The lines of the thread of [caller]'s project's decision
  /// [topic]/[code], each decoded.
  List<Object?> threadOf(Teammate caller, String topic, String code) {
    final file = File('${folderOf(caller, topic, code)}/thread.jsonl');
    if (!file.existsSync()) return [];
    return [for (final line in file.readAsLinesSync()) jsonDecode(line)];
  }

  /// What the app gets of decision [decisionId], at [version] when given,
  /// as it comes: the stream's snapshot first, waited for, then each
  /// change. Followed until the test ends.
  Future<List<DecisionViewEvent>> viewing(
    int decisionId, {
    int? version,
  }) async {
    final events = <DecisionViewEvent>[];
    final subscription = decisions
        .get(decisionId, version: version)
        .listen(events.add);
    addTearDown(subscription.cancel);
    await until(() => events.isNotEmpty);
    return events;
  }

  /// What the server typed into [agentId], in order, what hc refused
  /// included.
  /// Holds hc's answers to what is typed into [caller]'s agent until the
  /// returned completer completes, as hc slow to answer does: what goes in
  /// meanwhile is typed, not yet taken. The test's end lets them go.
  Completer<void> holdTypingInto(Teammate caller) {
    final release = Completer<void>();
    addTearDown(() {
      if (!release.isCompleted) release.complete();
    });
    final normal = chats.core.onCall;
    chats.core.onCall = (method, params) =>
        method == 'terminal.send' && params['terminal'] == caller.agent.id
        ? release.future.then((_) => normal(method, params))
        : normal(method, params);
    return release;
  }

  List<String> typedInto(String agentId) => [
    for (final (terminal, text, _) in sends(chats.core))
      if (terminal == agentId) text! as String,
  ];

  /// How many of each agent's `<ruddr-watch>` messages [nextWatch] read.
  final _watchesRead = <String, int>{};

  /// The lines of the next `<ruddr-watch>` message, or `<ruddr-ask>` one, an
  /// ask as its box came (S900), that the server typed into [caller]'s agent
  /// through hc, as it types each (S157; [typedInto]),
  /// after those this read before, one line each, as it went in: what
  /// that agent was owed then. Waits up to 15 s for it, as a test process
  /// beside others can stall for seconds, and for hc's answer to it to be
  /// kept, so what it held counts as given, as a watch's did once it
  /// returned.
  Future<String> nextWatch(Teammate caller) async {
    final agentId = caller.agent.id;
    final read = _watchesRead[agentId] ?? 0;
    List<String> watches() => [
      for (final text in typedInto(agentId))
        if (isTypedNote(text)) text,
    ];
    await until(
      () => watches().length > read,
      what: 'a note of the server\'s typed into ${caller.agent.id}',
    );
    // Kept once its typing ended, or once the next went in after it.
    await until(
      () => !decisions.typingInto(caller.chatId) || watches().length > read + 1,
      what: 'hc\'s answer to ${caller.agent.id}\'s message kept',
    );
    _watchesRead[agentId] = read + 1;
    // Between its tags, whichever they are.
    final lines = watches()[read].split('\n');
    return lines.sublist(1, lines.length - 1).join('\n');
  }

  /// Opens [topic]/p1 "Which layout?" for [caller], a decision off any
  /// page, and notes its A [text], which goes in at once (S157): what a
  /// test types into its agent to read that nothing else went with it, as
  /// a watch that gave nothing once read it (mechanics only).
  Future<void> noteOffPage(
    Teammate caller, {
    required String topic,
    required String text,
  }) async {
    await decisions.open(
      caller.token,
      topic: topic,
      kind: DecisionKind.one,
      waits: true,
      markdown: '# Which layout?\n## A. Compact',
    );
    final row = (await rowsOf(caller)).lastWhere((row) => row.topic == topic);
    await decisions.note(row.id!, version: 1, pin: 'A', text: text);
  }

  /// The lines of the next `<ruddr-watch>` messages typed into [caller]'s
  /// agent, read as [nextWatch] reads each, until they hold [count] lines,
  /// in the order they went in: what came for it then, whether in one
  /// message or in several.
  Future<List<String>> nextWatchLines(Teammate caller, int count) async {
    final lines = <String>[];
    while (lines.length < count) {
      lines.addAll((await nextWatch(caller)).split('\n'));
    }
    return lines;
  }

  /// Pauses [caller]'s agent as Pause does once it is ready (SPEC §21):
  /// its chat marked pausing with its [session], then its terminal ended.
  Future<void> pause(Teammate caller, {required String session}) =>
      chats.pause(caller.chatId, session: session);

  /// Waits for the agent that came back for paused chat [chatId], reports
  /// it ready, idle, as hc does, and returns it.
  Future<AgentView> readyBack(int chatId) => chats.readyBack(chatId);

  /// Pauses [caller]'s agent up to its pause's mark, as Pause does once it
  /// is ready (SPEC §21): its terminal labelled with its [session] and
  /// idle, its pause marked, and hc's end of its terminal held until the
  /// returned completer completes, as the test's end completes it too.
  Future<Completer<void>> markPause(
    Teammate caller, {
    required String session,
  }) async {
    final core = chats.core;
    final handler = core.onCall;
    final asked = Completer<void>();
    final ended = Completer<void>();
    core.onCall = (method, params) async {
      if (method == 'terminal.kill' && !asked.isCompleted) {
        asked.complete();
        await ended.future;
      }
      return handler(method, params);
    };
    addTearDown(() {
      if (!ended.isCompleted) ended.complete();
    });
    chats.terminals.label(caller.agent.id, {'ruddr.session': session});
    chats.terminals.status(caller.agent.id, 'idle');
    await until(
      () => chats.agents.recordOf(caller.chatId)?.hasSession ?? false,
    );
    await chats.agents.ask(caller.chatId, const m.Pause());
    await asked.future.timeout(hangAfter);
    return ended;
  }

  /// [caller]'s project's decision rows, in the order they were opened.
  Future<List<Decision>> rowsOf(Teammate caller) => Decision.db.find(
    _sessionBuilder.build(),
    where: (t) => t.projectId.equals(projectOf(caller)),
    orderBy: (t) => t.id,
  );

  /// The pages now (S52), which go with the decisions.
  PageService get pages => decisions.pages;

  /// [caller]'s project's page rows, in the order they were opened.
  Future<List<Page>> pageRowsOf(Teammate caller) => Page.db.find(
    _sessionBuilder.build(),
    where: (t) => t.projectId.equals(projectOf(caller)),
    orderBy: (t) => t.id,
  );

  /// The folder of [caller]'s project's page on [topic].
  String pageFolderOf(Teammate caller, String topic) =>
      '$directory/pages/${projectOf(caller)}/$topic';

  /// The lines of the thread of [caller]'s project's page on [topic], each
  /// decoded.
  List<Map<String, Object?>> pageThreadOf(Teammate caller, String topic) {
    final file = File('${pageFolderOf(caller, topic)}/thread.jsonl');
    if (!file.existsSync()) return [];
    return [
      for (final line in file.readAsLinesSync())
        jsonDecode(line) as Map<String, Object?>,
    ];
  }

  /// The lines of the thread of the page whose folder is [folder], as its
  /// row names it, each decoded: one no chat holds too (S567).
  List<Map<String, Object?>> threadAt(String folder) {
    final file = File('$directory/$folder/thread.jsonl');
    if (!file.existsSync()) return [];
    return [
      for (final line in file.readAsLinesSync())
        jsonDecode(line) as Map<String, Object?>,
    ];
  }

  /// The reviews now (S115), which go with the pages.
  ReviewService get reviews => decisions.reviews;

  /// Files beside the reviews, as the server wires them (S209): its Find
  /// reads a review's folder by its key ([ReviewService.codeFolderOf]),
  /// with the reviews' git, in the reviews' languages and their pool of
  /// servers (S161); closed after the test or group that made it.
  Future<FilesService> files() async {
    final threads = ThreadService(
      directory: directory,
      withSession: chats.withSession,
      agents: chats.agents,
      transcripts: chats.transcripts,
      team: chats.team,
      list: chats.list,
    );
    await threads.start();
    addTearDown(threads.close);
    final files = FilesService(
      projects: projects,
      agents: chats.agents,
      threads: threads,
      reviewFolder: reviews.codeFolderOf,
      languages: _languages,
      servers: decisions.servers,
      // Who works in a worktree, from the chats' transcripts (S130), and
      // the lines your saves there owe them (S408).
      chatWork: chats.transcripts.work,
      saves: saves,
      git: ReviewGit(
        git: _git,
        environment: {...scratchGit, ..._gitEnvironment},
      ),
    );
    addTearDown(files.close);
    return files;
  }

  /// What the app gets of review [pageId] as it comes: the stream's
  /// snapshot first, waited for, then each event; its state's moves by
  /// what moved with [readsMoves], as an app since A462 reads them (S626),
  /// and its new heads by what moved with [readsViewMoves], as an app since
  /// A475 reads them (S665). Followed until the test ends.
  Future<List<ReviewEvent>> reviewViewing(
    int pageId, {
    bool readsMoves = false,
    bool readsViewMoves = false,
    bool readsSteps = false,
  }) async {
    final events = <ReviewEvent>[];
    final subscription = reviews
        .get(
          pageId,
          readsMoves: readsMoves,
          readsViewMoves: readsViewMoves,
          readsSteps: readsSteps,
        )
        .listen(events.add);
    addTearDown(subscription.cancel);
    await until(() => events.isNotEmpty);
    return events;
  }

  /// The view the app has of review [pageId] once all of its code came
  /// (S875): the folder it's read in and its packages too, which come after
  /// its snapshot. Followed until the test ends.
  Future<ReviewView> reviewOnceWhole(int pageId) async {
    final events = await reviewViewing(pageId, readsSteps: true);
    ReviewView? whole() => events
        .map((event) => event.view)
        .nonNulls
        .where((view) => view.path != null)
        .lastOrNull;
    await until(
      () =>
          whole() != null &&
          events.any((event) => event.coming?.step == ReviewComingStep.ready),
      what: 'all of the review\'s code',
    );
    return whole()!;
  }

  /// What the app gets of page [pageId], at [version] when given, as it
  /// comes: the stream's snapshot first, waited for, then each change.
  /// Followed until the test ends.
  Future<List<PageViewEvent>> pageViewing(int pageId, {int? version}) async {
    final events = <PageViewEvent>[];
    final subscription = pages.get(pageId, version: version).listen(events.add);
    addTearDown(subscription.cancel);
    await until(() => events.isNotEmpty);
    return events;
  }
}

/// The pages' pictures as `run` takes them (S93): by this machine's
/// Chromium, as the server finds it, each browser's profile under the home
/// folder, logging to [log]; a page's live link loads [kit] (S208), the
/// server's own unless given, and its letters are those in the folder
/// [letters], the system's unless given (A633). Throws [StateError] on a
/// machine with none.
PagePictures chromiumPictures({
  void Function(String message)? log,
  String kit = kitStyle,
  String letters = '/no/letters',
}) => PagePictures(
  chromium:
      toolHere(Tool.chromium) ??
      (throw StateError('the pictures\' tests need Chromium')),
  home: Platform.environment['HOME']!,
  kit: kit,
  letters: letters,
  log: log,
);

/// Writes [text] at [path], from the root of [repository], its folders
/// made as needed.
Future<void> writeIn(String repository, String path, String text) async {
  final file = File('$repository/$path');
  await file.parent.create(recursive: true);
  await file.writeAsString(text);
}

/// Writes a PNG, its signature then [body], at [name] in a scratch folder
/// of its own, and returns its path.
Future<String> pngNamed(String name, {String body = 'drawn'}) =>
    _pngAt(name, utf8.encode(body));

/// Writes a PNG so, whose header says it's [width] by [height] pixels.
Future<String> pngSized(
  String name, {
  required int width,
  required int height,
}) {
  final size = ByteData(8)
    ..setUint32(0, width)
    ..setUint32(4, height);
  return _pngAt(name, [
    0, 0, 0, 13, //
    ...ascii.encode('IHDR'),
    ...size.buffer.asUint8List(),
  ]);
}

/// Writes a PNG's signature then [body] at [name], in a scratch folder of its
/// own, and returns its path.
Future<String> _pngAt(String name, List<int> body) async {
  final folder = await Directory.systemTemp.createTemp('captures.');
  addTearDown(() => folder.delete(recursive: true));
  final path = '${folder.path}/$name';
  await File(path).writeAsBytes([
    137, 80, 78, 71, 13, 10, 26, 10, //
    ...body,
  ]);
  return path;
}

/// The bytes a PNG [pngNamed] wrote with [body] holds.
List<int> pngBytes(String body) => [
  137, 80, 78, 71, 13, 10, 26, 10, //
  ...utf8.encode(body),
];

/// An image the app sends with a note (S84), as with a message (S72): a
/// PNG named [name], its signature then [name] as its body ([pngBytes]).
ChatImage pngImage(String name) => ChatImage(
  name: name,
  bytes: ByteData.sublistView(Uint8List.fromList(pngBytes(name))),
);

/// The id the server keeps [pngImage]'s [name] by, come [at].
String pngId(String at, String name) => pictureId(at, name, pngBytes(name));

/// Commits [message] in [repository], on [branch], made from the commit
/// checked out when it is new, and returns the commit's hash. With
/// [writtenAt] and [committedAt], git's dates for its author and its
/// committer, as `2026-11-05T14:30:00-03:00`.
Future<String> commitIn(
  String repository,
  String message, {
  required String branch,
  String? writtenAt,
  String? committedAt,
}) async {
  Future<String> git(List<String> args) async {
    final result = await Starts.here.run(
      'git',
      [
        '-C',
        repository,
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.com',
        ...args,
      ],
      environment: {
        ...scratchGit,
        'GIT_AUTHOR_DATE': ?writtenAt,
        'GIT_COMMITTER_DATE': ?committedAt,
      },
    );
    if (result.exitCode != 0) {
      throw StateError('git ${args.first}: ${result.stderr}');
    }
    return (result.stdout as String).trim();
  }

  await git(['checkout', '-q', '-B', branch]);
  await git(['commit', '-q', '--allow-empty', '-m', message]);
  return git(['rev-parse', 'HEAD']);
}

/// Deletes [branch] in [repository], main checked out, and prunes the
/// commits only it held, as a history rewritten and cleaned up does.
Future<void> forgetIn(String repository, String branch) async {
  for (final args in [
    ['checkout', '-q', 'main'],
    ['branch', '-q', '-D', branch],
    ['reflog', 'expire', '--expire=now', '--all'],
    ['gc', '-q', '--prune=now'],
  ]) {
    final result = await Starts.here.run('git', [
      '-C',
      repository,
      ...args,
    ], environment: scratchGit);
    if (result.exitCode != 0) {
      throw StateError('git ${args.first}: ${result.stderr}');
    }
  }
}

/// Merges [branch] into [onto] in [repository], as landing it does.
Future<void> landIn(
  String repository,
  String branch, {
  String onto = 'main',
}) async {
  for (final args in [
    ['checkout', '-q', onto],
    ['merge', '-q', '--ff-only', branch],
  ]) {
    final result = await Starts.here.run('git', [
      '-C',
      repository,
      ...args,
    ], environment: scratchGit);
    if (result.exitCode != 0) {
      throw StateError('git ${args.first}: ${result.stderr}');
    }
  }
}
