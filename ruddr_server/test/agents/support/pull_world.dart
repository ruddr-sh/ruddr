import 'package:ruddr_server/src/agents/queue_pulls.dart';
import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart' show addTearDown;

import '../../chats/support/chat_world.dart';
import '../../chats/support/compaction_world.dart' show claudePrompt;
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../transcripts/support/fixtures.dart';
import '../../transcripts/support/held_reads.dart';
import 'fleet_shows.dart';

/// A chat whose agent works on a fake core, for a pull of its queue (S57):
/// its transcript at [path], begun with your prompt, and its pulls. What
/// its screen shows and what Up writes are each test's own.
final class PullWorld {
  PullWorld._(this.chats, this.agent, this.path, this.pulls, this.reads);

  /// Starts the chat services, launches an agent of [kind], working, so
  /// drawing its screen again and again, its transcript labelled; its pulls
  /// count a message unaccounted for [accountWait] after Up as pulled. Your
  /// messages' images are kept by
  /// [images], and one with images holds the agent's lane for [pasteHold]
  /// at most (L103). What Ruddr typed is what its service typed, or
  /// [typedByRuddr] when given (S220); its service's clock is [now], else
  /// the system's. With [holdsReads], [reads] holds what its tail reads.
  static Future<PullWorld> start(
    TestSessionBuilder sessionBuilder, {
    AgentKind kind = AgentKind.claude,
    Duration accountWait = const Duration(seconds: 2),
    ChatImages? images,
    Duration pasteHold = const Duration(seconds: 10),
    bool Function(
      int chatId,
      String words,
      DateTime at,
      TranscriptPlace place, {
      bool asWritten,
    })?
    typedByRuddr,
    DateTime Function()? now,
    bool holdsReads = false,
  }) async {
    final path = '${(await scratchFolder()).path}/pull.jsonl';
    final reads = HeldReads(path);
    Future<ChatWorld> started() => ChatWorld.start(
      sessionBuilder,
      images: images,
      pasteHold: pasteHold,
      typedByRuddr: typedByRuddr,
      now: now,
    );
    final chats = await (holdsReads ? reads.run(started) : started());
    addTearDown(reads.release);
    final agent = await chats.launch(kind: kind);
    await statusShown(chats.agents, chats.terminals, agent.id, 'working');
    chats.terminals.drawing[agent.id] = 0;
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
      reads,
    );
  }

  final ChatWorld chats;
  final AgentView agent;
  final String path;
  final QueuePulls pulls;

  /// What the chat's tail reads of its transcript, for one started holding
  /// them ([start]).
  final HeldReads reads;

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
