import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show NoteEditBox;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, PanelKind;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueReplyCard;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;

import '../support/app.dart' show FakeFrame, mouseIn;
import '../support/code_read.dart' hide agentDrafts;
import '../support/decision_panel.dart' show inThread;
import '../support/decision_read.dart' show paragraphs;
import '../support/drafts_in_place.dart' show draftFieldIn;
import '../support/files_fixtures.dart' show filesMargin;
import '../support/fixtures.dart' show MadeUp;
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart' show settle;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/pull_requests.dart' show inIssue;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show restOn;
import '../support/thread_fixtures.dart';
import '../support/threads.dart' hide restOn;
import 'box_left_where_it_is_test.dart' show fieldIn;
import 'edits_go_with_notes_test.dart' show clickEdit;
import 'files_margin_test.dart' show cardOn, inFilesMargin, openSocketPath;
import 'page_answers_test.dart' show actionOf, editBox, openP9;
import 'page_margin_test.dart' show webWith;
import 'review_threads_stand_test.dart' show agentDrafts;
import 'review_whole_box_test.dart'
    show caretIn, fieldOf, standsBetween, writeAt;

// What you write stands still in its view as a card over it grows, comes or
// folds by itself, and the scroll takes up the rest (A721): in a pull request's
// Conversation, under a review's lines, on an issue's page, in a decision's
// thread, in a card of a page's margin, and in a chat's threads on the phone.
// In Files' margin a card's box stands under its scroll, which follows its foot.
// What the lists do by themselves is in test/widgets/glide_list_sight_test.dart
// and still_read_test.dart.

/// Another note of yours on the review itself, after the first.
final _second = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 14, 10),
  id: 'n12',
  note: 'n12',
  words: 'Does the phone take it too?',
  path: reviewItselfPath,
);

/// Forty lines, more than any of these views holds.
final _fortyLines = [
  for (var line = 1; line <= 40; line++) 'Line $line of the draft.',
].join('\n');

Finder _noteOf(PageEntry note) => inConversation(
  find.byWidgetPredicate(
    (widget) => widget is NoteCard && widget.thread.note?.id == note.id,
  ),
);

