import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';

import '../support/decision_panel.dart' show wordsIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show firstRulePressed;

// A page names the chat that holds it on the phone too (navigation/p6 A):
// its sheet's field for a new note says whose agent the note goes to; its
// bar names the page once, its title over the version it shows, and no
// chat (page-bar/p1 A).

void main() {
  readsSemantics();

  group('Given Design pages holding the decisions page, on the phone,', () {
    late FakePageWeb web;

    setUp(() => web = FakePageWeb());

    testWidgets(
      'when it opens full screen, '
      'then its bar says its title, then its file and its version under it, and no chat.',
      (tester) async {
        await startPhoneWithPage(tester, KestrelPages.backend(), web);

        await openPageIn(tester, id: PagesPage.id);

        expect(wordsIn(tester, inPage(find.byType(PhoneAppBar))).take(4), [
          'Decisions page',
          'design/decisions/index.html',
          ' · ',
          'v2',
        ]);
      },
    );

    testWidgets(
      'when it opens full screen and the page tells a long press noted its first rule, '
      "then the sheet's field for the new note says it is for Design pages' agent.",
      (tester) async {
        await startPhoneWithPage(tester, KestrelPages.backend(), web);
        await openPageIn(tester, id: PagesPage.id);

        web.shown.tell(firstRulePressed(web.shown.sizes.last));
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: theSheet,
            matching: find.text('Write a note for Design pages'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
