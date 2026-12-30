import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/agents/queue_pulls.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show
        AgentState,
        AgentKind,
        ChatImage,
        ChatItem,
        ChatListRow,
        Compaction,
        CompactionCause,
        PauseAllTold,
        PulledMessage;
import 'package:ruddr_server/src/roles/roles.dart' show Roles;
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeLineIn;
import 'package:test/test.dart' show addTearDown, pumpEventQueue;

import '../../agents/support/pull_world.dart' show claudeScreen;
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart' show tokenOf;
import '../../transcripts/support/held_reads.dart' show HeldReads;
import 'boots.dart';
import 'compaction_world.dart' show claudeEnqueue, claudePopAll;
import 'fake_clock.dart';
import 'pause_chats.dart' show holdNoChat;
import 'resume_world.dart';

/// An agent a pull meets: its terminal, its chat and its transcript.
typedef PulledAgent = ({String agentId, int chatId, String path});

/// The chats' services as pauses run them on a clock of the test's (S699),
/// for where an agent stands at a pull and how it comes back, its compactor
/// started and its rows' reads kept, as the server has them: mechanics
/// alone, each scenario's times, lines and screens its own.
final class PullWorld {
  PullWorld._(this._builder, this._boots, this._roles, this._world);

  final TestSessionBuilder _builder;
  final Boots _boots;
  final Roles? _roles;
  ResumeWorld _world;

  /// A server at [at], its pauses started, no chat of an earlier scenario
  /// held, its terminals made from then on; its teams' members start in
  /// [roles] when given, and it keeps your pictures in [images], when given.
  /// Its agents' own writes run through [agentSessions], when given.
  static Future<PullWorld> start(
    TestSessionBuilder builder, {
    required DateTime at,
    Roles? roles,
    ChatImages? images,
    WithSession? agentSessions,
  }) async {
    await holdNoChat(builder);
    final clock = FakeClock(at);
    final boots = await Boots.on(clock);
    final restart = boots.start();
    await restart.begin();
    final world = await ResumeWorld.start(
      builder,
      clock: clock,
      restart: restart,
      keepsReads: true,
      roles: roles,
      images: images,
      agentSessions: agentSessions,
    );
    world
      ..chats.terminals.createdAt = at
      ..startCompactor();
    await world.pauses.start();
    return PullWorld._(builder, boots, roles, world);
  }

  /// Stops the server and starts it again on the same core and clock, at
  /// [at] when given, once each agent of [last] wrote its lines with no
  /// server there. Its pauses under way ask the step of each agent at hc's
  /// first word, and its transcripts open once those asks had the time to be
  /// answered without them, as on a server with many chats (S768). The latest
  /// terminal of each of [rests] came to rest with no server there. With
  /// [rowsAfterHc], its chats' rows are built only once its records went on
  /// from that word.
  Future<void> restart({
    DateTime? at,
    Map<PulledAgent, List<String>> last = const {},
    List<PulledAgent> rests = const [],
    bool rowsAfterHc = false,
  }) async {
    await _world.close();
    for (final MapEntry(key: agent, value: lines) in last.entries) {
      await _world.writes(agent.path, lines);
    }
    for (final agent in rests) {
      final latest = _world.latestTerminalOf(agent.chatId);
      _world.chats.terminals.status(latest, 'idle');
    }
    if (at != null) moveTo(at);
    final opens = Completer<void>();
    await _startAgain(
      tailPace: (_) => opens.future,
      rowsAfterHc: rowsAfterHc,
    );
    final agents = _world.chats.agents;
    final live = [
      for (final agent in agents.agents.values)
        if (agent.live) agent,
    ];
    // One whose minute is over by then is paused meanwhile, with no screen.
    bool isLive(int chatId) => agents.agentOf(chatId)?.live ?? false;
    for (var read = 0; read < 2; read++) {
      for (final agent in live) {
        if (!isLive(agent.chatId)) continue;
        await agents.ask(agent.chatId, const m.TeamMoved());
        if (isLive(agent.chatId)) await agents.screen(agent.id);
      }
    }
    opens.complete();
    for (final agent in live) {
      await until(
        () =>
            _world.chats.list.hasTail(agent.chatId) ||
            agents.agentOf(agent.chatId)?.live != true,
        what: 'its transcript open',
      );
    }
  }

