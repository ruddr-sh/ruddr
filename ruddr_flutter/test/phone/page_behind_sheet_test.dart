import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewNoteCard, PageThreadList, SheetThread;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/page_margin_test.dart' show webWith;
import '../support/builds.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show n1OnPhone, openAtQuestion, risingLineOf;

// A420: a page on the phone scrolls behind a sheet at rest with no more
// work than it takes alone (the owner, 2026-12-22: "scrolling a page on
// mobile behind a reduced bottom sheet makes the scroll laggy. Closing the
// sheet makes it scroll fast as normal"). As the page scrolls it tells where
// its notes stand, and where the element a new note is on stands: only the
// light line reads those on the phone.

/// n4's element, the page's first rule, 300 points down the page's window,
/// above the sheet at rest.
const n4Lower = Rect.fromLTWH(24, 300, 300, 22);

/// The decisions page on the phone from its card, on [backend], n4's
/// element where [n4] says, and the sheet on the page's threads, at rest.
Future<FakePageWeb> openOnTheList(
  WidgetTester tester, {
  required FakeBackend backend,
  required Rect n4,
}) async {
  final web = webWith(n4: n4, n1: n1OnPhone);
  await openAtQuestion(tester, web, backend: backend);
  await backToTheList(tester);
  return web;
}

/// How many widgets of type [T] the page's sheet holds.
int heldInTheSheet<T extends Widget>() =>
    find.descendant(of: theSheet, matching: find.byType(T)).evaluate().length;

/// Scrolls the page [by] points down, 8 a frame, as the page tells where
/// its notes stand on each, and where the element the window follows
/// stands while it follows one.
Future<void> scrollPageDown(
  WidgetTester tester,
  FakePageWeb web,
  double by,
) async {
  for (var moved = 0.0; moved < by; moved += 8) {
    web.shown.scrollBy(8);
    await tester.pump();
  }
}

/// How many widgets built while [during] ran, and what was done under the
/// page's sheet meanwhile.
Future<({int built, Work sheet})> workOf(Future<void> Function() during) async {
  var built = -1;
  final sheet = await workUnder(theSheet, () async {
    built = await buildsOf<Widget>(during);
  });
  return (built: built, sheet: sheet);
}

/// Nothing built, and nothing under the sheet built, made, laid out or
/// painted.
const nothingDone = (
  built: 0,
  sheet: (built: 0, made: 0, laidOut: 0, painted: 0),
);

void main() {
  readsSemantics();

  testWidgets(
    'Given the decisions page on the phone from its card, its threads long, '
    'and a new note on its first rule 300 points down in the sheet, the page telling where the rule stands as it scrolls, '
    'when the page scrolls 160 points down, 8 a frame, '
    'then nothing builds, and nothing in the sheet is laid out or painted again, the new note still in it (A420).',
    (tester) async {
      final web = await openOnTheList(
        tester,
        backend: LongSheets.backend(),
        n4: n4Lower,
      );
      web.shown
        ..anchoredAt = n4Lower
        ..tell(
          PageNoteClick(
            path: PagesPage.n4.path!,
            tag: 'li',
            text: PagesPage.n4.text!,
            rect: n4Lower,
            viewport: web.shown.sizes.last,
            address: '#d-card',
            name: 'From the card',
          ),
        );
      await letPageSettle(tester);

      final work = await workOf(() => scrollPageDown(tester, web, 160));

      expect(
        (work: work, holds: heldInTheSheet<NewNoteCard>()),
        (work: nothingDone, holds: 1),
      );
    },
  );

  group('Given the decisions page on the phone from its card, its threads long, '
      "and n4's thread at rest in the sheet, its element 300 points down,", () {
    /// Opens n4's thread from the sheet's list.
    Future<FakePageWeb> openN4(WidgetTester tester) async {
      final web = await openOnTheList(
        tester,
        backend: LongSheets.backend(),
        n4: n4Lower,
      );
      await tester.tap(
        inPage(
          find.textContaining(PagesPage.n4.words!, findRichText: true),
        ).first,
      );
      await letPageSettle(tester);
      return web;
    }

    testWidgets(
      'when the page scrolls 160 points down, 8 a frame, '
      "then nothing builds, and nothing in the sheet is laid out or painted again, n4's thread still in it (A420).",
      (tester) async {
        final web = await openN4(tester);

        final work = await workOf(() => scrollPageDown(tester, web, 160));

        expect(
          (work: work, holds: heldInTheSheet<SheetThread>()),
          (work: nothingDone, holds: 1),
        );
      },
    );

    testWidgets(
      'when the page scrolls 160 points down, 8 a frame, '
      "then the light line ends 160 points higher, on n4's element as it stands (A420).",
      (tester) async {
        final web = await openN4(tester);
        final before = risingLineOf(tester)!.end;

        await scrollPageDown(tester, web, 160);

        expect(risingLineOf(tester)!.end.dy, before.dy - 160);
      },
    );
  });

  testWidgets(
    "Given the decisions page on the phone from its card, its threads long, and its threads' list at rest in the sheet, "
    'when the page scrolls 160 points down, 8 a frame, '
    "then nothing builds, and nothing in the sheet is laid out or painted again, the threads' list still in it (A420).",
    (tester) async {
      final web = await openOnTheList(
        tester,
        backend: LongSheets.backend(),
        n4: n4Lower,
      );

      final work = await workOf(() => scrollPageDown(tester, web, 160));

      expect(
        (work: work, holds: heldInTheSheet<PageThreadList>()),
        (work: nothingDone, holds: 1),
      );
    },
  );
}
