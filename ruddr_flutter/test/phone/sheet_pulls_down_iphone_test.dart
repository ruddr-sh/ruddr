import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import '../support/page_fixtures.dart';
import '../support/semantics.dart';
import '../support/sheet_pulls.dart';
import 'sheet_pulls_down_test.dart' show pastTop, showN4;
import 'sheet_pulls_up_test.dart' show footScroll, sheetTopOf;

// A419 on an iPhone, whose scroll goes on past its foot, less than the
// finger, and comes back so. By itself: the app keeps the platform it first
// drew on.

void main() {
  readsSemantics();

  // An iPhone's scroll goes on past its foot, less than the finger, and
  // comes back so (the app-reviewer's A419 round 1).
  testWidgets(
    "Given n4's thread in the page's sheet on an iPhone, short enough to show whole, "
    'when it is pulled up 100 px past its foot and then down 160 px in the same pull, '
    'then the sheet goes down only once the thread is back at its top.',
    (tester) async {
      await showN4(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(seenVersion: 1),
          view: PagesPage.v1TenNotes,
          questions: [PagesPage.p9],
        ),
      );
      final rested = sheetTopOf(tester);
      final pull = await takeHold(tester, footScroll, up: true);
      await moveOn(tester, pull, -100);
      final bounced = pastTop(tester);

      final seen = <({double sheet, double pastTop})>[];
      for (var move = 0; move < 20; move++) {
        await moveOn(tester, pull, 8);
        seen.add((
          sheet: sheetTopOf(tester) - rested,
          pastTop: pastTop(tester),
        ));
      }
      await pull.up();

      expect(
        [
          bounced,
          seen.where((at) => at.sheet > .1 && at.pastTop > .1).toList(),
          seen.last.sheet,
        ],
        [greaterThan(10), isEmpty, greaterThan(40)],
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
