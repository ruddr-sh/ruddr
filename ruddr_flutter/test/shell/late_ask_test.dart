import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/attention.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/late_ask.dart';
import '../support/motion.dart';
import '../support/system.dart';

// A permission whose hook asks late, once its agent's own dialog has its
// card (S657): it's one Allow?, and one card, which turns from the dialog's
// into the hook's where it stands.

void main() {
  group("Given Retry fix open at Claude's own dialog,", () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = FakeBackend(chats: FailedState.atRest(FailedState.blocked)),
    );

    testWidgets('when its hook asks for "git push" after all, '
        "then one card asks for it, the dialog's gone with no line.", (
      tester,
    ) async {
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

    testWidgets('when its hook asks for "git push" after all, '
        "then the dialog's card fades away where it stood.", (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);

      await hookAsksLate(tester, backend, command: 'git push');
      final dialog = onCard('Claude showed its own dialog');
      final shown = await eachFrame<double?>(
        tester,
        motionLimit,
        () => dialog.evaluate().isEmpty ? null : opacityOf(tester, dialog),
      );

      expect(shown, fadesEachFrameAway);
    });

    testWidgets('when its hook asks for "git push" after all, '
        "then its card's height glides to the hook's own.", (tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.retryFix.id);
      double height() => tester.getSize(find.byType(AttentionPiece)).height;

      await hookAsksLate(tester, backend, command: 'git push');
      final heights = await eachFrame(tester, motionLimit, height);
      await settle(tester);

      expect(heights, stepsEachFrameTo(height()));
    });

    testWidgets(
      'when its hook asks for "git push" after all, under reduced motion, '
      "then one frame shows the hook's card alone, at rest.",
      (tester) async {
        setReducedMotion(tester);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.retryFix.id);

        await hookAsksLate(tester, backend, command: 'git push');
        await tester.pump();

        expect(
          (
            asks: onCard('git push').evaluate().length,
            dialog: onCard('Claude showed its own dialog').evaluate().length,
            moving: moving(tester),
          ),
          (asks: 1, dialog: 0, moving: false),
        );
      },
    );
  });
}
