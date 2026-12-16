import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/system.dart';
import '../shell/from_agents_test.dart' show lineOf;
import 'background_command_test.dart' show waitOutMotion;

// Captures of design page 46's Your housekeeping, state a (SPEC §20; A237):
// a chat whose agent renamed it Payments, then archived Payments review, on
// your ask, each change its line, its reply after it.

/// Design pages, in kestrel, renamed Payments by its agent.
final payments = ChatState.designPages.copyWith(
  name: 'Payments',
  state: AgentState.idle,
);

/// Its thread: your ask to rename it, its rename and its reply; then your
/// ask to archive Payments review, its archive and its reply.
final thread = <ThreadItem>[
  YourMessage(
    id: 'ask-rename',
    at: DateTime(2026, 12, 6, 14, 10),
    text: 'Call this chat Payments.',
  ),
  HouseChange(
    id: 'renamed',
    at: DateTime(2026, 12, 6, 14, 10, 20),
    kind: HouseKind.renamedChat,
    toName: 'Design pages',
    toChat: ChatState.designPages.id,
    text: 'Payments',
  ),
  AgentMessage(
    id: 'said-renamed',
    at: DateTime(2026, 12, 6, 14, 10, 30),
    text: 'Done: this chat is Payments now.',
  ),
  YourMessage(
    id: 'ask-archive',
    at: DateTime(2026, 12, 6, 14, 12),
    text: "And archive Payments review: we're done there.",
  ),
  HouseChange(
    id: 'archived',
    at: DateTime(2026, 12, 6, 14, 12, 20),
    kind: HouseKind.archivedChat,
    toName: 'Payments review',
    toChat: const ChatId(7),
    text: '',
  ),
  AgentMessage(
    id: 'said-archived',
    at: DateTime(2026, 12, 6, 14, 12, 30),
    text: 'Archived it. Reopen brings it back whenever you need it.',
  ),
];

/// Starts the desktop, as big as a drawing, on the shell's chats, Design
/// pages renamed Payments, its thread [thread].
Future<void> startOnPayments(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: [
        for (final chat in ChatState.atRest)
          chat.id == payments.id ? payments : chat,
      ],
      threads: {payments.id: thread},
    ),
    frame: FakeFrame(),
  );
}

void main() {
  testWidgets(
    'Given Payments, whose agent renamed it and archived Payments review on your ask, in the light theme, '
    'when its chat opens and the window is captured, '
    'then the capture is a desktop drawing in size, with the rename line and the archive line.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnPayments(tester);

      openChat(tester, payments.id);
      await waitOutMotion(tester);
      final size = await captureWindow(tester, 'house-lines.light');

      expect(
        (
          size: size,
          renamed: lineOf('Renamed this chat to “Payments”').evaluate().length,
          archived: lineOf('Archived “Payments review”').evaluate().length,
        ),
        (size: desktopDrawing, renamed: 1, archived: 1),
      );
    },
  );

  testWidgets(
    'Given Payments, whose agent renamed it and archived Payments review on your ask, in the dark theme, '
    'when its chat opens and the window is captured, '
    'then the capture is a desktop drawing in size, with the rename line and the archive line.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnPayments(tester);

      openChat(tester, payments.id);
      await waitOutMotion(tester);
      final size = await captureWindow(tester, 'house-lines.dark');

      expect(
        (
          size: size,
          renamed: lineOf('Renamed this chat to “Payments”').evaluate().length,
          archived: lineOf('Archived “Payments review”').evaluate().length,
        ),
        (size: desktopDrawing, renamed: 1, archived: 1),
      );
    },
  );
}
