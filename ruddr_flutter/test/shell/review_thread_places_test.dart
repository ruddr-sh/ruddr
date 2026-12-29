import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/state.dart' show UnitStatus;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard, NoteFold;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewPeekLine;

import '../support/builds.dart' show builtOf;
import '../support/motion.dart'
    show drawnOpacityOf, midMotion, motionLimit, settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart' show StatePage;
import 'code_colours_test.dart' show fourHundredClasses;
import 'review_notes_test.dart' show line43, line44, noteBackend, standsBetween;
import 'review_outdated_test.dart' show line45, showThreads;
import 'team_review_test.dart' show added, openTeamReview;

// Where a review's thread opens, always in the code's place, never in the
// list (review.md, *Round 5*'s *Threads*; page 72's #threads-b): on its
// lines while the review holds them; under its file's end once they
// changed; alone, its lines as written, once its file left the review, or
// when it's on the review itself. Opening one changes what's picked and
// nothing else.

/// The card open anywhere in the review: in its code, in its list, or alone
/// in the code's place.
Finder get anyCard => inReview(find.byType(NoteCard));

/// The lines a card alone in the code's place quotes, each its number and
/// its text, one a line.
String quotedAlone(WidgetTester tester) => [
  for (final line in tester.widgetList<ReviewPeekLine>(
    inThreadAlone(find.byType(ReviewPeekLine)),
  ))
    '${line.number} ${line.text}',
].join('\n');

/// Clicks the row whose lines and file read [named] in the list's Threads,
/// and waits out what it moves.
Future<void> clickThreadRow(WidgetTester tester, String named) async {
  await tester.tap(inReviewList(findWords(named)));
  await letPageSettle(tester);
}

/// Takes the review's code down until the line reading [text] stands at
/// its top, and waits out what that moves.
Future<void> takeCodeTo(WidgetTester tester, String text) async {
  codeScrollOf(tester).jumpTo(
    codeScrollOf(tester).pixels +
        tester.getTopLeft(codeLine(text)).dy -
        tester.getTopLeft(reviewCode).dy,
  );
  await tester.pump();
  await letPageSettle(tester);
}

/// Sync v2's team's work with A110 in review, its card's two lines, the
/// units that [landed], the commits that landed others on its branch,
/// [lands], and [thread] as its threads.
FakeBackend teamReviewWith(
  List<PageEntry> thread, {
  List<ReviewUnit> landed = const [],
  List<ReviewCommit> lands = const [],
}) => TeamReview.backend(
  review: TeamReview.reviewOf(
    folders: const [
      ReviewFolder(
        key: '',
        name: 'pebble_sync',
        branch: 'sync-v2',
        base: TeamReview.base,
        head: TeamReview.landed,
        started: true,
      ),
      ReviewFolder(
        key: 'A110',
        name: 'A110',
        branch: 'sync-v2',
        base: TeamReview.landed,
        head: TeamReview.a110,
      ),
    ],
    units: [
      const ReviewUnit(
        key: 'A110',
        name: 'A110',
        title: 'A card opens around your pointer',
        member: 'implementer',
        reviewer: 'reviewer',
        status: UnitStatus.review,
        round: 2,
      ),
      ...landed,
    ],
    files: [
      ReviewFile(
        path: 'A110/lib/src/shell/card.dart',
        folderKey: 'A110',
        folderPath: 'lib/src/shell/card.dart',
        changes: [
          added('a1', [
            'final card = Card.around(pointer);',
            'card.show();',
          ], TeamReview.a110),
        ],
      ),
    ],
    commits: [
      ReviewCommit(
        sha: TeamReview.a110,
        key: 'A110@${TeamReview.a110}',
        folderKey: 'A110',
        subject: 'A110, its patch',
        author: 'implementer',
        at: StatePage.at(17, 0),
        files: const ['A110/lib/src/shell/card.dart'],
      ),
      ...lands,
    ],
  ),
  view: AgentPageView(
    page: TeamReview.id,
    version: 0,
    file: '',
    thread: thread,
  ),
);

