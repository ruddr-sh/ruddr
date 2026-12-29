import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewNoteCard, SheetThread;

import '../shell/begun_note_waits_test.dart'
    show
        begun,
        beginOnTheRule,
        panelOf,
        publishV2,
        sendFromElsewhere,
        versionsOf;
import '../shell/begun_stays_test.dart' show ruleStands;
import '../shell/page_pane_test.dart' show pageWords;
import '../support/app.dart';
import '../support/begun.dart' show heldIn;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';

// On the phone, a note you've begun on a page waits for the sheet's list, and
// goes as the desktop sends it (L692).

void main() {
  readsSemantics();

  group(
    "Given a note begun on the page's rule on the phone, the page left since, n1's agent having replied,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(view: PagesPage.v1Talked);
        web = FakePageWeb();
      });

      Future<void> beginAndLeave(WidgetTester tester) async {
        await startPhoneWithPage(tester, backend, web);
        await showChat(tester, PagesPage.chat.id);
        await openPageIn(tester);
        await beginOnTheRule(tester, web, begun);
        panelOf(tester).close();
        await letPageSettle(tester);
      }

      testWidgets('when the page is opened on n1, '
          "then the sheet shows n1's thread.", (tester) async {
        await beginAndLeave(tester);

        await openPageIn(tester, shows: const PageNoteShows('n1'));
        ruleStands(web);
        await letPageSettle(tester);

        expect(find.byType(SheetThread), findsOneWidget);
        expect(find.byType(NewNoteCard), findsNothing);
      });

      testWidgets(
        "when the page is opened on n1 and the sheet's ‹ Threads is tapped, "
        'then the note is open again, holding your words.',
        (tester) async {
          await beginAndLeave(tester);
          await openPageIn(tester, shows: const PageNoteShows('n1'));
          await letPageSettle(tester);

          await backToTheList(tester);
          ruleStands(web);
          await letPageSettle(tester);

          expect(heldIn(tester, pageWords), begun);
        },
      );
    },
  );

  testWidgets(
    "Given a note begun on the page's rule on the phone, its card up, "
    'when the agent publishes v2, which waits for it, and the desktop sends it, '
    'then its card is gone, and the page shows v2.',
    (tester) async {
      final backend = PagesPage.backend();
      final web = FakePageWeb();
      await startPhoneWithPage(tester, backend, web);
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);
      await beginOnTheRule(tester, web, begun);

      await publishV2(tester, backend);
      final waited = !versionsOf(web).contains(2);
      await sendFromElsewhere(tester, backend, begun);
      await letPageSettle(tester);

      expect(waited, isTrue);
      expect(find.byType(NewNoteCard), findsNothing);
      expect(versionsOf(web), contains(2));
    },
  );
}
