import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;
import 'package:ruddr_flutter/src/shell/review_list.dart' show unscopeLabel;
import 'package:ruddr_flutter/src/shell/state_today.dart' show TodayWork;

import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'review_phone_test.dart' show phoneThreads;
import 'state_today_test.dart' show openTodayOnPhone;

// A unit you pick scopes a team's review on the phone too (A297;
// review.md, *A unit scopes the review*, review-r5/p2 A): its chip stands
// over the list's keys, Back clears it before it leaves the review, as its
// × does (A297's answer), its Threads hold the unit's threads alone,
// and the state strip's card opens the review narrowed to its unit.

/// The review of Sync v2's team's work over its chat, from its card's Open
/// review in the chat.
Future<void> openTeamReviewOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await showStatePageOnPhone(tester, backend, TeamReview.chat.id);
  await tester.tap(find.text('Open review'));
  await letPageSettle(tester);
}

/// Taps the review list's row reading [words], and waits out what it
/// moves.
Future<void> tapInList(WidgetTester tester, String words) async {
  await tester.tap(inReviewList(find.text(words)));
  await letPageSettle(tester);
}

/// Presses the system's Back, and waits out what it moves.
Future<void> pressBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await letPageSettle(tester);
}

/// The list's texts down to its keys: the chip's, while it stands, the
/// progress, then the keys.
String listHeadOf(WidgetTester tester) {
  final listed = reviewListed(tester);
  final last = listed.indexWhere((each) => each.startsWith('Commits'));
  return listed.take(last + 1).join(' / ');
}

void main() {
  readsSemantics();

  group(
    "Given Sync v2's team's work on the phone, its review open from its card in the chat: what landed on sync-v2, A110 in review in round 2 adding two lines to card.dart, and S128 fixing round 1's findings adding a line to each of timing_test.dart and clock_test.dart,",
    () {
      late FakeBackend backend;

      setUp(() => backend = TeamReview.backend(review: TwoUnits.review()));

      testWidgets(
        "when S128's row is tapped and Back is pressed, "
        'then its list stands narrowed to S128, its chip over the keys (review-r5/p2 A).',
        (tester) async {
          await openTeamReviewOnPhone(tester, backend);

          await tapInList(tester, "S128 The server's timing tests hold");
          await pressBack(tester);

          expect(
            listHeadOf(tester),
            "S128 The server's timing tests hold / "
            "implementer · fixing round 1's findings · 2 files / "
            '2 changes to review / +2 −0 / Units 2 / Files 2 / Threads / Commits 1',
          );
        },
      );

      testWidgets(
        "when S128's row is tapped and Back is pressed twice, "
        "then the review still stands, its list the team's again, with no chip (A297's answer).",
        (tester) async {
          await openTeamReviewOnPhone(tester, backend);

          await tapInList(tester, "S128 The server's timing tests hold");
          await pressBack(tester);
          await pressBack(tester);

          expect(
            (
              screen: find.byType(ReviewScreen).evaluate().length,
              head: listHeadOf(tester),
            ),
            (
              screen: 1,
              head:
                  '4 changes to review / +5 −0 / Units 2 / Files 4 / Threads / Commits 3',
            ),
          );
        },
      );

      testWidgets(
        "when S128's row is tapped, Back is pressed and its chip's × is tapped, "
        "then its list is the team's again, with no chip (A297's answer).",
        (tester) async {
          await openTeamReviewOnPhone(tester, backend);

          await tapInList(tester, "S128 The server's timing tests hold");
          await pressBack(tester);
          await tester.tap(inReviewList(find.bySemanticsLabel(unscopeLabel)));
          await letPageSettle(tester);

          expect(
            listHeadOf(tester),
            '4 changes to review / +5 −0 / Units 2 / Files 4 / Threads / Commits 3',
          );
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's work on the phone, its review open from its card in the chat, with the reviewer's findings on A110's card.dart line 1, The card opens past the window's edge., and on S128's clock_test.dart line 1, The clock stops before the test ends., "
    "when S128's row is tapped and Threads is tapped in the app bar, "
    "then its list has S128's finding alone (review-r5/p2 A).",
    (tester) async {
      await openTeamReviewOnPhone(
        tester,
        TeamReview.backend(
          review: TwoUnits.review(),
          view: TwoUnits.findings(),
        ),
      );

      await tapInList(tester, "S128 The server's timing tests hold");
      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        [
          for (final row in tester.widgetList<ThreadRow>(
            inReviewList(find.byType(ThreadRow)),
          ))
            row.text,
        ],
        ['The clock stops before the test ends.'],
      );
    },
  );

  testWidgets(
    "Given Sync v2's state on the phone with Conflict resolution, A1, in review in its third round, and its team's review holding A1's patch, adding a line to merge.dart, and S128's, adding a line to clock_test.dart, "
    "when its re-review's bar is tapped, Review on its unit's sheet is tapped and Back is pressed, "
    'then the list stands narrowed to A1, its chip over the keys and the progress counting its 1 change alone (review-r5/p2 A).',
    (tester) async {
      await openTodayOnPhone(
        tester,
        TeamReview.backend(
          state: StatePage.today.copyWith(units: [StatePage.conflictsUnit]),
          review: TwoUnits.conflictsAndS128(),
        ),
      );

      await tapAndLetEnd(
        tester,
        barOf('Conflict resolution', TodayWork.review).last,
      );
      await tester.tap(onCard(find.text('Review')));
      await letPageSettle(tester);
      await pressBack(tester);

      expect(
        listHeadOf(tester),
        'A1 Conflict resolution / '
        'implementer · in review, round 3 · 1 file / '
        '1 change to review / +1 −0 / Units 2 / Files 1 / Threads / Commits',
      );
    },
  );
}
