import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'attention_test.dart' as attention;

/// The push's Allow?, as Retry fix's card showed it.
final push = FailedState.asking.approvals.single;

/// Retry fix with no Allow? waiting.
final asksNothing = FailedState.asking.copyWith(approvals: []);

/// The line of the push's Allow? once it went with [end], at 14:30, when the
/// server first listed it pending.
ApprovalLine pushLine(ApprovalEnd end) => ApprovalLine(
  id: 'approval:push',
  at: FailedState.askedAt,
  approval: push,
  end: end,
);

/// The information line of the open chat that says [what].
InfoLineRow lineSaying(WidgetTester tester, String what) =>
    tester.widget<InfoLineRow>(
      find.byWidgetPredicate(
        (widget) => widget is InfoLineRow && widget.what == what,
      ),
    );

void main() {
  testWidgets(
    "Given Retry fix's thread holding the line of its push's Allow? that you allowed, "
    'when Retry fix opens, '
    'then the line says Allowed, the push and 14:30, plainly, with a check.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: FailedState.atRest(asksNothing),
          threads: {
            ChatState.retryFix.id: [
              ...FailedState.thread,
              pushLine(ApprovalEnd.allowed),
            ],
          },
        ),
        clock: Clock.fixed(FailedState.drawnAt),
      );

      await attention.showChat(tester, ChatState.retryFix.id);

      expect(attention.linesShown(tester), [
        'Allowed | git push origin fix/sync-retry | 14:30',
      ]);
      final line = lineSaying(tester, 'Allowed');
      expect((line.glyph, line.warn), (Glyphs.check, false));
    },
  );

  testWidgets(
    "Given Retry fix's thread holding the line of its push's Allow? that you denied, "
    'when Retry fix opens, '
    'then the line says Denied, the push and 14:30, as a warning.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: FailedState.atRest(asksNothing),
          threads: {
            ChatState.retryFix.id: [
              ...FailedState.thread,
              pushLine(ApprovalEnd.denied),
            ],
          },
        ),
        clock: Clock.fixed(FailedState.drawnAt),
      );

      await attention.showChat(tester, ChatState.retryFix.id);

      expect(attention.linesShown(tester), [
        'Denied | git push origin fix/sync-retry | 14:30',
      ]);
      final line = lineSaying(tester, 'Denied');
      expect((line.glyph, line.warn), (Glyphs.alert, true));
    },
  );

  testWidgets(
    "Given Retry fix's thread holding the line of its push's Allow? that went with no answer, "
    'when Retry fix opens, '
    'then the line says No answer, the push and 14:30, as a warning.',
    (tester) async {
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: FailedState.atRest(asksNothing),
          threads: {
            ChatState.retryFix.id: [
              ...FailedState.thread,
              pushLine(ApprovalEnd.noAnswer),
            ],
          },
        ),
        clock: Clock.fixed(FailedState.drawnAt),
      );

      await attention.showChat(tester, ChatState.retryFix.id);

      expect(attention.linesShown(tester), [
        'No answer | git push origin fix/sync-retry | 14:30',
      ]);
      final line = lineSaying(tester, 'No answer');
      expect((line.glyph, line.warn), (Glyphs.alert, true));
    },
  );

  testWidgets("Given Retry fix open while its hook's Allow? waits, "
      'when its line comes while its row still lists it, '
      "then the line shows in the card's place, with no card.", (tester) async {
    final backend = FakeBackend(
      chats: FailedState.atRest(FailedState.asking),
      threads: {ChatState.retryFix.id: FailedState.thread},
    );
    await pumpApp(
      tester,
      backend: backend,
      clock: Clock.fixed(FailedState.askedAt),
    );
    await attention.showChat(tester, ChatState.retryFix.id);

    backend.endApproval(ChatState.retryFix.id, push, end: ApprovalEnd.noAnswer);
    await deliver(tester);
    await settle(tester);

    expect(attention.inThread('14:30 · in Needs you'), findsNothing);
    expect(attention.linesShown(tester), [
      'No answer | git push origin fix/sync-retry | 14:30',
    ]);
  });
}
