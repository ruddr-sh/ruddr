import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_margin_test.dart' show lineOf;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;

// A question open whole in the page's margin (the owner, 2026-11-14: "the
// link of a decision can pass above the header if its element passes below
// it; and two scrollbars are being shown overlapping (one of the page, the
// other of the decision)."; L109): its line stays inside the page's view,
// and each scrollbar stands beside what it scrolls, the question's at the
// margin's end and the page's by the line between them.

/// On Windows, where a question's own scroll draws its scrollbar: every
/// test here, as the app's themes keep the platform they were first made
/// on.
final windows = TargetPlatformVariant.only(TargetPlatform.windows);

/// P9's scrollbar in the margin, the app's one scrollbar: the first in it,
/// around its thread, before its answer's field's.
Finder get p9Bar => inPage(
  find.descendant(
    of: find.byType(DecisionPane),
    matching: find.byType(QuietScrollbar),
  ),
).first;

/// The page's scrollbar, the app's own, beside the margin: the one that
/// isn't in it.
Finder get pageBar => inPage(
  find.byWidgetPredicate(
    (widget) =>
        widget is QuietScrollbar &&
        widget.child is SingleChildScrollView &&
        (widget.child as SingleChildScrollView).child is SizedBox,
  ),
);

/// Shows v1 given the window, three windows tall, with [shows] in the
/// margin, or none with the list.
Future<void> showTall(WidgetTester tester, {required PageShows shows}) async {
  final web = marginWeb();
  await startWithPage(tester, marginBackend(), web);
  await openPageExpanded(tester, shows: shows);
  web.shown
    ..height = 3 * web.shown.sizes.last.height
    ..tellPlaces();
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets('Given v1 given the window on Windows, P9 opened in the '
      "margin, its element 300 points down the page's window, "
      'when the page scrolls 400 points down, '
      "then P9's line ends at the top edge of the page's view.", (
    tester,
  ) async {
    final web = marginWeb();
    await startWithPage(tester, marginBackend(), web);
    await openPageExpanded(tester, shows: PageQuestionShows(PagesPage.p9.id));

    web.shown.scrollBy(400);
    await tester.pump();

    expect(lineOf(tester)?.end.dy, tester.getTopLeft(thePage).dy);
  }, variant: windows);

  testWidgets('Given v1 given the window, three windows tall, on Windows, '
      'when P9 opens whole in the margin, '
      "then the page's scrollbar stands by the line between the page and the "
      "margin, apart from P9's at the margin's end.", (tester) async {
    await showTall(tester, shows: PageQuestionShows(PagesPage.p9.id));

    expect(
      (
        page: tester.getRect(pageBar).right <= tester.getRect(theMargin).left,
        p9: tester.getRect(p9Bar).right,
      ),
      (page: true, p9: tester.getRect(theMargin).right),
    );
  }, variant: windows);

  testWidgets('Given v1 given the window, three windows tall, on Windows, '
      'when Threads is clicked, its cards in the margin and no question whole, '
      "then the page's one scrollbar stands at the margin's end.", (
    tester,
  ) async {
    await showTall(tester, shows: const PageList());

    await openThreads(tester);

    expect(
      tester.getRect(pageBar).right,
      moreOrLessEquals(tester.getRect(theMargin).right),
    );
  }, variant: windows);
}