/// The reviewer's finding [number], on [path]'s lines, reading [text], in
/// [round], saying [words]; and the reviewer's resolve of it.
PageEntry findingOf(
  int number,
  String path,
  int round,
  String words, {
  String text = 'card.show();',
}) => PageEntry(
  kind: PageEntryKind.finding,
  at: StatePage.at(9, 0).add(Duration(minutes: number)),
  id: 'n$number',
  words: words,
  path: path,
  text: text,
  address: TeamReview.a110,
  by: 'reviewer',
  round: round,
);
PageEntry resolveOf(int number) => PageEntry(
  kind: PageEntryKind.resolve,
  at: StatePage.at(9, 0).add(Duration(minutes: number, seconds: 30)),
  note: 'n$number',
  upTo: number,
);

/// The rows of resolved findings the list's Threads has built.
Finder get resolvedRows =>
    inReviewList(find.textContaining('Resolved finding '));

/// Of [built], the rows the list's Threads holds, by their threads' keys:
/// the code keys its own rows of a thread the same way.
Set<String> threadRowsIn(WidgetTester tester, List<Widget> built) {
  final rows = {
    for (final row in tester.widgetList(
      inReviewList(
        find.byWidgetPredicate(
          (widget) => widget.key is ValueKey<(String, String)>,
        ),
      ),
    ))
      row: (row.key! as ValueKey<(String, String)>).value,
  };
  return {
    for (final widget in built)
      if (rows[widget] case ('thread', final key)) key,
  };
}

