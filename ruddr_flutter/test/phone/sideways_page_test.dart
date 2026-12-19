import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';

import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import 'page_screen_test.dart' show n1OnPhone, n4OnPhone;
import 'sideways_test.dart' show bars, setKeyboard;

// A page on a phone turned sideways, which keeps the phone's frame (L122):
// a question opened from its sheet opens whole there, the sheet taking up
// to three quarters of the page's room.

/// A phone turned sideways, as wide as a Pixel 7 is tall.
const sideways = Size(915, 412);

/// P9's box, at the foot of its question in the sheet.
Finder get p9Box => find.descendant(
  of: theSheet,
  matching: find.descendant(
    of: find.byType(DecisionFoot),
    matching: find.byType(EditableText),
  ),
);

/// P9's row in the sheet's list of the page's threads.
Finder get p9Row =>
    find.descendant(of: theSheet, matching: find.textContaining('P9 · '));

/// The first of P9's options, in the sheet.
Finder get firstOption => find.descendant(
  of: theSheet,
  matching: find.text('An overlay with its own instance'),
);

/// Opens Design pages' page on a phone turned sideways, from its card, and
/// takes the sheet back to the page's threads, and waits out what that
/// moves.
Future<void> showThreadsSideways(WidgetTester tester) async {
  tester.view.padding = bars;
  tester.view.viewPadding = bars;
  await startPhoneWithPage(
    tester,
    twoNotesBackend(),
    webWith(n4: n4OnPhone, n1: n1OnPhone),
    size: sideways,
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  await backToTheList(tester);
}

/// Opens P9 from its row in the sheet of the page shown as
/// [showThreadsSideways] shows it, and waits out what that moves.
Future<void> openP9FromTheSheet(WidgetTester tester) async {
  await showThreadsSideways(tester);
  await tester.tap(p9Row);
  await letPageSettle(tester);
}

/// Whether [finder]'s widget stands whole in sight in the sheet: inside it,
/// and inside each view that scrolls around it.
bool wholeInTheSheet(WidgetTester tester, Finder finder) {
  var sight = tester.getRect(theSheet);
  for (final view
      in find
          .ancestor(of: finder, matching: find.byType(Scrollable))
          .evaluate()) {
    final box = view.renderObject! as RenderBox;
    sight = sight.intersect(box.localToGlobal(Offset.zero) & box.size);
  }
  final rect = tester.getRect(finder);
  return rect.top >= sight.top - precisionErrorTolerance &&
      rect.bottom <= sight.bottom + precisionErrorTolerance;
}

void main() {
  readsSemantics();

  testWidgets(
    "Given Design pages' page on a phone turned sideways, its sheet on the page's threads, "
    "when P9's row in the sheet is tapped, "
    "then the sheet's head, P9's head, its question and its box show whole in it, nothing overflowing.",
    (tester) async {
      await showThreadsSideways(tester);

      await tester.tap(p9Row);
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      expect(
        (
          nav: wholeInTheSheet(
            tester,
            find.descendant(of: theSheet, matching: find.text('1 of 1')),
          ),
          head: wholeInTheSheet(
            tester,
            find.descendant(of: theSheet, matching: find.text('Waits on you')),
          ),
          question: wholeInTheSheet(
            tester,
            find.descendant(
              of: theSheet,
              matching: find.text(PagesPage.p9Question),
            ),
          ),
          box: wholeInTheSheet(tester, p9Box),
        ),
        (nav: true, head: true, question: true, box: true),
      );
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, "
    'when its body is scrolled to its first option, '
    'then that option shows whole in the sheet.',
    (tester) async {
      await openP9FromTheSheet(tester);

      await tester.ensureVisible(firstOption);
      await letPageSettle(tester);

      expect(wholeInTheSheet(tester, firstOption), isTrue);
    },
  );

  testWidgets(
    "Given P9 opened from the sheet of Design pages' page on a phone turned sideways, "
    'when the keyboard comes up 200 px tall, '
    'then its box stands whole above the keyboard, nothing overflowing.',
    (tester) async {
      await openP9FromTheSheet(tester);

      setKeyboard(tester, 200);
      await letPageSettle(tester);

      expect(tester.takeException(), isNull);
      final box = tester.getRect(p9Box);
      expect(box.bottom, lessThanOrEqualTo(sideways.height - 200));
      expect(wholeInTheSheet(tester, p9Box), isTrue);
    },
  );
}
