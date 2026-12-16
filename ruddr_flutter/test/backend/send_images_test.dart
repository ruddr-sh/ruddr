import 'dart:typed_data';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/brought_in_history_test.dart'
    show openRetryFix, transcriptLine;
import '../shell/your_turns_test.dart' show bubbleOf;
import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/images.dart';

void main() {
  test(
    'Given Search over the wire, '
    'when you send words with a screenshot, '
    'then the server gets the words with the screenshot, by its name and bytes.',
    () async {
      final api = FakeApi();
      final screen = searchScreen();

      await ServerBackend(api).send(
        ChatState.search.id,
        'This is how it looks today.',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );

      expect(api.calls, [
        [
          'sendToChat',
          ChatState.search.id.value,
          'This is how it looks today.',
          [
            ['search-today.png', screen],
          ],
        ],
      ]);
    },
  );

  test(
    'Given a new chat over the wire, '
    'when its first words start its agent with a screenshot, '
    'then the server starts it with the words and the screenshot, by its name and bytes.',
    () async {
      final api = FakeApi();
      final screen = searchScreen();

      await ServerBackend(api).launch(
        kind: AgentKind.claude,
        folder: '~/code/kestrel',
        task: 'Make the empty state match B.',
        seed: 'as56',
        images: [YourImage(name: 'search-today.png', bytes: screen)],
      );

      expect(api.calls, [
        [
          'launch',
          wire.AgentKind.claude,
          '~/code/kestrel',
          'Make the empty state match B.',
          'as56',
          null,
          [
            ['search-today.png', screen],
          ],
        ],
      ]);
    },
  );

  testWidgets(
    'Given Retry fix whose page holds your message that carried a screenshot, which the server keeps by its id, '
    'when the chat opens, '
    'then your bubble shows the screenshot the server serves by that id.',
    (tester) async {
      final screen = searchScreen();
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            transcriptLine(
              'ask',
              wire.ChatItemKind.userText,
              DateTime.utc(2026, 11, 6, 14),
              'This is how it looks today.',
            ).copyWith(images: ['20261106T140000.000Z-search-today.png']),
          ],
        )
        ..chatImages[(1, '20261106T140000.000Z-search-today.png')] =
            ByteData.sublistView(screen);

      await openRetryFix(tester, api, createdAt: DateTime.utc(2026, 11, 6, 13));

      expect(
        imageOf(screen, within: bubbleOf('This is how it looks today.')),
        findsOneWidget,
      );
    },
  );
}
