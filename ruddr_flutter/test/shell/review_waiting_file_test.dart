import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/path_tree.dart' show PathTreeRow;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewFoldRow;

import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'review_outdated_test.dart' show card, pile;
import 'review_beside_test.dart' show testRow;

// A file under Waiting on you opens at the thread that waits on you (A215;
// review.md, *Its list*): its row there opens the file's first thread with
// an answer you haven't read, its agent's word its last, open or resolved,
// in the file's order, as its row in Threads opens it; the same file in
// the tree opens at its top.

/// The picker's line 10 at the review's head, the first its changes show.
const line10 = '  Widget build(BuildContext context, WidgetRef ref) {';

/// The picker's rows in the review's list: under Waiting on you, the
/// first, over its tree's, the last.
Finder get pickerRows => find.ancestor(
  of: inReviewList(find.text('picker.dart')),
  matching: find.byType(PathTreeRow),
);

/// The notes whose threads you're in in the review's code, their cards in
/// their rings, by their numbers, as `n1`: every thread not resolved
/// stands open (review-threads/p1 A), and the one you opened is the one
/// you're in.
String cardsOpen(WidgetTester tester) => [
  for (final each in tester.widgetList<NoteCard>(card))
    if (each.focused) each.note.id,
].join(' ');

/// The notes whose cards stand open under their rows in the review's list,
/// by their numbers, as `n1`.
String cardsOpenInList(WidgetTester tester) => [
  for (final each in tester.widgetList<NoteCard>(
    inReviewList(find.byType(NoteCard)),
  ))
    each.note.id,
].join(' ');

/// [thread]'s notes, your words that start each thread.
List<PageEntry> notesIn(List<PageEntry> thread) => [
  for (final entry in thread)
    if (entry.kind == PageEntryKind.note) entry,
];

/// Opens the review given the window, takes the code to the picker's test
/// alone, and has the server tell the review's [thread], the replies in the
/// threads of [unread] unread, as its agent answers while the picker isn't
/// shown: every thread standing open reads its replies once it shows
/// (review-threads/p1 A). Waits out what each moves.
Future<void> answeredOutOfView(
  WidgetTester tester,
  FakeBackend backend,
  List<PageEntry> thread,
  Set<String> unread,
) async {
  await openReviewExpanded(tester);
  await tester.tap(testRow);
  await letPageSettle(tester);
  backend.tellPage(ReviewPage.id, viewWith(thread, unread));
  await letPageSettle(tester);
}

/// The agent's reply in note [note]'s thread, [id], saying [words].
PageEntry replyOf(String note, String id, String words) => PageEntry(
  kind: PageEntryKind.reply,
  at: DateTime(2026, 11, 6, 14),
  id: id,
  note: note,
  words: words,
);

/// The review's thread as [thread], with a reply you haven't read in the
/// threads of [unread].
AgentPageView viewWith(List<PageEntry> thread, Set<String> unread) =>
    AgentPageView(
      page: ReviewPage.id,
      version: 0,
      file: '',
      thread: thread,
      unread: unread,
    );

/// The picker's test, as the review's second commit added it.
ReviewFile get pickerTestFile => ReviewPage.reviewOf().files.last;

/// The picker's one change: three lines put in under its line 10, then
/// its line 12 at the base swapped for line 15, so that the head's line
/// 13 stands over the base's line 12 it took out.
const pickerPutInAbove = ReviewFile(
  path: ReviewPage.picker,
  changes: [
    ReviewChange(
      id: 'c1',
      oldStart: 10,
      oldCount: 4,
      newStart: 10,
      newCount: 7,
      lines: [
        ReviewLine(
          kind: ReviewLineKind.context,
          oldLine: 10,
          newLine: 10,
          text: '  Widget build(BuildContext context, WidgetRef ref) {',
        ),
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 11,
          text: '    final picked = ref.watch(pickedProvider);',
        ),
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 12,
          text: '    final shown = ref.watch(shownProvider);',
        ),
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 13,
          text: '    if (shown.isEmpty) return const Empty();',
        ),
        ReviewLine(
          kind: ReviewLineKind.context,
          oldLine: 11,
          newLine: 14,
          text: '    final models = ref.watch(modelsProvider);',
        ),
        ReviewLine(
          kind: ReviewLineKind.removed,
          oldLine: 12,
          text: '    return ModelList(models);',
        ),
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 15,
          text: '    return ModelList(models, picked: picked);',
        ),
        ReviewLine(
          kind: ReviewLineKind.context,
          oldLine: 13,
          newLine: 16,
          text: '  }',
        ),
      ],
    ),
  ],
);