  /// This PC restarts at [at], every terminal gone with it, and its server
  /// starts again (S700): what each agent of [last] wrote in its transcript
  /// once the server had stopped, before its terminal went. With [reads],
  /// the server's reads of that transcript wait as it says, its pauses
  /// starting beside them, as `run` starts them. With [beforePauses], they
  /// start once it ran, the records squared with hc before it (S761).
  Future<void> restartPc({
    required DateTime at,
    Map<PulledAgent, List<String>> last = const {},
    HeldReads? reads,
    Future<void> Function()? beforePauses,
  }) async {
    await _world.close();
    for (final MapEntry(key: agent, value: lines) in last.entries) {
      await _world.writes(agent.path, lines);
    }
    _world.chats.terminals.restartedPc();
    moveTo(at);
    _boots.restarted(at: at);
    await (reads == null
        ? _startAgain(beforePauses: beforePauses)
        : reads.run(() => _startAgain(waitsForHc: false)));
  }

  Future<void> _startAgain({
    bool waitsForHc = true,
    Future<void> Function()? beforePauses,
    Future<void>? Function(int chatId)? tailPace,
    bool rowsAfterHc = false,
  }) async {
    final restart = _boots.start();
    await restart.begin();
    _world = await ResumeWorld.start(
      _builder,
      clock: _world.clock,
      core: _world.chats.core,
      terminals: _world.chats.terminals,
      restart: restart,
      waitsForHc: waitsForHc,
      keepsReads: true,
      tailPace: tailPace,
      pausesAtOnce: true,
      rowsAfterHc: rowsAfterHc,
      roles: _roles,
    );
    _world.startCompactor();
    if (beforePauses != null) {
      await _world.chats.agents.ready;
      await beforePauses();
    }
    await _world.pauses.start();
  }

  void moveTo(DateTime at) => _world.clock.moveTo(at);

  /// hc refuses each launch from now, as [kind].
  void refusesLaunch(String kind) => _world.chats.terminals.refuseRun = kind;

  /// hc refuses what's typed as [kind] from now, or takes it with none; a
  /// terminal starts at the clock's time.
  void refusesTyping(String? kind) {
    _world.chats.terminals
      ..createdAt = _world.clock.now()
      ..refuseSend = kind;
  }

  /// Waits until hc was asked to type `/compact` into [agent]'s terminal
  /// [times] times, refused or not.
  Future<void> askedToCompact(PulledAgent agent, {required int times}) => until(
    () =>
        _world.chats.core.calls
            .where(
              (call) =>
                  call.$1 == 'terminal.send' &&
                  call.$2['terminal'] == agent.agentId &&
                  call.$2['text'] == '/compact',
            )
            .length >=
        times,
    what: 'its `/compact` asked',
  );

  /// A [kind] chat of [session] at work in the turn [lines] opens, its
  /// screen reading [screen], and its own words to hc [words] when given,
  /// with as many commands left running as [leftRunning].
  Future<PulledAgent> inTurn(
    String session, {
    required List<String> lines,
    AgentKind kind = AgentKind.claude,
    String screen = '',
    String? words,
    int leftRunning = 0,
  }) async {
    final agent = await _world.idleAgent(session, kind: kind);
    _world.chats.terminals.screens[agent.agentId] = screen;
    await _world.writes(agent.path, lines);
    await _world.status(agent.agentId, 'working', msg: words);
    await _world.readThrough(agent.chatId, agent.path);
    await _recordReads(
      agent,
      (record) => switch (record.liveTerminal) {
        final it? => it.tasks.length == leftRunning && it.inTurn,
        null => false,
      },
      what: 'its turn in its record',
    );
    return agent;
  }

  /// A [kind] chat of [session] at rest after the turn [lines] hold, with
  /// as many commands left running as [leftRunning], and wakes of its own set
  /// as [wakes].
  Future<PulledAgent> atRest(
    String session, {
    required List<String> lines,
    AgentKind kind = AgentKind.claude,
    int leftRunning = 0,
    int wakes = 0,
  }) async {
    final agent = await _world.idleAgent(session, kind: kind);
    await _restsAfter(agent, lines, leftRunning: leftRunning, wakes: wakes);
    return agent;
  }

