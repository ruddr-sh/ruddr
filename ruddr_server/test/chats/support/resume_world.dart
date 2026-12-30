import 'dart:async';

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/calls/call_service.dart';
import 'package:ruddr_server/src/calls/push_sender.dart';
import 'package:ruddr_server/src/chats/auto_resume.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/chats/pauses.dart';
import 'package:ruddr_server/src/chats/picks.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/late_start.dart';
import 'package:ruddr_server/src/machine/provider_accounts.dart'
    show LoginStatus;
import 'package:ruddr_server/src/machine/subscription_room.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/threads/thread_service.dart';
import 'package:test/test.dart';

import '../../agents/support/fake_terminals.dart';
import '../../agents/support/fleet_shows.dart';
import '../../decisions/support/decision_world.dart';
import '../../hc/support/fake_core.dart';
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart' show scratchFolder;
import 'chat_world.dart';
import 'fake_clock.dart';
import 'held_sessions.dart';

/// The chats' services on a fake core with AutoResume (S146), as `run`
/// wires it, on [clock]: the agents, their transcripts, the rail's rows,
/// and with [checks] the decisions, where a login's check opens. Stopped
/// after the test or group that started it.
final class ResumeWorld {
  ResumeWorld._(
    this.chats,
    this.clock,
    this.resume,
    this.decisionWorld,
    this.logLines,
    this.calls,
    this.picks,
    this.threads,
    this._compactor,
    this._restart,
  );

