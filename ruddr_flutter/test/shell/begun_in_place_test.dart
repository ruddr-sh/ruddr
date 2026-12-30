import 'dart:convert' show jsonEncode;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/begun_notes.dart' show BegunElsewhere;
import 'package:ruddr_flutter/src/shell/composer_images.dart' show ImageChip;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageLine;
import 'package:ruddr_flutter/src/shell/note_on.dart' show NoteOn;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show PageMargin, noteTitleOf;
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageNoteClick;
import 'package:ruddr_flutter/src/shell/thread_row.dart' show ThreadRow;

import '../support/app.dart' show FakeFrame, deliver;
import '../support/begun.dart' show Device, heldIn;
import '../support/begun_in_review.dart';
import '../support/begun_rows.dart';
import '../support/files_fixtures.dart'
    show CodeFiles, filesMargin, newNoteCard;
import '../support/handed_view.dart' show closeRuddr;
import '../support/images.dart';
import '../support/issue_threads.dart'
    show editComment, marginField, noteOnWords, openLocalDatabase;
import '../support/issues.dart' show HarborIssues;
import '../support/motion.dart'
    show drawnOpacityOf, midMotion, opacityOf, settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart' hide noteButton;
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart' show CodeWork;
import 'begun_stays_test.dart' show newFileNoteFields, ruleStands;
import 'code_size_test.dart' show dragFilesGutter;
import 'files_test.dart' show ctrlClickLine;
import 'not_sent_in_every_box_test.dart' show nameTheSession, openNoteOnLine4;
import 'page_margin_test.dart' as margin show newNoteCard;
import 'page_margin_test.dart' show onScreen, webWith;
import 'page_notes_test.dart' show sendNotes;
import 'page_pane_test.dart' show pageWords, ruleClicked;
import 'review_itself_test.dart' show boxInList, noteButton;
import 'review_note_card_test.dart'
    show clickInNewNote, newNoteBox, newNoteWords, writeInNewNote;
import 'review_notes_test.dart'
    show addedLine12, ctrlClick, line42, line43, line44, newNote;
import 'review_outdated_test.dart' show pile, showThreads, standsRightUnder;

// A note you begin stays on what you began it on (A704; design page 142): its
// box closed, it stands there as a row, which a click opens as you left it; a
// box you open elsewhere is empty, and says where the last one is, whose words
// Bring here moves into it.

const why = 'Why return here?';

/// What the row of [why] says, on the picker's line 42.
const whyRow = 'Your note begun on picker.dart 42: $why · Begun';

/// Opens the review given the window on [backend], begins a note on the
/// picker's line reading [line], saying [words], and closes its box.
Future<void> beginOn(
  WidgetTester tester,
  FakeBackend backend, {
  required String line,
  required String words,
}) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await beginAnother(tester, line: line, words: words);
}

/// Begins a note on the line reading [line], saying [words], and closes its
/// box.
Future<void> beginAnother(
  WidgetTester tester, {
  required String line,
  required String words,
}) async {
  await ctrlClick(tester, line);
  await writeInNewNote(tester, words);
  await clickInNewNote(tester, 'Cancel');
}

/// Clicks the code's line reading [line] with Shift, which takes the lines of
/// the box open up or down to it.
Future<void> shiftClick(WidgetTester tester, String line) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.tap(inReviewCode(find.text(line)));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await letPageSettle(tester);
}

/// The list the decisions page's rule is in, clicked to note it, the page
/// saying that it [takesIn] what the layer's notes by those ids are on.
PageNoteClick listClicked({required List<String> takesIn}) => PageNoteClick(
  path: '#s-d-card > ul',
  tag: 'ul',
  text: PagesPage.ruleText,
  rect: const Rect.fromLTWH(160, 270, 600, 90),
  viewport: const Size(904, 720),
  address: '#d-card',
  name: 'From the card',
  takesIn: takesIn,
);

/// The same rule, drawn in another state of the decisions page too, clicked
/// there to note it: at [address], which the page names [name], and which says
/// that it [takesIn] what the layer's notes by those ids are on.
PageNoteClick ruleClickedAt(
  String address, {
  required String name,
  required List<String> takesIn,
}) {
  final rule = ruleClicked();
  return PageNoteClick(
    path: rule.path,
    tag: rule.tag,
    text: rule.text,
    rect: rule.rect,
    viewport: rule.viewport,
    address: address,
    name: name,
    takesIn: takesIn,
  );
}

/// Begins a note on what [on] says was clicked on [web]'s page, given the
/// window, saying "Too hard?", closes its card, and has the page tell where its
/// row's element stands.
Future<void> beginOnPage(
  WidgetTester tester,
  FakePageWeb web,
  PageNoteClick on,
) async {
  web.shown.tell(on);
  await letPageSettle(tester);
  await tester.enterText(pageWords, 'Too hard?');
  await tester.pump(draftPause);
  await deliver(tester);
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await letPageSettle(tester);
  web.shown.tellPlaces();
  await letPageSettle(tester);
}

