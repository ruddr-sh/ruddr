import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/shell/chat_composer.dart';
import 'package:ruddr_flutter/src/shell/context_donut.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import 'app.dart';
import 'builds.dart';
import 'large_team.dart' show largeTeamAt, tellChat, workingFaces;
import 'motion.dart';
import 'phone.dart' show setPhoneDrawingSize, setWindowSize;

/// A chat at rest whose news came three hours before the window shows it,
/// archived at [archivedAt], if at all.
Chat chatAtRest(int id, {required String name, DateTime? archivedAt}) {
  final at = largeTeamAt.subtract(const Duration(hours: 3));
  return Chat(
    id: ChatId(id),
    name: name,
    project: 'atlas',
    projectId: const ProjectId(1),
    agentId: archivedAt == null ? 't$id' : null,
    latest: 'Reads the brief',
    latestAt: at,
    newsAt: at,
    seed: 'rest$id',
    archivedAt: archivedAt,
  );
}

/// [chatAtRest]'s chat at work on a turn since a minute before the window
/// shows it, its latest line as old, its step [step].
Chat chatAtWork(int id, {required String name, required LiveStep step}) =>
    chatAtRest(id, name: name).copyWith(
      state: AgentState.working,
      machineAtWork: true,
      turnSince: largeTeamAt.subtract(const Duration(minutes: 1)),
      latestAt: largeTeamAt.subtract(const Duration(minutes: 1)),
      step: step,
    );

/// When a thing [seconds] after the window shows its chats comes.
DateTime after(int seconds) => largeTeamAt.add(Duration(seconds: seconds));

/// Your question [n] and its agent's reply to it, two minutes a pair, the
/// twentieth's a minute before the last hour's end.
List<ThreadItem> exchange(int n) => [
  YourMessage(
    id: 'q$n',
    at: largeTeamAt.subtract(Duration(minutes: 100 - n * 2)),
    text: 'Question $n',
  ),
  AgentMessage(
    id: 'r$n',
    at: largeTeamAt.subtract(Duration(minutes: 99 - n * 2)),
    text:
        'Reply $n: the filters stand under the field, and each keeps its '
        'place as you type.',
  ),
];

/// The agent's call [n] of the turn it works on, of [command].
ToolCall callOf(int n, String command, {bool running = false}) => ToolCall(
  id: 'c$n',
  at: largeTeamAt.subtract(Duration(seconds: 50 - n)),
  name: 'Bash',
  summary: command,
  callId: 'c$n',
  running: running,
);

/// The parts of an open chat's view that built while [during] ran, each
/// once: a message by its first words, up to its colon, and the live line by
/// whatever built in it but its face that moves, as each of its lines builds
/// on its own (A765).
Future<Set<String>> partsBuilt(Future<void> Function() during) async {
  late final List<Widget> built;
  Future<void> watched() async => built = await builtOf<Widget>(during);
  final line = find.byType(LiveLine);
  var inLine = 0;
  if (line.evaluate().isEmpty) {
    await watched();
  } else {
    // It goes with its agent's turn.
    final work = await workUnder(
      line,
      watched,
      apart: workingFaces,
      goes: true,
    );
    inLine = work.built;
  }
  return {
    for (final widget in built)
      ?switch (widget) {
        ThreadView() => 'the thread',
        BubbleView(:final bubble) => switch (bubble.blocks.last) {
          YourMessage(:final text) ||
          AgentMessage(:final text) => text.split(':').first,
          _ => 'a message',
        },
        InfoRun() => 'the run',
        LiveLine() => 'the live line',
        AttentionPiece() => 'the card',
        ChatComposer() => 'the composer',
        ContextDonut() => 'the donut',
        _ => null,
      },
    if (inLine > 0) 'the live line',
  };
}

/// Shows [chats] on the desktop, [open] open, their threads [threads].
Future<FakeBackend> openOn(
  WidgetTester tester,
  List<Chat> chats, {
  required ChatId open,
  Map<ChatId, List<ThreadItem>> threads = const {},
}) async {
  setWindowSize(tester, const Size(1600, 1000));
  final backend = FakeBackend(chats: chats, threads: threads);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(largeTeamAt),
  );
  await showChat(tester, open);
  await tester.pump(motionLimit);
  return backend;
}

/// Shows [chats] on the phone, [open] open, their threads [threads].
Future<FakeBackend> openOnPhone(
  WidgetTester tester,
  List<Chat> chats, {
  required ChatId open,
  Map<ChatId, List<ThreadItem>> threads = const {},
}) async {
  setPhoneDrawingSize(tester);
  final backend = FakeBackend(chats: chats, threads: threads);
  await pumpApp(tester, backend: backend, clock: drawingClock(largeTeamAt));
  await showChat(tester, open);
  await tester.pump(motionLimit);
  return backend;
}

/// Tells of [chat]'s latest line, [line], as its row says it.
Future<void> tellLine(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  String line,
) => tellChat(
  tester,
  backend,
  chat,
  (chat) => chat.copyWith(latest: line, latestAt: after(1)),
);

/// Tells of the step of [chat]'s agent, in its [words].
Future<void> tellStep(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  String words,
) => tellChat(
  tester,
  backend,
  chat,
  (chat) => chat.copyWith(step: StepWords(words)),
);

/// Tells of [call], which [chat]'s agent runs now: its item, then its step.
Future<void> tellCall(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  ToolCall call,
) {
  backend.write(chat, [call]);
  return tellChat(
    tester,
    backend,
    chat,
    (chat) => chat.copyWith(step: StepCall(call)),
  );
}

/// Tells of [text], which [chat]'s agent writes.
Future<void> tellMessage(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  String text,
) {
  backend.write(chat, [
    AgentMessage(id: 'said:$text', at: after(1), text: text),
  ]);
  return deliver(tester);
}

/// Lets what the window was told come in, whole.
Future<void> letItCome(WidgetTester tester) async {
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
}
