import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart' show ListScreen;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/theme/sizes.dart' show Sizes;

import '../support/keys.dart' show shownTip;
import '../support/phone.dart';
import '../support/project_terminals.dart' show projectViewNamed, waitOutMotion;
import '../support/project_views.dart';
import '../support/pull_requests.dart' show startOnHarborPhone;

// A project's views on Home are the rail's icons, at a touch's size
// (github-issues/p2 A; navigation.md, *Doors, menus and keys*; L737).

/// harbor's eight views in one row, as Home reads them.
const inOneRow = [
  [
    'Overview',
    'Decisions',
    'Pages',
    'Notes',
    'Issues',
    'PRs',
    'Code',
    'Terminals',
  ],
];

/// The least of a view's width and height, over harbor's eight.
double leastSide(WidgetTester tester) => [
  for (final view in ProjectPage.values)
    viewRect(tester, view.label).size.shortestSide,
].reduce((a, b) => a < b ? a : b);

void main() {
  testWidgets(
    "Given a phone as narrow as Ruddr is drawn for, "
    'when Projects shows harbor, on GitHub, '
    'then its eight views stand in one row, each as wide and as high as a finger needs.',
    (tester) async {
      await startOnHarborPhone(
        tester,
        harborWaiting(decisions: 0),
        page: null,
        size: narrowPhone,
      );

      expect(viewsInRows(tester), inOneRow);
      expect(leastSide(tester), greaterThanOrEqualTo(Sizes.phone.menuRow));
    },
  );

  testWidgets(
    "Given a phone as narrow as Ruddr is drawn for, its text at its largest, "
    'when Projects shows harbor, two of its decisions waiting on you, '
    'then its eight views stand in one row still, all inside the screen.',
    (tester) async {
      setTextScaleOfPhone(largestText);

      await startOnHarborPhone(
        tester,
        harborWaiting(decisions: 2),
        page: null,
        size: narrowPhone,
      );

      expect(viewsInRows(tester), inOneRow);
      expect(viewRect(tester, 'Overview').left, greaterThanOrEqualTo(0));
      expect(
        viewRect(tester, 'Terminals').right,
        lessThanOrEqualTo(narrowPhone.width),
      );
    },
  );

  testWidgets('Given harbor open in Projects on the phone, '
      'when you press its Notes long, '
      'then its name shows and no screen opens.', (tester) async {
    await startOnHarborPhone(tester, harborWaiting(decisions: 0), page: null);

    final press = await tester.startGesture(
      tester.getCenter(projectViewNamed('Notes')),
    );
    await tester.pump(kLongPressTimeout);
    await waitOutMotion(tester);
    final named = find
        .descendant(of: shownTip, matching: find.text('Notes'))
        .evaluate()
        .length;
    await press.up();
    await waitOutMotion(tester);

    expect(
      (named: named, screens: find.byType(ListScreen).evaluate().length),
      (named: 1, screens: 0),
    );
  });
}