  /// A Claude member [name] that [lead]'s agent started on [task], of
  /// [session], at rest after the turn [lines] hold, as [atRest] has it.
  Future<PulledAgent> memberAtRest(
    PulledAgent lead,
    String session, {
    required String name,
    required String task,
    required List<String> lines,
    int leftRunning = 0,
  }) async {
    final agents = _world.chats.agents;
    await _world.chats.team.start(
      tokenOf(_world.chats.core, lead.chatId),
      role: 'implementer',
      name: name,
      task: task,
    );
    final chatId = agents.chats.values
        .singleWhere(
          (chat) =>
              chat.coordinatorChatId == lead.chatId && chat.memberName == name,
        )
        .id!;
    await until(() => agents.agentOf(chatId) != null, what: 'its agent up');
    final view = agents.agentOf(chatId)!;
    await _world.status(view.id, 'idle');
    await until(
      () => _world.typedInto(view.id).isNotEmpty,
      what: 'its task typed',
    );
    final path = await _world.chats.recordFor(view, const [], session: session);
    final member = (agentId: view.id, chatId: chatId, path: path);
    await _restsAfter(member, lines, leftRunning: leftRunning);
    await until(() => agents.heldOf(chatId).isEmpty, what: 'its task taken');
    return member;
  }

  /// [agent] writes [lines] and rests, its record holding what it left
  /// running.
  Future<void> _restsAfter(
    PulledAgent agent,
    List<String> lines, {
    required int leftRunning,
    int wakes = 0,
  }) async {
    await _world.writes(agent.path, lines);
    await _world.readThrough(agent.chatId, agent.path);
    await _recordReads(
      agent,
      (record) => switch (record.liveTerminal) {
        final it? =>
          it.tasks.length == leftRunning &&
              it.wakes.length == wakes &&
              !it.inTurn,
        null => false,
      },
      what: 'its rest in its record',
    );
  }

  /// [agent] waits on you for [summary], hc saying [state], and blocked, of
  /// [kind], since [since], in [words], at its turn 1; its hook's ask in
  /// [labels] when given, its screen reading [screen] when it draws its own.
  /// With [foundAtStart], a server that starts finds it so: hc's snapshot
  /// alone tells [since], where its events date a block by the real clock.
  Future<void> waitsOnYou(
    PulledAgent agent, {
    required String summary,
    required String state,
    String? kind,
    String? words,
    DateTime? since,
    String? screen,
    Map<String, String> labels = const {},
    bool foundAtStart = false,
  }) async {
    if (screen != null) _world.chats.terminals.screens[agent.agentId] = screen;
    _world.chats.terminals
      ..label(agent.agentId, labels)
      ..status(
        agent.agentId,
        state,
        kind: kind,
        msg: words,
        turn: 1,
        since: since,
      );
    if (foundAtStart) await restart();
    await _recordReads(
      agent,
      (record) =>
          (record.liveTerminal?.waitedOnYou ?? false) &&
          (record.liveTerminal?.waitsFor?.summary ?? '') == summary,
      what: 'what it waits on you for in its record',
    );
  }

  /// [agent]'s hook takes your answer to its ask [id], [answer], its agent
  /// not past it yet, and the record takes it.
  Future<void> hookTakes(
    PulledAgent agent, {
    required String id,
    required String answer,
  }) async {
    _world.chats.terminals.label(agent.agentId, {
      'ruddr.ack.$id': answer,
      'ruddr.ask.$id': '',
    });
    await _recordReads(
      agent,
      (record) => switch (record.liveTerminal?.waitsFor) {
        null => answer == 'allow',
        final it => answer == 'deny' && it.denied,
      },
      what: 'your answer in its record',
    );
  }

  /// Your [answer] went to [agent]'s own dialog, whose turn 1 it was, and
  /// its agent, past it, tells hc [words] as it works on; the record takes
  /// it.
  Future<void> dialogTakes(
    PulledAgent agent, {
    required String answer,
    required String words,
  }) async {
    _world.chats.terminals
      ..label(agent.agentId, {'ruddr.dialog.1': answer})
      ..status(agent.agentId, 'working', msg: words);
    await _recordReads(
      agent,
      // Its terminal may have ended by then: one that thinks on is paused at
      // once.
      (record) => switch (record.latestTerminal) {
        final it? =>
          it.waitsFor == null && it.denied.isNotEmpty == (answer == 'deny') ||
              it.waitsFor?.denied == true,
        null => false,
      },
      what: 'your answer in its record',
    );
  }

  /// WSL restarts: hc comes back with [agent]'s terminal lost to it.
  Future<void> loses(PulledAgent agent) async {
    _world.chats.terminals.finish(agent.agentId, reason: 'stopped_by_restart');
  }

