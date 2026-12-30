import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show ChoiceHead;

import '../shell/review_choice_head_test.dart'
    show dayBefore, headButtonsOf, headRowsOf, readsWhole, reviewWith;
import '../support/keys.dart' show findTip, tipSays;
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show inSheetThread;
import 'review_phone_test.dart' show phoneThreads;

// The head of GitHub's card of a thread on the phone's sheet, as it runs short of
// room (L551): by the desktop's rule, its lines and Ask Design pages read whole
// beside Preview and Resolve; and On its way, where it gives way, is a tap on its
// mark away.

/// The head of the thread the sheet shows.
Finder get sheetHead => inSheetThread(find.byType(ChoiceHead));

/// Opens PR #212's review on a phone [size] big, on [backend], and taps
/// Threads and tvaldez's thread's row in its list, which opens the thread
/// on the sheet.
Future<void> openThreadOnSheet(
  WidgetTester tester,
  FakeBackend backend, {
  required Size size,
}) async {
  await openReviewOnPhone(tester, backend, size: size);
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
}

/// Taps Threads, its Resolved, one thread under it, then that thread's row,
/// which opens it on the sheet again.
Future<void> openFromResolved(WidgetTester tester) async {
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('RESOLVED')));
  await letPageSettle(tester);
  final row = inReviewList(findWords('Lines 42–43  picker.dart'));
  await tester.ensureVisible(row);
  await letPageSettle(tester);
  await tester.tap(row);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review on a phone 360 wide, tvaldez's thread on GitHub on the picker's lines 42 to 43, "
    'when it opens on the sheet, '
    'then nothing overflows, its head reads its lines and Ask Design pages whole, and Preview and Resolve here stand in it.',
    (tester) async {
      await openThreadOnSheet(
        tester,
        reviewWith([dayBefore]),
        size: const Size(360, 800),
      );

      expect(tester.takeException(), isNull);
      expect(
        readsWhole(tester, sheetHead, ['Lines 42–43', 'Ask Design pages']),
        isTrue,
      );
      expect(headButtonsOf(tester, sheetHead), ['Preview', 'Resolve here']);
    },
  );

  testWidgets(
    "Given PR #212's review on a phone 360 wide, your Resolve here of tvaldez's thread on GitHub held by the server past its wait, and the thread opened again from Resolved, its lines whole and no words On its way beside them, "
    "when its head's mark is tapped, "
    'then its tip says On its way.',
    (tester) async {
      final backend = reviewWith([dayBefore])
        ..notedAfter = Completer<void>().future;
      await openThreadOnSheet(tester, backend, size: const Size(360, 800));
      await tester.tap(inSheetThread(find.bySemanticsLabel('Resolve here')));
      await letPageSettle(tester);
      await tester.pump(Acts.wait);
      await letPageSettle(tester);
      await openFromResolved(tester);
      final rows = headRowsOf(tester, sheetHead);
      final mark = find.descendant(
        of: sheetHead,
        matching: findTip('On its way'),
      );

      await tester.tap(mark);
      await letPageSettle(tester);

      expect(rows, [
        ['Lines 42–43', 'Ask Design pages'],
      ]);
      expect(tipSays(mark, 'On its way'), findsOneWidget);
    },
  );
}