/// Scrolls the thread your words are edited in to its foot.
Future<void> _scrollToFoot(WidgetTester tester) async {
  final scroll = Scrollable.of(tester.element(find.byType(NoteEditBox)));
  scroll.position.jumpTo(scroll.position.maxScrollExtent);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given a window 640 tall, its Conversation, two notes of yours on it at its top,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.itselfNote, _second],
        ),
      );

      final upper = ReviewPage.itselfNote.id!;

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend, size: const Size(1280, 640));
        await openReviewExpanded(tester);
        await openConversation(tester);
      }

      /// Begins a reply, `Both.`, in the lower note's box.
      Future<Finder> beginInLower(WidgetTester tester) async {
        final field = fieldIn(_noteOf(_second));
        await tester.tap(field);
        await letPageSettle(tester);
        await writeAt(tester, field, 'Both.', at: 5);
        return field;
      }

      testWidgets(
        'when a reply is begun in the lower one, and the agent answers the upper in more than the view holds, '
        'then the line you write stands where it stood.',
        (tester) async {
          await open(tester);
          final field = await beginInLower(tester);
          final stood = caretIn(tester, field).top;

          await agentReplies(tester, backend, upper, long: 14);
          await letPageSettle(tester);

          expect(
            caretIn(tester, field).top,
            moreOrLessEquals(stood, epsilon: 1),
          );
        },
      );

      testWidgets(
        'when a reply is begun in the lower one, and the agent answers that same one, '
        'then the line you write stands where it stood.',
        (tester) async {
          await open(tester);
          final field = await beginInLower(tester);
          final stood = caretIn(tester, field).top;

          await agentReplies(tester, backend, _second.id!, long: 3);
          await letPageSettle(tester);

          expect(
            caretIn(tester, field).top,
            moreOrLessEquals(stood, epsilon: 1),
          );
        },
      );

      testWidgets(
        'when a reply is begun in the lower one, and the upper is resolved on another device, folding to its line, '
        'then the line you write stands where it stood.',
        (tester) async {
          await open(tester);
          await agentReplies(tester, backend, upper, long: 14);
          await letPageSettle(tester);
          await tester.ensureVisible(fieldIn(_noteOf(_second)));
          await letPageSettle(tester);
          final field = await beginInLower(tester);
          final stood = caretIn(tester, field).top;

          await youResolveElsewhere(tester, backend, upper);
          await letPageSettle(tester);

          expect(
            (
              folded: _noteOf(ReviewPage.itselfNote).evaluate().isEmpty,
              stays: (caretIn(tester, field).top - stood).abs() < 1,
            ),
            (folded: true, stays: true),
          );
        },
      );

      testWidgets(
        'when it is scrolled until the lower one stands at its top, your cursor in no box, and the agent answers the upper, '
        'then the lower one stands where it stood.',
        (tester) async {
          await open(tester);
          await agentReplies(tester, backend, upper, long: 14);
          await letPageSettle(tester);
          final lower = _noteOf(_second);
          await tester.ensureVisible(lower);
          await letPageSettle(tester);
          final stood = topOf(tester, lower);

          await agentReplies(tester, backend, upper, long: 3);
          await letPageSettle(tester);

          expect(topOf(tester, lower), moreOrLessEquals(stood, epsilon: 1));
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, your notes on the picker's line 11 and on its lines 42 to 43, and a reply begun in the second, "
    'when the agent drafts forty lines for GitHub in the first, '
    'then the line you write stands where it stood.',
    (tester) async {
      final backend = PullReview.backend(
        thread: [ReviewPage.line11Note, ReviewPage.note],
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      final field = fieldIn(noteCardOf(ReviewPage.note.id!));
      await tester.ensureVisible(field);
      await letPageSettle(tester);
      await tester.tap(field);
      await letPageSettle(tester);
      await writeAt(tester, field, 'Both.', at: 5);
      final stood = caretIn(tester, field).top;

      agentDrafts(backend, ReviewPage.line11Note.id!, _fortyLines);
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(caretIn(tester, field).top, moreOrLessEquals(stood, epsilon: 1));
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, and its drafted reply, First answer., open to edit, "
    'when a comment of fourteen paragraphs comes over it from GitHub, '
    'then the line you edit stands where it stood.',
    (tester) async {
      final backend = backendReplied('First answer.');
      await openLocalDatabase(tester, backend);
      await editReply(tester);
      final field = draftFieldIn(inIssue(find.byType(IssueReplyCard)));
      await writeAt(tester, field, 'First answer, shorter.', at: 5);
      final stood = caretIn(tester, field).top;

      final issue = HarborIssues.localDatabaseGlance;
      backend.tellIssue(
        MadeUp.harbor.id,
        IssueGlance(
          number: issue.number,
          title: issue.title,
          url: issue.url,
          post: issue.post,
          comments: [
            ...issue.comments,
            IssueComment(
              id: 61502,
              login: 'quayside',
              at: HarborIssues.drawnAt,
              body: paragraphs('Comment', 14),
            ),
          ],
          login: issue.login,
        ).replied(IssueReply(words: 'First answer.', at: HarborIssues.drawnAt)),
      );
      await settle(tester);
      await settle(tester);

      expect(caretIn(tester, field).top, moreOrLessEquals(stood, epsilon: 1));
    },
  );

  testWidgets(
    "Given P9 open in the side panel, scrolled to its thread's foot, your note on A waiting there, its Edit clicked, "
    'when Design pages replies under it in fourteen paragraphs, '
    'then the line you edit stands where it stood.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Talked,
        questions: [PagesPage.p9],
      )..tellView(PagesPage.p9.id, PagesPage.p9ViewNoted);
      await startWithPage(tester, backend, webWith(), frame: FakeFrame());
      await openP9(tester);
      final note = inThread(find.text(PagesPage.p9Note.text!));
      await tester.ensureVisible(note);
      await letPageSettle(tester);
      await restOn(tester, note);
      await tester.tap(actionOf(note, 'Edit'));
      await letPageSettle(tester);
      await _scrollToFoot(tester);
      final stood = caretIn(tester, editBox).top;

      backend.replyToDecision(PagesPage.p9.id, paragraphs('Reply', 14));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        (
          came: find
              .textContaining('Reply, 1:', findRichText: true)
              .evaluate()
              .isNotEmpty,
          stays: (caretIn(tester, editBox).top - stood).abs() < 1,
        ),
        (came: true, stays: true),
      );
    },
  );

  testWidgets(
    "Given the decisions page's margin, n4's card open at its foot, your write in it waiting there, its Edit clicked, "
    'when Design pages replies under it in fourteen paragraphs, more than the card holds, '
    'then the line you edit stands where it stood.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: PagesPage.v1Waiting,
      );
      await startWithPage(tester, backend, webWith(), frame: FakeFrame());
      await openPageExpanded(tester, shows: const PageNoteShows('n4'));
      final mouse = await mouseIn(tester);
      await clickEdit(tester, mouse, PagesPage.n4More.words!);
      await _scrollToFoot(tester);
      final stood = caretIn(tester, editBox).top;

      backend.replyInPageNote(PagesPage.id, 'n4', paragraphs('Reply', 14));
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        (
          came: find
              .textContaining('Reply, 1:', findRichText: true)
              .evaluate()
              .isNotEmpty,
          stays: (caretIn(tester, editBox).top - stood).abs() < 1,
        ),
        (came: true, stays: true),
      );
    },
  );

  testWidgets(
    "Given a thread on socket_path.dart open in Files' margin, and a reply begun in its box, which stands under its scroll, "
    'when its agent answers in fourteen paragraphs, more than the card holds, '
    "then the answer's foot shows over the box, whose words stay.",
    (tester) async {
      const words = 'Which chats wait on you?';
      final backend = fileWith(const [(words: words, stands: Stands.waiting)]);
      await openSocketPath(tester, backend);
      await tester.tap(cardOn(words));
      await letPageSettle(tester);
      final field = fieldIn(filesMargin);
      await tester.tap(field);
      await letPageSettle(tester);
      await writeAt(tester, field, 'Both.', at: 5);

      backend.writeToThread(const ChatThreadId(60), [
        AgentMessage(
          id: 'answer',
          at: DateTime(2026, 11, 19, 15),
          text: paragraphs('Answer', 14),
        ),
      ]);
      await letPageSettle(tester);
      await letPageSettle(tester);

      final last = tester.getRect(
        inFilesMargin(find.textContaining('Answer, 14:', findRichText: true)),
      );
      final margin = tester.getRect(filesMargin);
      final box = tester.getRect(field);
      expect(
        (
          foot: standsBetween(
            last.bottomLeft & Size.zero,
            over: margin.top,
            under: box.top,
          ),
          inside: box.bottom <= margin.bottom,
          words: fieldOf(tester, field).textEditingValue.text,
        ),
        (foot: true, inside: true, words: 'Both.'),
      );
    },
  );

  testWidgets(
    "Given a chat's Threads on the phone, a thread's card open among twelve others, and a reply begun in it, "
    'when the agent opens another thread, which comes in over them, '
    'then the line you write stands where it stood.',
    (tester) async {
      final backend = manyThreads();
      await startThreadedPhone(tester, backend);
      await goThrough(tester, PanelKind.threads);
      await tapThenSettle(tester, cardOf(Threaded.context));
      await tester.showKeyboard(contextBoxField);
      await letPageSettle(tester);
      await writeAt(tester, contextBoxField, 'Both.', at: 5);
      final stood = caretIn(tester, contextBoxField).top;

      final newest = part(0);
      backend.tellThread(newest);
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        (
          came: cardOf(newest).evaluate().length,
          stays: (caretIn(tester, contextBoxField).top - stood).abs() < 1,
        ),
        (came: 1, stays: true),
      );
    },
  );
}
