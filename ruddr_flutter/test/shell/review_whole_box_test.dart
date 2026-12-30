import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NoteCard, PendingReply;
import 'package:ruddr_flutter/src/widgets/follows_foot.dart' show FollowsFoot;

import '../support/code_read.dart';
import '../support/drafts_in_place.dart' show draftFieldIn;
import '../support/images.dart' show pasteWithCtrlV, setClipboardText;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show setWindowSize;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'box_left_where_it_is_test.dart' show beginReply, fieldIn;
import 'review_github_threads_test.dart' show gitHubCard, inGitHubCard;
import 'review_itself_test.dart' show noteButton;
import 'review_note_in_sight_test.dart' show writeNote;
import 'review_notes_test.dart' show ctrlClick, newNote;
import 'review_outdated_test.dart' show clickRowInThreads;
import 'review_tall_thread_test.dart'
    show card, head, noteOf, replyOf, rowInThreads, tallThread;
import 'review_threads_stand_test.dart' show takeCodeToStart;

// A box in the code's scroll, or in a pull request's Conversation, is as tall
// as its words, with no scroll of its own (A708; the owner, 2026-12-29: "It
// does not need to be bounded, as the page can scroll"): the scroll it stands
// in carries it, and the line you write stays in sight.

/// Thirty lines, more than the code's view holds in a window 640 tall.
final thirtyLines = [
  for (var line = 1; line <= 30; line++) 'Line $line of your reply.',
].join('\n');

/// The comment its agent drafted for GitHub in your note's thread, in forty
/// lines, more than the code's view holds in a window 640 tall.
final _longDraft = PageEntry(
  kind: PageEntryKind.draft,
  at: DateTime(2026, 11, 23, 11, 4),
  id: 'n10',
  note: 'n1',
  words: [
    for (var line = 1; line <= 40; line++) 'Line $line of the draft.',
  ].join('\n'),
);

/// The state of the field [field] finds.
EditableTextState fieldOf(WidgetTester tester, Finder field) =>
    tester.state<EditableTextState>(field);

/// How far the words of the field [field] finds scroll inside it.
double scrollsInside(WidgetTester tester, Finder field) =>
    fieldOf(tester, field).renderEditable.maxScrollExtent;

/// The line the caret of the field [field] finds is on, in the window.
Rect caretIn(WidgetTester tester, Finder field) {
  final render = fieldOf(tester, field).renderEditable;
  final caret = render.getLocalRectForCaret(render.selection!.extent);
  return MatrixUtils.transformRect(render.getTransformTo(null), caret);
}

/// Whether [what] stands under [over], and over [under], in the window.
bool standsBetween(Rect what, {required double over, required double under}) =>
    what.top >= over - .5 && what.bottom <= under + .5;

