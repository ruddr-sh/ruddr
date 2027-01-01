import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show reviewPageViewOf;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decision_thread.dart'
    show DecisionThread;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;
import 'package:ruddr_flutter/src/shell/margin.dart' show AgentNote;
import 'package:ruddr_flutter/src/widgets/unread_dot.dart';

import '../phone/sent_shows_test.dart' show sendInReviews, sendInSheet;
import '../phone/thread_queue_back_test.dart' show openContextWholeOnPhone;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setTextScale;
import '../support/phone_decision.dart' show decisionField, showPhoneDecision;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'decision_thread_note_test.dart' show noted, p8With, replied;
import 'icon_tips_test.dart' show openContextWhole;
import 'page_margin_test.dart' show n1Card, unreadBackend, webWith;
import 'page_pane_test.dart' show sendNote;
import 'review_agent_notes_test.dart' show answerInCard, card, clickCard;
import 'review_notes_test.dart' show line42, line43;
import 'thread_foot_test.dart' show talkIn;
import 'thread_new_to_you_test.dart'
    show holding, neverRead, writeInCard, yourQuestion;

// A reply you haven't read has its dot beside its words, in room its face keeps
// free over it: its lines are the same with the dot as without it (A798), in
// every kind of thread, on the desktop and on the phone, so nothing you read
// moves as you send and the dots of the replies before it go (A187).

/// An agent's reply, of so many lines that some run to their room's end in each
/// place it's read in, within the room a dot takes.
const longReply =
    'It keeps the folder you opened last, and asks again only once that folder '
    'is gone from your computer, so that a new chat starts where you stopped, '
    'and never in one that another of your chats already works in while you '
    'write there. The first time, with none to keep, it offers the folders your '
    'agents worked in this week, the newest first, each with how many chats it '
    'has, and the one you pick is the one it keeps from then on.';

/// The words of the reply [longReply] in [thread], and the dots that lead it.
Finder replyIn(Finder thread) => find.descendant(
  of: thread,
  matching: find.text(longReply, findRichText: true),
);
Finder dotsIn(Finder thread) => find.descendant(
  of: find.ancestor(of: replyIn(thread), matching: find.byType(AgentNote)),
  matching: find.byType(UnreadDot),
);

/// How the reply [longReply] stands in [thread]: how many dots lead it, and
/// each line its words are drawn in.
({int dots, String lines}) replyStands(WidgetTester tester, Finder thread) => (
  dots: dotsIn(thread).evaluate().length,
  lines: linesOf(tester, replyIn(thread)),
);

/// The lines [words] are drawn in, one under another, as each reads.
String linesOf(WidgetTester tester, Finder words) {
  final paragraph = tester.renderObject<RenderParagraph>(words);
  final said = paragraph.text.toPlainText();
  final lines = <double, StringBuffer>{};
  for (var at = 0; at < said.length; at++) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: at, extentOffset: at + 1),
    );
    if (boxes.isEmpty) continue;
    (lines[boxes.first.top] ??= StringBuffer()).write(said[at]);
  }
  return [for (final line in lines.values) line.toString().trim()].join('\n');
}

/// The twenty replies of the agent's that a chat's thread holds, as its [view]
/// has them built, in sight and past its ends: each one's number, where its
/// words stand and how tall they are; how far down it the view stands, and how
/// many dots lead them.
({String replies, double at, int dots}) repliesStand(
  WidgetTester tester,
  Finder view,
) => (
  replies: [
    for (var number = 1; number <= 20; number++)
      if (saidIn(view, 'Reply $number, 1:') case final words
          when words.evaluate().isNotEmpty)
        '$number: ${tester.getRect(words).top}, ${tester.getSize(words).height}',
  ].join('\n'),
  at: standsAt(tester, view).pixels,
  dots: find
      .descendant(
        of: view,
        matching: find.byType(UnreadDot, skipOffstage: false),
        skipOffstage: false,
      )
      .evaluate()
      .length,
);

/// Design pages with Pause beside the name, your question in it and then
/// [longReply], which you haven't read.
FakeBackend longUnread() => holding(
  neverRead(
    from: Threaded.answerContext,
    messages: [
      yourQuestion,
      AgentMessage(id: 'thread:2:m1', at: Threaded.at(14, 25), text: longReply),
    ],
    unread: true,
  ),
);

