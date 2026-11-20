import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/motion.dart';
import 'new_chat_test.dart' as fresh;

/// [name], the new chat's name in its header.
Finder newChatName(String name) =>
    find.descendant(of: find.byType(NewChatName), matching: find.text(name));

/// The field that names the new chat.
final newChatNameField = find.descendant(
  of: find.byType(NewChatName),
  matching: find.byType(EditableText),
);

/// [name], the started chat's name in its header.
Finder chatName(String name) =>
    find.descendant(of: find.byType(ChatName), matching: find.text(name));

/// Opens a new chat from Search on [backend], with +.
Future<void> openNewChat(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend, seeds: () => 'as56');
  await fresh.showChat(tester, ChatState.search.id);
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks New chat in the new chat's header, types [name] and presses
/// Enter.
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
  await fresh.sendFromComposer(tester, text);
  await fresh.pumpUntilFound(tester, fresh.inThread(text));
}

void main() {
  testWidgets('Given a new chat opened from Search, '
      'when Plan the release is kept as its name in its header, '
      'then its row reads Plan the release · Larch.', (tester) async {
    await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

    await nameNewChat(tester, 'Plan the release');

    expect(fresh.rowOf('Plan the release · Larch'), findsOneWidget);
  });

  testWidgets('Given a new chat opened from Search, '
      'when Plan the release is kept as its name in its header, '
      'then how it will be named goes.', (tester) async {
    await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

    await nameNewChat(tester, 'Plan the release');

    expect(fresh.inChatArea('named after your first message'), findsNothing);
  });

  testWidgets('Given a new chat opened from Search and named Plan the release, '
      'when its name is cleared in its header, '
      'then its header reads New chat again, '
      'and how it will be named comes back.', (tester) async {
    await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
    await nameNewChat(tester, 'Plan the release');

    await tester.tap(newChatName('Plan the release'));
    await tester.pump();
    await tester.enterText(newChatNameField, '');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(newChatName('New chat'), findsOneWidget);
    expect(fresh.inChatArea('named after your first message'), findsOneWidget);
  });

  testWidgets('Given a new chat opened from Search, '
      'when F2 is pressed in its composer, '
      'then its name turns into its field, empty.', (tester) async {
    await openNewChat(tester, FakeBackend(chats: ChatState.atRest));

    await pressKey(tester, LogicalKeyboardKey.f2);
    await tester.pump();
    await tester.pump();

    expect(
      tester.widget<EditableText>(newChatNameField).controller.text,
      isEmpty,
    );
  });

  group('Given a new chat opened from Search and named Plan the release,', () {
    testWidgets('when its first message starts its agent, '
        'then the server starts it named Plan the release.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await openNewChat(tester, backend);
      await nameNewChat(tester, 'Plan the release');

      await sendFirst(tester, 'Next: the release notes.');

      expect(backend.chats.last.name, 'Plan the release');
      expect(backend.renamed, isEmpty);
    });

    testWidgets('when its first message starts its agent, '
        'then its row reads Plan the release · Larch in every frame, '
        'and never New chat.', (tester) async {
      await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
      await nameNewChat(tester, 'Plan the release');
      final unnamed = <int>[];

      await fresh.sendFromComposer(tester, 'Next: the release notes.');
      final message = fresh.inThread('Next: the release notes.');
      for (var frame = 0; frame < 10 && message.evaluate().isEmpty; frame++) {
        unnamed.add(fresh.rowOf('New chat · Larch').evaluate().length);
        await tester.pump();
      }

      expect(unnamed, everyElement(0));
      expect(fresh.rowOf('Plan the release · Larch'), findsOneWidget);
    });

    testWidgets('when its first message starts its agent, '
        'then its header reads Plan the release.', (tester) async {
      await openNewChat(tester, FakeBackend(chats: ChatState.atRest));
      await nameNewChat(tester, 'Plan the release');

      await sendFirst(tester, 'Next: the release notes.');
      await deliver(tester);

      expect(chatName('Plan the release'), findsOneWidget);
    });

    group('when its first message starts its agent, '
        'and its agent then titles its session Release checklist,', () {
      testWidgets('then its row still reads Plan the release · Larch.', (
        tester,
      ) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await openNewChat(tester, backend);
        await nameNewChat(tester, 'Plan the release');

        await sendFirst(tester, 'Next: the release notes.');
        backend.titleByAgent(backend.chats.last.id, 'Release checklist');
        await deliver(tester);

        expect(fresh.rowOf('Plan the release · Larch'), findsOneWidget);
      });

      testWidgets('then its header still reads Plan the release.', (
        tester,
      ) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await openNewChat(tester, backend);
        await nameNewChat(tester, 'Plan the release');

        await sendFirst(tester, 'Next: the release notes.');
        backend.titleByAgent(backend.chats.last.id, 'Release checklist');
        await deliver(tester);

        expect(chatName('Plan the release'), findsOneWidget);
      });
    });
  });

  testWidgets('Given a new chat opened from Search and left as New chat, '
      'when its first message starts its agent, '
      'and its agent then titles its session Release checklist, '
      'then its row reads Release checklist · Larch.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await openNewChat(tester, backend);

    await sendFirst(tester, 'Next: the release notes.');
    backend.titleByAgent(backend.chats.last.id, 'Release checklist');
    await deliver(tester);

    expect(fresh.rowOf('Release checklist · Larch'), findsOneWidget);
  });
}