/// Puts [words] in the field [field] finds, the caret [at] so far into them,
/// as a key there leaves it.
Future<void> writeAt(
  WidgetTester tester,
  Finder field,
  String words, {
  required int at,
}) async {
  fieldOf(tester, field).updateEditingValue(
    TextEditingValue(
      text: words,
      selection: TextSelection.collapsed(offset: at),
    ),
  );
  await letPageSettle(tester);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given the moorings' review given a window 640 tall, and your note on mooring 60 with its agent's reply, read, its thread open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = tallThread([
          noteOf(note: 1),
          replyOf('n2', about: 'Lamps', long: 1),
        ], unread: false),
      );

      Finder field() => fieldIn(card);

      /// Opens the review at the thread, and writes [words] in its box.
      Future<void> openAndWrite(WidgetTester tester, String words) async {
        await openMoorings(tester, backend);
        await clickRowInThreads(tester, rowInThreads);
        await beginReply(tester, card, words);
        await letPageSettle(tester);
      }

      testWidgets(
        'when thirty lines are written in its box, '
        'then the box shows them all, its last line and its Add note over the pill.',
        (tester) async {
          await openAndWrite(tester, thirtyLines);

          final over = tester.getRect(head).bottom;
          final under = tester.getRect(reviewPill).top;
          expect(
            (
              inside: scrollsInside(tester, field()),
              line: standsBetween(
                caretIn(tester, field()),
                over: over,
                under: under,
              ),
              add: standsBetween(
                tester.getRect(lastInFoot(card)),
                over: over,
                under: under,
              ),
            ),
            (inside: 0, line: true, add: true),
          );
        },
      );

      testWidgets(
        'when thirty lines are pasted in its box, '
        'then the box shows them all, its last line and its Add note over the pill.',
        (tester) async {
          await openMoorings(tester, backend);
          await clickRowInThreads(tester, rowInThreads);
          await tester.tap(field());
          await letPageSettle(tester);

          setClipboardText(tester, thirtyLines);
          await pasteWithCtrlV(tester);
          await letPageSettle(tester);
          await letPageSettle(tester);

          final over = tester.getRect(head).bottom;
          final under = tester.getRect(reviewPill).top;
          expect(
            (
              holds: fieldOf(tester, field()).textEditingValue.text,
              inside: scrollsInside(tester, field()),
              line: standsBetween(
                caretIn(tester, field()),
                over: over,
                under: under,
              ),
              add: standsBetween(
                tester.getRect(lastInFoot(card)),
                over: over,
                under: under,
              ),
            ),
            (holds: thirtyLines, inside: 0, line: true, add: true),
          );
        },
      );

      testWidgets(
        'when thirty lines are written in its box, and one more over them, '
        "then the line over them stands in sight under the card's head.",
        (tester) async {
          await openAndWrite(tester, thirtyLines);

          const first = 'First.';
          await writeAt(
            tester,
            field(),
            '$first\n$thirtyLines',
            at: first.length,
          );

          expect(
            standsBetween(
              caretIn(tester, field()),
              over: tester.getRect(head).bottom,
              under: tester.getRect(reviewPill).top,
            ),
            isTrue,
          );
        },
      );

      testWidgets(
        'when thirty lines are written in its box, and the caret leaves it, '
        'then the box stays as tall, showing them all.',
        (tester) async {
          await openAndWrite(tester, thirtyLines);
          final tall = tester.getSize(field()).height;

          FocusManager.instance.primaryFocus!.unfocus();
          await letPageSettle(tester);

          expect(
            (
              tall: tester.getSize(field()).height,
              inside: scrollsInside(tester, field()),
            ),
            (tall: tall, inside: 0),
          );
        },
      );

      testWidgets(
        'when thirty lines are written in its box, and the wheel turned 200 px up over it, '
        'then the code goes, the box 200 px down with it.',
        (tester) async {
          await openAndWrite(tester, thirtyLines);
          final stood = topOf(tester, field());

          await wheelBy(tester, field(), -200);

          expect(
            topOf(tester, field()) - stood,
            moreOrLessEquals(200, epsilon: 1),
          );
        },
      );

      testWidgets(
        "when thirty lines are written in its box, and a selection dragged from the first of them past the foot of the code's view, "
        'then the code goes on down with it, and it holds from there past what stood in sight.',
        (tester) async {
          await openAndWrite(tester, thirtyLines);
          await takeCodeToStart(tester, card);
          final scroll = codeScrollOf(tester);
          final before = scroll.pixels;
          final view = tester.getRect(reviewCodeView);
          final from = tester.getTopLeft(field()) + const Offset(2, 8);
          final inSight = fieldOf(tester, field()).renderEditable
              .getPositionForPoint(Offset(from.dx, view.bottom))
              .offset;

          final mouse = await tester.startGesture(
            from,
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump(const Duration(milliseconds: 300));
          await mouse.moveTo(Offset(from.dx + 60, view.center.dy));
          await tester.pump(const Duration(milliseconds: 100));
          await mouse.moveTo(Offset(from.dx + 60, view.bottom + 30));
          await letPageSettle(tester);
          final selection = fieldOf(tester, field()).textEditingValue.selection;
          final went = scroll.pixels - before;
          await mouse.up();
          await letPageSettle(tester);

          expect(
            (
              went: went > 0,
              start: selection.baseOffset,
              further: selection.extentOffset > inSight,
            ),
            (went: true, start: 0, further: true),
          );
        },
      );

      testWidgets(
        'when thirty lines are written in its box, and its agent replies in three paragraphs meanwhile, '
        'then the line you write stands where it stood.',
        (tester) async {
          await openAndWrite(tester, thirtyLines);
          final stood = caretIn(tester, field()).top;

          await agentReplies(tester, backend, 'n1', long: 3);
          await letPageSettle(tester);

          expect(
            caretIn(tester, field()).top,
            moreOrLessEquals(stood, epsilon: 1),
          );
        },
      );

      testWidgets(
        'when thirty lines are written in its box, and Add note is clicked under them, '
        'then its agent gets them all.',
        (tester) async {
          await openAndWrite(tester, thirtyLines);

          await tester.tap(lastInFoot(card));
          await letPageSettle(tester);

          expect(backend.pageNotes.last.$2.words, thirtyLines);
        },
      );
    },
  );

  testWidgets(
    "Given the moorings' review given a window 640 tall, and a new note begun on mooring 60, "
    'when thirty lines are written in its box, '
    'then the box shows them all, its last line and its Add note over the pill.',
    (tester) async {
      await openMoorings(tester, mooringsBackend(on: const {}));
      await readLineAt(tester, reviewCode, mooring(60), under: 200);
      await ctrlClick(tester, mooring(60));

      await writeNote(tester, thirtyLines);

      final field = fieldIn(newNote);
      final over = tester.getRect(reviewCodeView).top;
      final under = tester.getRect(reviewPill).top;
      expect(
        (
          inside: scrollsInside(tester, field),
          line: standsBetween(caretIn(tester, field), over: over, under: under),
          add: standsBetween(
            tester.getRect(lastInFoot(newNote)),
            over: over,
            under: under,
          ),
        ),
        (inside: 0, line: true, add: true),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given a window 640 tall, its agent's reply in your note's thread and a draft of forty lines in GitHub's card over it, the draft edited from its first line, its foot under the view, the pointer resting on it, "
    'when its agent replies in three paragraphs in your talk under it, '
    'then the line you write stands where it stood, in sight.',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.note, ReviewPage.reply, _longDraft],
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openWhole(tester, gitHubCard);
      final edit = find.descendant(
        of: inGitHubCard(find.byType(PendingReply)),
        matching: find.bySemanticsLabel('Edit'),
      );
      await bringToMiddle(tester, edit);
      await tester.tap(edit);
      await letPageSettle(tester);
      setWindowSize(tester, const Size(1280, 640));
      await letPageSettle(tester);
      final field = draftFieldIn(gitHubCard);
      const first = 'First.';
      await writeAt(
        tester,
        field,
        '$first\n${_longDraft.words}',
        at: first.length,
      );
      final scroll = codeScrollOf(tester);
      scroll.jumpTo(
        scroll.pixels +
            topOf(tester, field) -
            tester.getRect(reviewCodeView).top -
            100,
      );
      await letPageSettle(tester);
      await restMouseAt(
        tester,
        tester.getTopLeft(field) + const Offset(40, 40),
      );
      final stood = caretIn(tester, field);

      await agentReplies(tester, backend, 'n1', long: 3);
      await letPageSettle(tester);

      final view = tester.getRect(reviewCodeView);
      final now = caretIn(tester, field);
      expect(
        (
          stays: (now.top - stood.top).abs() < 1,
          inSight: standsBetween(now, over: view.top, under: view.bottom),
          footUnder: tester.getRect(gitHubCard).bottom > view.bottom,
        ),
        (stays: true, inSight: true, footUnder: true),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given a window 640 tall, your note on it at Conversation's top, and a reply of thirty lines begun there, its first line written on, its foot under the view, "
    'when its agent replies in three paragraphs over the box, '
    'then the line you write stands in sight.',
    (tester) async {
      final backend = PullReview.backend(thread: [ReviewPage.itselfNote]);
      await startWithReview(tester, backend, size: const Size(1280, 640));
      await openReviewExpanded(tester);
      await openConversation(tester);
      final field = fieldIn(inConversation(find.byType(NoteCard)));
      await tester.tap(field);
      await letPageSettle(tester);
      const first = 'First.';
      await writeAt(tester, field, '$first\n$thirtyLines', at: first.length);

      await agentReplies(tester, backend, ReviewPage.itselfNote.id!, long: 3);
      await letPageSettle(tester);

      final view = tester.getRect(
        inConversation(find.byType(FollowsFoot)).first,
      );
      expect(
        standsBetween(
          caretIn(tester, field),
          over: view.top,
          under: view.bottom,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given PR #212's review given a window 640 tall, its Conversation, and a note begun there on the review itself, "
    'when thirty lines are written in its box, '
    'then the box shows them all, its last line and its last button in sight.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(),
        size: const Size(1280, 640),
      );
      await openReviewExpanded(tester);
      await openConversation(tester);
      await tester.tap(noteButton);
      await letPageSettle(tester);

      await writeNote(tester, thirtyLines);

      final field = fieldIn(inConversation(newNote));
      final view = tester.getRect(
        inConversation(find.byType(FollowsFoot)).first,
      );
      expect(
        (
          inside: scrollsInside(tester, field),
          line: standsBetween(
            caretIn(tester, field),
            over: view.top,
            under: view.bottom,
          ),
          add: standsBetween(
            tester.getRect(lastInFoot(newNote)),
            over: view.top,
            under: view.bottom,
          ),
        ),
        (inside: 0, line: true, add: true),
      );
    },
  );
}