/// Design pages with A context with no window, twenty replies of its agent's
/// in it that you haven't read, each a word longer than the one before: some run
/// to their last line's end in each place they're read in.
FakeBackend twentyUnread() =>
    Threaded.backend()..writeToThread(Threaded.context.id, [
      for (var number = 1; number <= 20; number++)
        AgentMessage(
          id: 'reply-$number',
          at: Threaded.at(15, 24).add(Duration(seconds: number)),
          text:
              'Reply $number, 1: '
              '${longReply.split(' ').take(30 + number).join(' ')}',
        ),
    ]);

/// The decisions page with your note n1 on it and its agent's reply to it,
/// [longReply], which you haven't read.
FakeBackend pageUnread() => unreadBackend(
  thread: [
    PagesPage.note,
    PageEntry(
      kind: PageEntryKind.reply,
      at: PagesPage.reply.at,
      id: PagesPage.reply.id,
      note: PagesPage.reply.note,
      words: longReply,
    ),
  ],
  unread: {PagesPage.note.id!},
);

/// The review with its agent's own note on lines 42 to 43, [longReply], which
/// you haven't read.
FakeBackend reviewUnread() => ReviewPage.backend(
  row: ReviewPage.row.copyWith(notes: PageNotes.atOnce),
  view: reviewPageViewOf(
    ReviewPage.id,
    [
      wire.PageEntry(
        id: 'n2',
        kind: wire.PageEntryKind.agentNote,
        at: DateTime.utc(2026, 11, 6, 14, 2),
        path: '${ReviewPage.picker}:42-43',
        element: '$line42\n$line43',
        address: ReviewPage.second,
        text: longReply,
        byChatId: ReviewPage.chat.id.value,
      ),
    ],
    unread: ['n2'],
  ),
);

