import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/device_pictures.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fake_api.dart';
import '../support/motion.dart';
import '../support/wire_fixtures.dart';
import 'from_agents_test.dart' show lineOf;
import 'your_turns_test.dart' show bubbleOf;

/// Retry fix's chat, the one the server lists.
const retryFix = ChatId(1);

/// A line of Retry fix's transcript, [id], of [kind], at [at], with [text].
wire.ChatItem transcriptLine(
  String id,
  wire.ChatItemKind kind,
  DateTime at,
  String text,
) => wire.ChatItem(
  id: id,
  kind: kind,
  text: text,
  at: at,
  truncated: false,
  running: false,
  queued: false,
);

/// Starts the app over [api], which lists Retry fix as a chat made at
/// [createdAt], and opens it.
Future<void> openRetryFix(
  WidgetTester tester,
  FakeApi api, {
  required DateTime createdAt,
  DevicePictures? pictures,
  List<Override> overrides = const [],
}) async {
  await pumpApp(
    tester,
    backend: ServerBackend(api, pictures: pictures),
    overrides: overrides,
  );
  api.lists.last.add(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.snapshot,
      rows: [retryFixRow().copyWith(createdAt: createdAt)],
    ),
  );
  await deliver(tester);
  openChat(tester, retryFix);
  await settle(tester);
}

void main() {
  testWidgets(
    "Given Retry fix's session brought in at 13:00, its history holding a finished job's notice at 12:40 after the agent's reply to you, and the agent's words on it, "
    'when the chat opens, '
    "then the agent's words are on the page.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            transcriptLine(
              'ask',
              wire.ChatItemKind.userText,
              DateTime.utc(2026, 11, 6, 12, 30),
              'Run the sync tests in the background.',
            ),
            transcriptLine(
              'reply',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 12, 31),
              'They run now.',
            ),
            transcriptLine(
              'job',
              wire.ChatItemKind.notice,
              DateTime.utc(2026, 11, 6, 12, 40),
              'Background command "flutter test" completed (exit code 0)',
            ),
            transcriptLine(
              'words',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 12, 41),
              'All 42 sync tests pass.',
            ),
          ],
        );

      await openRetryFix(tester, api, createdAt: DateTime.utc(2026, 11, 6, 13));

      expect(bubbleOf('All 42 sync tests pass.'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix's session brought in at 13:00 after the agent's reply to you, and since it came in a finished job's notice at 13:20 and the agent's words on it, "
    'when the chat opens, '
    "then the agent's words are a line of the job's run.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            transcriptLine(
              'ask',
              wire.ChatItemKind.userText,
              DateTime.utc(2026, 11, 6, 12, 30),
              'Run the sync tests in the background.',
            ),
            transcriptLine(
              'reply',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 12, 31),
              'They run now.',
            ),
            transcriptLine(
              'job',
              wire.ChatItemKind.notice,
              DateTime.utc(2026, 11, 6, 13, 20),
              'Background command "flutter test" completed (exit code 0)',
            ),
            transcriptLine(
              'words',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 13, 21),
              'All 42 sync tests pass.',
            ),
          ],
        );

      await openRetryFix(tester, api, createdAt: DateTime.utc(2026, 11, 6, 13));

      expect(lineOf('All 42 sync tests pass.'), findsOneWidget);
      expect(bubbleOf('All 42 sync tests pass.'), findsNothing);
    },
  );
}
