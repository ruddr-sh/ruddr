import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;

import 'composer_test.dart' as composer;
import 'queue_test.dart' as queue;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

class HeldSend extends FakeBackend {
  HeldSend({super.chats});

  final result = Completer<void>();

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
  }) {
    sent.add((chat, text));
    return result.future;
  }
}

void main() {
  testWidgets('Given a pending send and a newer draft in Search, '
      'when the send fails, '
      'then the failed text is restored without losing the newer draft.', (
    tester,
  ) async {
    final backend = HeldSend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await composer.showChat(tester, ChatState.search.id);
    await queue.sendFromComposer(tester, 'B it is.');
    await tester.enterText(composer.field, 'Both widths, please.');

    backend.result.completeError(const Refused('Send failed'));
    await tester.pump();
    final error = tester.takeException();
    final text = composer.written(tester);

    expect(error, isA<Refused>());
    expect(text, contains('B it is.'));
    expect(text, contains('Both widths, please.'));
  });

  testWidgets('Given a pending send from Search after another chat has opened, '
      'when the send fails, '
      'then the disposed composer is not touched.', (tester) async {
    final backend = HeldSend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await composer.showChat(tester, ChatState.search.id);
    await queue.sendFromComposer(tester, 'B it is.');
    await composer.showChat(tester, ChatState.home.id);

    backend.result.completeError(const Refused('Send failed'));
    await tester.pump();
    final error = tester.takeException();

    expect(error, anyOf(isNull, isA<Refused>()));
  });

  testWidgets(
    'Given a queued message whose removal arrived before its delivered message, '
    'when the delivered message arrives, '
    'then it comes up to full instead of appearing so at once.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.queued('live:q:1', 'Both widths, please.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      backend.write(ChatState.designPages.id, const [], gone: ['live:q:1']);
      await deliver(tester);

      backend.write(ChatState.designPages.id, [
        queue.taken('m:1', 'Both widths, please.'),
      ]);
      await deliver(tester);
      await tester.pump(midMotion);
      final fading = queue.groundColour(tester, 'Both widths, please.').a;
      await tester.pump(motionLimit);
      final settled = queue.groundColour(tester, 'Both widths, please.');

      expect(fading, inExclusiveRange(0, settled.a));
      expect(settled, Palette.light.me);
    },
  );

  testWidgets('Given two queued messages and an agent whose stop is pending, '
      'when both Interrupt and send links are tapped before another frame, '
      'then the stop key is pressed for each.', (tester) async {
    final backend = queue.SlowStops(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [
          queue.queued('live:q:1', 'Both widths, please.'),
          queue.queued('live:q:2', 'And the same in dark theme.'),
        ],
      },
    );
    await pumpApp(tester, backend: backend);
    await queue.showChat(tester, ChatState.designPages.id);

    await tester.tap(find.text('Interrupt and send').first);
    await tester.tap(find.text('Interrupt and send').last);
    await tester.pump();

    expect(backend.interrupted, [
      ChatState.designPages.id,
      ChatState.designPages.id,
    ]);
  });

  testWidgets(
    'Given a queued message already interrupted before leaving its chat, '
    'when the chat is reopened and Interrupt and send is tapped again, '
    'then the stop key is pressed again.',
    (tester) async {
      final backend = queue.SlowStops(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.queued('live:q:1', 'Both widths, please.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);
      await tester.tap(find.text('Interrupt and send'));
      await tester.pump();
      await queue.showChat(tester, ChatState.search.id);

      await queue.showChat(tester, ChatState.designPages.id);
      await tester.tap(find.text('Interrupt and send'));
      await tester.pump();

      expect(backend.interrupted, [
        ChatState.designPages.id,
        ChatState.designPages.id,
      ]);
    },
  );
}
