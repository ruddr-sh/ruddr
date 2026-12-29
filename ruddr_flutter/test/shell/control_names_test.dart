import 'dart:ui' show CheckedState;

import 'package:flutter/semantics.dart' show SemanticsAction, SemanticsData;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart' show PagesFind;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/agents_page_fixtures.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart' show ChatState;
import '../support/pages.dart' show letPageSettle;
import '../support/rail_find.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'view_header_find_test.dart' show openViewIn, wordsIn;

// What a button says to a screen reader is its own, wherever it stands: the ×
// of a search is heard by its name beside the field it clears, and what its
// tip or its choice adds to a control is heard with it (A595).

/// What a screen reader hears of the one thing whose name begins with
/// [name], all that's joined to it included.
SemanticsData heardAs(String name) => screenReaderNodes()
    .map((node) => node.getSemanticsData())
    .singleWhere((heard) => heard.label.startsWith(name));

void main() {
  readsSemantics();

  testWidgets("Given 'sync' typed in the rail's Find on the desktop, "
      'when a screen reader taps Close Find by its name, '
      'then Find is gone (A595).', (tester) async {
    await showAgentsPage(
      tester,
      AgentsPage.backend(),
      chat: ChatState.designPages.id,
    );
    await clickRailGlass(tester);
    await typeInRailFind(tester, 'sync');

    await doByName(tester, FindField.closeLabel);

    expect(railFind, findsNothing);
  });

  testWidgets(
    "Given 'state' typed in Find over kestrel's Pages on the desktop, "
    'when a screen reader taps Clear by its name, '
    'then Find is empty (A595).',
    (tester) async {
      await openViewIn(tester, ProjectPage.pages, width: 1280);
      final words = wordsIn(find.byType(PagesFind));
      await tester.enterText(words, 'state');
      await letPageSettle(tester);

      await doByName(tester, FindField.clearLabel);

      expect(tester.widget<EditableText>(words).controller.text, isEmpty);
    },
  );

  testWidgets(
    "Given the picker's review given the window on the desktop, a commit in it since your last review, "
    'when Commits is clicked, '
    'then a screen reader hears All changes as the choice made, and taps it there (A595).',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
              seenAt: ReviewPage.seenAt,
              seen: [ReviewPage.seenAfterFirst],
            ),
          ),
        ),
      );
      await openReviewExpanded(tester);

      await tester.tap(inReviewList(find.text('Commits')));
      await letPageSettle(tester);

      final choice = heardAs('All changes');
      expect(
        (checked: choice.flagsCollection.isChecked, taps: _taps(choice)),
        (checked: CheckedState.isTrue, taps: true),
      );
    },
  );

  testWidgets(
    "Given the picker's review on the desktop, "
    'when it opens given the window, '
    "then a screen reader hears Mark and go to the next's key with its name, on what it taps (A595).",
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());

      await openReviewExpanded(tester);

      final mark = heardAs('Mark and go to the next');
      expect(
        (key: mark.tooltip.contains('Space'), taps: _taps(mark)),
        (key: true, taps: true),
      );
    },
  );
}

bool _taps(SemanticsData data) => data.hasAction(SemanticsAction.tap);
