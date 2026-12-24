import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import 'app.dart';
import 'fixtures.dart';
import 'motion.dart';

// A new chat's first message as it goes, and its agent's start (L602).

/// The first message the tests send.
const words = 'Count the free berths.';

/// The chats of the shell page, Search and the rest at rest, and those
/// named [atWork] at work, as their machines tell it.
List<Chat> chatsWith({required Set<String> atWork}) => [
  for (final chat in ChatState.atRest)
    chat.copyWith(
      approvals: const [],
      state: atWork.contains(chat.name) ? AgentState.working : AgentState.idle,
      machineAtWork: atWork.contains(chat.name),
    ),
];

/// Opens a new chat from Search, and sends [words] from it.
Future<void> sendFromNewChat(WidgetTester tester) async {
  await showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await settle(tester);
  await writeInComposer(tester, words);
  await ctrlEnter(tester);
  await tester.pump();
}

/// The chat [backend] started from the new one.
Chat startedOn(FakeBackend backend) =>
    backend.chats.singleWhere((chat) => chat.latest == words);

/// Writes [words] in the new chat's box on the phone and sends them, up to
/// the first frame after.
Future<void> sendOnPhone(WidgetTester tester) async {
  Finder onChat(Finder finder) =>
      find.descendant(of: find.byType(ChatScreen), matching: finder);
  await tester.enterText(onChat(find.byType(EditableText)), words);
  await tester.tap(onChat(findGlyph(Glyphs.send)));
  await tester.pump();
}