  /// hc is stopped by hand, [agent]'s terminal ended with it, and started
  /// again at [backAt], the server up all along (S772).
  Future<void> hcStopped(PulledAgent agent, {required DateTime backAt}) async {
    final terminals = _world.chats.terminals..refuseRun = 'unavailable';
    terminals.finish(agent.agentId, reason: 'server_stop');
    await untilPaused(agent);
    await _world.chats.core.down();
    await until(
      () => !_world.chats.agents.gateway.connected,
      what: 'hc\'s connection to drop',
    );
    terminals.refuseRun = null;
    moveTo(backAt);
    await _world.chats.core.restart(
      seq: 0,
      terminals: terminals.records.values.toList(),
    );
    await until(
      () =>
          _world.chats.agents.gateway.connected &&
          !_world.chats.agents.resyncing,
      what: 'hc back',
    );
  }

  /// What hc was last asked to run for [agent]'s chat.
  List<String> latestRunOf(PulledAgent agent) =>
      _world.runsFor(agent.chatId).last;

  /// Pause all, pulled at [at], compacting large contexts first with
  /// [compactFirst].
  Future<void> pullAt(DateTime at, {bool compactFirst = false}) async {
    moveTo(at);
    await _world.pauses.pauseAll(compactFirst: compactFirst);
  }

  /// Pause now, at [at], on a Pause all under way.
  Future<void> pauseNowAt(DateTime at) async {
    moveTo(at);
    await _world.pauses.pauseAll(now: true);
  }

  /// [agent], at work, tells hc [words] of what it does now.
  Future<void> says(PulledAgent agent, String words) async {
    _world.chats.terminals.status(agent.agentId, 'working', msg: words);
  }

  /// [agent] writes [lines] in its transcript.
  Future<void> writes(PulledAgent agent, List<String> lines) =>
      _world.writes(agent.path, lines);

  /// [agent] writes [lines] as its terminal ends, before hc tells its end, the
  /// server's reads of them waiting from then on as [unread] says when given.
  void writesAsItEnds(
    PulledAgent agent,
    List<String> lines, {
    HeldReads? unread,
  }) => _world.chats.terminals.onKill = (terminal) {
    if (terminal != agent.agentId) return;
    unread?.hold();
    File(agent.path).writeAsStringSync(
      [for (final line in lines) '$line\n'].join(),
      mode: FileMode.append,
    );
  };

  /// [agent] rests, as your Esc stopped its turn, and writes [lines].
  Future<void> interrupted(PulledAgent agent, List<String> lines) async {
    _world.chats.terminals.status(agent.agentId, 'idle');
    await _world.writes(agent.path, lines);
    await _world.readThrough(agent.chatId, agent.path);
    await _recordReads(
      agent,
      (record) => switch (record.liveTerminal) {
        final it? => it.status == AgentState.idle && !it.inTurn,
        null => false,
      },
      what: 'its rest in its record',
    );
  }

  /// [agent], at work, shows [screen] now, its words to hc moving with it.
  Future<void> shows(PulledAgent agent, String screen) async {
    _world.chats.terminals.screens[agent.agentId] = screen;
    _world.chats.terminals.status(agent.agentId, 'working', msg: 'on it');
  }

  /// [agent], at work, has its screen read, and writes [lines] before hc
  /// answers that read: the server took them by then.
  Future<void> writesAsItsScreenIsRead(
    PulledAgent agent,
    List<String> lines,
  ) => _writesAsRead(
    agent,
    lines,
    reads: (_) => true,
    act: () async =>
        _world.chats.terminals.status(agent.agentId, 'working', msg: 'on it'),
  );

  /// Pause all, pulled at [at], compacting large contexts first; [agent]
  /// writes [lines] as the first read of its screen for its turn's stop is
  /// asked, before hc answers it: the server took them by then.
  Future<void> pullAtAsItsTurnIsToStop(
    PulledAgent agent,
    DateTime at, {
    required List<String> writing,
  }) => _writesAsRead(
    agent,
    writing,
    reads: (record) => record.openPause?.cutting ?? false,
    act: () => pullAt(at, compactFirst: true),
  );