void main() {
  readsSemantics();

  testWidgets(
    "Given a chat's thread open in its card, its agent's long reply marked with a dot, "
    'when you write in its box, '
    "then the reply's dot goes and its lines stay as they are.",
    (tester) async {
      await startThreaded(tester, longUnread());
      await tapThenSettle(tester, lineOf(Threaded.pause));
      final before = replyStands(tester, cardOf(Threaded.pause));

      await writeInCard(tester);
      await settle(tester);
      final after = replyStands(tester, cardOf(Threaded.pause));

      expect(before.dots, 1);
      expect(after, (dots: 0, lines: before.lines));
    },
  );

  testWidgets(
    "Given a page's note open in its card, its agent's long reply marked with a dot, "
    'when you write in its box, '
    "then the reply's dot goes and its lines stay as they are.",
    (tester) async {
      await startWithPage(tester, pageUnread(), webWith());
      await openPageExpanded(tester);
      await openThreads(tester);
      await tester.tap(n1Card);
      await letPageSettle(tester);
      final before = replyStands(tester, n1Card);

      await sendNote(tester, 'And on the phone?');
      final after = replyStands(tester, n1Card);

      expect(before.dots, 1);
      expect(after, (dots: 0, lines: before.lines));
    },
  );

  testWidgets(
    "Given a page's note open in the page's sheet on the phone, its agent's long reply marked with a dot, "
    'when you write in the box at its foot, '
    "then the reply's dot goes and its lines stay as they are.",
    (tester) async {
      await startPhoneWithPage(tester, pageUnread(), webWith());
      await openPageIn(tester, shows: PageNoteShows(PagesPage.note.id!));
      final before = replyStands(tester, theSheet);

      await sendInSheet(tester, 1);
      final after = replyStands(tester, theSheet);

      expect(before.dots, 1);
      expect(after, (dots: 0, lines: before.lines));
    },
  );

  group(
    "Given a decision with your note on it, its agent's long reply to it one you haven't read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = p8With([
          noted('n1', 30, 'Which folder?', version: 1, pin: 'q'),
          replied('n2', 31, longReply),
        ], replyUnseen: true),
      );

      testWidgets(
        'when it shows in the side panel and you write in the box at its foot, '
        "then the reply's dot goes and its lines stay as they are.",
        (tester) async {
          await showDecision(tester, backend, DecisionsPage.p8.id);
          final before = replyStands(tester, find.byType(DecisionThread));

          await writeInDecision(tester, 'And with none?');
          await clickFoot(tester, 'Send');
          await settle(tester);
          final after = replyStands(tester, find.byType(DecisionThread));

          expect(before.dots, 1);
          expect(after, (dots: 0, lines: before.lines));
        },
      );

      testWidgets(
        "when it shows on the phone's screen of it and you write in the box at its foot, "
        "then the reply's dot goes and its lines stay as they are.",
        (tester) async {
          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
          final before = replyStands(tester, find.byType(DecisionThread));

          await tester.enterText(decisionField, 'And with none?');
          await settle(tester);
          await tapSend(tester, find.byType(SendButton));
          final after = replyStands(tester, find.byType(DecisionThread));

          expect(before.dots, 1);
          expect(after, (dots: 0, lines: before.lines));
        },
      );

      testWidgets(
        "when it shows on the phone's screen of it, the phone's text twice its size, "
        "then the reply's dot stands level with the middle of its first line.",
        (tester) async {
          setTextScale(tester, 2);

          await showPhoneDecision(tester, backend, DecisionsPage.p8.id);

          final thread = find.byType(DecisionThread);
          final words = tester.getRect(replyIn(thread));
          final lines = linesOf(tester, replyIn(thread)).split('\n').length;
          expect(
            tester.getCenter(dotsIn(thread)).dy,
            moreOrLessEquals(words.top + words.height / lines / 2),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a review given the window, its agent's own long note on its lines marked with a dot, "
    'when you write in its card, '
    "then the note's dot goes and its lines stay as they are.",
    (tester) async {
      await startWithReview(tester, reviewUnread());
      await openReviewExpanded(tester);
      await clickCard(tester);
      final before = replyStands(tester, card);

      await answerInCard(tester, 'Keep it once, then.');
      final after = replyStands(tester, card);

      expect(before.dots, 1);
      expect(after, (dots: 0, lines: before.lines));
    },
  );

  testWidgets(
    "Given a review's thread open in its sheet on the phone, its agent's own long note marked with a dot, "
    'when you write in the box at its foot, '
    "then the note's dot goes and its lines stay as they are.",
    (tester) async {
      await openReviewOnPhone(tester, reviewUnread());
      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);
      final before = replyStands(tester, reviewSheet);

      await sendInReviews(tester, 1);
      final after = replyStands(tester, reviewSheet);

      expect(before.dots, 1);
      expect(after, (dots: 0, lines: before.lines));
    },
  );

  testWidgets(
    "Given a chat's thread given the panel, scrolled up among its agent's twenty replies you haven't read, "
    'when you send a message, '
    'then their dots go, and every reply above, in and under the view stays where it stands.',
    (tester) async {
      await startThreaded(tester, twentyUnread());
      await openContextWhole(tester);
      final thread = find.byType(ThreadWhole);
      await scrolledUp(tester, thread);
      final before = repliesStand(tester, talkIn(thread));

      await writeMine(tester, 1, box: boxIn(thread), view: talkIn(thread));
      await tapSend(tester, sendIn(thread));
      final after = repliesStand(tester, talkIn(thread));

      expect(before.dots, greaterThan(0));
      expect(after, (replies: before.replies, at: before.at, dots: 0));
    },
  );

  testWidgets(
    "Given a chat's thread on its own screen of the phone, scrolled up among its agent's twenty replies you haven't read, "
    'when you send a message, '
    'then their dots go, and every reply above, in and under the view stays where it stands.',
    (tester) async {
      await openContextWholeOnPhone(tester, twentyUnread());
      final thread = find.byType(ThreadWhole);
      await scrolledUp(tester, thread);
      final before = repliesStand(tester, talkIn(thread));

      await writeMine(tester, 1, box: boxIn(thread), view: talkIn(thread));
      await tapSend(tester, sendIn(thread));
      final after = repliesStand(tester, talkIn(thread));

      expect(before.dots, greaterThan(0));
      expect(after, (replies: before.replies, at: before.at, dots: 0));
    },
  );
}
