import 'package:flutter_test/flutter_test.dart';

import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_question_options_test.dart' show drawnBackend;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_answers_test.dart' show openP9InItsSheet;
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;

// A page's question in the phone's sheet over its drawing (asks/p1 A), as
// beside it given the window: the option you pick takes the page to the
// state it's drawn in, its question's element in the room above the
// sheet.

void main() {
  readsSemantics();

  testWidgets(
    'Given the phone, the decisions page open with P9 whole in its sheet, its A drawn at #d-card and its B at #d-tryit, '
    'when B is picked in the sheet, '
    "then the page goes to #d-tryit, P9's element above the sheet as it stood at P9's own state.",
    (tester) async {
      final web = webWith(n4: n4OnPhone, n1: n1OnPhone);
      await startPhoneWithPage(
        tester,
        drawnBackend(
          PagesPage.p9,
          PagesPage.p9ViewDrawn(a: '#d-card', b: '#d-tryit'),
        ),
        web,
      );
      await openP9InItsSheet(tester);

      final b = inSheet(find.text('In the App tab'));
      await tester.ensureVisible(b);
      await settle(tester);
      await tester.tap(b);
      await letPageSettle(tester);

      final went = web.shown.wentTo;
      expect(
        (
          address: went.last.address,
          path: went.last.path,
          above:
              went.last.covered > 0 && went.last.covered == went.first.covered,
        ),
        (address: '#d-tryit', path: PagesPage.p9.pageOn, above: true),
      );
    },
  );
}
