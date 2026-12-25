import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentKind, ChatListRow;
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeLineIn;

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'fake_clock.dart';
import 'pause_chats.dart' show holdNoChat;
import 'resume_world.dart';

/// An agent a pull meets: its terminal, its chat and its transcript.
typedef PulledAgent = ({String agentId, int chatId, String path});

/// The chats' services as pauses run them on a clock of the test's (S699),
/// for where an agent stands at a pull and how it comes back: mechanics
/// alone, each scenario's times, lines and screens its own.
final class PullWorld {
  PullWorld._(this._builder, this._world);

  final TestSessionBuilder _builder;
  ResumeWorld _world;

  /// A server at [at], its pauses started, no chat of an earlier scenario
  /// held, its terminals made from then on.
  static Future<PullWorld> start(
    TestSessionBuilder builder, {
    required DateTime at,
  }) async {
    await holdNoChat(builder);
    final world = await ResumeWorld.start(builder, clock: FakeClock(at));
    world.chats.terminals.createdAt = at;
    await world.pauses.start();
    return PullWorld._(builder, world);
  }

  /// Stops the server and starts it again on the same core and clock.
  Future<void> restart() async {
    await _world.close();
    _world = await ResumeWorld.start(
      _builder,
      clock: _world.clock,
      core: _world.chats.core,
      terminals: _world.chats.terminals,
    );
    await _world.pauses.start();
  }

  void moveTo(DateTime at) => _world.clock.moveTo(at);

  /// A [kind] chat of [session] at work in the turn [lines] opens, its
  /// screen reading [screen], and its own words to hc [words] when given.
  Future<PulledAgent> inTurn(
    String session, {
    required List<String> lines,
    AgentKind kind = AgentKind.claude,
    String screen = '',
    String? words,
  }) async {
    final agent = await _world.idleAgent(session, kind: kind);
    _world.chats.terminals.screens[agent.agentId] = screen;
    await _world.writes(agent.path, lines);
    await _world.status(agent.agentId, 'working', msg: words);
    await _recordReads(
      agent,
      (record) => record.liveTerminal?.inTurn ?? false,
      what: 'its turn in its record',
    );
    await _world.readThrough(agent.chatId, agent.path);
    return agent;
  }

  /// A [kind] chat of [session] at rest after the turn [lines] hold, with
  /// as many commands left running as [leftRunning].
  Future<PulledAgent> atRest(
    String session, {
    required List<String> lines,
    AgentKind kind = AgentKind.claude,
    int leftRunning = 0,
  }) async {
    final agent = await _world.idleAgent(session, kind: kind);
    await _world.writes(agent.path, lines);
    await _world.readThrough(agent.chatId, agent.path);
    await _recordReads(
      agent,
      (record) => switch (record.liveTerminal) {
        final it? => it.tasks.length == leftRunning && !it.inTurn,
        null => false,
      },
      what: 'its rest in its record',
    );
    return agent;
  }

  /// Pause all, pulled at [at].
  Future<void> pullAt(DateTime at) async {
    moveTo(at);
    await _world.pauses.pauseAll();
  }

  /// [agent], at work, tells hc [words] of what it does now.
  Future<void> says(PulledAgent agent, String words) async {
    _world.chats.terminals.status(agent.agentId, 'working', msg: words);
  }

  /// [agent] writes [lines] in its transcript.
  Future<void> writes(PulledAgent agent, List<String> lines) =>
      _world.writes(agent.path, lines);

  /// [agent], at work, shows [screen] now, its words to hc moving with it.
  Future<void> shows(PulledAgent agent, String screen) async {
    _world.chats.terminals.screens[agent.agentId] = screen;
    _world.chats.terminals.status(agent.agentId, 'working', msg: 'on it');
  }

  /// Whether [agent] was stopped once it took all it was told so far, and
  /// the step it's on was read by it: that read asks hc for its screen last,
  /// which hc answers in the order it's asked, so two more reads of it come
  /// after its answer.
  Future<bool> stopped(PulledAgent agent) async {
    await _world.readThrough(agent.chatId, agent.path);
    bool marked() =>
        _world.chats.agents.recordOf(agent.chatId)?.openPause?.marked ?? true;
    for (var read = 0; read < 2; read++) {
      await _settled(agent);
      if (marked()) return true;
      await _world.chats.list.readToEnd(agent.chatId);
      await _world.chats.agents.screen(agent.agentId);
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

  /// Your Pause of [agent]'s chat alone, under way.
  Future<void> pause(PulledAgent agent) => _world.pauses.begin(agent.chatId);

  Future<void> resumeAll() => _world.pauses.resumeAll();

  /// Your Resume of [agent]'s chat alone.
  Future<void> resume(PulledAgent agent) =>
      _world.chats.agents.resume(agent.chatId);

  /// Your message [text] to [agent]'s chat, or that of [from]'s agent.
  Future<void> write(PulledAgent agent, String text, {PulledAgent? from}) =>
      _world.chats.agents.sendToChat(agent.chatId, text, caller: from?.agentId);

  /// Compact now on [agent]'s chat, its `/compact` in and its agent on it.
  Future<void> compactsNow(PulledAgent agent) async {
    await _world.chats.agents.ask(agent.chatId, const m.CompactNow());
    await until(
      () => _world.typedInto(agent.agentId).contains('/compact'),
      what: 'its `/compact` typed',
    );
    await _world.status(agent.agentId, 'working');
  }

  /// What waits for [agent] in its chat, as it shows it.
  List<String?> waitingIn(PulledAgent agent) => [
    for (final item in _world.chats.agents.heldOf(agent.chatId)) item.text,
  ];

  /// Waits until [count] messages were typed into [agent]'s terminal.
  Future<void> typedInto(PulledAgent agent, {required int count}) => until(
    () => _world.typedInto(agent.agentId).length >= count,
    what: 'what goes in',
  );

  /// What [agent]'s next terminal is told as it rests there, at least
  /// [count] of it, Ruddr's line as its words.
  Future<List<String>> toldBack(PulledAgent agent, {required int count}) async {
    await until(
      () => _world.runsFor(agent.chatId).length == 2,
      what: 'its resume',
    );
    final back = _world.latestTerminalOf(agent.chatId);
    await _world.status(back, 'idle');
    await until(
      () => _world.typedInto(back).length >= count,
      what: 'what it\'s told',
    );
    await _settled(agent);
    return [
      for (final text in _world.typedInto(back)) resumeLineIn(text) ?? text,
    ];
  }

  /// A move of the rules alone, through [agent]'s record's own queue:
  /// whatever it was told before is taken by then.
  Future<void> _settled(PulledAgent agent) =>
      _world.chats.agents.ask(agent.chatId, const m.TeamMoved());
}
