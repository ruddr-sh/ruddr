import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../shell/thread_foot_test.dart'
    show endsIn, longP8Reply, n4Reply, n4Talk, p8ReplyEnd, scrollToFoot, talkIn;
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone;

// On the phone, a thread open at its foot follows what comes in, as the
// chat's thread does (L69): a page's note in its sheet, and a decision's
// thread on its screen.

void main() {
  readsSemantics();

  testWidgets(
    "Given the decisions page full screen on the phone from its card, n4 picked in the threads its sheet's ‹ Threads brings up, its sheet holding all of its thread, "
    'when its agent replies at more length than the sheet holds, '
    "then the reply ends at the sheet's foot, in sight.",
    (tester) async {
      final backend = twoNotesBackend();
      await startPhoneWithPage(
        tester,
        backend,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await backToTheList(tester);
      await tester.tap(n4Row);
      await letPageSettle(tester);

      backend.replyInPageNote(
        PagesPage.id,
        'n4',
        [for (final entry in n4Talk) entry.words!, n4Reply].join(' '),
      );
      await deliver(tester);
      await settle(tester);

      expect(
        tester.getRect(
          find.descendant(
            of: theSheet,
            matching: find.textContaining(n4Reply, findRichText: true),
          ),
        ),
        endsIn(tester.getRect(talkIn(theSheet))),
      );
    },
  );

  testWidgets('Given P8 at v2 on its screen on the phone, with your note on '
      'A and the patch it brought, its question scrolled to its foot, '
      'when its agent replies at more length than the screen holds, '
      "then the reply ends at the screen's foot, in sight.", (tester) async {
    final backend = DecisionsPage.backend(
      views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
    );
    await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
    await scrollToFoot(tester, find.byType(DecisionScreen));

    backend.tellView(
      DecisionsPage.p8.id,
      DecisionsPage.p8Patched.copyWith(
        thread: [...DecisionsPage.p8Patched.thread, longP8Reply(p8ReplyEnd)],
      ),
    );
    await deliver(tester);
    await settle(tester);

    expect(
      tester.getRect(wordsOnDecision(p8ReplyEnd)),
      endsIn(tester.getRect(talkIn(find.byType(DecisionScreen)))),
    );
  });
}
