import 'dart:async';

import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/terminal.dart';
import 'leaving_chat_test.dart' as leaving;
import 'new_chat_test.dart' as launching;
import 'queue_test.dart' as queue;
import 'screen_lifecycle_test.dart' as screens;

/// The providers of the app under test.
ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Shell)));

/// Publishes the launched chat before the launch call's reply arrives.
class LaunchReplyLater extends FakeBackend {
  LaunchReplyLater({super.chats});

  final reply = Completer<void>();

  @override
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
    String? role,
    String? model,
    String? effort,
    List<YourImage> images = const [],
    String? name,
    List<MessageChip> chips = const [],
    String? sendId,
  }) async {
    final chat = await super.launch(
      kind: kind,
      folder: folder,
      task: task,
      seed: seed,
      role: role,
      model: model,
      effort: effort,
      images: images,
      name: name,
      chips: chips,
      sendId: sendId,
    );
    await reply.future;
    return chat;
  }
}

void main() {
  testWidgets('Given text in Search, '
      'when Retry fix opens and Search is clicked and Ctrl+Enter is pressed before the switch frame, '
      'then nothing is sent to Search.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    final field = leaving.composerOf('Message Search…');
    await tester.enterText(field, 'Hello');
    await tester.pump();

    openChat(tester, ChatState.retryFix.id);
    await tester.tap(field);
    await ctrlEnter(tester);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets('Given text in Search, '
      'when its chat key changes and the old field is clicked and Ctrl+Enter is pressed before the switch frame, '
      'then that field cannot send the text.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      threads: {ChatState.search.id: ChatState.searchThread},
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.search.id);
    final field = leaving.composerOf('Message Search…');
    await tester.enterText(field, 'Hello');
    await tester.pump();

    containerOf(
      tester,
    ).read(chatKeysProvider.notifier).keep(ChatState.search.id, Object());
    await tester.tap(field);
    await ctrlEnter(tester);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(backend.sent, isEmpty);
  });

  testWidgets(
    'Given a new chat starting while its next message is already typed, '
    'when launch settles and Ctrl+Enter precedes the handoff frame, '
    'then the next message goes to the started chat.',
    (tester) async {
      final backend = launching.SlowStarts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tapPlus(tester);
      final field = leaving.composerOf('What should this chat work on?');
      await tester.enterText(field, 'Draw the Projects view.');
      await ctrlEnter(tester);
      await tester.enterText(field, 'Check its empty state too.');
      await tester.pump();

      backend.letThrough();
      await tester.idle();
      final container = containerOf(tester);
      final settled = container.read(newChatProvider) == null;
      final started = container.read(openChatIdProvider);
      final focused = leaving.hasKeyboard(tester, field);
      await ctrlEnter(tester);
      await tester.pump();
      await tester.pump(motionLimit);
      final remaining = tester
          .widget<EditableText>(leaving.composerOf('Message New chat…'))
          .controller
          .text;

      expect(remaining, isEmpty);
      expect(settled, isTrue);
      expect(focused, isTrue);
      expect(started, isNotNull);
      expect(backend.sent, [(started, 'Check its empty state too.')]);
    },
  );

  testWidgets(
    'Given a new chat starting while its next message is already typed, '
    'when launch settles and Ctrl+Enter follows the handoff frame, '
    'then the next message goes to the started chat.',
    (tester) async {
      final backend = launching.SlowStarts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tapPlus(tester);
      final field = leaving.composerOf('What should this chat work on?');
      await tester.enterText(field, 'Draw the Projects view.');
      await ctrlEnter(tester);
      await tester.enterText(field, 'Check its empty state too.');
      await tester.pump();

      backend.letThrough();
      await tester.idle();
      await tester.pump();
      final started = containerOf(tester).read(openChatIdProvider);
      await ctrlEnter(tester);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(started, isNotNull);
      expect(backend.sent, [(started, 'Check its empty state too.')]);
    },
  );

  testWidgets(
    'Given a launched chat listed before the launch reply returns, stopped on an error at its terminal, its screen open with the keys, '
    'when that reply comes and Enter precedes the next frame, '
    "then its screen stays, under the key its listed row took, and takes the Enter (A425's answer 3).",
    (tester) async {
      final backend = LaunchReplyLater(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await tapPlus(tester);
      await tester.enterText(
        leaving.composerOf('What should this chat work on?'),
        'Draw the Projects view.',
      );
      await ctrlEnter(tester);
      await deliver(tester);
      final container = containerOf(tester);
      final started = container.read(chatsProvider).requireValue.last;
      final listedKey = container.read(chatKeysProvider)[started.id];
      // Its terminal joins its row at hc's first report, then it stops.
      backend.ready(started.id);
      backend.chats = [
        for (final chat in backend.chats)
          chat.id == started.id
              ? chat.copyWith(state: AgentState.stopped, stop: AgentStop.error)
              : chat,
      ];
      backend.screens[started.id] = 'The agent stopped.';
      await deliver(tester);
      await screens.showScreenWithKeys(tester, started.id);

      backend.reply.complete();
      await tester.idle();
      final keyAfter = container.read(chatKeysProvider)[started.id];
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(listedKey, isNotNull);
      expect(keyAfter, same(listedKey));
      expect(backend.typedIn(started.id), keyBytes.enter);
    },
  );
}
