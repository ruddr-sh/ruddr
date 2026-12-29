import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show NoLines;

import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../phone/review_folders_test.dart' show showDesignPagesOnPhone;
import 'review_folders_test.dart' show inWorkLine;

/// A file at [path] git shows no lines of, its one change [id]: a binary
/// one, or one renamed [from] another path with no line changed.
ReviewFile noLines(
  String path,
  String id, {
  required ReviewFileStatus status,
  required bool binary,
  String? from,
}) => ReviewFile(
  path: path,
  from: from,
  status: status,
  binary: binary,
  changes: [
    ReviewChange(id: id, commits: const [ReviewPage.second], lines: const []),
  ],
);

/// Opens the file at [path] under its commit in History, as a click on its
/// row does. Returns what the open box says in its lines' place.
Future<List<String>> openedInHistory(WidgetTester tester, String path) async {
  await tester.tap(historyFileRow(path));
  await letPageSettle(tester);
  final said = inHistory(find.byType(NoLines)).hitTestable();
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: said, matching: find.byType(Text)),
    ))
      text.data!,
  ];
}

void main() {
  readsSemantics();

  setUpAll(startCodeThread);

  group(
    'Given the review of a branch that adds assets/logo.png, changes assets/mark.png, takes assets/old.png away, adds fonts/plex.ttf, renames lib/halt.dart to lib/stop.dart with no line changed, renames lib/way.dart to lib/road.dart with "road();" added, and adds lib/a.dart with "a();",',
    () {
      late FakeBackend backend;

      setUp(() {
        final files = [
          noLines(
            'assets/logo.png',
            'logo',
            status: ReviewFileStatus.added,
            binary: true,
          ),
          noLines(
            'assets/mark.png',
            'mark',
            status: ReviewFileStatus.changed,
            binary: true,
          ),
          noLines(
            'assets/old.png',
            'old',
            status: ReviewFileStatus.removed,
            binary: true,
          ),
          noLines(
            'fonts/plex.ttf',
            'plex',
            status: ReviewFileStatus.added,
            binary: true,
          ),
          noLines(
            'lib/stop.dart',
            'stop',
            status: ReviewFileStatus.renamed,
            binary: false,
            from: 'lib/halt.dart',
          ),
          const ReviewFile(
            path: 'lib/road.dart',
            from: 'lib/way.dart',
            status: ReviewFileStatus.renamed,
            changes: [
              ReviewChange(
                id: 'road',
                newStart: 1,
                newCount: 1,
                commits: [ReviewPage.second],
                lines: [
                  ReviewLine(
                    kind: ReviewLineKind.added,
                    newLine: 1,
                    text: 'road();',
                  ),
                ],
              ),
            ],
          ),
          addedFile('lib/a.dart', 'a1', ['a();'], by: ReviewPage.second),
        ];
        backend = stagedReview(
          files,
          commits: [
            stagesCommit(ReviewPage.second, 'feat: Stops', [
              'logo',
              'mark',
              'old',
              'plex',
              'stop',
              'road',
              'a1',
            ]),
          ],
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              files: files,
            ),
          ],
        );
      });

      testWidgets(
        'when All changes is clicked, '
        'then each picture and the font say Binary at their heads, the file renamed alone Renamed, and those with lines neither, their lines under them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            'assets/logo.png Binary · 1 change',
            'assets/mark.png Binary · 1 change',
            'assets/old.png Binary · 1 change',
            'fonts/plex.ttf Binary · 1 change',
            'lib/stop.dart Renamed · 1 change',
            'lib/road.dart 1 change',
            '1 + road();',
            'lib/a.dart 1 change',
            '1 + a();',
          ]);
        },
      );

      testWidgets(
        'when All changes is tapped on the phone, '
        'then each picture and the font say Binary at their heads there, the file renamed alone Renamed, and those with lines neither, their lines under them.',
        (tester) async {
          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          await tester.tap(inReviewList(find.text('All changes')));
          await letPageSettle(tester);

          expect(codeShownIn(tester, phoneCode), [
            'assets/logo.png Binary · 1 change',
            'assets/mark.png Binary · 1 change',
            'assets/old.png Binary · 1 change',
            'fonts/plex.ttf Binary · 1 change',
            'lib/stop.dart Renamed · 1 change',
            'lib/road.dart 1 change',
            '1 + road();',
            'lib/a.dart 1 change',
            '1 + a();',
          ]);
        },
      );

      testWidgets('when logo.png is clicked in its list, '
          "then the code's head says it's an added file, and binary.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewOnFile(tester, 'logo.png');

        expect(
          inReview(find.text('Added file · Binary · 1 change, 1 left')),
          findsOneWidget,
        );
      });

      testWidgets('when mark.png is tapped in its list on the phone, '
          "then the code's head there says it's binary.", (tester) async {
        await showDesignPagesOnPhone(tester, backend);
        await tester.tap(inWorkLine(find.text('Its work')));
        await letPageSettle(tester);

        await openOnPhone(tester, 'mark.png');

        expect(
          inReview(find.text('mark.png  Binary · 1 change')),
          findsOneWidget,
        );
      });

      testWidgets(
        'when logo.png, mark.png, old.png and stop.dart are each clicked in turn under their commit in History, '
        'then the box that opens under each picture says Binary, and the one under the file renamed alone Renamed.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          final added = await openedInHistory(tester, 'assets/logo.png');
          final changed = await openedInHistory(tester, 'assets/mark.png');
          final removed = await openedInHistory(tester, 'assets/old.png');
          final renamed = await openedInHistory(tester, 'lib/stop.dart');

          expect(
            [added, changed, removed, renamed],
            [
              ['Binary'],
              ['Binary'],
              ['Binary'],
              ['Renamed'],
            ],
          );
        },
      );

      testWidgets(
        'when logo.png, mark.png and old.png are each tapped in turn under their commit in History on the phone, '
        'then the box that opens under each says Binary.',
        (tester) async {
          await showDesignPagesOnPhone(tester, backend);
          await tester.tap(inWorkLine(find.text('Its work')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          final added = await openedInHistory(tester, 'assets/logo.png');
          final changed = await openedInHistory(tester, 'assets/mark.png');
          final removed = await openedInHistory(tester, 'assets/old.png');

          expect(
            [added, changed, removed],
            [
              ['Binary'],
              ['Binary'],
              ['Binary'],
            ],
          );
        },
      );

      testWidgets(
        'when a.dart is clicked under its commit in History, '
        'then the box that opens under it holds its line alone, and says neither.',
        (tester) async {
          await openHistoryExpanded(tester, backend);

          final said = await openedInHistory(tester, 'lib/a.dart');

          expect(said, isEmpty);
          expect(historyCodeShown(tester), ['1 + a();']);
        },
      );
    },
  );
}