  /// [agent] writes [lines] as its screen is read once its record [reads]
  /// so, after [act], before hc answers that read.
  Future<void> _writesAsRead(
    PulledAgent agent,
    List<String> lines, {
    required bool Function(m.AgentRecord record) reads,
    required Future<void> Function() act,
  }) async {
    final asked = Completer<void>();
    final answered = Completer<void>();
    _world.chats.terminals.answeringRead = (terminal) {
      if (terminal != agent.agentId ||
          !reads(_world.chats.agents.recordOf(agent.chatId)!)) {
        return null;
      }
      if (!asked.isCompleted) asked.complete();
      return answered.future;
    };
    await act();
    await until(() => asked.isCompleted, what: 'its screen read');
    await writes(agent, lines);
    await _world.readThrough(agent.chatId, agent.path);
    _world.chats.terminals.answeringRead = null;
    answered.complete();
  }

  /// Whether [agent] was stopped once it took all it was told so far, and
  /// the step it's on was read by it: that read asks hc for its screen, which
  /// hc answers in the order it's asked, then the transcript for what its
  /// turn was asked, so two more reads of both come after its answer.
  Future<bool> stopped(PulledAgent agent) async {
    await _world.readThrough(agent.chatId, agent.path);
    bool marked() =>
        _world.chats.agents.recordOf(agent.chatId)?.openPause?.marked ?? true;
    for (var read = 0; read < 2; read++) {
      await _settled(agent);
      if (marked()) return true;
      await _world.chats.list.readToEnd(agent.chatId);
      await _world.chats.agents.screen(agent.agentId);
      await _world.chats.list.transcripts.askedInTurn(agent.chatId);
    }
    await _settled(agent);
    return marked();
  }

  /// [agent]'s chat's row, once it reads as [reads] wants.
  Future<ChatListRow> rowOf(
    PulledAgent agent,
    bool Function(ChatListRow row) reads,
  ) async {
    await rowRead(_world.chats.list, agent.chatId, reads);
    return _world.chats.list.rowOf(agent.chatId)!;
  }

  /// Each row of [agent]'s chat that's told as [act] goes on.
  Future<List<ChatListRow>> rowsAs(
    PulledAgent agent,
    Future<void> Function() act,
  ) async {
    final rows = <ChatListRow>[];
    final told = _world.chats.list.changes.listen((event) {
      if (event.row case final row? when row.chatId == agent.chatId)
        rows.add(row);
    });
    try {
      await act();
    } finally {
      await told.cancel();
    }
    return rows;
  }

  /// Whether Pause all's agents come back by themselves once this PC
  /// restarts.
  Future<void> resumesAfterRestart(bool on) =>
      _world.pauses.setResumesAfterRestart(on);

  /// Pause all, pulled at [at], each agent's terminal slow to end: they're
  /// stopping still once [agent]'s was told to.
  Future<void> pullStopping(PulledAgent agent, DateTime at) async {
    _world.chats.terminals.killsHang = true;
    await pullAt(at);
    await _recordReads(
      agent,
      (record) => record.openPause?.marked ?? false,
      what: 'its mark',
    );
  }

  /// Waits until [agent]'s record knows hc lost its terminal, its transcript
  /// not read since.
  Future<void> untilLostUnread(PulledAgent agent) => _recordReads(
    agent,
    (record) => switch (record.latestTerminal) {
      final it? => !it.live && it.lossUnread,
      null => false,
    },
    what: 'its loss, unread',
  );

  /// What Pause all's sheet is told as it opens now.
  Future<PauseAllTold> sheetNow() => _world.pauses.watchAll().first;

  /// Where [agent]'s record stands.
  m.AgentStand? standOf(PulledAgent agent) =>
      _world.chats.agents.recordOf(agent.chatId)?.stand;

  /// When [agent] was paused.
  DateTime? pausedAtOf(PulledAgent agent) =>
      _world.chats.agents.recordOf(agent.chatId)?.pausedAt;

  /// Waits until [agent] is paused, and what its terminal ended is read.
  Future<void> untilPaused(PulledAgent agent) => _recordReads(
    agent,
    (record) =>
        record.stand is m.Paused &&
        !(record.latestTerminal?.lossUnread ?? false),
    what: 'its pause',
  );

  /// Waits until [agent]'s record reads as [reads] wants, and fails naming
  /// [what] once it's too late, where the service's own `until` only returns.
  Future<void> _recordReads(
    PulledAgent agent,
    bool Function(m.AgentRecord record) reads, {
    required String what,
  }) => until(() {
    final record = _world.chats.agents.recordOf(agent.chatId);
    return record != null && reads(record);
  }, what: what);

  /// Your Pause of [agent]'s chat alone, or your Pause now, under way.
  Future<void> pause(PulledAgent agent, {bool now = false}) =>
      _world.pauses.begin(agent.chatId, now: now);

