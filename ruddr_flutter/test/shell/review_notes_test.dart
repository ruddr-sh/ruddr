import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_code_test.dart' show pickerShown;
import 'review_folded_test.dart' show benchReview;

// A note on a review's lines is a thread of its page (A101; review.md,
// *Round 2: Ruddr's own*; round 2's note state), inline under its lines
// (review.md, *Threads inline*; A151): Ctrl+click on a line, or a drag down
// the gutter, starts one, its box opening under the lines' last line; its
// thread stands open there until resolved (review-threads/p1 A), its lines
// ringed while you're in it or rest on it, a click on them putting you in
// it; Send notes, and Resolve on its head.
// review_threads_test.dart holds how a thread opens and folds inline.

/// The picker's two lines that keep the model it picks, 42 and 43.
const line42 = '    if (model == state) return;';
const line43 = '    state = model;';

/// The line the first commit took out, line 12 at the review's base, and
/// the one it put in its place.
const removedLine = '    return ModelList(models);';
const addedLine12 = '    final picked = ref.watch(pickedProvider);';

/// The picker's line under 43, 44.
const line44 = '    _keep(model);';

/// Whether [finder] stands between the lines reading [above] and [below],
/// clear of both.
bool standsBetween(
  WidgetTester tester,
  Finder finder, {
  required String above,
  required String below,
}) =>
    tester.getRect(codeLine(above)).bottom <= tester.getTopLeft(finder).dy &&
    tester.getBottomLeft(finder).dy <= tester.getTopLeft(codeLine(below)).dy;

/// The new note's box, and your note's thread on lines 42 to 43, inline.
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
  readsSemantics();

  group('Given the review given the window, no note on it yet,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when line 42 is clicked with Ctrl held, '
        'then a new note opens on it, between it and line 43.', (tester) async {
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
          between: standsBetween(tester, newNote, above: line42, below: line43),
        ),
        (on: 1, between: true),
      );
    });

    testWidgets('when lines 42 to 43 are dragged down the gutter, '
        'then a new note opens on both, between line 43 and line 44.', (
      tester,
    ) async {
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
          between: standsBetween(tester, newNote, above: line43, below: line44),
        ),
        (on: 1, between: true),
      );
    });

    testWidgets(
      'when a note on line 42 is begun and Space is typed in its box, '
      'then no change is marked.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await ctrlClick(tester, line42);
        await tester.enterText(inReview(find.byType(EditableText)), 'Why');

        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await letPageSettle(tester);

        expect(backend.reviewMarks, isEmpty);
      },
    );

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

    testWidgets(
      'when the removed line 12 is clicked with Ctrl held, '
      'then a new note opens on it, between it and the line put in its place.',
      (tester) async {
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
            between: standsBetween(
              tester,
              newNote,
              above: removedLine,
              below: addedLine12,
            ),
          ),
          (on: 1, between: true),
        );
      },
    );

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
        'when its thread is clicked, '
        'then the fold opens, read once, and its card stands between line 20 and line 21.',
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
            standsBetween(
              tester,
              inReviewCode(find.byType(NoteCard)),
              above: ReviewPage.pickerAtHead[19],
              below: ReviewPage.pickerAtHead[20],
            ),
            isTrue,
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

      testWidgets('when its thread is clicked, '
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

      testWidgets(
        'when it opens, '
        'then its thread stands open between the removed line and the line put in its place.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            standsBetween(
              tester,
              inReviewCode(find.byType(NoteCard)),
              above: removedLine,
              below: addedLine12,
            ),
            isTrue,
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change marked, and your note on lines 12 to 13 at the review’s base, the line the change takes out and the one under it, "
    'when its thread is clicked, '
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

      expect(codeShown(tester).take(7), [
        ...pickerShown.take(3),
        '12 −     return ModelList(models); hide diff',
        ...pickerShown.skip(4).take(3),
      ]);
    },
  );

  testWidgets(
    'Given the review given the window, both changes of lib/bench.dart marked, each turning a line into another, '
    "and your note on its base's lines 1 to 8, from the first's removed line to the second's, "
    'when its thread is clicked, '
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

    testWidgets('when the pointer rests on its thread, '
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

    testWidgets('when Resolve is clicked on its open card, '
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

    testWidgets('when Resolve is clicked on its open card, '
        'then the open card folds away as the server takes it.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(n1Card);
      await letPageSettle(tester);

      await tester.tap(inReview(find.bySemanticsLabel('Resolve')));
      await letPageSettle(tester);

      expect(inReview(find.byType(NoteCard)), findsNothing);
    });
  });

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
              shows: containerOf(
                tester,
              ).read(sidePanelProvider).code.reviewShows,
              front: lineRowOf(tester, line43).front,
            ),
            (shows: const PageNoteShows('n1'), front: false),
          );
        },
      );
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

  testWidgets(
    'Given the review of the long list given the window, the long list shown, '
    'and a new note\'s box open on its line 3, Split the list? written in it, '
    'when the code is taken to its foot and back to its top, '
    'then the box still holds Split the list?, and the focus.',
    (tester) async {
      await startWithReview(tester, LongReview.backend());
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('long_list.dart')));
      await letPageSettle(tester);
      await ctrlClick(tester, LongReview.listLine(3));
      final box = find.descendant(
        of: newNote,
        matching: find.byType(EditableText),
      );
      await tester.enterText(box, 'Split the list?');
      await tester.pump();

      await takeCodeToFoot(tester);
      codeScrollOf(tester).jumpTo(0);
      await letPageSettle(tester);

      final field = box.evaluate().singleOrNull?.widget as EditableText?;
      expect(
        (words: field?.controller.text, focused: field?.focusNode.hasFocus),
        (words: 'Split the list?', focused: true),
      );
    },
  );
}
