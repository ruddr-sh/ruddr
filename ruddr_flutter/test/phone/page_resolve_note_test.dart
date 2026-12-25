import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/page_docked_test.dart' show n4Row;
import '../shell/page_margin_test.dart' show webWith;
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/page_pane_test.dart' show threadOn;
import '../support/app.dart';
import '../support/motion.dart' show motionLimit;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show narrowPhone;
import '../support/semantics.dart';
import '../support/sheet_pulls.dart' show scrollTo;
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;
import 'page_settled_questions_test.dart' show resolvedInSheet;

// You resolve a page's thread on the phone (L117), from its head in the
// page's sheet, as on the desktop.

void main() {
  readsSemantics();

  group(
    "Given Design pages open on the phone, the decisions page with P9 and P10 open on it and your two open notes, n4 its agent's reply its last word,",
    () {
      late FakeBackend backend;

      setUp(() => backend = marginBackend());

      /// Opens the page from its card at P9, takes the sheet to its list
      /// and opens n4's thread from its row.
      Future<void> openN4(WidgetTester tester) async {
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
      }

      testWidgets(
        "when n4's thread is open in the sheet and its Resolve tapped, "
        'then the server is asked to resolve n4, as you.',
        (tester) async {
          await openN4(tester);

          await tester.tap(inSheet(find.bySemanticsLabel('Resolve')));
          await letPageSettle(tester);

          expect(backend.pageNotesResolved, [(PagesPage.id, 'n4')]);
        },
      );

      testWidgets(
        "when n4's thread is open in the sheet, its Resolve tapped and then the list's Resolved, "
        "then the page's list shows n4 there, its thread away.",
        (tester) async {
          await openN4(tester);

          await tester.tap(inSheet(find.bySemanticsLabel('Resolve')));
          await letPageSettle(tester);
          await tester.tap(resolvedInSheet);
          await letPageSettle(tester);

          expect(
            [
              threadOn(PagesPage.n4.text!),
              inSheet(n4Row),
            ].map((each) => each.evaluate().length),
            [0, 1],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone 360 wide, the decisions page with your two open notes, n4 its agent's reply its last word, the server holding your resolves, "
    "when n4's thread is open in the sheet and its Resolve tapped, and in the frame after it the list's Resolved, "
    'then the list holds n4 there (A425).',
    (tester) async {
      final backend = marginBackend()..notedAfter = Completer<void>().future;
      await startPhoneWithPage(
        tester,
        backend,
        webWith(n4: n4OnPhone, n1: n1OnPhone),
        size: narrowPhone,
      );
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);
      await backToTheList(tester);
      await scrollTo(tester, theSheet, 1);
      await tester.tap(n4Row);
      await letPageSettle(tester);

      await tester.tap(inSheet(find.bySemanticsLabel('Resolve')));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tap(resolvedInSheet);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        [
          threadOn(PagesPage.n4.text!),
          inSheet(n4Row),
        ].map((each) => each.evaluate().length),
        [0, 1],
      );
    },
  );
}