  /// Starts the services, on a new fake core, or on [core] and its
  /// [terminals] as another server left them, a restart's; [loginFiles]
  /// are each vendor's login file; a lost connection or capacity waits for
  /// you after [giveUpAfter]. With `checks`, the decisions' sessions are
  /// [decisionSessions] when given. With [subscriptions], a Claude chat on
  /// one launches with its token, its file in [credentials], new chats
  /// start on the one [startsOn] names, and a usage limit's chat goes on
  /// with the one [rooms] has room on (S204). The agents' models are
  /// [models]' when given (S85), which name each model's own week (S500). A chat's pause and resume
  /// lines, its switch's lines, and its limit question's answer (S182),
  /// are in its pages. A usage limit's
  /// question is looked for [questionWithin], a look each 50 ms. A chat's images are kept in
  /// [images] when given. The agents' own writes run through
  /// [agentSessions] when given (S207). It returns once each live chat
  /// whose terminal names a transcript has its tail following it (S288);
  /// with [waitsForHc] false, it starts before hc's first snapshot comes,
  /// as the server's services do, and its auto resume takes up what was
  /// kept once the server's state is whole (S216). With [onWsl], it runs as a server in WSL does (S233).
  /// With [keepsReads] and [keepsScans], it keeps its rows' reads and its
  /// transcripts' scans, as the server does (S301, S354; ChatWorld.start).
  /// Its chats start in [roles] when given. With `checks`, and with
  /// [calls] too, the calls run on its chats as `run` wires them, a
  /// member's stop its coordinator's line (S55). With [tailPace], each
  /// chat's tail opens once the future it gives for that chat completes,
  /// and the world comes without waiting for its tails (S346). Each
  /// agent's home is in [homes], none without (ChatWorld.start). Whether a
  /// vendor's login works is [loggedIn]'s answer, where it reads one
  /// (S318), a subscription's under its login file (S319); its whole
  /// status, with when it runs out, is [loginStatus]'s, a subscription's
  /// under its login file or its token (S371). With [picksWithin], your
  /// picks go into its agents as the server types them (Picks), each
  /// taken within it (S506). With [threads], its chats' threads run as
  /// `run` wires them (S94), their lines in its chats' pages. Its pauses
  /// read the machine's restart from [restart] when given (S700), and its
  /// resume when it booted (S866); its pauses are
  /// made with [pausesAtOnce] before hc first answers, as `run` makes them:
  /// a pause a server left under way asks its agent's step then (S768). With
  /// [rowsAfterHc], its chats' rows are built only once its records went on
  /// from hc's first word, as `run` builds them after it. What
  /// went into an agent with hc's answer lost is looked for [settleAfter]
  /// later (S750). With [ranOnPace], what each agent last ran on is read from
  /// its transcript at that pace (ChatWorld.start).
  static Future<ResumeWorld> start(
    TestSessionBuilder sessionBuilder, {
    required FakeClock clock,
    bool checks = false,
    Map<AgentKind, String> loginFiles = const {},
    Duration giveUpAfter = const Duration(hours: 6),
    FakeHcCore? core,
    FakeTerminals? terminals,
    WithSession? decisionSessions,
    Subscriptions? subscriptions,
    String? credentials,
    Future<int?> Function()? startsOn,
    SubscriptionRooms? rooms,
    ModelLists? models,
    ChatImages? images,
    Duration questionWithin = const Duration(seconds: 10),
    WithSession? agentSessions,
    bool waitsForHc = true,
    bool onWsl = false,
    bool keepsReads = false,
    bool keepsScans = false,
    Roles? roles,
    bool calls = false,
    Future<void>? Function(int chatId)? tailPace,
    Map<AgentKind, String> homes = const {},
    Future<bool?> Function(AgentKind vendor, {String? file})? loggedIn,
    Future<LoginStatus?> Function(
      AgentKind vendor, {
      String? file,
      String? token,
    })?
    loginStatus,
    Duration? picksWithin,
    bool threads = false,
    OutsideSessions? outside,
    Duration runTimeout = const Duration(seconds: 60),
    Duration startLimit = const Duration(minutes: 5),
    LateStart? restart,
    Duration settleAfter = const Duration(seconds: 10),
    bool pausesAtOnce = false,
    bool rowsAfterHc = false,
    Future<void> Function(int chatId)? ranOnPace,
  }) async {
    // The chats the scenarios before it left in the database are none of
    // its own: once its scenario is done, those it made go as a deletion
    // takes them, and the next world starts without them. A restart's
    // pause keeps an open interruption (S233), which would go on in a
    // world that isn't theirs. A restart's world, which makes none, leaves
    // them to the world that made them.
    final session = sessionBuilder.build();
    final before = {for (final chat in await Chat.db.find(session)) chat.id};
    addTearDown(() async {
      final made = await Chat.db.find(
        session,
        where: (t) => t.deletedAt.equals(null),
      );
      final at = DateTime.now().toUtc();
      await Chat.db.update(session, [
        for (final chat in made)
          if (!before.contains(chat.id)) chat.copyWith(deletedAt: at),
      ]);
    });
    final logLines = <String>[];
    // One compactor, which your picks wait on too.
    Compactor? compactor;
    Compactor compactorOn(ChatWorld chats) => compactor ??= Compactor(
      agents: chats.agents,
      transcripts: chats.transcripts,
      list: chats.list,
      log: CompactionLog(withSession: chats.withSession),
      now: clock.now,
    );
    Pauses? pauses;
    AutoResume resumeOn(ChatWorld chats, DecisionService? decisions) =>
        AutoResume(
          agents: chats.agents,
          list: chats.list,
          decisions: decisions,
          loginFiles: loginFiles,
          loginStatus:
              loginStatus ??
              switch (loggedIn) {
                final loggedIn? =>
                  (vendor, {file, token}) async =>
                      switch (await loggedIn(vendor, file: file)) {
                        final works? => LoginStatus(loggedIn: works),
                        null => null,
                      },
                null => null,
              },
          giveUpAfter: giveUpAfter,
          rooms: rooms,
          questionWithin: questionWithin,
          screenEvery: const Duration(milliseconds: 50),
          // The computer's own sleeps, where its clock has some (S866).
          sleeps: switch (clock) {
            SleepingClock(:final sleeps) => sleeps,
            _ => null,
          },
          restart: restart,
          now: clock.now,
          timer: clock.timer,
          log: logLines.add,
        );
    // Ruddr types nothing of its own into a chat out of room (S219), as
    // `run` wires it. Its start takes up what was kept once the server's
    // state is whole (S216): with [waitsForHc] false, hc's first snapshot
    // may come after.
    late final AutoResume resume;
    late final Future<void> starting;
    void startResume(ChatWorld chats, DecisionService? decisions) {
      resume = resumeOn(chats, decisions);
      if (rooms != null) chats.agents.rooms = rooms;
      starting = resume.start();
    }

    // Its chats' threads, read once the agents start, before the rail's rows
    // start their tails, as ThreadWorld starts them.
    ThreadService? threading;
    Future<void> startThreads(ChatWorld chats) async {
      if (!threads) return;
      final started = threading = ThreadService(
        directory: (await scratchFolder()).path,
        withSession: chats.withSession,
        agents: chats.agents,
        transcripts: chats.transcripts,
        team: chats.team,
        list: chats.list,
        now: clock.now,
      );
      await started.start();
      addTearDown(started.close);
    }

    final ChatWorld chats;
    DecisionWorld? decisions;
    if (checks) {
      decisions = await DecisionWorld.start(
        sessionBuilder,
        core: core,
        terminals: terminals,
        typesNotes: true,
        decisionSessions: decisionSessions,
        chatsNow: clock.now,
        waitsForHc: waitsForHc,
        roles: roles,
        homes: homes,
        subscriptions: subscriptions,
        credentials: credentials,
        startsOn: startsOn,
        settleAfter: settleAfter,
      );
      chats = decisions.chats;
    } else {
      // The agents on the same clock as the transcripts' lines: their
      // records date what the server typed by it (S168).
      late final ChatWorld started;
      chats = started = await ChatWorld.start(
        sessionBuilder,
        core: core,
        terminals: terminals,
        now: clock.now,
        subscriptions: subscriptions,
        credentials: credentials,
        startsOn: startsOn,
        models: models,
        roles: roles,
        images: images,
        // Its pauses' and resumes' lines and its switches', as `run` gives
        // its pages (§21, S204).
        recordedLines: (chatId) => [
          ...started.agents.pauseLinesOf(chatId),
          ...started.agents.switchLinesOf(chatId),
          // Its runs of tries (S244), as `run` has them.
          ...started.agents.lostConnectionLinesOf(chatId),
          // Its agent's stops that are over (S747).
          ...started.agents.stopLinesOf(chatId),
          // Its threads' lines (S94).
          ...?threading?.chatLinesOf(chatId),
        ],
        agentSessions: agentSessions,
        waitsForHc: waitsForHc,
        onWsl: onWsl,
        keepsReads: keepsReads,
        keepsScans: keepsScans,
        homes: homes,
        outside: outside,
        runTimeout: runTimeout,
        startLimit: startLimit,
        settleAfter: settleAfter,
        ranOnPace: ranOnPace,
        // AutoResume follows the rows' tails before they open, as `run`
        // starts it (S343): a tail tells the turn its transcript holds
        // open as it opens, to whoever follows it then.
        beforeRows: (world) async {
          if (rowsAfterHc) await world.agents.ready;
          await startThreads(world);
          startResume(world, null);
        },
        beforeHc: (world) {
          if (!pausesAtOnce) return;
          pauses = _pausesOn(
            world,
            clock: clock,
            compactor: compactorOn(world),
            restart: restart,
            logLines: logLines,
          );
        },
        tailPace: tailPace,
      );
    }
    // With the decisions, made once the rows started (DecisionWorld),
    // AutoResume starts after them, out of `run`'s order: none of these
    // worlds' scenarios is about what a tail tells as it opens (S343).
    if (decisions != null) startResume(chats, decisions.decisions);
    addTearDown(resume.close);
    if (waitsForHc) {
      await starting;
      // A server's start opens each live chat's tail after hc's first
      // snapshot, in the background: the world is given once each whose
      // terminal names a transcript follows it, so that what a scenario
      // writes after, the tail tells, as a running server's does (S288);
      // one whose tails wait on [tailPace], at once.
      final gateway = chats.agents.gateway;
      bool names(AgentView agent) =>
          gateway.terminals[agent.id]?.labels.containsKey('ruddr.transcript') ??
          false;
      await until(
        () =>
            tailPace != null ||
            chats.agents.agents.values.every(
              (agent) =>
                  !agent.live ||
                  !names(agent) ||
                  chats.list.follows(agent.chatId),
            ),
        what: 'each live chat\'s tail following its transcript',
      );
    } else {
      unawaited(starting);
    }
    CallService? calling;
    if (calls && decisions != null) {
      calling = CallService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        agents: chats.agents,
        list: chats.list,
        decisions: decisions.decisions,
        transcripts: chats.transcripts,
        projects: decisions.projects,
        asks: chats.asks,
        sender: PushSender(
          push: (_, _, _, {day, but = const {}}) async =>
              (reached: const <int>[], owed: false),
        ),
        now: clock.now,
        comesBack: Duration.zero,
        log: logLines.add,
      );
      await calling.start();
      addTearDown(calling.close);
    }
    final picks = picksWithin == null
        ? null
        : Picks(
            agents: chats.agents,
            compactor: compactorOn(chats),
            takeWithin: picksWithin,
          );
    return ResumeWorld._(
      chats,
      clock,
      resume,
      decisions,
      logLines,
      calling,
      picks,
      threading,
      compactorOn(chats),
      restart,
    ).._pauses = pauses;
  }

  final Compactor _compactor;
  final LateStart? _restart;

  /// Your Compact now on chat [chatId].
  Future<void> compact(int chatId) => _compactor.compact(chatId);

  /// Starts its idle rule, and its rows saying since when each compacts, as
  /// `run` does, until it's stopped.
  void startCompactor() {
    _compactor.start();
    addTearDown(_compactor.close);
  }

  /// Has chat [chatId]'s agent compact at its next rest, as its coordinator
  /// asks it, with [focus] where it gives one (S165; Compactor.compactMember).
  Future<void> compactMember(int chatId, {String focus = ''}) =>
      _compactor.compactMember(chatId, focus: focus);

  /// The pauses of its chats (Pauses), as `run` wires them, by its clock:
  /// Pause all, Resume all and one chat's Pause, made at their first use. A
  /// pull's minute ends on its clock once they're started (S699).
  Pauses get pauses => _pauses ??= _pausesOn(
    chats,
    clock: clock,
    compactor: _compactor,
    restart: _restart,
    logLines: logLines,
  );
  Pauses? _pauses;

  static Pauses _pausesOn(
    ChatWorld chats, {
    required FakeClock clock,
    required Compactor compactor,
    required LateStart? restart,
    required List<String> logLines,
  }) => Pauses(
    agents: chats.agents,
    list: chats.list,
    compactor: compactor,
    team: chats.team,
    restart: restart,
    now: clock.now,
    timer: clock.timer,
    logLine: logLines.add,
  );

  /// Its chats' threads, with [ResumeWorld.start]'s `threads`.
  final ThreadService? threads;

  /// Your picks of what its agents run on, with [ResumeWorld.start]'s
  /// `picksWithin`.
  final Picks? picks;

  /// The calls on its chats, with [ResumeWorld.start]'s `calls`.
  final CallService? calls;

  final ChatWorld chats;

  /// What AutoResume logged.
  final List<String> logLines;
  final FakeClock clock;
  final AutoResume resume;

  /// The decisions' world, with [ResumeWorld.start]'s `checks`.
  final DecisionWorld? decisionWorld;

  /// The decisions, where a login's check opens, with `checks`.
  DecisionService? get decisions => decisionWorld?.decisions;

  /// Stops this server's services, as a server that stops; its rows, the
  /// core and its terminals remain.
  Future<void> close() async {
    await resume.close();
    await threads?.close();
    await _pauses?.close();
    await _compactor.close();
    await chats.close();
  }

  /// A [kind] agent launched in [cwd], else a scratch folder, on [model]
  /// and [effort] when given, its session
  /// [session] with an empty transcript the server follows, and idle: its
  /// id, its chat and its transcript's path.
  Future<({String agentId, int chatId, String path})> idleAgent(
    String session, {
    AgentKind kind = AgentKind.claude,
    String? cwd,
    String? model,
    String? effort,
  }) async {
    final agent = await chats.launch(
      kind: kind,
      cwd: cwd,
      model: model,
      effort: effort,
    );
    final path = await chats.recordFor(agent, const [], session: session);
    await status(agent.id, 'idle');
    return (agentId: agent.id, chatId: agent.chatId, path: path);
  }

  /// Sets [agentId]'s status to [state], as hc tells it, with its words
  /// [msg] when given, and waits for the fleet to show it, even for a
  /// moment, as [statusShown] does (L230).
  Future<void> status(String agentId, String state, {String? msg}) async {
    final shown = await statusShown(
      chats.agents,
      chats.terminals,
      agentId,
      state,
      msg: msg,
    );
    // Its record takes hc's word after the fleet shows it (S168), when the
    // terminal is its record's.
    await chats.agents.until(
      shown.chatId,
      (record) =>
          record.liveTerminal?.address != agentId ||
          record.liveTerminal?.status.name == state,
    );
  }

  /// Adds [lines] to the transcript at [path], as its agent writes them.
  Future<void> writes(String path, List<String> lines) => File(
    path,
  ).writeAsString(lines.map((line) => '$line\n').join(), mode: FileMode.append);

  /// Waits for chat [chatId]'s transcript at [path] to be read to its end
  /// as it is now: each of its whole lines told, as its live tail reads it
  /// ([ChatList.readToEnd]), and its row's newest line at the file's last
  /// write. The date alone never says it: it comes in whole seconds, which
  /// a read earlier in the same second already bears (L342).
  Future<void> readThrough(int chatId, String path) =>
      chats.readThrough(chatId, path);

  /// The command lines hc was asked to run for chat [chatId], in order.
  List<List<String>> runsFor(int chatId) => [
    for (final (method, params) in chats.core.calls)
      if (method == 'terminal.run' &&
          (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
        (params['argv']! as List).cast<String>(),
  ];

  /// The terminal hc made for chat [chatId]'s latest run.
  String latestTerminalOf(int chatId) => chats.terminals.records.entries
      .lastWhere(
        (entry) => (entry.value['labels'] as Map)['ruddr.chat'] == '$chatId',
      )
      .key;

  /// What the server typed into [agentId], in order.
  List<String> typedInto(String agentId) => [
    for (final (method, params) in chats.core.calls)
      if (method == 'terminal.send' && params['terminal'] == agentId)
        params['text']! as String,
  ];

  /// A Claude agent of [session], whose turn ended on a lost connection at
  /// 17:00, hc saying error, whose try comes at 17:01 while another
  /// agent's refused login has its check held opening, [sessions] holding
  /// the decisions' writes: its id, its chat and its transcript's path.
  /// With `checks`, on `decisionSessions: sessions.call`, the clock at
  /// 17:00.
  Future<({String agentId, int chatId, String path})> dueBehindLogin(
    HeldSessions sessions,
    String session,
  ) async {
    final agent = await idleAgent(session);
    final login = await idleAgent('$session-login');
    await writes(agent.path, [
      claudeApiError(
        'e1',
        'API Error: Connection refused',
        DateTime.utc(2026, 11, 20, 17),
        error: 'server_error',
        apiError: 'connection_failed',
      ),
    ]);
    await status(agent.agentId, 'error');
    await until(() => interruptionOf(agent.chatId) != null);
    sessions.hold();
    await writes(login.path, [
      claudeApiError(
        'auth',
        'Invalid API key · Fix external API key',
        DateTime.utc(2026, 11, 20, 17),
        error: 'authentication_failed',
      ),
    ]);
    await sessions.held;
    clock.moveTo(DateTime.utc(2026, 11, 20, 17, 1));
    return agent;
  }

  /// Chat [chatId]'s interruption, as its row tells it.
  Interruption? interruptionOf(int chatId) =>
      chats.list.rowOf(chatId)?.interruption;
}

/// Claude's API error line, as Claude Code 2.1.330 ends a turn whose request
/// failed, once its own retries gave up (claude/connection_lost.jsonl's
/// line 66, S146's probe): [text] its words, [error] the error's kind,
/// [apiError] its typed cause, and a usage limit's [resetsAt], in seconds
/// as Claude's rate limits give it, with the window that ran out as its
/// [rateLimitType] labels it, `five_hour` or `seven_day`, in its
/// `quotaLimits` and its `rate_limit_info` both, as 2.1.332 writes them
/// (S219).
String claudeApiError(
  String id,
  String text,
  DateTime at, {
  required String error,
  String? apiError,
  DateTime? resetsAt,
  String? rateLimitType,
}) => jsonEncode({
  'isSidechain': false,
  'type': 'assistant',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'msg_$id',
    'model': '<synthetic>',
    'usage': {
      'input_tokens': 0,
      'cache_creation_input_tokens': 0,
      'cache_read_input_tokens': 0,
    },
    'content': [
      {'type': 'text', 'text': text},
    ],
  },
  'isApiErrorMessage': true,
  'error': error,
  'apiError': ?apiError,
  if (rateLimitType != null) ...{
    'apiErrorStatus': 429,
    'quotaLimits': {
      'rateLimitType': rateLimitType,
      'resetsAt': ?_seconds(resetsAt),
    },
  },
  if (resetsAt != null || rateLimitType != null)
    'apiErrorParams': {
      'rate_limit_info': {
        'rateLimitType': ?rateLimitType,
        'resetsAt': ?_seconds(resetsAt),
      },
    },
});

