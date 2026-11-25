import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/calls.dart' show containerOf;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_code_test.dart' show pickerShown;
import 'review_folded_test.dart' show benchReview;

// A note on a review's lines is a thread of its page (A101; review.md,
// *Round 2: Ruddr's own*; round 2's note state): Ctrl+click on a line, or a
// drag down the gutter, starts one, its card opening level with its lines;
// its card stands in the margin level with them, as a page's does with its
// element, its lines ringed while it's focused or rested on, a click on
// them opening it; Send notes, the agent's reply in its thread, and
// Resolve on its head.

/// The picker's two lines that keep the model it picks, 42 and 43.
const line42 = '    if (model == state) return;';
const line43 = '    state = model;';

/// The line the first commit took out, line 12 at the review's base.
const removedLine = '    return ModelList(models);';

/// The new note's card, and your note's on lines 42 to 43, in the margin.
Finder get newNote => inReview(find.bySemanticsLabel(RegExp('^A new note')));
Finder get n1Card =>
    inReview(find.bySemanticsLabel(RegExp('^Your note on picker.dart 42–43')));

/// Where the gutter's numbers stand on the line reading [text].
Offset numberOf(WidgetTester tester, String text) =>
    tester.getTopLeft(codeLine(text)) + const Offset(45, 10);

/// Clicks the line reading [text] with Ctrl held, and waits out what it
/// moves.
Future<void> ctrlClick(WidgetTester tester, String text) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(inReviewCode(find.text(text)));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// Drags the mouse down the gutter from the line reading [from] to the one
/// reading [to], and waits out what it moves.
Future<void> dragGutter(WidgetTester tester, String from, String to) async {
  final mouse = await tester.startGesture(
    numberOf(tester, from),
    kind: PointerDeviceKind.mouse,
  );
  await mouse.moveTo(numberOf(tester, to));
  await tester.pump();
  await mouse.up();
  await letPageSettle(tester);
}

/// The review with your note on lines 42 to 43 and [thread] after it.
FakeBackend noteBackend({List<PageEntry> thread = const [], AgentPage? row}) =>
    ReviewPage.backend(
      row: row,
      view: ReviewPage.viewOf([ReviewPage.note, ...thread]),
    );