void main() {
  readsSemantics();

  group(
    'Given the review given the window, its list on Threads, and your note on lines 42 to 43, which the review holds,',
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      testWidgets('when its row is clicked, '
          'then its card opens in the code, between line 43 and line 44.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await showThreads(tester);

        await clickThreadRow(tester, 'Lines 42–43  picker.dart');

        expect(
          (
            inCode: inReviewCode(find.byType(NoteCard)).evaluate().length,
            between: standsBetween(
              tester,
              inReviewCode(find.byType(NoteCard)),
              above: line43,
              below: line44,
            ),
          ),
          (inCode: 1, between: true),
        );
      });
    },
  );

  group(
    "Given the review given the window, its list on Threads, and your note on the picker's line 12 as its first commit wrote it, which the second changed since,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.placedBackend(ReviewPage.changedNote));

      testWidgets('when its row is clicked, '
          "then its card opens in the code, under the picker's last line.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await showThreads(tester);

        await clickThreadRow(tester, 'Line 12  picker.dart');

        expect(
          (
            inCode: inReviewCode(find.byType(NoteCard)).evaluate().length,
            under:
                tester.getTopLeft(inReviewCode(find.byType(NoteCard))).dy >=
                tester.getRect(line45).bottom,
          ),
          (inCode: 1, under: true),
        );
      });
    },
  );

  group(
    'Given the review given the window, its list on Threads, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.placedBackend(ReviewPage.goneNote));

      testWidgets(
        'when its row is clicked, '
        'then its card stands alone in the code, quoting its lines 5 and 6 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await showThreads(tester);

          await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

          expect(
            (
              cards: anyCard.evaluate().length,
              alone: inThreadAlone(find.byType(NoteCard)).evaluate().length,
              quoted: quotedAlone(tester),
            ),
            (
              cards: 1,
              alone: 1,
              quoted:
                  '5   final List<Model> models;\n'
                  '6   final Model? picked;',
            ),
          );
        },
      );

      testWidgets('when its row is clicked, '
          "then the code's head names its file, no longer in this review.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await showThreads(tester);

        await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

        expect(
          (
            file: find
                .descendant(
                  of: inReview(find.bySemanticsLabel('The path')),
                  matching: find.text('model_list.dart'),
                )
                .evaluate()
                .length,
            says: inReview(
              find.text('no longer in this review'),
            ).evaluate().length,
          ),
          (file: 1, says: 1),
        );
      });

      testWidgets(
        'when its row is clicked, '
        'then over its card it says its file left the review and its lines stand as written.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await showThreads(tester);

          await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

          expect(
            inThreadAlone(
              findWords(
                'Your note · Nov 6. '
                'This file is no longer in the review. The lines are shown as they were.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when its row is clicked, '
          'then its card fades in over the code, within the motion limit.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await showThreads(tester);

        await tester.tap(inReviewList(findWords('Lines 5–6  model_list.dart')));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = drawnOpacityOf(
          tester,
          inThreadAlone(find.byType(NoteCard)),
        );
        await tester.pump(motionLimit - midMotion);
        final atLimit = drawnOpacityOf(
          tester,
          inThreadAlone(find.byType(NoteCard)),
        );

        expect(
          (midway: midway > 0 && midway < 1, atLimit: atLimit),
          (midway: true, atLimit: 1.0),
        );
      });
    },
  );

  group(
    'Given the review given the window, its code taken down to line 43, its list on Threads, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review, its card open alone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.placedBackend(ReviewPage.goneNote));

      testWidgets(
        'when Escape is pressed, '
        'then line 43 fades back in as the card goes, within the motion limit.',
        (tester) async {
          await startWithReview(tester, backend, size: const Size(1280, 480));
          await openReviewExpanded(tester);
          await takeCodeTo(tester, line43);
          await showThreads(tester);
          await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = drawnOpacityOf(tester, codeLine(line43));
          await tester.pump(motionLimit - midMotion);
          final atLimit = drawnOpacityOf(tester, codeLine(line43));

          expect(
            (midway: midway > 0 && midway < 1, atLimit: atLimit),
            (midway: true, atLimit: 1.0),
          );
        },
      );

      testWidgets('when Escape is pressed, '
          'then the code comes back where it stood, line 43 where it was.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: const Size(1280, 480));
        await openReviewExpanded(tester);
        await takeCodeTo(tester, line43);
        await showThreads(tester);
        await settle(tester);
        final before = tester.getTopLeft(codeLine(line43));
        await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (
            alone: threadAlone.evaluate().length,
            line43: tester.getTopLeft(codeLine(line43)),
          ),
          (alone: 0, line43: before),
        );
      });
    },
  );

  group(
    'Given the review given the window, the picker picked in its Files, its list on Threads, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review, its card open alone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.placedBackend(ReviewPage.goneNote));

      testWidgets("when Files and then the picker's row are clicked again, "
          "then the picker's code takes the card's place, no card left.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewList(find.text('picker.dart')));
        await letPageSettle(tester);
        await showThreads(tester);
        await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

        await tester.tap(inReviewList(find.text('Files')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('picker.dart')));
        await letPageSettle(tester);

        expect(
          (
            alone: threadAlone.evaluate().length,
            cards: anyCard.evaluate().length,
            line43: codeLine(line43).hitTestable().evaluate().length,
          ),
          (alone: 0, cards: 0, line43: 1),
        );
      });
    },
  );

  group(
    "Given the review docked beside its chat, its list shown in the code's place, and your resolved note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.goneNote,
            PageEntry(
              kind: PageEntryKind.resolve,
              at: DateTime(2026, 11, 6, 13, 55),
              note: 'n1',
              upTo: 1,
              byYou: true,
            ),
          ]),
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        ),
      );

      testWidgets(
        "when Threads, Resolved and its row are clicked, and then the list's button, "
        'then Resolved stands open as it was left, its row in the list.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);
          await showReviewList(tester);
          await showThreads(tester);
          await tester.tap(inReviewList(find.text('RESOLVED')));
          await letPageSettle(tester);

          await clickThreadRow(tester, 'Lines 5–6  model_list.dart');
          await showReviewList(tester);

          expect(
            inReviewList(findWords('Lines 5–6  model_list.dart')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, its list on Threads, and your note on 400 lines of Dart of the model list, more than the grammars read on the window\'s thread, a file the first commit added and the second took out of the review,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime(2026, 11, 6, 13, 50),
            id: 'n1',
            note: 'n1',
            words: 'Does the list need its own file?',
            path: '${ReviewPage.modelList}:1-400',
            text: fourHundredClasses('GoneModel'),
            address: ReviewPage.first,
          ),
        ),
      );

      testWidgets(
        "when its row is clicked, and the grammars' own thread answers, "
        "then its quote's first line takes its grammar's colours (A306's answer 4).",
        (tester) async {
          await codeThreadAnswered(tester);
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await showThreads(tester);

          await clickThreadRow(tester, 'Lines 1–400  model_list.dart');
          await codeThreadAnswered(tester);
          await letPageSettle(tester);

          expect(
            tester
                .widgetList<ReviewPeekLine>(
                  inThreadAlone(find.byType(ReviewPeekLine)),
                )
                .first
                .tokens,
            isNotEmpty,
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, its list on Threads, and Design pages' agent's own note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          PageEntry(
            kind: PageEntryKind.agentNote,
            at: DateTime(2026, 11, 6, 13, 50),
            id: 'n1',
            words: 'The list could stand in a file of its own.',
            path: '${ReviewPage.modelList}:5-6',
            text: '  final List<Model> models;\n  final Model? picked;',
            address: ReviewPage.first,
            byChat: ReviewPage.chat.id,
          ),
        ),
      );

      testWidgets(
        'when its row is clicked, '
        "then over its card it names Design pages' agent as its writer, and says its file left the review.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await showThreads(tester);

          await clickThreadRow(tester, 'Lines 5–6  model_list.dart');

          expect(
            inThreadAlone(
              findWords(
                "Design pages's note · Nov 6. "
                'This file is no longer in the review. The lines are shown as they were.',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, its list on Threads, its notes all sent, and your note on the review itself with its reply,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([
            ReviewPage.itselfNote,
            ReviewPage.itselfReply,
          ]),
        ),
      );

      testWidgets("when the review's row is clicked, "
          'then its card stands alone in the code, with nothing over it.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await showThreads(tester);

        await clickThreadRow(tester, 'The review');

        expect(
          (
            cards: anyCard.evaluate().length,
            alone: inThreadAlone(find.byType(NoteCard)).evaluate().length,
            over: inThreadAlone(
              find.textContaining('its lines stand as written'),
            ).evaluate().length,
          ),
          (cards: 1, alone: 1, over: 0),
        );
      });
    },
  );

  group(
    "Given Sync v2's team's work given the window, A110 in review with three open findings on its card's lines and a resolved one on its line 1, and 3,000 resolved findings on files of units that landed,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = teamReviewWith([
          for (var number = 1; number <= 3; number++)
            findingOf(
              number,
              'A110/lib/src/shell/card.dart:2',
              2,
              'Open finding $number.',
            ),
          findingOf(4, 'A110/lib/src/shell/card.dart:1', 1, 'Line one.'),
          resolveOf(4),
          for (var number = 5; number < 3005; number++) ...[
            findingOf(
              number,
              'S${100 + number % 40}/lib/gone/part_${number % 50}.dart:'
                  '${1 + number % 300}',
              1,
              'Resolved finding $number.',
            ),
            resolveOf(number),
          ],
        ]),
      );

      testWidgets(
        'when Threads and Resolved are clicked, '
        'then of its rows it builds only those the list shows, and a little past them.',
        (tester) async {
          await openTeamReview(tester, backend);
          await showThreads(tester);

          await tester.tap(inReviewList(find.text('RESOLVED')));
          await letPageSettle(tester);

          final step =
              tester.getTopLeft(resolvedRows.at(1)).dy -
              tester.getTopLeft(resolvedRows.at(0)).dy;
          final shows =
              (tester.getSize(reviewList).height +
                  2 * RenderAbstractViewport.defaultCacheExtent) /
              step;
          expect(resolvedRows.evaluate().length, lessThanOrEqualTo(shows + 1));
        },
      );

      testWidgets('when Threads and Resolved are clicked, '
          'then Resolved lists the latest resolved first.', (tester) async {
        await openTeamReview(tester, backend);
        await showThreads(tester);

        await tester.tap(inReviewList(find.text('RESOLVED')));
        await letPageSettle(tester);

        expect(
          [
            for (final row in tester.widgetList<Text>(resolvedRows).take(3))
              row.data ?? row.textSpan!.toPlainText(includePlaceholders: false),
          ],
          [
            'Resolved finding 3004.',
            'Resolved finding 3003.',
            'Resolved finding 3002.',
          ],
        );
      });

      testWidgets(
        'when Resolved and its third row are clicked, '
        "then the third's card stands alone in the code's place, and the list stands as it did, each row in its place.",
        (tester) async {
          await openTeamReview(tester, backend);
          await showThreads(tester);
          await tester.tap(inReviewList(find.text('RESOLVED')));
          await letPageSettle(tester);
          final before = reviewListed(tester).join('\n');

          await tester.tap(resolvedRows.at(2));
          await letPageSettle(tester);

          expect(
            (
              alone: inThreadAlone(
                find.textContaining('Resolved finding 3002.'),
              ).evaluate().length,
              listed: reviewListed(tester).join('\n'),
            ),
            (alone: 1, listed: before),
          );
        },
      );

      testWidgets('when Resolved is clicked, and then its third row, '
          'then of its rows only the third builds again as it opens.', (
        tester,
      ) async {
        await openTeamReview(tester, backend);
        await showThreads(tester);
        await tester.tap(inReviewList(find.text('RESOLVED')));
        await letPageSettle(tester);

        final built = await builtOf<Widget>(() async {
          await tester.tap(resolvedRows.at(2));
          await letPageSettle(tester);
        });

        expect(threadRowsIn(tester, built), {'n3002'});
      });

      testWidgets(
        "when A110's row and Threads are clicked, and then the resolved finding's folded line under line 1 in the code, "
        'then its card opens there, and Resolved stays folded, none of its rows built.',
        (tester) async {
          await openTeamReview(tester, backend);
          await tester.tap(inReviewList(find.textContaining('A card opens')));
          await letPageSettle(tester);
          await showThreads(tester);

          await tester.tap(inReviewCode(find.byType(NoteFold)));
          await letPageSettle(tester);

          expect(
            (
              open: inReviewCode(find.byType(NoteCard)).evaluate().isNotEmpty,
              rows: resolvedRows.evaluate().length,
            ),
            (open: true, rows: 0),
          );
        },
      );
    },
  );

  group(
    "Given Sync v2's team's work given the window, its list on Threads, and the reviewer's round-1 finding on line 3 of S121's lib/gone/part.dart, S121 since landed on the team's branch and gone from its units,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = teamReviewWith(
          [findingOf(1, 'S121/lib/gone/part.dart:3', 1, 'A finding.')],
          lands: [
            ReviewCommit(
              sha: 'c121c121c121c121c121c121c121c121c121c121',
              key: 'c121c121c121c121c121c121c121c121c121c121',
              subject: 'feat: S121, its land',
              author: 'coordinator',
              at: StatePage.at(12, 0),
              files: const ['lib/gone/part.dart'],
              landed: const [
                CodeLanded(unit: 'S121', member: 'implementer', round: 1),
              ],
            ),
          ],
        ),
      );

      testWidgets(
        'when its row is clicked, '
        'then over its card it names S121 and its round, and says its file left the review when S121 landed.',
        (tester) async {
          await openTeamReview(tester, backend);
          await showThreads(tester);

          await clickThreadRow(tester, 'Line 3  part.dart');

          expect(
            inThreadAlone(
              findWords(
                'S121, round 1 · Nov 14. '
                'This file left the review when S121 landed. The lines are shown as they were.',
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
