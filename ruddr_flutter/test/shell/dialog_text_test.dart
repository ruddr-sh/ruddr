import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell/attention.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

/// [text] as a card in the open chat's thread shows it.
Finder onCard(String text) => find.descendant(
  of: find.byType(AttentionPiece),
  matching: find.text(text, findRichText: true),
);

/// Opens [chat] and waits for its view to arrive.
Future<void> showChat(WidgetTester tester, ChatId chat) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  test('Given a screen whose cursor is on input rather than a numbered option, '
      'when the dialog card extracts its text, '
      'then it retains the screen excerpt.', () {
    const screen = 'Waiting for permission…\n❯';

    final shown = dialogOf(screen);

    expect(shown, screen);
  });

  test('Given the agent\'s whole screen at Claude\'s own dialog, '
      'when its card shows it, '
      'then it shows the dialog\'s question and options, one line each.', () {
    final shown = dialogOf(FailedState.screen);

    expect(shown, FailedState.dialog);
  });

  test('Given the dialog as its card shows it, '
      'when its card shows it, '
      'then it shows it as it is.', () {
    final shown = dialogOf(FailedState.dialog);

    expect(shown, FailedState.dialog);
  });

  test('Given a screen with no option under the cursor, '
      'when a dialog\'s card shows it, '
      'then it shows the screen\'s last lines.', () {
    final shown = dialogOf('⏺ Pushing.\n\n  ⎿  Waiting for permission…\n');

    expect(shown, '⏺ Pushing.\n\n  ⎿  Waiting for permission…');
  });

  test('Given a screen of twenty lines, '
      'when a stop\'s card shows it, '
      'then it shows the last twelve.', () {
    final screen = [for (var n = 1; n <= 20; n++) 'line $n'].join('\n');

    final shown = tailOf(screen);

    expect(shown, [for (var n = 9; n <= 20; n++) 'line $n'].join('\n'));
  });

  test('Given a Codex agent stopped at its own dialog, '
      'when its card names the stop, '
      'then it says Blocked at Codex\'s own dialog.', () {
    final reason = stopReason(AgentStop.ownDialog, AgentKind.codex);

    expect(reason, "Blocked at Codex's own dialog");
  });

  testWidgets(
    'Given Retry fix at Claude\'s own dialog, with the agent\'s whole screen, '
    'when its chat shows, '
    'then the dialog\'s card shows its question and options alone.',
    (tester) async {
      final backend = FakeBackend(
        chats: FailedState.atRest(
          FailedState.blocked.copyWith(
            approvals: [
              Approval(
                id: 'dialog',
                summary: FailedState.push,
                requestedAt: FailedState.drawnAt,
                kind: ApprovalKind.dialog,
                tool: 'Bash',
                screen: FailedState.screen,
              ),
            ],
          ),
        ),
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.retryFix.id);

      expect(onCard(FailedState.dialog), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search stopped on an error, with twenty lines on its agent\'s screen, '
    'when its chat shows, '
    'then the stop\'s card shows the last twelve.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          Chat(
            id: ChatState.search.id,
            name: ChatState.search.name,
            project: ChatState.search.project,
            folder: ChatState.search.folder,
            seed: ChatState.search.seed,
            agentId: 't9',
            state: AgentState.stopped,
            stop: AgentStop.error,
            since: FailedState.askedAt,
            attention: [for (var n = 1; n <= 20; n++) 'line $n'].join('\n'),
          ),
        ],
      );
      await pumpApp(tester, backend: backend);

      await showChat(tester, ChatState.search.id);

      expect(
        onCard([for (var n = 9; n <= 20; n++) 'line $n'].join('\n')),
        findsOneWidget,
      );
    },
  );
}
