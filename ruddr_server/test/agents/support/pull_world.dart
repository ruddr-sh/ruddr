import 'package:ruddr_server/src/agents/queue_pulls.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../../chats/support/chat_world.dart';
import '../../chats/support/compaction_world.dart' show claudePrompt;
import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart';

/// A chat whose agent works on a fake core, for a pull of its queue (S57):
/// its transcript at [path], begun with your prompt, and its pulls. What
/// its screen shows and what Up writes are each test's own.
final class PullWorld {
  PullWorld._(this.chats, this.agent, this.path, this.pulls);

  /// Starts the chat services, launches an agent of [kind], working, its
  /// transcript labelled; its pulls count a message unaccounted for
  /// [accountWait] after Up as pulled. Your messages' images are kept by
  /// [images], and one with images holds the agent's lane for [pasteHold]
  /// at most (L103).
  static Future<PullWorld> start(
    TestSessionBuilder sessionBuilder, {
    AgentKind kind = AgentKind.claude,
    Duration accountWait = const Duration(seconds: 2),
    ChatImages? images,
    Duration pasteHold = const Duration(seconds: 10),
  }) async {
    final chats = await ChatWorld.start(
      sessionBuilder,
      images: images,
      pasteHold: pasteHold,
    );
    final agent = await chats.launch(kind: kind);
    chats.terminals.status(agent.id, 'working');
    await until(
      () => chats.agents.agents[agent.id]?.status?.state == AgentState.working,
    );
    final path = '${(await scratchFolder()).path}/pull.jsonl';
    await writeLines(path, [
      claudePrompt('prompt', 'Run the long task.', DateTime.utc(2026, 11, 10)),
    ]);
    await chats.labelSession(agent.id, sessionId: 'pull', path: path);
    return PullWorld._(
      chats,
      agent,
      path,
      QueuePulls(
        agents: chats.agents,
        transcripts: chats.transcripts,
        accountWait: accountWait,
      ),
    );
  }

  final ChatWorld chats;
  final AgentView agent;
  final String path;
  final QueuePulls pulls;

  /// Shows Claude's input box holding [box] on the agent's screen.
  void showBox(String box) => chats.terminals.screens[agent.id] = claudeScreen(
    box,
  );

  /// What Claude writes to its transcript as Up goes in: [lines], appended
  /// before the keys call answers.
  void onUp(List<String> lines) {
    chats.terminals.onKeys = (terminal, keys) async {
      if (terminal == agent.id && keys.first == 'up') {
        await appendLines(path, lines);
      }
    };
  }

  /// Each keys call pressed in the agent's terminal, as its keys: `up
  /// ctrl+u backspace …`.
  List<String> get pressed => [
    for (final call in chats.terminals.pressed)
      if (call.startsWith('${agent.id} ')) call.substring(agent.id.length + 1),
  ];

  /// What hc typed into the agent, in order.
  List<String> get typed => [
    for (final (method, params) in chats.core.calls)
      if (method == 'terminal.send' && params['terminal'] == agent.id)
        params['text']! as String,
  ];
}

/// Claude's screen as hc reads it (S57's probe), its input box holding
/// [box]: `❯` and the box's first line between its two rules, each further
/// line indented, its status line under them. Claude's empty box shows
/// "Press up to edit queued messages" while messages are queued.
String claudeScreen(String box) {
  final [first, ...rest] = box.split('\n');
  return [
    '● Running the long task.',
    '',
    '─' * 40,
    '❯ $first',
    for (final line in rest) '  $line',
    '─' * 40,
    '  Haiku · command',
  ].join('\n');
}
