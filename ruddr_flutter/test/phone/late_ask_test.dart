import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/late_ask.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// A permission whose hook asks late is one card on the phone as on the
// desktop (S657), and your answer is that card's.

void main() {
  group("Given Retry fix open on the phone at Claude's own dialog,", () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = FakeBackend(chats: FailedState.atRest(FailedState.blocked)),
    );

    testWidgets('when its hook asks for "git push" after all, '
        "then one card asks for it, the dialog's gone with no line.", (
      tester,
    ) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);

      await hookAsksLate(tester, backend, command: 'git push');
      await settle(tester);

      expect(
        (
          cards: find.byType(AttentionPiece).evaluate().length,
          asks: onCard('git push').evaluate().length,
          allows: onCard('Allow').evaluate().length,
          dialog: onCard('Claude showed its own dialog').evaluate().length,
          unanswered: onCard('No answer').evaluate().length,
        ),
        (cards: 1, asks: 1, allows: 1, dialog: 0, unanswered: 0),
      );
    });

    testWidgets(
      'when its hook asks for "git push" after all, and you tap Allow, '
      "then your Allow answers the Allow? the dialog's card came with.",
      (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.retryFix.id);
        await hookAsksLate(tester, backend, command: 'git push');
        await settle(tester);

        await tester.tap(onCard('Allow'));
        await tester.pump();

        expect(backend.answered, [
          (FailedState.blocked.approvals.single.id, true),
        ]);
      },
    );
  });
}