  /// Your Resume all, and the chats it answers it brings back.
  Future<List<int>> resumeAll() => _world.pauses.resumeAll();

  /// Your Resume of [agent]'s chat alone.
  Future<void> resume(PulledAgent agent) =>
      _world.chats.agents.resume(agent.chatId);

  /// Your message [text] to [agent]'s chat, or that of [from]'s agent.
  Future<void> write(
    PulledAgent agent,
    String text, {
    PulledAgent? from,
    List<ChatImage> images = const [],
  }) => _world.chats.agents.sendToChat(
    agent.chatId,
    text,
    caller: from?.agentId,
    images: images,
  );

  /// Your ↑ in the composer of [agent]'s chat, its box empty: Claude's queue,
  /// [queue], comes out whole, [then] what comes before hc answers, and what
  /// goes in again is queued as it's typed. Done once the rest is back in.
  Future<List<PulledMessage>> pressUp(
    PulledAgent agent, {
    required List<String> queue,
    required Future<void> Function() then,
  }) async {
    final terminals = _world.chats.terminals;
    terminals
      ..screens[agent.agentId] = claudeScreen(
        'Press up to edit queued messages',
      )
      ..answeringSend = ((terminal, text) => terminal == agent.agentId
          ? writes(agent, [claudeEnqueue(text, _world.clock.now())])
          : null)
      ..onKeys = ((terminal, keys) async {
        if (terminal != agent.agentId || keys.first != 'up') return;
        await writes(agent, [
          for (final message in queue)
            claudePopAll(message, _world.clock.now()),
        ]);
        await then();
      });
    final back = await QueuePulls(
      agents: _world.chats.agents,
      transcripts: _world.chats.transcripts,
    ).pullOf(agent.chatId);
    await _world.chats.agents.pulling(agent.agentId, () async {});
    return back;
  }

  /// Your Compact now on [agent]'s chat, as its menu asks it.
  Future<void> compact(PulledAgent agent) => _world.compact(agent.chatId);

  /// Compact now on [agent]'s chat, its `/compact` in and its agent on it.
  Future<void> compactsNow(PulledAgent agent) async {
    await _world.chats.agents.ask(agent.chatId, const m.CompactNow());
    await compacts(agent);
  }

  /// [agent]'s terminal names the session it was resumed on, as its
  /// SessionStart hook does as it starts.
  Future<void> namesItsSession(PulledAgent agent) => _world.chats.labelSession(
    agent.agentId,
    sessionId: agent.path.split('/').last.replaceFirst('.jsonl', ''),
    path: agent.path,
    source: 'resume',
  );

  /// Waits for [agent]'s `/compact`, which it then works on.
  Future<void> compacts(PulledAgent agent) async {
    await until(
      () => _world.typedInto(agent.agentId).contains('/compact'),
      what: 'its `/compact` typed',
    );
    await _world.status(agent.agentId, 'working');
  }

  /// [agent]'s compaction is done, and it rests: its [lines], when given, in
  /// its transcript, which its terminal's hook names as it's compacted.
  Future<void> compacted(
    PulledAgent agent, {
    List<String> lines = const [],
  }) async {
    if (lines.isNotEmpty) {
      await _world.chats.labelSession(
        agent.agentId,
        sessionId: agent.path.split('/').last.replaceFirst('.jsonl', ''),
        path: agent.path,
        source: 'compact',
      );
      await writes(agent, lines);
    }
    await _world.status(agent.agentId, 'idle');
  }

  /// Waits until [agent]'s stop key was pressed, which stops its turn, its
  /// transcript saying so in [lines], and it rests.
  Future<void> turnStops(
    PulledAgent agent, {
    required List<String> lines,
  }) async {
    await keyPressed(agent, count: 1);
    await writes(agent, lines);
    await _world.readThrough(agent.chatId, agent.path);
    await _settled(agent);
    await _world.status(agent.agentId, 'idle');
  }

  /// hc says its agents work on through their stop key, for all its watch,
  /// as while one's queue begins its next turn at once.
  void worksOnThroughItsKey() {
    final watched = Completer<String>();
    addTearDown(() => watched.complete('still_working'));
    _world.chats.terminals.answeringInterrupt = (_) => watched.future;
  }

  /// hc says nothing of what's typed from now on, for all its watch, the
  /// next server's too (S761).
  void answersNoTyping() {
    final watched = Completer<void>();
    addTearDown(watched.complete);
    _world.chats.terminals.answeringSend = (_, _) => watched.future;
  }

