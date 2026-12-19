import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import 'app.dart';
import 'captures.dart' show setDesktopDrawingSize;
import 'fixtures.dart';
import 'phone.dart';

// A stopped agent's chat, as the return's captures (fidelity/return_test)
// and its card's Resume (shell/stop_resume_test) show it: Design pages'
// agent stopped at 14:30 on the pages' day, on the desktop and the phone.

/// A time on the pages' day, 6 November 2026.
DateTime at(int hour, int minute) => DateTime(2026, 11, 6, hour, minute);

/// Design pages' thread before its agent stopped: your ask and its word on
/// it.
final designPagesThread = <ThreadItem>[
  YourMessage(id: 'ask', at: at(14, 10), text: 'Draw the Projects view.'),
  AgentMessage(
    id: 'drawn',
    at: at(14, 26),
    text: 'The Projects view is drawn. Capturing it in both themes next.',
  ),
];

/// Design pages' agent, live in t3, stopped at 14:30 for [stop], its
/// screen showing [screen].
Chat designPagesStopped(AgentStop stop, {required String screen}) {
  final chat = ChatState.designPages;
  return Chat(
    id: chat.id,
    name: chat.name,
    project: chat.project,
    projectId: chat.projectId,
    palette: chat.palette,
    folder: chat.folder,
    seed: chat.seed,
    latest: chat.latest,
    latestAt: chat.latestAt,
    agentId: 't3',
    state: AgentState.stopped,
    stop: stop,
    word: 'stopped',
    since: at(14, 30),
    attention: screen,
  );
}

/// Every chat at rest, with Design pages as [designPages], on its thread,
/// on the server [server] makes, a [FakeBackend] unless given.
FakeBackend withDesignPages(
  Chat designPages, {
  FakeBackend Function(List<Chat> chats, Map<ChatId, List<ThreadItem>> threads)
      server =
      _server,
}) => server(
  [
    for (final chat in ChatState.atRest)
      chat.id == designPages.id ? designPages : chat,
  ],
  {ChatState.designPages.id: designPagesThread},
);

FakeBackend _server(List<Chat> chats, Map<ChatId, List<ThreadItem>> threads) =>
    FakeBackend(chats: chats, projects: Projects.all, threads: threads);

/// A server that took a stop's Resume and hasn't answered it yet: its
/// agent stays stopped meanwhile.
class SlowResume extends FakeBackend {
  SlowResume(List<Chat> chats, Map<ChatId, List<ThreadItem>> threads)
    : super(chats: chats, projects: Projects.all, threads: threads);

  @override
  Future<void> resume(ChatId chat) {
    resumes.add(chat);
    return Completer<void>().future;
  }
}

/// Every chat at rest, Design pages' agent live in t3, tried for its 6
/// hours since 8:30 at Claude's capacity, now waiting for you (S146).
FakeBackend interruptedFor6Hours() =>
    withDesignPages(ChatState.designPages.copyWith(agentId: 't3'))..endsShort(
      ChatState.designPages.id,
      Interruption(
        cause: InterruptionCause.capacity,
        since: at(8, 30),
        attempt: 28,
        waitsForYouSince: at(14, 30),
      ),
    );

/// Design pages' screen as its agent stopped on an error.
const errorScreen =
    '⏺ The Projects view is drawn. Capturing it in both themes next.\n'
    '\n'
    '⏺ API Error: 500 Internal server error';

/// Design pages' screen as its program exited, back at the shell.
const exitScreen =
    '⏺ The Projects view is drawn. Capturing it in both themes next.\n'
    '\n'
    'you@desk:~/code/kestrel\$ ';

/// Starts the app on [backend] in a desktop window, with Design pages
/// open.
Future<void> showOnDesktop(WidgetTester tester, FakeBackend backend) async {
  setDesktopDrawingSize(tester);
  await pumpApp(tester, backend: backend, frame: FakeFrame());
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
}

/// Starts the app on [backend] on the phone, with Design pages pushed.
Future<void> showOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await deliver(tester);
  await showChat(tester, ChatState.designPages.id);
}

/// What the stopped agent's card says, and the buttons it offers, in
/// order, each after a slash.
({String? says, String offers}) cardOf(WidgetTester tester) {
  final card = find.byType(AttentionPiece);
  return (
    says: [
      for (final text in tester.widgetList<Text>(
        find.descendant(of: card, matching: find.byType(Text)),
      ))
        ?text.data,
    ].firstOrNull,
    offers: [
      for (final button in tester.widgetList<Button>(
        find.descendant(of: card, matching: find.byType(Button)),
      ))
        button.label,
    ].join(' / '),
  );
}

/// The stopped agent's card's button that reads [label].
Finder cardButton(String label) => find.descendant(
  of: find.byType(AttentionPiece),
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// Whether the stopped agent's card's button [label] takes a press.
bool takesPress(WidgetTester tester, String label) =>
    tester.widget<Button>(cardButton(label)).onPressed != null;
