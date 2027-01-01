import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/check_log_view.dart' show CheckLogView;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewProgress;
import 'package:ruddr_flutter/src/shell/review_state.dart'
    show reviewPlaceProvider;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/calls.dart' show containerOf;
import '../support/check_logs.dart';
import '../support/descendant.dart';
import '../support/keys_review_fixtures.dart';
import '../support/big_review.dart' show listKeys, scrollReviewList;
import '../support/long_lists.dart' show positionIn, takeListToFoot;
import '../support/motion.dart' show midMotion, opacityOf;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/review_steps.dart' show tipSays;
import '../support/review_tests_view.dart' show testsListRow, testsView;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show restOn;
import '../support/side_lines.dart' show dragMouse;
import '../support/tabs.dart' show tabRectOf;
import 'review_beside_test.dart' show listColumn, listLineOf;
import 'review_itself_test.dart' show noteButton;

// Each page of a review stands under its key (A788; review-list/p1 A; design
// page 155): a key changes the list alone, a row what stands at the right, and one
// row is lit, the one that's open. The phone's are in
// test/phone/review_keys_test.dart, and the checks' own in review_checks_test.dart
// and check_log_test.dart.

/// How many lines of the review's code stand in sight.
int _linesShown(WidgetTester tester) => codeShown(tester).length;

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, its Conversation open, tvaldez's thread waiting on you and one of its two checks failed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CheckLogs.backend());

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
      }

      testWidgets(
        'when it opens, '
        'then the count of its threads that wait on you is gold, and those of its files and its commits dim.',
        (tester) async {
          await open(tester);

          final palette = Palette.of(tester.element(threadsKey));
          expect(
            (
              threads: keyCountInk(tester, 'Threads'),
              files: keyCountInk(tester, 'Files'),
              commits: keyCountInk(tester, 'Commits'),
            ),
            (
              threads: palette.accent,
              files: palette.ink3,
              commits: palette.ink3,
            ),
          );
        },
      );

      testWidgets(
        'when Files is clicked, '
        'then its files take the list alone, the Conversation still open and no row lit.',
        (tester) async {
          await open(tester);

          await pressReviewKey(tester, 'Files');

          expect(
            {
              'files': treeShown(tester).join(' / '),
              'open': conversation.evaluate().length,
              'lit': reviewRowsLit(tester).join(', '),
            },
            {
              'files':
                  'ruddr_flutter /   lib/src/shell /     picker.dart /   test/shell /     picker_test.dart',
              'open': 1,
              'lit': '',
            },
          );
        },
      );

      testWidgets(
        'when Commits is clicked, '
        'then History stands first in the list, the Conversation still open and no row lit.',
        (tester) async {
          await open(tester);

          await pressReviewKey(tester, 'Commits');

          expect(
            {
              'first': reviewListed(tester).skip(6).take(2).join(' '),
              'open': conversation.evaluate().length,
              'lit': reviewRowsLit(tester).join(', '),
            },
            {'first': 'History 2', 'open': 1, 'lit': ''},
          );
        },
      );

      testWidgets(
        'when Checks is clicked, '
        'then its checks take the list alone, no log open, the Conversation still open and no row lit.',
        (tester) async {
          await open(tester);

          await openChecks(tester);

          expect(
            {
              'checks': checksRead(tester).first,
              'log': checkLog.evaluate().length,
              'open': conversation.evaluate().length,
              'lit': reviewRowsLit(tester).join(', '),
            },
            {
              'checks': startsWith('✕ | Integration te'),
              'log': 0,
              'open': 1,
              'lit': '',
            },
          );
        },
      );

      testWidgets(
        'when the picker is opened from Files and Threads is clicked, '
        'then its code stays open, Conversation lit no more.',
        (tester) async {
          await open(tester);
          await pressReviewKey(tester, 'Files');
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);
          final lines = _linesShown(tester);

          await pressReviewKey(tester, 'Threads');

          expect(lines, greaterThan(0));
          expect(
            {
              'lines': _linesShown(tester),
              'lit': reviewRowsLit(tester).join(', '),
            },
            {'lines': lines, 'lit': ''},
          );
        },
      );

      testWidgets(
        'when the picker is opened from Files, Threads is clicked and Files again, '
        'then its row alone is lit, as its code is open.',
        (tester) async {
          await open(tester);
          await pressReviewKey(tester, 'Files');
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);
          await pressReviewKey(tester, 'Threads');

          await pressReviewKey(tester, 'Files');

          expect(reviewRowsLit(tester), [contains('picker.dart')]);
        },
      );

      testWidgets("when tvaldez's thread is clicked in Threads, "
          'then its row alone is lit, and Conversation no more.', (
        tester,
      ) async {
        await open(tester);

        await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
        await letPageSettle(tester);

        expect(
          {
            'lit': reviewRowsLit(tester).length,
            'conversation': reviewRowsLit(tester).contains('Conversation'),
            'open': conversation.evaluate().length,
          },
          {'lit': 1, 'conversation': false, 'open': 0},
        );
      });

      testWidgets('when Commits and then History are clicked, '
          'then History alone is lit, All changes picked by its ring alone.', (
        tester,
      ) async {
        await open(tester);
        await pressReviewKey(tester, 'Commits');

        await tester.tap(inReviewList(find.text('History')));
        await letPageSettle(tester);

        expect(
          {
            'history': reviewHistory.evaluate().length,
            'lit': reviewRowsLit(tester).join(', '),
            'radios': historyRadiosShown(tester).join(', '),
          },
          {'history': 1, 'lit': 'History', 'radios': 'on All changes 3'},
        );
      });

      testWidgets('when Commits and then its first commit are clicked, '
          'then the commit alone is lit, and History no more.', (tester) async {
        await open(tester);
        await pressReviewKey(tester, 'Commits');

        await tester.tap(inReviewList(find.text('Pick a model by its name')));
        await letPageSettle(tester);

        expect(reviewRowsLit(tester), ['Pick a model by its name']);
      });

      testWidgets('when the check that failed is opened and Files is clicked, '
          'then its log stays open, no file lit.', (tester) async {
        await open(tester);
        await openChecks(tester);
        await pressOn(tester, checkLine(CheckLogs.failed.name));

        await pressReviewKey(tester, 'Files');

        expect(
          {
            'log': checkLog.evaluate().length,
            'lit': reviewRowsLit(tester).join(', '),
          },
          {'log': 1, 'lit': ''},
        );
      });

      testWidgets(
        'when the check that failed is opened, and Conversation then from Threads, '
        'then the Conversation takes the place of its log.',
        (tester) async {
          await open(tester);
          await openChecks(tester);
          await pressOn(tester, checkLine(CheckLogs.failed.name));

          await pressReviewKey(tester, 'Threads');
          await openConversation(tester);

          expect(
            {
              'log': checkLog.evaluate().length,
              'open': conversation.evaluate().length,
              'lit': reviewRowsLit(tester).join(', '),
            },
            {'log': 0, 'open': 1, 'lit': 'Conversation'},
          );
        },
      );

      testWidgets('when the check that failed is clicked, '
          'then midway its log is fading in over the Conversation.', (
        tester,
      ) async {
        await open(tester);
        await openChecks(tester);

        await tester.tap(checkLine(CheckLogs.failed.name));
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, checksView), inExclusiveRange(0, 1));
        expect(conversation, findsOneWidget);
      });

      testWidgets(
        'when Files is clicked and Note then, '
        'then the list goes to Threads, where Conversation, open with its box, is lit.',
        (tester) async {
          await open(tester);
          await pressReviewKey(tester, 'Files');

          await tester.tap(noteButton);
          await letPageSettle(tester);

          expect(
            {
              'key': reviewKeyChosen(tester),
              'lit': reviewRowsLit(tester).join(', '),
            },
            {'key': 'Threads', 'lit': 'Conversation'},
          );
        },
      );

      testWidgets(
        'when Files is clicked and its checks end meanwhile, all passed, '
        "then its key's mark is a ✓, the list still on its files.",
        (tester) async {
          await open(tester);
          await pressReviewKey(tester, 'Files');
          final files = treeShown(tester);

          backend.tellReview(
            MadeChecks.reviewOf(
              MadeChecks.of([
                CheckLogs.analyze,
                CheckLogs.row(
                  CheckLogs.failed.id,
                  CheckLogs.failed.name,
                  ReviewChecksState.passed,
                ),
              ]),
            ),
          );
          await letPageSettle(tester);

          expect(
            {
              'checks': checksKeyRead(tester),
              'key': reviewKeyChosen(tester),
              'files': treeShown(tester).join(' / '),
            },
            {'checks': '✓', 'key': 'Files', 'files': files.join(' / ')},
          );
        },
      );

      testWidgets(
        'when the check that failed is opened and a new commit comes with none of its checks yet, '
        'then its log stays open, the list on Threads, whose keys have no Checks.',
        (tester) async {
          await open(tester);
          await openChecks(tester);
          await pressOn(tester, checkLine(CheckLogs.failed.name));

          backend.tellReview(
            PullReview.atThird().withChecks(
              MadeChecks.of(const [], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);

          expect(
            {
              'log': checkLog.evaluate().length,
              'key': reviewKeyChosen(tester),
              'keys': reviewKeysRead(tester).join(' / '),
            },
            {
              'log': 1,
              'key': 'Threads',
              'keys': 'Files 2 / Threads 1 / Commits 2',
            },
          );
        },
      );

      testWidgets(
        "when Checks is clicked, a new commit comes with none of its checks yet, and then the first of them, "
        'then the list is on Checks again.',
        (tester) async {
          await open(tester);
          await openChecks(tester);
          backend.tellReview(
            PullReview.atThird().withChecks(
              MadeChecks.of(const [], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);
          final without = reviewKeyChosen(tester);

          backend.tellReview(
            PullReview.atThird().withChecks(
              MadeChecks.of([CheckLogs.running], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);

          expect([without, reviewKeyChosen(tester)], ['Threads', 'Checks']);
        },
      );

      testWidgets(
        "when Checks is clicked, a new commit comes with none of its checks yet, tvaldez's thread is opened from Threads, and then the first of them comes, "
        'then the list stays on Threads, where you picked.',
        (tester) async {
          await open(tester);
          await openChecks(tester);
          backend.tellReview(
            PullReview.atThird().withChecks(
              MadeChecks.of(const [], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);
          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          backend.tellReview(
            PullReview.atThird().withChecks(
              MadeChecks.of([CheckLogs.running], head: ReviewPage.third),
            ),
          );
          await letPageSettle(tester);

          expect(reviewKeyChosen(tester), 'Threads');
        },
      );

      testWidgets('when the pointer rests on the key of its checks, '
          'then its tip names it.', (tester) async {
        await open(tester);

        await restOn(tester, checksKey);

        expect(tipSays(tester).first, 'Checks');
      });

      testWidgets(
        'when it opens, '
        'then a screen reader hears each key by its name, with what it holds.',
        (tester) async {
          await open(tester);

          expect(
            [
              for (final key in ['Files', 'Threads', 'Commits', 'Checks'])
                '$key: ${heardNamed(key).value}',
            ],
            [
              'Files: 2 files',
              'Threads: 1 waiting on you',
              'Commits: 2 commits',
              'Checks: 1 of 2 failed',
            ],
          );
        },
      );

      testWidgets(
        'when its checks are shown with none of them picked, as the place an older app kept has them, '
        'then the list goes to Checks, the log of the first that failed open, its row lit.',
        (tester) async {
          await open(tester);

          containerOf(
            tester,
          ).read(reviewPlaceProvider(ReviewPage.id).notifier).showChecks();
          await letPageSettle(tester);

          expect(
            {
              'key': reviewKeyChosen(tester),
              'last': logShown(tester).last,
              'lit': reviewRowsLit(tester).join(', '),
            },
            {
              'key': 'Checks',
              'last': '140 ${CheckLogs.exitWords}',
              'lit':
                  '${CheckLogs.failed.name}, failed at ${CheckLogs.testStep}, 10 min 54 s',
            },
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its checks all passed, "
    'when its checks are shown with none of them picked, as the place an older app kept has them, '
    'then the list goes to Checks, the Conversation still open.',
    (tester) async {
      await startWithReview(
        tester,
        CheckLogs.backend(MadeChecks.of([CheckLogs.analyze])),
      );
      await openReviewExpanded(tester);

      containerOf(
        tester,
      ).read(reviewPlaceProvider(ReviewPage.id).notifier).showChecks();
      await letPageSettle(tester);

      expect(
        {
          'key': reviewKeyChosen(tester),
          'log': find.byType(CheckLogView).evaluate().length,
          'open': conversation.evaluate().length,
        },
        {'key': 'Checks', 'log': 0, 'open': 1},
      );
    },
  );

  group(
    "Given harbor's PR #5710 given the window, its nine new tests in two of its six files,",
    () {
      late FakeBackend backend;

      setUp(() => backend = KeysReview.backend());

      testWidgets('when Files is clicked, '
          'then Tests stands first in its files, with the 9 it adds.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await pressReviewKey(tester, 'Files');

        expect(reviewListed(tester).skip(6).take(3), [
          'Tests',
          '9',
          'changelog.d',
        ]);
      });

      testWidgets(
        'when Files and then Tests are clicked, '
        'then Tests takes the place of its Conversation, its row alone lit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await pressReviewKey(tester, 'Files');

          await tester.tap(testsListRow);
          await letPageSettle(tester);

          expect(
            {
              'tests': testsView.evaluate().length,
              'conversation': conversation.evaluate().length,
              'lit': reviewRowsLit(tester).join(', '),
            },
            {'tests': 1, 'conversation': 0, 'lit': 'Tests'},
          );
        },
      );

      testWidgets(
        'when Checks is clicked and "deploy" is typed in Find a check, '
        'then the four it finds stand alone, and are found again once you come back from Files.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openChecks(tester);
          await tester.enterText(
            inReviewList(find.byType(EditableText)),
            'deploy',
          );
          await letPageSettle(tester);
          final found = checksRead(tester);

          await pressReviewKey(tester, 'Files');
          await openChecks(tester);

          const deploys = [
            'Deploy a preview',
            '– | 1 of 4',
            '– | 2 of 4',
            '– | 3 of 4',
            '– | 4 of 4',
          ];
          expect(found, deploys);
          expect(checksRead(tester), deploys);
        },
      );

      testWidgets(
        'when Checks is clicked, "deploy" is typed in Find a check and a new commit comes with one check so far, the tests, '
        'then Find a check still stands with its word, over no results.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openChecks(tester);
          await tester.enterText(
            inReviewList(find.byType(EditableText)),
            'deploy',
          );
          await letPageSettle(tester);

          backend.tellReview(
            KeysReview.reviewOf().withChecks(
              MadeChecks.of([KeysReview.failed], head: KeysReview.checks.head),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              typed: tester
                  .widget<FindField>(inReviewList(find.byType(FindField)))
                  .text,
              read: checksRead(tester).join(' / '),
            ),
            (typed: 'deploy', read: 'No results'),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review in a window 560 tall, twelve of one kind of its checks failed, more than its list has room for,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CheckLogs.backend(CheckLogs.many));

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend, size: const Size(1280, 560));
        await openReviewExpanded(tester);
      }

      testWidgets(
        'when Checks is clicked, that job is opened and the list is scrolled to its foot, '
        'then what is left and its keys stay where they stood, and Find a check comes up under them, over the list.',
        (tester) async {
          await open(tester);
          await openChecks(tester);
          await pressOn(tester, checkLine(CheckLogs.kind));
          List<Offset> stands() => [
            for (final head in [
              inReviewList(find.byType(ReviewProgress)),
              listKeys,
            ])
              tester.getTopLeft(head),
          ];
          final stood = stands();
          final looks = inReviewList(find.byType(FindField));

          await takeListToFoot(tester, reviewList);

          expect(positionIn(tester, reviewList).pixels, greaterThan(0));
          expect(stands(), stood);
          expect(looks.hitTestable(), findsOneWidget);
          expect(
            tester.getTopLeft(looks).dy - tester.getBottomLeft(listKeys).dy,
            inInclusiveRange(0, tester.getSize(looks).height),
          );
        },
      );

      testWidgets(
        'when Checks is clicked, that job is opened, the list is scrolled down, and Files is clicked and Checks again, '
        'then they stand where you left them, that job open.',
        (tester) async {
          await open(tester);
          await openChecks(tester);
          await pressOn(tester, checkLine(CheckLogs.kind));
          await scrollReviewList(tester, 60);
          final stood = (
            at: positionIn(tester, reviewList).pixels,
            read: checksRead(tester).join(' / '),
          );

          await pressReviewKey(tester, 'Files');
          await openChecks(tester);

          expect(stood.at, greaterThan(0));
          expect((
            at: positionIn(tester, reviewList).pixels,
            read: checksRead(tester).join(' / '),
          ), stood);
        },
      );
    },
  );

  testWidgets(
    "Given a pull request of 4,495 files given a desktop window, 164 of its 480 checks failed, "
    'when the line between its list and its code is dragged 300 px left, '
    'then each key stands whole on its own ground inside the list, its count shortened to 4.5k and none cut.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review:
              ReviewPage.reviewOf(
                source: ReviewSource.pr,
                url: PullReview.url,
                title: PullReview.title,
                files: [
                  for (var n = 1; n <= 4495; n++)
                    ReviewFile(path: 'lib/part_$n.dart', changes: const []),
                ],
              ).withChecks(
                const ReviewChecks(
                  head: ReviewPage.second,
                  checks: 480,
                  failedChecks: 164,
                ),
              ),
        ),
      );
      await openReviewExpanded(tester);

      await dragMouse(tester, listLineOf(tester), -300);
      await letPageSettle(tester);

      final keys = [
        for (final key in ['Files', 'Threads', 'Commits', 'Checks'])
          reviewKey(key),
      ];
      expect(reviewKeysRead(tester), [
        'Files 4.5k',
        'Threads',
        'Commits 2',
        'Checks ✕ 164',
      ]);
      expect([
        for (final key in keys)
          tabRectOf(tester, key).expandToInclude(tester.getRect(key)) ==
              tabRectOf(tester, key),
      ], everyElement(isTrue));
      expect(
        tabRectOf(tester, keys.last).right,
        lessThanOrEqualTo(tester.getRect(listColumn).right),
      );
    },
  );

  group("Given the review of a branch given the window, no thread on it yet,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      'when it opens, '
      'then it opens on its Files as before, with no Checks key, the picker lit as its code is open.',
      (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          {
            'keys': reviewKeysRead(tester).join(' / '),
            'key': reviewKeyChosen(tester),
            'lit': reviewRowsLit(tester).length,
          },
          {'keys': 'Files 2 / Threads / Commits 2', 'key': 'Files', 'lit': 1},
        );
      },
    );

    testWidgets(
      'when a thread of yours comes to it, '
      "then its Threads key's count is on its way in, and stands whole after.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        double wide() => tester.getSize(threadsKey).width;
        final from = wide();

        backend.tellPage(ReviewPage.id, ReviewPage.viewOf([ReviewPage.note]));
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final midway = wide();
        await letPageSettle(tester);

        expect(reviewKeysRead(tester)[1], 'Threads 1');
        expect(midway, inExclusiveRange(from, wide()));
      },
    );
  });

  testWidgets(
    'Given the review of a branch given the window, a note of yours on it its agent has yet to answer, '
    'when it opens, '
    'then its Threads key says the 1 open in the quiet ink, as none waits on you.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
      );

      await openReviewExpanded(tester);

      final count = descendant(of: threadsKey, matching: find.text('1'));
      expect(
        tester.widget<Text>(count).style?.color,
        Palette.of(tester.element(count)).ink3,
      );
      expect(heardNamed('Threads').value, '1 open');
    },
  );
}