  /// [agent]'s new terminal rests, and the line its record owes it is being
  /// typed there (S761).
  Future<void> untilTelling(PulledAgent agent) async {
    await _world.status(_world.latestTerminalOf(agent.chatId), 'idle');
    await _recordReads(
      agent,
      (record) => record.openMove?.step == m.MoveStep.typing,
      what: 'its line being typed',
    );
  }

  /// Waits until [agent]'s pause is to stop its turn for it to compact, and
  /// the server took all it was told by then.
  Future<void> toCompactInItsTurn(PulledAgent agent) async {
    await _recordReads(
      agent,
      (record) => record.openPause?.cutting ?? false,
      what: 'its turn\'s stop',
    );
    await _world.readThrough(agent.chatId, agent.path);
    await _settled(agent);
  }

  /// Waits until [agent]'s stop key was pressed [count] times.
  Future<void> keyPressed(PulledAgent agent, {required int count}) => until(
    () => stopKeys(agent) == count,
    what: 'its stop key pressed',
  );

  /// How many times [agent]'s stop key was pressed: hc's interrupt, or
  /// Grok's Ctrl+C.
  int stopKeys(PulledAgent agent) => _world.chats.core.calls
      .where(
        (call) =>
            call.$2['terminal'] == agent.agentId &&
            switch (call) {
              ('terminal.interrupt', _) => true,
              ('terminal.keys', {'keys': ['ctrl+c']}) => true,
              _ => false,
            },
      )
      .length;

  /// How many times [agent]'s stop key was pressed, once the server had the
  /// time to press it: it reads that turn's calls first.
  Future<int> stopKeysInTime(PulledAgent agent) async {
    await stopped(agent);
    for (var read = 0; read < 3; read++) {
      await _world.chats.transcripts.callsAtEnd(agent.chatId);
      await _settled(agent);
    }
    return stopKeys(agent);
  }

  /// What waits for [agent] in its chat, as it shows it.
  List<String?> waitingIn(PulledAgent agent) => [
    for (final item in heldIn(agent)) item.text,
  ];

  /// [agent]'s program ends by itself, failing.
  void crashes(PulledAgent agent) =>
      _world.chats.terminals.exit(agent.agentId, exitCode: 1);

  /// What stands Not sent in [agent]'s chat, once something does: its words,
  /// and why.
  Future<(String?, String?)> notSentIn(PulledAgent agent) async {
    ChatItem? notSent() => _world.chats.agents
        .heldOf(agent.chatId)
        .where((item) => item.notSent != null)
        .firstOrNull;
    await until(() => notSent() != null, what: 'a message Not sent');
    return (notSent()!.text, notSent()!.notSent);
  }

  /// The items that Ruddr holds for [agent] in its chat.
  List<ChatItem> heldIn(PulledAgent agent) =>
      _world.chats.agents.heldOf(agent.chatId);

  /// Waits until the chat shows [text] in Claude's own queue.
  Future<void> untilQueued(PulledAgent agent, String text) async {
    final seen = _world.chats.streams
        .watch(agent.chatId)
        .expand((event) => event.items ?? const <ChatItem>[])
        .firstWhere(
          (item) => item.queued && item.held != true && item.text == text,
        );
    await untilDone(seen, 'Claude to queue $text');
  }

  /// Waits until [agent]'s record has a message in Claude's own queue, whoever
  /// wrote it.
  Future<void> untilOneQueues(PulledAgent agent) => _recordReads(
    agent,
    (record) => record.liveAsks.any((ask) => ask.waiting),
    what: 'a message in its queue',
  );

  /// Waits until [agent]'s record has a message it was typed as taken, whoever
  /// wrote it.
  Future<void> untilOneTaken(PulledAgent agent) => _recordReads(
    agent,
    (record) => record.asks.any((ask) => ask.takenAt != null),
    what: 'a message it took',
  );

  /// Waits until [count] messages were typed into [agent]'s terminal.
  Future<void> typedInto(PulledAgent agent, {required int count}) => until(
    () => _world.typedInto(agent.agentId).length >= count,
    what: 'what goes in',
  );

  /// What [agent]'s next terminal, its [runs]th, is told as it rests there,
  /// at least [count] of it, Ruddr's line as its words.
  Future<List<String>> toldBack(
    PulledAgent agent, {
    required int count,
    int runs = 2,
  }) async {
    final back = await backUp(agent, runs: runs);
    return told(back, count: count);
  }

