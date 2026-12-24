import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';

import 'app.dart';
import 'fixtures.dart';

/// What of [text] a card or a line in the open chat's thread draws.
Finder onCard(String text) =>
    find.descendant(of: find.byType(AttentionPiece), matching: find.text(text));

/// Tells [backend] that Retry fix's hook asked for [command] after all, once
/// its agent's own dialog had its card, whose place the ask takes under the
/// dialog's id, as the server tells it (S657), and lets it reach the window.
Future<void> hookAsksLate(
  WidgetTester tester,
  FakeBackend backend, {
  required String command,
}) async {
  final dialog = FailedState.blocked.approvals.single;
  backend.chats = FailedState.atRest(
    FailedState.asking.copyWith(
      approvals: [
        Approval(
          id: dialog.id,
          summary: command,
          requestedAt: dialog.requestedAt,
          tool: 'Bash',
        ),
      ],
    ),
  );
  await deliver(tester);
}