/// Opens [web]'s page, which no note is on, given the window, and begins a note
/// on what [on] says was clicked on it, as [beginOnPage] does.
Future<void> beginOnBarePage(
  WidgetTester tester,
  FakePageWeb web,
  PageNoteClick on,
) async {
  await startWithPage(
    tester,
    PagesPage.backend(row: PagesPage.together, view: PagesPage.v1Bare),
    web,
    frame: FakeFrame(),
  );
  await openPageExpanded(tester);
  await beginOnPage(tester, web, on);
}

/// The heading of the decisions page's rules, clicked to note it, in no drawing
/// of a page made from the kit, else at the card's state.
PageNoteClick headingClicked({bool inNoDrawing = false}) => PageNoteClick(
  path: '#s-d-card > h2',
  tag: 'h2',
  text: 'How it behaves',
  rect: const Rect.fromLTWH(160, 240, 600, 16),
  viewport: const Size(904, 720),
  address: inNoDrawing ? '' : '#d-card',
  name: inNoDrawing ? null : 'From the card',
);

void main() {
  readsSemantics();

  group(
    'Given "$why" begun on the picker\'s line 42 in the review, its box closed,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      Future<void> begin(WidgetTester tester) =>
          beginOn(tester, backend, line: line42, words: why);

      testWidgets('when you read the code, '
          'then its row stands right under that line, saying it, and no box.', (
        tester,
      ) async {
        await begin(tester);

        expect(
          (
            rows: begunIn(tester, reviewCode).join(),
            under: standsRightUnder(tester, begunRowsIn(reviewCode), line42),
            boxes: newNote.evaluate().length,
          ),
          (rows: whyRow, under: true, boxes: 0),
        );
      });

      testWidgets('when its row is clicked, '
          'then its box is open under that line, as you left it, and no row.', (
        tester,
      ) async {
        await begin(tester);

        await openBegunIn(tester, reviewCode);

        expect(
          (
            words: newNoteWords(tester),
            under: standsRightUnder(tester, newNote, line42),
            rows: begunRowsIn(reviewCode).evaluate().length,
          ),
          (words: why, under: true, rows: 0),
        );
      });

      testWidgets('when line 42 is Ctrl+clicked again, '
          'then its box is open there, as you left it.', (tester) async {
        await begin(tester);

        await ctrlClick(tester, line42);

        expect(newNoteWords(tester), why);
      });

      testWidgets('when line 44 is Ctrl+clicked, '
          'then its box is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        await ctrlClick(tester, line44);

        expect(
          (
            words: newNoteWords(tester),
            over: begunElsewhereIn(tester, newNote),
            rows: begunIn(tester, reviewCode).join(),
          ),
          (words: '', over: 'Begun on line 42: $why', rows: whyRow),
        );
      });

      testWidgets(
        'when line 44 is Ctrl+clicked and Bring here clicked, '
        'then the words are in its box, and neither the row nor the line stands.',
        (tester) async {
          await begin(tester);
          await ctrlClick(tester, line44);

          await bringHere(tester, newNote);

          expect(
            (
              words: newNoteWords(tester),
              over: begunElsewhereIn(tester, newNote),
              rows: begunRowsIn(reviewCode).evaluate().length,
            ),
            (words: why, over: null, rows: 0),
          );
        },
      );

      testWidgets(
        'when line 44 is Ctrl+clicked and "And here?" typed in its box, '
        'then the line over it is gone, and the row stays.',
        (tester) async {
          await begin(tester);
          await ctrlClick(tester, line44);

          await writeInNewNote(tester, 'And here?');
          await settle(tester);

          expect(
            (
              over: begunElsewhereIn(tester, newNote),
              rows: begunIn(tester, reviewCode).join(),
            ),
            (over: null, rows: whyRow),
          );
        },
      );

      testWidgets('when another is begun on line 44, and line 12 Ctrl+clicked, '
          "then the line over line 12's box names the last, on line 44.", (
        tester,
      ) async {
        await begin(tester);
        await beginAnother(tester, line: line44, words: 'And here?');

        await ctrlClick(tester, addedLine12);

        expect(
          begunElsewhereIn(tester, newNote),
          'Begun on line 44: And here?',
        );
      });

      testWidgets('when its row is clicked, its box emptied and closed, '
          'then no row stands there.', (tester) async {
        await begin(tester);
        await openBegunIn(tester, reviewCode);

        await writeInNewNote(tester, '');
        await clickInNewNote(tester, 'Cancel');

        expect(begunRowsIn(reviewCode), findsNothing);
      });

      testWidgets('when a note is written on line 44 and added, '
          'then that one alone went, and the row stays.', (tester) async {
        await begin(tester);
        await ctrlClick(tester, line44);
        await writeInNewNote(tester, 'Keep it always?');

        await clickInNewNote(tester, 'Add note');

        expect(
          (
            went: [
              for (final (_, entry) in backend.pageNotes) entry.words,
            ].join(', '),
            rows: begunIn(tester, reviewCode).join(),
          ),
          (went: 'Keep it always?', rows: whyRow),
        );
      });

      testWidgets('when Threads is clicked in the list, '
          'then its row stands first there, Begun.', (tester) async {
        await begin(tester);

        await showThreads(tester);

        expect(
          tester
              .widgetList<ThreadRow>(inReviewList(find.byType(ThreadRow)))
              .first
              .on,
          'Line 42, picker.dart, Begun',
        );
      });

      testWidgets('when its row in the list\'s Threads is clicked, '
          'then its box is open under line 42, as you left it.', (
        tester,
      ) async {
        await begin(tester);
        await showThreads(tester);

        await tester.tap(inReviewList(find.byType(ThreadRow)).first);
        await letPageSettle(tester);
        await settle(tester);

        expect(
          (
            words: newNoteWords(tester),
            under: standsRightUnder(tester, newNote, line42),
          ),
          (words: why, under: true),
        );
      });

      testWidgets('when its row is clicked, and line 43 clicked with Shift, '
          'then its box is on both lines, with what you wrote.', (
        tester,
      ) async {
        await begin(tester);
        await openBegunIn(tester, reviewCode);

        await shiftClick(tester, line43);

        expect(
          (on: saidOn(tester, newNote), words: newNoteWords(tester)),
          (on: 'picker.dart 42–43', words: why),
        );
      });
    },
  );

  testWidgets(
    'Given "$why" begun on the picker\'s line 42 and one on line 43 after it, their boxes closed, '
    'when line 44 is Ctrl+clicked, and line 42 clicked with Shift, '
    "then the box on lines 42 to 44 has the last one's words, and the first stays on its row.",
    (tester) async {
      await beginOn(tester, ReviewPage.backend(), line: line42, words: why);
      await beginAnother(tester, line: line43, words: 'And here?');

      await ctrlClick(tester, line44);
      await shiftClick(tester, line42);

      expect(
        (words: newNoteWords(tester), rows: begunIn(tester, reviewCode).join()),
        (words: 'And here?', rows: whyRow),
      );
    },
  );

  testWidgets(
    'Given "$why" begun on the picker\'s line 42, its box closed, '
    'when line 44 is Ctrl+clicked, and line 42 clicked with Shift, '
    'then the box on lines 42 to 44 has the words, nothing said, and no row stands.',
    (tester) async {
      await beginOn(tester, ReviewPage.backend(), line: line42, words: why);

      await ctrlClick(tester, line44);
      await shiftClick(tester, line42);

      expect(
        (
          on: saidOn(tester, newNote),
          words: newNoteWords(tester),
          over: begunElsewhereIn(tester, newNote),
          rows: begunRowsIn(reviewCode).evaluate().length,
        ),
        (on: 'picker.dart 42–44', words: why, over: null, rows: 0),
      );
    },
  );

  testWidgets('Given "$why" begun on the picker\'s line 42, its box closed, '
      'when line 44 is Ctrl+clicked, and line 43 clicked with Shift, '
      'then the box on lines 43 and 44 is empty, saying where the other is.', (
    tester,
  ) async {
    await beginOn(tester, ReviewPage.backend(), line: line42, words: why);

    await ctrlClick(tester, line44);
    await shiftClick(tester, line43);

    expect(
      (
        on: saidOn(tester, newNote),
        words: newNoteWords(tester),
        over: begunElsewhereIn(tester, newNote),
        rows: begunIn(tester, reviewCode).join(),
      ),
      (
        on: 'picker.dart 43–44',
        words: '',
        over: 'Begun on line 42: $why',
        rows: whyRow,
      ),
    );
  });

  testWidgets(
    'Given "$why" begun on the picker\'s lines 42 and 43, its box closed, '
    'when line 42 alone is Ctrl+clicked, '
    'then its box is empty, a line over it saying where the other is.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      await shiftClick(tester, line43);
      await writeInNewNote(tester, why);
      await clickInNewNote(tester, 'Cancel');

      await ctrlClick(tester, line42);

      expect(
        (words: newNoteWords(tester), over: begunElsewhereIn(tester, newNote)),
        (words: '', over: 'Begun on lines 42–43: $why'),
      );
    },
  );

  group(
    'Given a note of two paragraphs, longer than its row, begun on the picker\'s line 42, its box closed,',
    () {
      const paragraphs =
          'Could this read the provider once, and pass it down?\n\n'
          'Each row watches it too, so one pick builds the whole list again, '
          'and on a long list you can see it as it goes by, row after row.';
      const onOneRow =
          'Could this read the provider once, and pass it down? '
          'Each row watches it too, so one pick builds the whole list again, '
          'and on a long list you can see it as it goes by, row after row.';

      Future<void> begin(WidgetTester tester) => beginOn(
        tester,
        ReviewPage.backend(),
        line: line42,
        words: paragraphs,
      );

      testWidgets('when you read the code, '
          'then its row says both, one after the other.', (tester) async {
        await begin(tester);

        expect(begunIn(tester, reviewCode), [
          'Your note begun on picker.dart 42: $onOneRow · Begun',
        ]);
      });

      testWidgets(
        'when line 44 is Ctrl+clicked, '
        'then the line over its box quotes both on one row, Bring here whole beside them.',
        (tester) async {
          await begin(tester);

          await ctrlClick(tester, line44);

          final line = find.byType(BegunElsewhere);
          final quoted = tester.getRect(
            find.descendant(of: line, matching: find.byType(MessageLine)),
          );
          final bring = tester.getRect(
            find.descendant(
              of: line,
              matching: find.text(BegunElsewhere.bringLabel),
            ),
          );
          expect(
            (
              says: begunElsewhereIn(tester, newNote),
              beside: bring.left >= quoted.right,
              onItsRow: (bring.center.dy - quoted.center.dy).abs() < 1,
              inside: bring.right <= tester.getRect(newNote).right,
            ),
            (
              says: 'Begun on line 42: $onOneRow',
              beside: true,
              onItsRow: true,
              inside: true,
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given "$why" just written in the new note\'s box on the picker\'s line 42, '
    'when Cancel is clicked and half its fold passes, '
    'then its row is fading in where the box folds.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      await writeInNewNote(tester, why);

      await tester.tap(
        find.descendant(of: newNote, matching: find.text('Cancel')),
      );
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        drawnOpacityOf(tester, begunRowsIn(reviewCode)),
        inExclusiveRange(0, 1),
      );
    },
  );

  testWidgets(
    'Given a box open on line 44, over it the line saying "$why" is begun on line 42, '
    'when a word is typed and half a fold passes, '
    'then that line is folding away.',
    (tester) async {
      await beginOn(tester, ReviewPage.backend(), line: line42, words: why);
      await ctrlClick(tester, line44);
      final line = find.byType(BegunElsewhere);
      final whole = tester.getSize(line).height;

      await writeInNewNote(tester, 'And');
      await tester.pump(midMotion);

      expect(tester.getSize(line).height, inExclusiveRange(0, whole));
    },
  );

  testWidgets(
    'Given "$why" begun on the picker\'s line 42 in the review and its box closed, '
    'when you quit Ruddr and open the review again, '
    'then its row stands there, and no box opens.',
    (tester) async {
      final backend = ReviewPage.backend();
      final desktop = Device();
      await startWithReview(tester, backend, overrides: desktop.start);
      await openReviewExpanded(tester);
      await beginAnother(tester, line: line42, words: why);

      await closeRuddr(tester);
      await startWithReview(tester, backend, overrides: desktop.start);
      await openReviewExpanded(tester);
      await letPageSettle(tester);

      expect(
        (
          rows: begunIn(tester, reviewCode).join(),
          boxes: newNote.evaluate().length,
        ),
        (rows: whyRow, boxes: 0),
      );
    },
  );

  testWidgets(
    "Given a picture attached after 'Like this ' in a note begun on the picker's line 42, its box closed, "
    'when line 44 is Ctrl+clicked and Bring here clicked, '
    'then the picture stands in its box, after its words.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(),
        overrides: [GivenImages(clipboard: searchScreen()).override],
      );
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      await writeInNewNote(tester, 'Like this ');
      await pasteWithCtrlV(tester);
      await settle(tester);
      await clickInNewNote(tester, 'Cancel');

      await ctrlClick(tester, line44);
      await bringHere(tester, newNote);

      expect(
        (
          drawn: drawnInField(tester, newNoteBox).trim(),
          chips: find
              .descendant(of: newNote, matching: find.byType(ImageChip))
              .evaluate()
              .length,
        ),
        (drawn: 'Like this <1>', chips: 1),
      );
    },
  );

  group(
    'Given "$why" begun on the picker\'s line 42, its box closed, the review docked,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: pickerAtSecond));

      Future<void> begin(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await beginAnother(tester, line: addedLine42, words: why);
      }

      testWidgets('when a third commit writes three lines over it, '
          'then its row stands under that line, 45 now.', (tester) async {
        await begin(tester);

        backend.tellReview(threeOverThePick);
        await settle(tester);

        expect(
          (
            rows: begunIn(tester, reviewCode).join(),
            under: standsRightUnder(
              tester,
              begunRowsIn(reviewCode),
              addedLine42,
            ),
          ),
          (
            rows: 'Your note begun on picker.dart 45: $why · Begun',
            under: true,
          ),
        );
      });

      testWidgets(
        'when a third commit writes that line anew, and the pile at the file\'s foot is clicked, '
        'then its row stands there.',
        (tester) async {
          await begin(tester);
          backend.tellReview(line42Rewritten);
          await settle(tester);

          await tester.ensureVisible(pile);
          await tester.tap(pile);
          await letPageSettle(tester);

          expect(begunIn(tester, reviewCode), [whyRow]);
        },
      );
    },
  );

  testWidgets(
    'Given "$why" begun on the picker\'s line 42, its box closed, and a third commit that took the picker out of the review, '
    "when its row in the list's Threads is clicked, "
    'then its box is open there, on the lines you read, with what you wrote.',
    (tester) async {
      final backend = ReviewPage.backend(review: pickerAtSecond);
      await beginOn(tester, backend, line: addedLine42, words: why);
      backend.tellReview(withoutThePicker);
      await settle(tester);
      await showThreads(tester);

      await tester.tap(inReviewList(find.byType(ThreadRow)).first);
      await letPageSettle(tester);

      expect(
        (
          on: saidOn(tester, boxInList),
          words: heldIn(
            tester,
            find.descendant(of: boxInList, matching: find.byType(EditableText)),
          ),
        ),
        (on: 'picker.dart 42', words: why),
      );
    },
  );

  testWidgets("Given \"Reads well.\" begun on PR #212 itself with Note, "
      "when Cancel is clicked, "
      "then its row stands at Conversation's top.", (tester) async {
    await startWithReview(tester, PullReview.backend());
    await openReviewExpanded(tester);
    await tester.tap(noteButton);
    await letPageSettle(tester);
    await writeInNewNote(tester, 'Reads well.');

    await clickInNewNote(tester, 'Cancel');

    expect(begunIn(tester, theReview), [
      'Your note begun on the review: Reads well. · Begun',
    ]);
  });

  testWidgets(
    'Given "$why" that a version before this kept for the next note on the review, on no line, '
    'when line 44 is Ctrl+clicked, '
    'then its box holds it.',
    (tester) async {
      final backend = ReviewPage.backend();
      backend.boxDrafts.write(
        DraftPlace.page(ReviewPage.id),
        const BoxDraft(text: why),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await ctrlClick(tester, line44);

      expect(newNoteWords(tester), why);
    },
  );

  testWidgets(
    'Given "$why" that a version before this kept on the picker\'s line 42, '
    'when the review is opened and line 44 Ctrl+clicked, '
    'then its row stands under line 42, and the box on 44 is empty.',
    (tester) async {
      final backend = ReviewPage.backend();
      backend.boxDrafts.write(
        DraftPlace.page(ReviewPage.id),
        BoxDraft(
          text: why,
          extra: jsonEncode({
            'on': NoteOn((
              file: ReviewPage.picker,
              first: 42,
              last: 42,
              side: CodeSide.head,
            ), at: ReviewPage.reviewOf().head).toKept(),
          }),
        ),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await letPageSettle(tester);

      await ctrlClick(tester, line44);

      expect(
        (
          rows: begunIn(tester, reviewCode).join(),
          under: standsRightUnder(tester, begunRowsIn(reviewCode), line42),
          words: newNoteWords(tester),
        ),
        (rows: whyRow, under: true, words: ''),
      );
    },
  );

  group(
    "Given \"Too hard?\" begun on the decisions page's rule, n4 waiting for Send notes, its card closed,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.together,
          view: PagesPage.v1Waiting,
        );
        web = webWith()
          ..elementPlaces[PagesPage.rulePath] = ruleClicked().rect
          ..elementPlaces[headingClicked().path] = headingClicked().rect;
      });

      final rule = noteTitleOf(PagesPage.ruleText, PagesPage.rulePath, null);

      Future<void> begin(WidgetTester tester) async {
        await startWithPage(tester, backend, web, frame: FakeFrame());
        await openPageExpanded(tester);
        await beginOnPage(tester, web, ruleClicked());
      }

      testWidgets('when you read its margin, '
          "then the note's row stands there, and no new note's card.", (
        tester,
      ) async {
        await begin(tester);

        expect(
          (
            rows: begunIn(tester, theMargin).join(),
            cards: pageWords.evaluate().length,
          ),
          (rows: 'Your note begun on “$rule”: Too hard? · Begun', cards: 0),
        );
      });

      testWidgets(
        'when its row is clicked, its card closed by Escape and half its fold passes, '
        'then its row is fading in where the card folds.',
        (tester) async {
          await begin(tester);
          await openBegunIn(tester, theMargin);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(midMotion);

          expect(
            opacityOf(tester, begunRowsIn(theMargin)),
            inExclusiveRange(0, 1),
          );
        },
      );

      testWidgets('when its row is clicked, '
          'then its card is open again, with what you wrote.', (tester) async {
        await begin(tester);

        await openBegunIn(tester, theMargin);

        expect(heldIn(tester, pageWords), 'Too hard?');
      });

      testWidgets('when the heading over the rules is clicked for a note, '
          'then its card is empty, a line over it saying where the other is.', (
        tester,
      ) async {
        await begin(tester);

        web.shown.tell(headingClicked());
        await letPageSettle(tester);

        expect(
          (
            words: heldIn(tester, pageWords),
            over: begunElsewhereIn(tester, theMargin),
          ),
          (words: '', over: 'Begun on “$rule”: Too hard?'),
        );
      });

      testWidgets(
        'when the heading over the rules is clicked for a note and Bring here clicked, '
        'then its card holds the words, and no row stands.',
        (tester) async {
          await begin(tester);
          web.shown.tell(headingClicked());
          await letPageSettle(tester);

          await bringHere(tester, theMargin);

          expect(
            (
              words: heldIn(tester, pageWords),
              rows: begunIn(tester, theMargin).length,
            ),
            (words: 'Too hard?', rows: 0),
          );
        },
      );

      testWidgets('when the list the rule is in is clicked for a note, '
          'then its card has the words, nothing said, and no row stands.', (
        tester,
      ) async {
        await begin(tester);

        web.shown.tell(
          listClicked(takesIn: [web.shown.layers.last.notes.last.id]),
        );
        await letBegunOpen(tester);

        expect(
          (
            words: heldIn(tester, pageWords),
            over: begunElsewhereIn(tester, theMargin),
            rows: begunIn(tester, theMargin).length,
          ),
          (words: 'Too hard?', over: null, rows: 0),
        );
      });

      testWidgets(
        'when the page goes to Try it, which draws the same rule, and the rule is clicked there for a note, '
        'then its card is empty, a line over it saying where the other is.',
        (tester) async {
          await begin(tester);
          web.shown.picks('#d-tryit', name: 'Try it');
          await letPageSettle(tester);

          web.shown.tell(
            ruleClickedAt(
              '#d-tryit',
              name: 'Try it',
              takesIn: [web.shown.layers.last.notes.last.id],
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              words: heldIn(tester, pageWords),
              over: begunElsewhereIn(tester, theMargin),
            ),
            (words: '', over: 'Begun on “$rule”: Too hard?'),
          );
        },
      );

      testWidgets(
        'when the page goes to Try it, which draws the same rule, and its row is clicked, '
        'then the page goes back to From the card, and its card is open there with the words.',
        (tester) async {
          await begin(tester);
          web.shown.picks('#d-tryit', name: 'Try it');
          await letPageSettle(tester);

          await openBegunIn(tester, theMargin);
          ruleStands(web);
          await letBegunOpen(tester);

          expect(
            (
              went: web.shown.wentTo.lastOrNull?.address,
              words: heldIn(tester, pageWords),
            ),
            (went: '#d-card', words: 'Too hard?'),
          );
        },
      );

      testWidgets('when Send notes is clicked, '
          'then n4 goes, and what you began stays on its row.', (tester) async {
        await begin(tester);

        await tester.tap(sendNotes);
        await letPageSettle(tester);

        expect(
          (
            sent: backend.notesSent.length,
            written: backend.pageNotes.length,
            rows: begunIn(tester, theMargin).join(),
          ),
          (
            sent: 1,
            written: 0,
            rows: 'Your note begun on “$rule”: Too hard? · Begun',
          ),
        );
      });
    },
  );

  group(
    "Given \"Too hard?\" begun on the rule in The code, a drawing of a page made from the kit, whose first tab is called Today as The path's is, before any is picked, its card closed,",
    () {
      late FakePageWeb web;

      setUp(
        () => web = webWith()
          ..drawsTwo()
          ..elementPlaces[PagesPage.rulePath] = ruleClicked().rect,
      );

      Future<void> begin(WidgetTester tester) => beginOnBarePage(
        tester,
        web,
        ruleClickedAt('#code-a', name: 'Today', takesIn: const []),
      );

      testWidgets(
        'when its row is clicked, '
        'then its card is open with the words, and the page stays as it was.',
        (tester) async {
          await begin(tester);

          await openBegunIn(tester, theMargin);

          expect(
            (words: heldIn(tester, pageWords), went: web.shown.wentTo.length),
            (words: 'Too hard?', went: 0),
          );
        },
      );

      testWidgets(
        'when Reading a change is picked in The code, then Today in The path, and its row is clicked, '
        'then The code is at Today again, the page not loaded anew, and its card is open level with the rule, with the words.',
        (tester) async {
          await begin(tester);

          web.shown
            ..picks('#code-b', name: 'Reading a change')
            ..picks('#path-a', name: 'Today');
          await letPageSettle(tester);
          await openBegunIn(tester, theMargin);
          ruleStands(web);
          await letBegunOpen(tester);

          expect(
            (
              state: web.shown.stateOf(PagesPage.rulePath),
              loads: web.shown.loads.length,
              words: heldIn(tester, pageWords),
              top: tester.getTopLeft(margin.newNoteCard).dy,
            ),
            (
              state: '#code-a',
              loads: 1,
              words: 'Too hard?',
              top: onScreen(tester, ruleClicked().rect).top,
            ),
          );
        },
      );

      testWidgets(
        'when Reading a change is picked in The code, then Today in The path, and the rule is clicked for a note, '
        'then its card is empty, a line over it saying where the other is.',
        (tester) async {
          await begin(tester);

          web.shown
            ..picks('#code-b', name: 'Reading a change')
            ..picks('#path-a', name: 'Today');
          await letPageSettle(tester);
          web.shown.tell(
            ruleClickedAt(
              '#code-b',
              name: 'Reading a change',
              takesIn: [web.shown.layers.last.notes.last.id],
            ),
          );
          await letPageSettle(tester);

          final rule = noteTitleOf(
            PagesPage.ruleText,
            PagesPage.rulePath,
            null,
          );
          expect(
            (
              words: heldIn(tester, pageWords),
              over: begunElsewhereIn(tester, theMargin),
            ),
            (words: '', over: 'Begun on “$rule”: Too hard?'),
          );
        },
      );

      testWidgets(
        'when Folded is picked in The path, and the rule is clicked for a note, '
        'then its card has the words, and nothing is said.',
        (tester) async {
          await begin(tester);

          web.shown.picks('#path-b', name: 'Folded');
          await letPageSettle(tester);
          web.shown.tell(
            ruleClickedAt('#code-a', name: 'Today', takesIn: const []),
          );
          await letPageSettle(tester);

          expect(
            (
              words: heldIn(tester, pageWords),
              over: begunElsewhereIn(tester, theMargin),
            ),
            (words: 'Too hard?', over: null),
          );
        },
      );
    },
  );

  testWidgets(
    'Given "Too hard?" begun on the heading of a page made from the kit, in neither of its drawings, its card closed, '
    'when Reading a change is picked in The code, and its row is clicked, '
    'then its card is open with the words, and The code stays at Reading a change.',
    (tester) async {
      final web = webWith()
        ..drawsTwo()
        ..elementPlaces[headingClicked().path] = headingClicked().rect;
      await beginOnBarePage(tester, web, headingClicked(inNoDrawing: true));

      web.shown.picks('#code-b', name: 'Reading a change');
      await letPageSettle(tester);
      await openBegunIn(tester, theMargin);

      expect(
        (
          words: heldIn(tester, pageWords),
          state: web.shown.stateOf(PagesPage.rulePath),
        ),
        (words: 'Too hard?', state: '#code-b'),
      );
    },
  );

  testWidgets(
    'Given "Too hard?" begun on the rule in The code, a drawing of a page made from the kit, with a version before this, which kept no state for it, its card closed, '
    'when Reading a change is picked in The code, and its row is clicked, '
    'then the page is loaded anew, The code at Today, and its card is open level with the rule, with the words.',
    (tester) async {
      final web = webWith()
        ..drawsTwo()
        ..elementPlaces[PagesPage.rulePath] = ruleClicked().rect;
      await beginOnBarePage(
        tester,
        web,
        ruleClickedAt('', name: 'Today', takesIn: const []),
      );

      web.shown.picks('#code-b', name: 'Reading a change');
      await letPageSettle(tester);
      await openBegunIn(tester, theMargin);
      ruleStands(web);
      await letBegunOpen(tester);

      expect(
        (
          state: web.shown.stateOf(PagesPage.rulePath),
          loads: web.shown.loads.length,
          words: heldIn(tester, pageWords),
          top: tester.getTopLeft(margin.newNoteCard).dy,
        ),
        (
          state: '#code-a',
          loads: 2,
          words: 'Too hard?',
          top: onScreen(tester, ruleClicked().rect).top,
        ),
      );
    },
  );

  group(
    "Given a note titled The name begun on line 4 of kestrel's socket_path.dart, its card closed,",
    () {
      const row = 'Your note begun on socket_path.dart 4: The name · Begun';

      Future<void> begin(WidgetTester tester) async {
        await openNoteOnLine4(
          tester,
          CodeFiles.backend(
            chats: CodeWork.chats,
            worktrees: CodeFiles.worktrees,
            files: CodeFiles.files,
          ),
        );
        await tester.enterText(newFileNoteFields.first, 'The name');
        await tester.enterText(newFileNoteFields.last, nameTheSession);
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
      }

      testWidgets("when you read the file's margin, "
          'then its row stands there, saying its title.', (tester) async {
        await begin(tester);

        expect(begunIn(tester, filesMargin), [row]);
      });

      testWidgets('when its row is clicked, '
          'then its card holds the title and the words.', (tester) async {
        await begin(tester);

        await tester.tap(begunRowsIn(filesMargin));
        await settle(tester);

        expect(
          (
            heldIn(tester, newFileNoteFields.first),
            heldIn(tester, newFileNoteFields.last),
          ),
          ('The name', nameTheSession),
        );
      });

      testWidgets(
        "when line 5 is Ctrl+clicked, and the code's gutter dragged from line 4 to line 5, "
        'then the card on both lines has the title and the words, and no row stands (A704).',
        (tester) async {
          await begin(tester);

          await ctrlClickLine(
            tester,
            "  final socket = environment['HC_SOCKET'];",
            on: '=',
          );
          await settle(tester);
          await dragFilesGutter(
            tester,
            'String hcSocketPath(Map<String, String> environment) {',
            "  final socket = environment['HC_SOCKET'];",
          );
          await settle(tester);

          expect(
            (
              title: heldIn(tester, newFileNoteFields.first),
              words: heldIn(tester, newFileNoteFields.last),
              rows: begunIn(tester, filesMargin).length,
            ),
            (title: 'The name', words: nameTheSession, rows: 0),
          );
        },
      );

      testWidgets(
        'when line 5 is Ctrl+clicked, '
        'then its card is empty, a line over its box saying where the other is.',
        (tester) async {
          await begin(tester);

          await ctrlClickLine(
            tester,
            "  final socket = environment['HC_SOCKET'];",
            on: '=',
          );
          await settle(tester);

          expect(
            (
              title: heldIn(tester, newFileNoteFields.first),
              words: heldIn(tester, newFileNoteFields.last),
              over: begunElsewhereIn(tester, newNoteCard),
              rows: begunIn(tester, filesMargin).join(),
            ),
            (
              title: '',
              words: '',
              over: 'Begun on line 4: The name',
              rows: row,
            ),
          );
        },
      );
    },
  );

  group(
    'Given "Which build?" begun on "socket path" in issue #6150, its card closed,',
    () {
      const row = 'Your note begun on “socket path”: Which build? · Begun';

      late FakeBackend backend;

      setUp(() => backend = HarborIssues.backend());

      Future<void> begin(WidgetTester tester) async {
        await openLocalDatabase(tester, backend);
        await noteOnWords(tester, 'socket path');
        await tester.enterText(marginField, 'Which build?');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
      }

      testWidgets('when "The socket path is too long" is selected for a note, '
          'then its card has the words, and no row stands.', (tester) async {
        await begin(tester);

        await noteOnWords(tester, 'The socket path is too long');

        expect(
          (
            words: heldIn(tester, marginField),
            rows: begunIn(tester, find.byType(PageMargin)).length,
          ),
          (words: 'Which build?', rows: 0),
        );
      });

      testWidgets(
        'when quayside edits their comment to say "mooring key" where "socket path" stood, and "mooring key" is selected for a note, '
        'then its card is empty, a line over it saying where the other is.',
        (tester) async {
          const edited = 'The mooring key is too long on Windows.';
          await begin(tester);
          await editComment(tester, backend, edited);

          await noteOnWords(
            tester,
            'mooring key',
            text: inIssue(find.text(edited, findRichText: true)),
          );

          expect(
            (
              words: heldIn(tester, marginField),
              over: begunElsewhereIn(tester, find.byType(PageMargin)),
            ),
            (words: '', over: 'Begun on “socket path”: Which build?'),
          );
        },
      );

      testWidgets(
        'when quayside writes "Seen on two machines." before it, and "The socket path is too long" is selected for a note, '
        'then its card has the words, and no row stands.',
        (tester) async {
          const edited =
              'Seen on two machines. The socket path is too long on Windows.';
          await begin(tester);
          await editComment(tester, backend, edited);

          await noteOnWords(
            tester,
            'The socket path is too long',
            text: inIssue(find.text(edited, findRichText: true)),
          );

          expect(
            (
              words: heldIn(tester, marginField),
              rows: begunIn(tester, find.byType(PageMargin)).length,
            ),
            (words: 'Which build?', rows: 0),
          );
        },
      );

      testWidgets("when you read the issue's margin, "
          'then its row stands there.', (tester) async {
        await begin(tester);

        expect(
          (
            rows: begunIn(tester, find.byType(PageMargin)).join(),
            cards: marginField.evaluate().length,
          ),
          (rows: row, cards: 0),
        );
      });

      testWidgets('when its row is clicked, '
          'then its card is open again, with what you wrote.', (tester) async {
        await begin(tester);

        await tester.tap(begunRowsIn(find.byType(PageMargin)));
        await settle(tester);

        expect(heldIn(tester, marginField), 'Which build?');
      });
    },
  );
}
