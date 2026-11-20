import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Finds what [finder] finds on the chat pushed over Home.
Finder onChat(Finder finder) =>
    find.descendant(of: find.byType(ChatScreen), matching: finder);

/// [name], the new chat's name in its app bar.
Finder newChatName(String name) => onChat(
  find.descendant(of: find.byType(NewChatName), matching: find.text(name)),
);

/// The field that names the new chat.
final newChatNameField = onChat(
  find.descendant(
    of: find.byType(NewChatName),
    matching: find.byType(EditableText),
  ),
);

/// [name], the started chat's name in its app bar.
Finder chatName(String name) => onChat(
  find.descendant(of: find.byType(ChatName), matching: find.text(name)),
);

/// Opens a new chat from Home on [backend], with +.
Future<void> openNewChat(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await chooseNewChat(tester);
  await settle(tester);
}

/// Taps New chat in the new chat's app bar, types [name] and presses Enter.
Future<void> nameNewChat(WidgetTester tester, String name) async {
  await tester.tap(newChatName('New chat'));
  await tester.pump();
  await tester.enterText(newChatNameField, name);
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
}

/// Sends [text] as the new chat's first message and waits for its thread
/// to show it.
Future<void> sendFirst(WidgetTester tester, String text) async {
  await tester.enterText(onChat(find.byType(EditableText)), text);
  await tester.tap(onChat(findGlyph(Glyphs.send)));
  // Its agent works from then on, and its avatar never comes to rest.
  final message = onChat(find.text(text));
  for (var frame = 0; frame < 10 && message.evaluate().isEmpty; frame++) {
    await tester.pump();
  }
  await deliver(tester);
}

void main() {
  testWidgets('Given a new chat on the phone, '
      'when New chat in its app bar is tapped, '
      'then its name turns into its field, empty.', (tester) async {
    await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

    await tester.tap(newChatName('New chat'));
    await tester.pump();

    expect(
      tester.widget<EditableText>(newChatNameField).controller.text,
      isEmpty,
    );
  });

  group('Given a new chat on the phone, named Plan the release,', () {
    testWidgets('when its first message starts its agent, '
        'then its app bar reads Plan the release.', (tester) async {
      await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
      await nameNewChat(tester, 'Plan the release');

      await sendFirst(tester, 'Next: the release notes.');

      expect(chatName('Plan the release'), findsOneWidget);
    });

    testWidgets('when its first message starts its agent, '
        'and its agent then titles its session Release checklist, '
        'then its app bar still reads Plan the release.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await openNewChat(tester, backend);
      await nameNewChat(tester, 'Plan the release');

      await sendFirst(tester, 'Next: the release notes.');
      backend.titleByAgent(backend.chats.last.id, 'Release checklist');
      await deliver(tester);

      expect(chatName('Plan the release'), findsOneWidget);
    });
  });

  testWidgets('Given a new chat on the phone, left as New chat, '
      'when its first message starts its agent, '
      'and its agent then titles its session Release checklist, '
      'then its app bar reads Release checklist.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNewChat(tester, backend);

    await sendFirst(tester, 'Next: the release notes.');
    backend.titleByAgent(backend.chats.last.id, 'Release checklist');
    await deliver(tester);

    expect(chatName('Release checklist'), findsOneWidget);
  });
}