/// Claude's informational line [id], at [at], in its [text], after the
/// line [parent] names, as Claude Code 2.1.353 writes one after its API
/// error line of a usage limit (S549): "Usage limit reached · set to
/// continue automatically at 11am".
String claudeInformational(
  String id,
  String text,
  DateTime at, {
  required String parent,
}) => jsonEncode({
  'parentUuid': parent,
  'isSidechain': false,
  'type': 'system',
  'subtype': 'informational',
  'content': text,
  'isMeta': false,
  'timestamp': at.toUtc().toIso8601String(),
  'uuid': id,
  'level': 'notice',
});

/// [at] in seconds since the epoch, as Claude's rate limits give it.
int? _seconds(DateTime? at) =>
    at == null ? null : at.millisecondsSinceEpoch ~/ 1000;

/// Codex's turn ending on [info], its `codex_error_info`, as Codex 0.169
/// ends a turn that failed (codex/login_refused.jsonl, S146's probe), in
/// its [message]'s words when given.
String codexFailedEnd(DateTime at, Object info, {String? message}) =>
    jsonEncode({
      'timestamp': at.toUtc().toIso8601String(),
      'type': 'event_msg',
      'payload': {
        'type': 'task_complete',
        'error': {'codex_error_info': info, 'message': ?message},
        'duration_ms': 20000,
      },
    });

/// Codex's turn ending as it got through.
String codexTurnEnd(DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {'type': 'task_complete', 'duration_ms': 2000},
});
