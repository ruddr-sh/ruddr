import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show isTypedNote;

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../team/support/team_support.dart';
import 'decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const _window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// A chat with shell/p1 open, what you write its agent while that can't take it,
/// and what goes into that agent once it can (S967): mechanics alone.
final class WrittenChat {
  WrittenChat._(this._sessions, this._world, this._agent, this._decision)
    : _agentId = _agent.agent.id;

  /// A chat on [kind] in [world], its agent at rest.
  static Future<WrittenChat> atRest(
    TestSessionBuilder sessions,
    DecisionWorld world,
    AgentKind kind,
  ) async => on(sessions, world, await coordinatorIn(world.chats, kind: kind));

  /// A chat on [kind] in [world], its agent yet to give its first word.
  static Future<WrittenChat> starting(
    TestSessionBuilder sessions,
    DecisionWorld world,
    AgentKind kind,
  ) async {
    final agent = await world.chats.launch(kind: kind);
    return on(sessions, world, (
      agent: agent,
      chatId: agent.chatId,
      token: tokenOf(world.chats.core, agent.chatId),
    ));
  }

  /// The chat of [agent] in [world], with shell/p1 open on it.
  static Future<WrittenChat> on(
    TestSessionBuilder sessions,
    DecisionWorld world,
    Teammate agent,
  ) async {
    await world.decisions.open(
      agent.token,
      topic: 'shell',
      kind: DecisionKind.one,
      waits: true,
      markdown: _window,
    );
    final decision = (await Decision.db.find(
      sessions.build(),
      where: (t) => t.chatId.equals(agent.chatId),
    )).single;
    return WrittenChat._(sessions, world, agent, decision.id!);
  }

  final TestSessionBuilder _sessions;
  final Teammate _agent;
  final int _decision;

  /// The server's, or the one's that started after it ([serverRestarts]).
  DecisionWorld _world;

  /// Its agent's terminal: another once it came back ([comesBack]).
  String _agentId;

  /// How much hc was asked to type into it before it took any ([takesAgain]).
  var _refused = 0;

  int get _chatId => _agent.chatId;

  /// What hc was asked to type into its agent, but what it refused, in order: a
  /// message as it is, and each of your notes by its words.
  List<String> get typed => [
    for (final text in _world.typedInto(_agentId).skip(_refused))
      if (isTypedNote(text))
        for (final note in RegExp('· “(.+?)”').allMatches(text)) note[1]!
      else
        text,
  ];

  // What keeps its agent from taking what you write.

  /// Its agent asks you something, on a card.
  Future<void> asksYou() async {
    _world.chats.terminals.status(_agentId, 'blocked');
    await _world.chats.agents.until(
      _chatId,
      (record) => record.waitsOnYou,
      timeout: hangAfter,
    );
  }

  /// You pause it.
  Future<void> paused() => _world.pause(
    _agent,
    session: '5e967a00-0000-4000-8000-${'$_chatId'.padLeft(12, '0')}',
  );

  /// hc refuses all it's asked to type.
  void refused() => _world.chats.terminals.refuseSend = 'unavailable';

  // What you write.

  /// You note [words] on shell/p1's A.
  Future<void> notes(String words) =>
      _world.decisions.note(_decision, version: 1, pin: 'A', text: words);

  /// You note [words] on shell/p1's A, and hc refuses them.
  Future<void> notesRefused(String words) async {
    final before = _world.typedInto(_agentId).length;
    await notes(words);
    await until(
      () =>
          _world.typedInto(_agentId).length > before &&
          !_world.decisions.typingInto(_chatId),
      what: 'hc refusing the note',
    );
  }

  /// You send it [words].
  Future<void> sends(String words) =>
      _world.chats.agents.sendToChat(_chatId, words);

  // What lets its agent take it.

  /// Its agent is idle: it comes to rest, or its card was answered.
  void rests() => _world.chats.terminals.status(_agentId, 'idle');

  /// Its agent works on: its card was answered.
  void worksOn() => _world.chats.terminals.status(_agentId, 'working');

  /// Its paused agent comes back, at rest.
  Future<void> comesBack() async =>
      _agentId = (await _world.readyBack(_chatId)).id;

  /// Its paused agent comes back, yet to give its first word.
  Future<void> startsBack() async =>
      _agentId = (await _world.chats.cameBack(_chatId)).id;

  /// hc takes what it's asked to type again, its agent at rest.
  void takesAgain() {
    _refused = _world.typedInto(_agentId).length;
    _world.chats.terminals.refuseSend = null;
    rests();
  }

  /// The server stops, and starts again on what it kept.
  Future<void> serverRestarts() async {
    // As the server's stop, which ends them side by side.
    await Future.wait([_world.decisions.close(), _world.chats.close()]);
    _world = await DecisionWorld.start(
      _sessions,
      typesNotes: true,
      core: _world.chats.core,
      terminals: _world.chats.terminals,
      directory: _world.directory,
    );
  }

  /// Waits until its agent, at rest, was found taking nothing by the server, or
  /// something was typed into it.
  Future<void> tried() => until(() {
    final record = _world.chats.agents.recordOf(_chatId);
    return typed.isNotEmpty ||
        (!record!.waitsOnYou &&
            record.batches.any((it) => it.phase == m.BatchPhase.waiting));
  }, what: 'what waits tried');

  /// What went into its agent, in order, once [count] of yours are in: all that
  /// did before one more message, sent then, which what goes in twice precedes.
  Future<List<String>> wentIn(int count) async {
    await until(() => typed.length >= count, what: '$count of yours in');
    const last = 'And that is all.';
    await sends(last);
    await until(() => typed.contains(last), what: 'the last message in');
    return typed.takeWhile((words) => words != last).toList();
  }
}
