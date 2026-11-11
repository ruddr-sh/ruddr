import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import 'brought_in_history_test.dart' show openRetryFix, transcriptLine;
import 'from_agents_test.dart' show lineOf;
import 'your_turns_test.dart' show bubbleOf;

/// Retry fix's call [id] at [at], the call [callId], which left the sync
/// tests running in the background; its result came, as a background
/// command's does at once.
wire.ChatItem syncTestsCall(String id, DateTime at, {required String callId}) =>
    wire.ChatItem(
      id: id,
      kind: wire.ChatItemKind.toolCall,
      toolName: 'Bash',
      toolSummary: 'Run the sync tests',
      toolCallId: callId,
      at: at,
      truncated: false,
      running: false,
      queued: false,
    );

/// The notice [id] at [at] that the sync tests' job ended, naming the call
/// that left it running, [callId], when it names one.
wire.ChatItem syncTestsEnded(String id, DateTime at, {String? callId}) =>
    transcriptLine(
      id,
      wire.ChatItemKind.notice,
      at,
      'Background command "Run the sync tests" completed (exit code 0)',
    ).copyWith(toolCallId: callId);

void main() {
  testWidgets(
    "Given Retry fix made at 13:00, your message asking for the sync tests in the background, the agent's call leaving them running and its reply, and after the reply their job's notice naming that call and the agent's words on it, "
    'when the chat opens, '
    "then the agent's words are a bubble, as its reply to you.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            transcriptLine(
              'ask',
              wire.ChatItemKind.userText,
              DateTime.utc(2026, 11, 6, 14),
              'Run the sync tests in the background, and tell me how they went.',
            ),
            syncTestsCall(
              'tests',
              DateTime.utc(2026, 11, 6, 14, 1),
              callId: 'toolu_01SyncTests',
            ),
            transcriptLine(
              'reply',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 1),
              "They run now. I'll tell you how they went.",
            ),
            syncTestsEnded(
              'job',
              DateTime.utc(2026, 11, 6, 14, 20),
              callId: 'toolu_01SyncTests',
            ),
            transcriptLine(
              'words',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 21),
              'All 42 sync tests pass.',
            ),
          ],
        );

      await openRetryFix(tester, api, createdAt: DateTime.utc(2026, 11, 6, 13));

      expect(bubbleOf('All 42 sync tests pass.'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Retry fix made at 13:00 and the agent's reply to you, after it the reviewer's mail, the agent's call leaving the sync tests running and its words on the mail, and after those words their job's notice naming that call and the agent's words on it, "
    'when the chat opens, '
    "then the agent's words are a line of its run.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            transcriptLine(
              'ask',
              wire.ChatItemKind.userText,
              DateTime.utc(2026, 11, 6, 14),
              'Land the retry fix once the reviewer approves it.',
            ),
            transcriptLine(
              'reply',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 1),
              "I'll land it once they do.",
            ),
            transcriptLine(
              'mail',
              wire.ChatItemKind.fromAgent,
              DateTime.utc(2026, 11, 6, 14, 10),
              'approved: the retry fix',
            ).copyWith(fromTerminal: 't12', fromName: 'reviewer'),
            syncTestsCall(
              'tests',
              DateTime.utc(2026, 11, 6, 14, 11),
              callId: 'toolu_01SyncTests',
            ),
            transcriptLine(
              'approved',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 11),
              'The sync tests run before it lands.',
            ),
            syncTestsEnded(
              'job',
              DateTime.utc(2026, 11, 6, 14, 30),
              callId: 'toolu_01SyncTests',
            ),
            transcriptLine(
              'words',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 31),
              'All 42 sync tests pass.',
            ),
          ],
        );

      await openRetryFix(tester, api, createdAt: DateTime.utc(2026, 11, 6, 13));

      expect(lineOf('All 42 sync tests pass.'), findsOneWidget);
      expect(bubbleOf('All 42 sync tests pass.'), findsNothing);
    },
  );

  testWidgets(
    "Given Retry fix made at 13:00, your message asking for the sync tests in the background, the agent's call leaving them running and its reply, and after the reply a finished job's notice naming no call and the agent's words on it, "
    'when the chat opens, '
    "then the agent's words are a line of its run.",
    (tester) async {
      final api = FakeApi()
        ..pages[(1, null)] = wire.ChatPage(
          items: [
            transcriptLine(
              'ask',
              wire.ChatItemKind.userText,
              DateTime.utc(2026, 11, 6, 14),
              'Run the sync tests in the background, and tell me how they went.',
            ),
            syncTestsCall(
              'tests',
              DateTime.utc(2026, 11, 6, 14, 1),
              callId: 'toolu_01SyncTests',
            ),
            transcriptLine(
              'reply',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 1),
              "They run now. I'll tell you how they went.",
            ),
            syncTestsEnded('job', DateTime.utc(2026, 11, 6, 14, 20)),
            transcriptLine(
              'words',
              wire.ChatItemKind.assistantText,
              DateTime.utc(2026, 11, 6, 14, 21),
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
