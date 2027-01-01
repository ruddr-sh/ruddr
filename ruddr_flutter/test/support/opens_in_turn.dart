import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';

import 'app.dart';
import 'fixtures.dart';
import 'motion.dart';

/// [count] decisions of [chat]'s waiting on you: "Question 1?" the newest, their
/// ids past [from].
List<Decision> questionsOf(ChatId chat, int count, {int from = 700}) => [
  for (var n = 1; n <= count; n++)
    Decision(
      id: DecisionId(from + n),
      project: Projects.kestrel.id,
      topic: 'cranes',
      code: 'p$n',
      chat: chat,
      state: DecisionState.waiting,
      kind: DecisionKind.one,
      latestVersion: 1,
      question: 'Question $n?',
      openedAt: ChatState.drawnAt.subtract(Duration(minutes: n)),
    ),
];

/// The words [of] lays out within [room], seen yet or not.
Set<String> wordsInRoom(Finder of, Rect room) => {
  for (final each
      in find.descendant(of: of, matching: find.byType(RichText)).evaluate())
    if (each.renderObject case final RenderBox box
        when (box.localToGlobal(Offset.zero) & box.size).overlaps(room))
      (each.widget as RichText).text.toPlainText(),
};

/// Opens four chats in turn, each whole before the next: one more than the
/// phone keeps the screens of, so the one open before them opens anew.
Future<void> openFourChats(WidgetTester tester) => _openEach(tester, [
  ChatState.retryFix,
  ChatState.designPages,
  ChatState.observacoes,
  ChatState.search,
]);

/// Opens seven chats in turn, each whole before the next: one more than the
/// window keeps the places of, so the one open before them opens anew.
Future<void> openSevenChats(WidgetTester tester) => _openEach(tester, [
  ChatState.retryFix,
  ChatState.designPages,
  ChatState.observacoes,
  ChatState.contagens,
  ChatState.triage,
  ChatState.cadernos,
  ChatState.search,
]);

Future<void> _openEach(WidgetTester tester, List<Chat> chats) async {
  for (final chat in chats) {
    openChat(tester, chat.id);
    await settle(tester);
  }
}

/// What [read] reads in the frame [act] is drawn in, and in each frame of the
/// half second after it.
Future<List<T>> framesFrom<T>(
  WidgetTester tester,
  Future<void> Function() act,
  T Function() read,
) async {
  await act();
  await tester.pump();
  return [
    read(),
    ...await eachFrame(tester, const Duration(milliseconds: 500), read),
  ];
}