  /// What [agent]'s next terminal, its [runs]th, is told as it rests there, at
  /// least [count] of it, once nothing waits for it any more.
  Future<List<String>> toldAllBack(
    PulledAgent agent, {
    required int count,
    required int runs,
  }) async {
    final back = await backUp(agent, runs: runs);
    await told(back, count: count);
    await until(
      () => _world.chats.agents.waitingCount(agent.chatId) == 0,
      what: 'all that waited typed',
    );
    return told(back, count: count);
  }

  /// How many times hc was asked to run [agent], once its record took all it
  /// was told so far.
  Future<int> runsInTime(PulledAgent agent) async {
    await _settled(agent);
    await pumpEventQueue();
    return _world.runsFor(agent.chatId).length;
  }

  /// The chats hc was asked to run an agent for since its first [calls]
  /// calls, in order.
  List<int> ranSince(int calls) => [
    for (final (method, params) in _world.chats.core.calls.skip(calls))
      if (method == 'terminal.run')
        int.parse((params['labels']! as Map)['ruddr.chat']! as String),
  ];

  /// How many calls hc was asked so far.
  int get calls => _world.chats.core.calls.length;

  /// Moves the clock to each try of [agent]'s way back from a restart, as it
  /// comes due, until hc is asked to run it again.
  Future<void> triedBack(PulledAgent agent) => until(() {
    final open = _world.chats.agents.recordOf(agent.chatId)?.openInterruption;
    if (open?.interruption.nextTryAt case final at?
        when at.isAfter(_world.clock.now())) {
      moveTo(at);
    }
    return _world.runsFor(agent.chatId).length > 1;
  }, what: 'its try');

  /// The lines of pauses in [agent]'s chat, once its record took all it was
  /// told so far, and at least [count] of them are in.
  Future<List<ChatItem>> pauseLinesOf(
    PulledAgent agent, {
    int count = 0,
  }) async {
    await _settled(agent);
    await until(
      () => _world.chats.agents.pauseLinesOf(agent.chatId).length >= count,
      what: 'its lines',
    );
    return _world.chats.agents.pauseLinesOf(agent.chatId);
  }

  /// What `ruddr agent ls` calls [agent]'s state.
  String listedAs(PulledAgent agent) => _world.chats.team.standOf(
    _world.chats.agents.chat(agent.chatId)!,
  );

  /// [agent] on its next terminal, its [runs]th, up and at rest there.
  Future<PulledAgent> backUp(PulledAgent agent, {int runs = 2}) async {
    await until(
      () => _world.runsFor(agent.chatId).length == runs,
      what: 'its resume',
    );
    final back = _world.latestTerminalOf(agent.chatId);
    await _world.status(back, 'idle');
    return (agentId: back, chatId: agent.chatId, path: agent.path);
  }

  /// What was typed into [agent]'s terminal, at least [count] of it, once it
  /// took all it was told so far, Ruddr's line as its words.
  Future<List<String>> told(PulledAgent agent, {required int count}) async {
    await until(
      () => _world.typedInto(agent.agentId).length >= count,
      what: 'what it\'s told',
    );
    await _settled(agent);
    return [
      for (final text in _world.typedInto(agent.agentId))
        resumeLineIn(text) ?? text,
    ];
  }

  /// Why each compaction of [agent]'s chat ran, as its lines say it, oldest
  /// first.
  Future<List<CompactionCause>> compactionsOf(PulledAgent agent) async {
    final rows = await Compaction.db.find(
      _builder.build(),
      where: (t) => t.chatId.equals(agent.chatId),
      orderBy: (t) => t.id,
    );
    return [for (final row in rows) row.cause];
  }

  /// Waits until [agent] has its next terminal, which tells nothing yet
  /// (S700).
  Future<void> untilJoining(PulledAgent agent) => _recordReads(
    agent,
    (record) => record.stand is m.Moving && record.liveTerminal != null,
    what: 'its new terminal',
  );

  /// Waits until [agent] runs in its latest terminal, its way back over
  /// (S700).
  Future<void> untilBack(PulledAgent agent) =>
      until(() => standOf(agent) is m.Running, what: 'its agent back');

  /// A move of the rules alone, through [agent]'s record's own queue:
  /// whatever it was told before is taken by then.
  Future<void> _settled(PulledAgent agent) =>
      _world.chats.agents.ask(agent.chatId, const m.TeamMoved());
}
