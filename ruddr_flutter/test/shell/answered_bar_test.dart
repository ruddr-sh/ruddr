import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/answered_bar.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/composer.dart' show MessageBox;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/answered.dart';
import '../support/answered_fixtures.dart';
import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneSideways;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A chat says where its agent answered your notes (review-threads/p2 B,
// design page 62's *Where its agent answered*, state b; threads.md, *A
// reply to your note says where it is*): its row's line names the newest
// reply until you read it, and a bar over its box a chip each, which
// opens its reply where it stands, until you've read them.

/// When the agent's next reply comes, as the backend's clock tells it.
var _at = DateTime(2026, 11, 6, 14, 40);

/// Clicks the chip named [name], which opens what it names, and waits out
/// what it moves.
Future<void> clickChip(WidgetTester tester, String name) async {
  await tester.tap(chipNamed(name));
  await letPageOpen(tester);
}

/// [line] on a chat's row in the list.
Finder rowLine(String line) =>
    find.descendant(of: find.byType(ChatRow), matching: find.text(line));

/// [words], where [of] draws them.
Finder wordsIn(Finder of, String words) => find.descendant(
  of: of,
  matching: find.textContaining(words, findRichText: true),
);

/// Gives the side panel the window, as its Expand does, and waits out what
/// it moves.
Future<void> expandPanel(WidgetTester tester) async {
  ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(sidePanelProvider.notifier).expand();
  await letPageSettle(tester);
}

/// How wide what [finder] finds is drawn, past what cuts it: none while
/// it isn't there.
double drawnWidthOf(WidgetTester tester, Finder finder) {
  if (finder.evaluate().isEmpty) return 0;
  final rect = tester.getRect(finder);
  return math.max(0, uncutOf(tester, finder).intersect(rect).width);
}

/// How tall the bar over the chat's box stands now: none while it's
/// folded.
double barHeight(WidgetTester tester) =>
    tester.getSize(find.byType(AnsweredBar)).height;

/// Adds to Design pages in [backend] its page [id] on [topic], opened now,
/// with your note on it, as on the decisions page's rule.
void addNotedPage(FakeBackend backend, PageId id, String topic) {
  backend.agentPages = [
    ...backend.agentPages,
    AgentPage(
      id: id,
      project: PagesPage.page.project,
      topic: topic,
      chat: AnsweredChat.chat.id,
      file: PagesPage.file,
      latestVersion: 1,
      openedAt: _at,
    ),
  ];
  backend.tellPage(
    id,
    AgentPageView(
      page: id,
      version: 1,
      file: PagesPage.file,
      thread: [PagesPage.note],
    ),
  );
}

void main() {
  readsSemantics();

  group(
    "Given Design pages, your notes on its review's picker lines 42 to 43, on the decisions page's rule and on P8's A,",
    () {
      late FakeBackend backend;

      setUp(() {
        _at = DateTime(2026, 11, 6, 14, 40);
        backend = AnsweredChat.backend(clock: Clock(() => _at));
      });

      testWidgets(
        "when its agent replies in your note's thread on the page at 14:40, then in P8's at 14:41, "
        'then the bar over its box names Decisions page, then Shell P8.',
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          _at = DateTime(2026, 11, 6, 14, 41);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          expect(chipsOf(tester), ['Decisions page', 'Shell P8']);
        },
      );

      testWidgets('when its agent answers your note on the review, '
          'then the bar over its box names picker.dart 42–43.', (tester) async {
        await startWithReview(tester, backend);

        backend.replyInPageNote(ReviewPage.id, 'n1', AnsweredChat.reviewReply);
        await letPageSettle(tester);

        expect(chipsOf(tester), ['picker.dart 42–43']);
      });

      testWidgets(
        'when its agent replies on the page and on P8, '
        "then the bar stands between the chat and its box, from the box's start.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          final bar = tester.getRect(find.byType(AnsweredBar));
          final box = tester.getRect(find.byType(MessageBox));
          expect(
            (
              chat: tester.getRect(find.byType(ThreadView)).bottom <= bar.top,
              box: bar.bottom <= box.top,
              start: tester
                  .getTopLeft(
                    find.descendant(
                      of: find.byType(AnsweredBar),
                      matching: find.text('Answered'),
                    ),
                  )
                  .dx,
            ),
            (chat: true, box: true, start: box.left),
          );
        },
      );

      testWidgets(
        'when its agent replies on the page and on P8, '
        "then the chat's newest line, your note on the decisions page, stays in sight above the bar, which stands right over its box.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          final chat = tester.getRect(find.byType(ThreadView));
          final newest = tester.getRect(
            find.text('Your note on Decisions page'),
          );
          final head = tester.getRect(
            find.descendant(
              of: find.byType(AnsweredBar),
              matching: find.text('Answered'),
            ),
          );
          final box = tester.getRect(find.byType(MessageBox));
          expect(
            (
              newest: chat.contains(newest.center) && newest.bottom <= head.top,
              over: box.top - head.bottom < AnsweredChip.height,
            ),
            (newest: true, over: true),
          );
        },
      );

      testWidgets(
        'when its agent replies on the page and on P8, and the Decisions page chip is clicked, '
        "then the page opens beside the chat at your note's thread, its reply in sight.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          await clickChip(tester, 'Decisions page');

          expect(
            drawnShareOf(tester, wordsIn(theMargin, AnsweredChat.pageReply)),
            1,
          );
        },
      );

      testWidgets(
        'when its agent replies on the page, the page is opened beside the chat at its list, and its chip then clicked, '
        "then the page shows your note's thread, its reply in sight.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);
          await openPageIn(tester);

          await clickChip(tester, 'Decisions page');

          expect(
            drawnShareOf(tester, wordsIn(theMargin, AnsweredChat.pageReply)),
            1,
          );
        },
      );

      testWidgets(
        'when its agent replies on the page and on P8, and the Shell P8 chip is clicked, '
        "then P8 opens beside the chat at its thread's foot, its reply in sight.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          await clickChip(tester, 'Shell P8');

          expect(
            drawnShareOf(
              tester,
              wordsIn(find.byType(DecisionPane), AnsweredChat.decisionReply),
            ),
            1,
          );
        },
      );

      testWidgets(
        'when its agent replies on P8, its chip is clicked, the panel then closed, and P8 opened again as its row does, '
        "then P8 opens at its question, its reply out of sight, as it always opens.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);
          await clickChip(tester, 'Shell P8');

          ProviderScope.containerOf(
            tester.element(find.byType(RuddrApp)),
          ).read(sidePanelProvider.notifier).close();
          await letPageSettle(tester);
          openDecision(tester, DecisionsPage.p8.id);
          await letPageSettle(tester);

          expect(
            (
              question: drawnShareOf(
                tester,
                wordsIn(find.byType(DecisionPane), DecisionsPage.p8Question),
              ),
              reply: drawnShareOf(
                tester,
                wordsIn(find.byType(DecisionPane), AnsweredChat.decisionReply),
              ),
            ),
            (question: 1, reply: 0),
          );
        },
      );

      testWidgets(
        'when its agent replies on P8, its chip is clicked, and the panel then given the window, '
        "then P8's thread stands open beside it, its reply in sight.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);
          await clickChip(tester, 'Shell P8');

          await expandPanel(tester);

          expect(
            drawnShareOf(
              tester,
              wordsIn(find.byType(DecisionPane), AnsweredChat.decisionReply),
            ),
            1,
          );
        },
      );

      testWidgets(
        'when its agent answers your note on the review, and its chip is clicked, '
        "then the review opens beside the chat with your note's card at its lines, its reply in sight.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(
            ReviewPage.id,
            'n1',
            AnsweredChat.reviewReply,
          );
          await letPageSettle(tester);

          await clickChip(tester, 'picker.dart 42–43');

          expect(
            drawnShareOf(
              tester,
              inReviewCode(
                find.textContaining(
                  AnsweredChat.reviewReply,
                  findRichText: true,
                ),
              ).first,
            ),
            1,
          );
        },
      );

      testWidgets(
        'when its agent answers your note on the review, the review is opened beside the chat, and its chip then clicked, '
        "then your note's card stands open at its lines, its reply in sight.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(
            ReviewPage.id,
            'n1',
            AnsweredChat.reviewReply,
          );
          await letPageSettle(tester);
          await openReviewDocked(tester);

          await clickChip(tester, 'picker.dart 42–43');

          expect(
            drawnShareOf(
              tester,
              inReviewCode(
                find.textContaining(
                  AnsweredChat.reviewReply,
                  findRichText: true,
                ),
              ).first,
            ),
            1,
          );
        },
      );

      testWidgets(
        'when its agent replies on the page and on P8, and both chips are clicked, '
        'then the bar is gone, and the chat holds no line of the replies.',
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          await clickChip(tester, 'Decisions page');
          await clickChip(tester, 'Shell P8');

          expect(
            (
              bar: barHeight(tester),
              lines: [
                for (final words in [
                  AnsweredChat.pageReply,
                  AnsweredChat.decisionReply,
                ])
                  ...find
                      .descendant(
                        of: find.byType(ThreadView),
                        matching: find.textContaining(
                          words,
                          findRichText: true,
                        ),
                      )
                      .evaluate(),
              ].length,
            ),
            (bar: 0, lines: 0),
          );
        },
      );

      testWidgets(
        'when its agent replies on the page at 14:40, '
        "then Design pages' row reads Page · Decisions page: Design pages replied.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);

          expect(
            rowLine('Page · Decisions page: Design pages replied'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its agent replies on the page at 14:40, then on P8 at 14:41, '
        "then Design pages' row reads Decision · Shell P8: Design pages replied.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          _at = DateTime(2026, 11, 6, 14, 41);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);

          expect(
            rowLine('Decision · Shell P8: Design pages replied'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its agent answers your note on the review at 14:40, '
        "then Design pages' row reads Review · picker.dart 42–43: Design pages replied.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(
            ReviewPage.id,
            'n1',
            AnsweredChat.reviewReply,
          );
          await letPageSettle(tester);

          expect(
            rowLine('Review · picker.dart 42–43: Design pages replied'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its agent replies on the page at 14:40, and its message The rules page is next. then comes at 14:45, '
        "then Design pages' row reads The rules page is next.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);
          backend.chats = [
            for (final chat in backend.chats)
              chat.id == AnsweredChat.chat.id
                  ? chat.copyWith(
                      latest: 'The rules page is next.',
                      latestWrittenAt: DateTime(2026, 11, 6, 14, 45),
                    )
                  : chat,
          ];
          await letPageSettle(tester);

          expect(
            (
              message: rowLine('The rules page is next.').evaluate().length,
              reply: rowLine(
                'Page · Decisions page: Design pages replied',
              ).evaluate().length,
            ),
            (message: 1, reply: 0),
          );
        },
      );

      testWidgets(
        'when its agent replies on the page at 14:40, and you then read the reply on another device, '
        "then Design pages' row reads its latest message again.",
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);
          await backend.readPageNote(PagesPage.id, 'n1');
          await letPageSettle(tester);

          expect(rowLine(AnsweredChat.chat.latest!), findsOneWidget);
        },
      );

      testWidgets(
        'when its agent replies on the page, and the frames that follow are watched, '
        'then the bar opens in over the box, through heights between none and its own.',
        (tester) async {
          await startWithReview(tester, backend);

          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          final heights = await eachFrame(
            tester,
            motionLimit,
            () => barHeight(tester),
          );

          expect(
            (
              between: heights.any(
                (height) => height > 0 && height < heights.last,
              ),
              growing: [
                for (var at = 1; at < heights.length; at++)
                  heights[at] >= heights[at - 1],
              ].every((grows) => grows),
            ),
            (between: true, growing: true),
          );
        },
      );

      testWidgets(
        "when its agent replies on the page at 14:40, then on P8 at 14:41 once the page's chip shows, and the frames that follow are watched, "
        "then P8's chip opens in after the page's, through drawn widths between none and its own.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);

          _at = DateTime(2026, 11, 6, 14, 41);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          final widths = await eachFrame(
            tester,
            motionLimit,
            () => drawnWidthOf(tester, chipNamed('Shell P8')),
          );

          expect(
            (
              order: chipsOf(tester).join(', '),
              between: widths.any((width) => width > 0 && width < widths.last),
            ),
            (order: 'Decisions page, Shell P8', between: true),
          );
        },
      );

      testWidgets(
        'when its agent replies on the page, the reply is then read on another device, and the frames that follow are watched, '
        'then the bar folds away, through heights between its own and none.',
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);
          final open = barHeight(tester);

          await backend.readPageNote(PagesPage.id, 'n1');
          final heights = await eachFrame(
            tester,
            motionLimit,
            () => barHeight(tester),
          );

          expect(
            (
              between: heights.any((height) => height > 0 && height < open),
              gone: heights.last,
            ),
            (between: true, gone: 0),
          );
        },
      );

      testWidgets(
        "when its agent replies on the page at 14:40 and on P8 at 14:41, P8's reply is then seen on another device, and the frames that follow are watched, "
        "then P8's chip folds away where it stood, through widths between its own and none, the page's standing still.",
        (tester) async {
          await startWithReview(tester, backend);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          _at = DateTime(2026, 11, 6, 14, 41);
          backend.replyToDecision(
            DecisionsPage.p8.id,
            AnsweredChat.decisionReply,
          );
          await letPageSettle(tester);
          final whole = drawnWidthOf(tester, chipNamed('Shell P8'));
          final page = tester.getRect(chipNamed('Decisions page'));

          await backend.seeDecision(DecisionsPage.p8.id);
          final frames = await eachFrame(
            tester,
            motionLimit,
            () => (
              width: drawnWidthOf(tester, chipNamed('Shell P8')),
              page: tester.getRect(chipNamed('Decisions page')),
            ),
          );

          expect(
            (
              between: frames.any(
                (frame) => frame.width > 0 && frame.width < whole,
              ),
              gone: frames.last.width,
              still: frames.every((frame) => frame.page == page),
            ),
            (between: true, gone: 0, still: true),
          );
        },
      );
    },
  );

  group(
    "Given Design pages open with its agent's replies on the decisions page and on three pages of long topics, more chips than its bar holds,",
    () {
      late FakeBackend backend;

      setUp(() {
        _at = DateTime(2026, 11, 6, 14, 40);
        backend = AnsweredChat.backend(clock: Clock(() => _at));
        addNotedPage(
          backend,
          const PageId(82),
          'release-checklist-for-reconnects-across-the-desktop-and-phone',
        );
        addNotedPage(
          backend,
          const PageId(83),
          'screen-reader-navigation-for-keyboard-only-review-and-notes',
        );
        addNotedPage(
          backend,
          const PageId(84),
          'connection-recovery-after-you-return-to-the-app',
        );
        backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
        for (final page in const [PageId(82), PageId(83), PageId(84)]) {
          backend.replyInPageNote(page, 'n1', 'Covered on both devices.');
        }
      });

      testWidgets(
        "when you hold Shift and turn the mouse's wheel down a notch over the bar, and the frames that follow are watched, "
        'then its row glides left, through the places between where it stood and where it rests.',
        (tester) async {
          await startWithReview(tester, backend);
          final head = find.descendant(
            of: find.byType(AnsweredBar),
            matching: find.text('Answered'),
          );
          final stood = tester.getTopLeft(head).dx;

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await turnWheel(tester, tester.getCenter(head), 100);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          final moved = await eachFrame(
            tester,
            motionLimit,
            () => stood - tester.getTopLeft(head).dx,
          );

          expect(
            (
              left: moved.last > 0,
              between: moved.any((step) => step > 0 && step < moved.last),
            ),
            (left: true, between: true),
          );
        },
      );
    },
  );

  group(
    "Given on the phone, Design pages open with its agent's reply on the decisions page answered over its box, and your note on its page Release checklist for reconnects across the desktop and phone,",
    () {
      late FakeBackend backend;

      setUp(() {
        _at = DateTime(2026, 11, 6, 14, 40);
        backend = AnsweredChat.backend(clock: Clock(() => _at));
        addNotedPage(
          backend,
          const PageId(82),
          'release-checklist-for-reconnects-across-the-desktop-and-phone',
        );
        backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
      });

      testWidgets(
        "when its agent replies on the release checklist at 14:41, and the frames that follow are watched, "
        "then that page's chip opens in after the decisions page's, on its row, standing where it opens.",
        (tester) async {
          await startPhoneWithPage(tester, backend, FakePageWeb());
          await showChat(tester, AnsweredChat.chat.id);
          final first = find.ancestor(
            of: chipNamed('Decisions page'),
            matching: find.byType(AnsweredChip),
          );
          final added = find.ancestor(
            of: chipNamed(
              'Release checklist for reconnects across the desktop and phone',
            ),
            matching: find.byType(AnsweredChip),
          );

          _at = DateTime(2026, 11, 6, 14, 41);
          backend.replyInPageNote(
            const PageId(82),
            'n1',
            'The checklist now covers both devices.',
          );
          final frames = await eachFrame(tester, motionLimit, () {
            if (drawnWidthOf(tester, added) <= 0) return null;
            final rect = tester.getRect(added);
            final from = tester.getRect(first);
            return (
              top: rect.top == from.top,
              after: rect.left > from.right,
              left: rect.left,
            );
          });
          final drawn = frames.nonNulls.toList();

          expect(
            (
              opening: drawn.length > 1,
              onItsRow: drawn.every((frame) => frame.top),
              after: drawn.every((frame) => frame.after),
              still: drawn.every((frame) => frame.left == drawn.last.left),
            ),
            (opening: true, onItsRow: true, after: true, still: true),
          );
        },
      );
    },
  );

  group(
    "Given on the phone turned sideways, Design pages open, with your note on P8's A, and P9 asked on the decisions page,",
    () {
      late FakeBackend backend;

      setUp(() {
        _at = DateTime(2026, 11, 6, 14, 40);
        backend = AnsweredChat.backend(clock: Clock(() => _at));
        backend.decisions = [...backend.decisions, PagesPage.p9];
        backend.tellView(PagesPage.p9.id, PagesPage.p9View);
      });

      testWidgets('when its agent replies on P8, and its chip is tapped, '
          "then P8's screen opens at its thread's foot, its reply in sight.", (
        tester,
      ) async {
        await startPhoneWithPage(
          tester,
          backend,
          FakePageWeb(),
          size: phoneSideways,
        );
        await showChat(tester, AnsweredChat.chat.id);
        backend.replyToDecision(
          DecisionsPage.p8.id,
          AnsweredChat.decisionReply,
        );
        await letPageSettle(tester);

        await clickChip(tester, 'Shell P8');

        expect(
          drawnShareOf(
            tester,
            wordsIn(find.byType(DecisionScreen), AnsweredChat.decisionReply),
          ),
          1,
        );
      });

      testWidgets(
        "when its agent replies on P9 The overlay keeps its own window, so the App tab stays as it is., and the chip of Decisions page P9 is tapped, "
        "then the page opens with P9 at its thread's foot, its reply in sight.",
        (tester) async {
          await startPhoneWithPage(
            tester,
            backend,
            FakePageWeb(),
            size: phoneSideways,
          );
          await showChat(tester, AnsweredChat.chat.id);
          backend.replyToDecision(
            PagesPage.p9.id,
            'The overlay keeps its own window, so the App tab stays as it is.',
          );
          await letPageSettle(tester);

          await clickChip(tester, 'Decisions page P9');

          expect(
            drawnShareOf(
              tester,
              find.textContaining(
                'The overlay keeps its own window, so the App tab stays as it is.',
                findRichText: true,
              ),
            ),
            1,
          );
        },
      );
    },
  );

  group(
    "Given on the phone turned sideways, Design pages open, with your note on the decisions page's rule in eight long paragraphs,",
    () {
      late FakeBackend backend;

      setUp(() {
        _at = DateTime(2026, 11, 6, 14, 40);
        backend = AnsweredChat.backend(clock: Clock(() => _at));
        backend.tellPage(
          PagesPage.id,
          AgentPageView(
            page: PagesPage.id,
            version: 1,
            file: PagesPage.file,
            thread: [
              PagesPage.note.edited(
                [
                  for (var paragraph = 1; paragraph <= 8; paragraph++)
                    'Paragraph $paragraph asks how this option behaves as the app opens again.',
                ].join('\n\n'),
                const [],
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when its agent replies on the page, and the page's chip is tapped, "
        "then the page's sheet shows your note's thread at its foot, its reply in sight.",
        (tester) async {
          await startPhoneWithPage(
            tester,
            backend,
            FakePageWeb(),
            size: phoneSideways,
          );
          await showChat(tester, AnsweredChat.chat.id);
          backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
          await letPageSettle(tester);

          await clickChip(tester, 'Decisions page');

          expect(
            drawnShareOf(
              tester,
              find.textContaining(AnsweredChat.pageReply, findRichText: true),
            ),
            1,
          );
        },
      );
    },
  );
}