void main() {
  group('Given the review given the window, no note on it yet,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when line 42 is clicked with Ctrl held, '
        'then a new note opens on it, in the margin, level with it.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClick(tester, line42);

      expect(
        (
          on: find
              .descendant(
                of: newNote,
                matching: find.text('On “picker.dart 42”'),
              )
              .evaluate()
              .length,
          top: tester.getTopLeft(newNote).dy,
        ),
        (on: 1, top: tester.getTopLeft(codeLine(line42)).dy),
      );
    });

    testWidgets('when lines 42 to 43 are dragged down the gutter, '
        'then a new note opens on both, level with the first.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await dragGutter(tester, line42, line43);

      expect(
        (
          on: find
              .descendant(
                of: newNote,
                matching: find.text('On “picker.dart 42–43”'),
              )
              .evaluate()
              .length,
          top: tester.getTopLeft(newNote).dy,
        ),
        (on: 1, top: tester.getTopLeft(codeLine(line42)).dy),
      );
    });

    testWidgets('when a note on line 42 is written and sent, '
        'then the server keeps it on line 42 at the review’s head.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClick(tester, line42);
      await tester.enterText(inReview(find.byType(EditableText)), 'Why here?');
      await tester.pump();
      await tester.tap(inReview(find.bySemanticsLabel('Send')));
      await letPageSettle(tester);

      expect(
        [
          for (final (page, entry) in backend.pageNotes)
            '$page ${entry.path} ${entry.address} ${entry.words}',
        ],
        [
          '${ReviewPage.id} ${ReviewPage.picker}:42 ${ReviewPage.second} Why here?',
        ],
      );
    });

    testWidgets('when the removed line 12 is clicked with Ctrl held, '
        'then a new note opens on it, in the margin, level with it.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClick(tester, removedLine);

      expect(
        (
          on: find
              .descendant(
                of: newNote,
                matching: find.text('On “picker.dart 12”'),
              )
              .evaluate()
              .length,
          top: tester.getTopLeft(newNote).dy,
        ),
        (on: 1, top: tester.getTopLeft(codeLine(removedLine)).dy),
      );
    });

    testWidgets('when a note on the removed line 12 is written and sent, '
        'then the server keeps it on line 12 at the review’s base.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClick(tester, removedLine);
      await tester.enterText(inReview(find.byType(EditableText)), 'Why?');
      await tester.pump();
      await tester.tap(inReview(find.bySemanticsLabel('Send')));
      await letPageSettle(tester);

      expect(
        [
          for (final (page, entry) in backend.pageNotes)
            '$page ${entry.path} ${entry.address} ${entry.words}',
        ],
        ['${ReviewPage.id} ${ReviewPage.picker}:12 ${ReviewPage.base} Why?'],
      );
    });

    testWidgets(
      'when a note on line 43 is started, the third commit lands as it is written, and it is sent, '
      'then the server keeps it on line 43 at the head it was started on.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await ctrlClick(tester, line43);
        await tester.enterText(inReview(find.byType(EditableText)), 'Why?');
        backend.tellReview(ReviewPage.atThird());
        await tester.pump();
        await tester.tap(inReview(find.bySemanticsLabel('Send')));
        await letPageSettle(tester);

        expect(
          [
            for (final (page, entry) in backend.pageNotes)
              '$page ${entry.path} ${entry.address}',
          ],
          ['${ReviewPage.id} ${ReviewPage.picker}:43 ${ReviewPage.second}'],
        );
      },
    );
  });

  group(
    "Given the review given the window, your note on line 20, among the lines folded between the picker's changes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.foldedNote]),
        ),
      );

      testWidgets(
        'when its card is clicked, '
        'then the fold opens, read once, and line 20 stands level with its card.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(
            inReview(
              find.bySemanticsLabel(RegExp('^Your note on picker.dart 20')),
            ),
          );
          await letPageSettle(tester);

          expect(backend.reviewLinesRead, ['${ReviewPage.picker} head 15–40']);
          expect(
            tester.getTopLeft(codeLine(ReviewPage.pickerAtHead[19])).dy,
            tester
                .getTopLeft(
                  inReview(
                    find.bySemanticsLabel(
                      RegExp('^Your note on picker.dart 20'),
                    ),
                  ),
                )
                .dy,
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, the picker renamed from old_picker.dart, no note on it yet,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(files: [ReviewPage.renamedPicker]),
        ),
      );

      testWidgets(
        'when a note on the removed line 12 is written and sent, '
        'then the server keeps it on old_picker.dart’s line 12 at the review’s base.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await ctrlClick(tester, removedLine);
          await tester.enterText(inReview(find.byType(EditableText)), 'Why?');
          await tester.pump();
          await tester.tap(inReview(find.bySemanticsLabel('Send')));
          await letPageSettle(tester);

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                '$page ${entry.path} ${entry.address}',
            ],
            ['${ReviewPage.id} ${ReviewPage.oldPicker}:12 ${ReviewPage.base}'],
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, the picker renamed from old_picker.dart, your note on old_picker.dart’s line 12 at the review’s base,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(files: [ReviewPage.renamedPicker]),
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 58),
              id: 'n5',
              note: 'n5',
              words: 'Why not keep the list as it was?',
              path: '${ReviewPage.oldPicker}:12',
              text: removedLine,
              address: ReviewPage.base,
            ),
          ]),
        ),
      );

      testWidgets('when its card is clicked, '
          'then the removed line is ringed in the renamed picker.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(
          inReview(
            find.bySemanticsLabel(RegExp('^Your note on old_picker.dart 12')),
          ),
        );
        await letPageSettle(tester);

        expect(ringedLines(tester), [12]);
      });
    },
  );

  group(
    'Given the review given the window, your note on the removed line 12, written at the review’s base,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.removedNote]),
        ),
      );

      testWidgets('when it opens, '
          'then its card stands in the margin, level with the removed line.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          tester
              .getTopLeft(
                inReview(
                  find.bySemanticsLabel(RegExp('^Your note on picker.dart 12')),
                ),
              )
              .dy,
          tester.getTopLeft(codeLine(removedLine)).dy,
        );
      });
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change marked, and your note on lines 12 to 13 at the review’s base, the line the change takes out and the one under it, "
    'when its card is clicked, '
    'then the line it takes out shows again in its diff, hide diff at its end.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 57),
              id: 'n4',
              note: 'n4',
              words: 'Why not keep the list as it was?',
              path: '${ReviewPage.picker}:12-13',
              text: removedLine,
              address: ReviewPage.base,
            ),
          ]),
        ),
      );
      await openReviewExpanded(tester);

      await tester.tap(
        inReview(find.bySemanticsLabel(RegExp('^Your note on picker.dart 12'))),
      );
      await letPageSettle(tester);

      expect(codeShown(tester).take(6), [
        ...pickerShown.take(2),
        '12 −     return ModelList(models); hide diff',
        ...pickerShown.skip(3).take(3),
      ]);
    },
  );

  testWidgets(
    'Given the review given the window, both changes of lib/bench.dart marked, each turning a line into another, '
    "and your note on its base's lines 1 to 8, from the first's removed line to the second's, "
    'when its card is clicked, '
    'then both removed lines show again.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: benchReview(
            [
              ReviewFile(
                path: 'lib/bench.dart',
                changes: [
                  ReviewChange(
                    id: 'c1',
                    lines: const [
                      ReviewLine(
                        kind: ReviewLineKind.removed,
                        oldLine: 1,
                        text: '  first();',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 1,
                        text: '  updatedFirst();',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.context,
                        oldLine: 2,
                        newLine: 2,
                        text: '  keepFirst();',
                      ),
                    ],
                  ),
                  ReviewChange(
                    id: 'c2',
                    lines: const [
                      ReviewLine(
                        kind: ReviewLineKind.context,
                        oldLine: 7,
                        newLine: 7,
                        text: '  keepSecond();',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.removed,
                        oldLine: 8,
                        text: '  second();',
                      ),
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 8,
                        text: '  updatedSecond();',
                      ),
                    ],
                  ),
                ],
              ),
            ],
            marked: {'c1', 'c2'},
          ).reviewOf(ReviewPage.id),
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 57),
              id: 'n4',
              note: 'n4',
              words: 'Can both calls stay?',
              path: 'lib/bench.dart:1-8',
              text: '  first();',
              address: ReviewPage.base,
            ),
          ]),
        ),
      );
      await openReviewExpanded(tester);

      await tester.tap(
        inReview(find.bySemanticsLabel(RegExp('^Your note on bench.dart 1'))),
      );
      await letPageSettle(tester);

      expect(
        [
          codeLine('  first();').evaluate().length,
          codeLine('  second();').evaluate().length,
        ],
        [1, 1],
      );
    },
  );

  group('Given the review given the window, your note on lines 42 to 43,', () {
    late FakeBackend backend;

    setUp(() => backend = noteBackend());

    testWidgets('when it opens, '
        "then its card stands in the margin, level with line 42.", (
      tester,
    ) async {
      await startWithReview(tester, backend);

      await openReviewExpanded(tester);

      expect(
        tester.getTopLeft(n1Card).dy,
        tester.getTopLeft(codeLine(line42)).dy,
      );
    });

    testWidgets('when its card is clicked, '
        'then lines 42 and 43 are ringed.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(n1Card);
      await letPageSettle(tester);

      expect(ringedLines(tester), [42, 43]);
    });

    testWidgets('when the pointer rests on its card, '
        'then lines 42 and 43 are ringed.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      // A rest begins as the pointer moves onto the card (patches/c6,
      // rule 4).
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(n1Card));
      await tester.pump();
      await letPageSettle(tester);

      expect(ringedLines(tester), [42, 43]);
    });

    testWidgets('when Resolve is clicked on its focused card, '
        'then the server resolves it.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(n1Card);
      await letPageSettle(tester);

      await tester.tap(inReview(find.bySemanticsLabel('Resolve')));
      await letPageSettle(tester);

      expect(
        [for (final (page, note) in backend.pageNotesResolved) '$page $note'],
        ['${ReviewPage.id} n1'],
      );
    });
  });

  group(
    "Given the review given the window on the long list, its code scrolled down 200, your notes on its lines 20 to 21 and on its line 21, the second's card pushed down under the first's,",
    () {
      late FakeBackend backend;

      /// Your note on the long list's [lines], from its [first] line.
      PageEntry listNote(String id, String lines, int first, int last) =>
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime(2026, 11, 6, 13, 58),
            id: id,
            note: id,
            words: 'Is $lines right?',
            path: '${LongReview.longList}:$lines',
            text: [
              for (var n = first; n <= last; n++) LongReview.listLine(n),
            ].join('\n'),
            address: ReviewPage.second,
          );

      setUp(
        () => backend = LongReview.backend(
          view: ReviewPage.viewOf([
            listNote('n1', '20-21', 20, 21),
            listNote('n5', '21', 21, 21),
          ]),
        ),
      );

      testWidgets(
        "when the second's card is clicked, "
        'then the code scrolls its line 21 level with its card, which stayed where it opened.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('long_list.dart')));
          await letPageSettle(tester);
          tester
              .widgetList<Scrollable>(
                find.descendant(
                  of: reviewCode,
                  matching: find.byType(Scrollable),
                ),
              )
              .firstWhere((each) => each.axisDirection == AxisDirection.down)
              .controller!
              .jumpTo(200);
          await letPageSettle(tester);
          final card = inReview(
            find.bySemanticsLabel(RegExp('^Your note on long_list.dart 21')),
          );
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: Offset.zero);
          await mouse.moveTo(tester.getCenter(card));
          await tester.pump();
          final stood = tester.getTopLeft(card).dy;

          await mouse.down(tester.getCenter(card));
          await mouse.up();
          await letPageSettle(tester);
          await settle(tester);

          expect(
            (
              card: tester.getTopLeft(card).dy,
              line: tester.getTopLeft(codeLine(LongReview.listLine(21))).dy,
            ),
            (card: stood, line: stood),
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, your note on lines 42 to 43 open, its lines ringed,',
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      testWidgets(
        'when line 43 is clicked, '
        'then your note stays open, and the change in front of you stays where it was.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          containerOf(tester)
              .read(sidePanelProvider.notifier)
              .focusOnPage(const PageNoteShows('n1'));
          await letPageSettle(tester);

          await tester.tap(inReviewCode(find.text(line43)));
          await letPageSettle(tester);

          expect(
            (
              shows: containerOf(tester).read(sidePanelProvider).pageShows,
              front: lineRowOf(tester, line43).front,
            ),
            (shows: const PageNoteShows('n1'), front: false),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, your note on lines 42 to 43 and its agent's reply,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend(thread: [ReviewPage.reply]));

      testWidgets('when its card is clicked, '
          'then the reply shows in its thread.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(n1Card);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: n1Card,
            matching: find.textContaining(ReviewPage.reply.words!),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given the review given the window, its notes going together, and your note on lines 42 to 43 not sent yet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      testWidgets('when Send notes is clicked, '
          'then the server gives the agent its notes.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inReview(find.text('Send notes')));
        await letPageSettle(tester);

        expect(backend.notesSent.join(', '), '${ReviewPage.id}');
      });
    },
  );
}