void main() {
  group(
    "Given the review given the window, a file of sixty lines before the picker, the picker under Waiting on you for its agent's answer to your note on its line 12 as the first commit wrote it, which you haven't read, the agent having resolved the note, and the second commit having changed the line since,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: viewWith(
            [
              ReviewPage.changedNote,
              replyOf('n1', 'n2', 'Done in c2c2c2c.'),
              PageEntry(
                kind: PageEntryKind.resolve,
                at: DateTime(2026, 11, 6, 14, 1),
                note: 'n1',
                upTo: 2,
              ),
            ],
            {'n1'},
          ),
          review: ReviewPage.reviewOf(
            files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
            state: ReviewPage.stateOf(
              pickerGroup: ReviewGroup.waitingOnYou,
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        ),
      );

      testWidgets(
        'when its row under Waiting on you is clicked, '
        "then the note's card opens under the picker's pile, in the code's view.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(pickerRows.first);
          await letPageSettle(tester);

          expect(
            (
              open: cardsOpen(tester),
              under: tester.getTopLeft(card).dy >= tester.getRect(pile).bottom,
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
            ),
            (open: 'n1', under: true, inView: true),
          );
        },
      );

      testWidgets('when its row in the tree is clicked, '
          'then the code shows the picker from its top, with no card open.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(pickerRows.last);
        await letPageSettle(tester);

        final scroll = codeScrollOf(tester);
        expect(
          (
            first: codeShown(tester).first,
            top: scroll.pixels == scroll.minScrollExtent,
            open: cardsOpen(tester),
          ),
          (first: '10 $line10', top: true, open: ''),
        );
      });
    },
  );

  testWidgets(
    "Given the review given the window, your notes on the picker's lines 42 to 43 and on its line 20, written in that order, the picker's test then shown, and its agent's answers to both, neither read, which put the picker under Waiting on you, "
    'when its row under Waiting on you is clicked, '
    "then the card of the note on line 20, the first in the picker's order, opens, in the code's view.",
    (tester) async {
      final thread = [
        ReviewPage.note,
        replyOf('n1', 'n2', 'Yes: it returns first now.'),
        ReviewPage.foldedNote,
        replyOf('n3', 'n4', 'Yes: the list reads it.'),
      ];
      final backend = ReviewPage.backend(
        view: viewWith(notesIn(thread), const {}),
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await answeredOutOfView(tester, backend, thread, {'n1', 'n3'});

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(
        (
          open: cardsOpen(tester),
          inView: tester
              .getRect(reviewCode)
              .overlaps(tester.getRect(noteCardOf('n3'))),
        ),
        (open: 'n3', inView: true),
      );
    },
  );

  testWidgets(
    "Given the review given the window, your notes on the picker's line 12 the first commit put in and on the line 12 it took out, written in that order, the picker's test then shown, and its agent's answers to both, neither read, which put the picker under Waiting on you, "
    'when its row under Waiting on you is clicked, '
    "then the card of the note on the line taken out, which stands first, over the line put in, opens.",
    (tester) async {
      final thread = [
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 13, 50),
          id: 'n1',
          note: 'n1',
          words: 'Why watch the picked model here?',
          path: '${ReviewPage.picker}:12',
          text: '    final picked = ref.watch(pickedProvider);',
          address: ReviewPage.second,
        ),
        replyOf('n1', 'n2', 'The list draws it picked.'),
        ReviewPage.removedNote,
        replyOf('n4', 'n5', 'The list needs the pick now.'),
      ];
      final backend = ReviewPage.backend(
        view: viewWith(notesIn(thread), const {}),
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await answeredOutOfView(tester, backend, thread, {'n1', 'n4'});

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n4');
    },
  );

  testWidgets(
    "Given the review given the window, your notes on the line 12 the picker's change took out and on the line 13 it put in over it, written in that order, the picker's test then shown, and its agent's answers to both, neither read, which put the picker under Waiting on you, "
    'when its row under Waiting on you is clicked, '
    "then the card of the note on line 13, which stands first in the change, opens.",
    (tester) async {
      final thread = [
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 13, 50),
          id: 'n1',
          note: 'n1',
          words: 'Why not keep the list as it was?',
          path: '${ReviewPage.picker}:12',
          text: '    return ModelList(models);',
          address: ReviewPage.base,
        ),
        replyOf('n1', 'n2', 'The list needs the pick now.'),
        PageEntry(
          kind: PageEntryKind.note,
          at: DateTime(2026, 11, 6, 13, 52),
          id: 'n3',
          note: 'n3',
          words: 'Is an empty list possible here?',
          path: '${ReviewPage.picker}:13',
          text: '    if (shown.isEmpty) return const Empty();',
          address: ReviewPage.second,
        ),
        replyOf('n3', 'n4', 'Yes: before the first read.'),
      ];
      final backend = ReviewPage.backend(
        view: viewWith(notesIn(thread), const {}),
        review: ReviewPage.reviewOf(
          files: [pickerPutInAbove, pickerTestFile],
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await answeredOutOfView(tester, backend, thread, {'n1', 'n3'});

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n3');
    },
  );

  testWidgets(
    "Given the review given the window, your notes on the picker's lines 13 to 24 and on its line 20, written in that order, the context between its changes unfolded, the picker's test then shown, and its agent's answers to both, neither read, which put the picker under Waiting on you, "
    'when its row under Waiting on you is clicked, '
    "then the card of the note on line 20, which the code shows first, opens.",
    (tester) async {
      final backend = ReviewPage.backend(
        view: viewWith([
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime(2026, 11, 6, 13),
            id: 'n1',
            note: 'n1',
            words: 'Could we keep this together?',
            path: '${ReviewPage.picker}:13-24',
            text: ReviewPage.pickerAtHead.sublist(12, 24).join('\n'),
            address: ReviewPage.second,
          ),
          ReviewPage.foldedNote,
        ], const {}),
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(pickerRows.last);
      await letPageSettle(tester);
      await tester.tap(inReviewCode(find.byType(ReviewFoldRow)));
      await letPageSettle(tester);
      await tester.tap(testRow);
      await letPageSettle(tester);
      backend
        ..replyInPageNote(
          ReviewPage.id,
          'n1',
          'Yes, the next patch keeps it together.',
        )
        ..replyInPageNote(ReviewPage.id, 'n3', 'The picker still uses it.');
      await letPageSettle(tester);

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n3');
    },
  );

  testWidgets(
    "Given the review given the window, its files' lines read only as each shows, the picker under Waiting on you for its agent's answers to your notes on the line 15 its change put in and on the line 12 it took out above it, written in that order, neither read, "
    'when its row under Waiting on you is clicked before its lines come, '
    "then once they have, the card of the note on line 12, which stands first in the change, opens.",
    (tester) async {
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      final backend = ReviewPage.backend(
        view: viewWith(
          [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13),
              id: 'n1',
              note: 'n1',
              words: 'What does picked select?',
              path: '${ReviewPage.picker}:15',
              text: '    return ModelList(models, picked: picked);',
              address: ReviewPage.second,
            ),
            replyOf('n1', 'n2', 'It narrows the list.'),
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 1),
              id: 'n3',
              note: 'n3',
              words: 'Why replace the full list?',
              path: '${ReviewPage.picker}:12',
              text: '    return ModelList(models);',
              address: ReviewPage.base,
            ),
            replyOf('n3', 'n4', 'The list needs the pick now.'),
          ],
          {'n1', 'n3'},
        ),
        review: ReviewPage.reviewOf(
          files: [ReviewPage.helpersFile, pickerPutInAbove],
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      )..sendsStaged = true;
      // The helpers' lines, read as the review opens on them, and the
      // picker's, held until the row is clicked.
      backend.reviewChangesWait.addAll([held.future, held.future]);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(pickerRows.first);
      await tester.pump();
      held.complete();
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n3');
    },
  );

  testWidgets(
    "Given the review given the window, the picker removed by the second commit, under Waiting on you for its agent's answer to your note on its line 12 as the first commit wrote it, which you haven't read, "
    'when its row under Waiting on you is clicked, '
    "then the note's card opens under its row in Threads.",
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          view: viewWith(
            [
              ReviewPage.changedNote,
              replyOf('n1', 'n2', 'The second commit took the picker out.'),
            ],
            {'n1'},
          ),
          review: ReviewPage.reviewOf(
            files: const [ReviewPage.pickerRemoved],
            state: ReviewPage.stateOf(
              pickerGroup: ReviewGroup.waitingOnYou,
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        ),
      );
      await openReviewExpanded(tester);

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(
        (inCode: cardsOpen(tester), inList: cardsOpenInList(tester)),
        (inCode: '', inList: 'n1'),
      );
    },
  );

  testWidgets(
    "Given the review given the window, your note on the picker's lines 42 to 43, the picker's test then shown, and its agent's draft for GitHub in its thread, which you haven't read, and your edit of the draft after it, which put the picker under Waiting on you, "
    'when its row under Waiting on you is clicked, '
    "then your note's card opens.",
    (tester) async {
      final thread = [
        ReviewPage.note,
        PageEntry(
          kind: PageEntryKind.draft,
          at: DateTime(2026, 11, 6, 14),
          id: 'n2',
          note: 'n1',
          words: 'Return before keeping it.',
        ),
        PageEntry(
          kind: PageEntryKind.draft,
          at: DateTime(2026, 11, 6, 14, 2),
          id: 'n3',
          note: 'n1',
          words: 'Return before keeping it, so a second pick keeps nothing.',
          byYou: true,
        ),
      ];
      final backend = ReviewPage.backend(
        view: viewWith(notesIn(thread), const {}),
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(pickerGroup: ReviewGroup.waitingOnYou),
        ),
      );
      await startWithReview(tester, backend);
      await answeredOutOfView(tester, backend, thread, {'n1'});

      await tester.tap(pickerRows.first);
      await letPageSettle(tester);

      expect(cardsOpen(tester), 'n1');
    },
  );
}
