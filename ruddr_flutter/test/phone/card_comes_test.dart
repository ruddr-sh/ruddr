import 'dart:async';

import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/card_comes.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart'
    show ScrollPlace;

import '../shell/page_stands_for_questions_test.dart' show p9Card;
import '../shell/scrollbar_test.dart'
    show placeOf, scrollThreadUp, searchOver, threadScroll;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/card_comes.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/phone.dart';
import '../support/quiet_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show cardOf, startThreadedPhone;

// A chat opens on its items on the phone as on the desktop (A351;
// chat-open/p1 A, page 92; chat.md): each card stands as still bars until
// its record comes, then fills in place, nothing under it moving, through
// the same card pieces; the map and the state come the same way.

void main() {
  readsSemantics();

  group('Given Design pages on the phone, your message alone in its turn,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [under],
        },
      ),
    );

    testWidgets(
      "when its turn moves on to P8's card over your message, P8's record following it, "
      "then P8's card stands as still bars.",
      (tester) async {
        await openDesignPagesOnPhone(tester, backend);

        await turnMovesOn(tester, backend, [DecisionsPage.p8Card, under]);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      },
    );

    testWidgets(
      "when its turn moves on to P8's card over your message, P8's record following it, and P8's record comes then, "
      "then P8's card reads its question over Open decision, its bars gone.",
      (tester) async {
        await openDesignPagesOnPhone(tester, backend);
        await turnMovesOn(tester, backend, [DecisionsPage.p8Card, under]);

        await decisionComesAfter(
          tester,
          backend,
          ChatDecision(DecisionsPage.p8, DecisionsPage.p8View),
        );

        expect(
          (
            question: drawsIn(
              find.byType(DecisionCardView),
              DecisionsPage.p8.question,
            ),
            open: drawsIn(find.byType(DecisionCardView), 'Open decision'),
            bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
          ),
          (question: true, open: true, bars: 0),
        );
      },
    );

    testWidgets(
      "when its turn moves on to P8's card over your message, P8's record following it, and P8's record comes then, "
      'then your message under the card stands where it stood.',
      (tester) async {
        await openDesignPagesOnPhone(tester, backend);
        await turnMovesOn(tester, backend, [DecisionsPage.p8Card, under]);
        final stood = tester.getRect(underShown);

        await decisionComesAfter(
          tester,
          backend,
          ChatDecision(DecisionsPage.p8, DecisionsPage.p8View),
        );

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      },
    );
  });

  group(
    'Given Design pages on the phone, your message "Before the card." alone in its turn,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [before],
          },
        ),
      );

      testWidgets(
        "when P8's card and your message under it come as new items, P8's record following them, "
        "then P8's card stands as still bars.",
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);

          await itemsCome(tester, backend, [DecisionsPage.p8Card, under]);

          expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
        },
      );

      testWidgets(
        "when P8's card and your message under it come as new items, P8's record following them, and P8's record comes then, "
        "then P8's card reads its question over Open decision, its bars gone.",
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);
          await itemsCome(tester, backend, [DecisionsPage.p8Card, under]);

          await decisionComesAfter(
            tester,
            backend,
            ChatDecision(DecisionsPage.p8, DecisionsPage.p8View),
          );

          expect(
            (
              question: drawsIn(
                find.byType(DecisionCardView),
                DecisionsPage.p8.question,
              ),
              open: drawsIn(find.byType(DecisionCardView), 'Open decision'),
              bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
            ),
            (question: true, open: true, bars: 0),
          );
        },
      );

      testWidgets(
        "when P8's card and your message under it come as new items, P8's record following them, and P8's record comes then, "
        'then your message under the card stands where it stood.',
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);
          await itemsCome(tester, backend, [DecisionsPage.p8Card, under]);
          final stood = tester.getRect(underShown);

          await decisionComesAfter(
            tester,
            backend,
            ChatDecision(DecisionsPage.p8, DecisionsPage.p8View),
          );

          expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
        },
      );
    },
  );

  group(
    "Given Design pages on the phone, P8's card over your message, P8's record on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [DecisionsPage.p8Card, under],
          },
        )..modelFollows[DecisionsPage.designPages.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          "then P8's card stands as still bars.", (tester) async {
        await openDesignPagesOnPhone(tester, backend);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets(
        "when P8's record comes, "
        "then P8's card reads its question over Open decision, its bars gone.",
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);

          await recordsCome(tester, backend);

          expect(
            (
              question: drawsIn(
                find.byType(DecisionCardView),
                DecisionsPage.p8.question,
              ),
              open: drawsIn(find.byType(DecisionCardView), 'Open decision'),
              bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
            ),
            (question: true, open: true, bars: 0),
          );
        },
      );

      testWidgets("when P8's record comes, "
          'then your message under the card stands where it stood.', (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openDesignPagesOnPhone(tester, backend);

        expect(
          await captureWindow(tester, 'a351/phone.bars.light'),
          phoneDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a phone drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openDesignPagesOnPhone(tester, backend);

        expect(
          await captureWindow(tester, 'a351/phone.bars.dark'),
          phoneDrawing,
        );
      });

      testWidgets(
        "when P8's record comes, and it is captured in the light theme, "
        'then the capture is the size of a phone drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await openDesignPagesOnPhone(tester, backend);

          await recordsCome(tester, backend);

          expect(
            await captureWindow(tester, 'a351/phone.filled.light'),
            phoneDrawing,
          );
        },
      );

      testWidgets(
        "when P8's record comes, and it is captured in the dark theme, "
        'then the capture is the size of a phone drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await openDesignPagesOnPhone(tester, backend);

          await recordsCome(tester, backend);

          expect(
            await captureWindow(tester, 'a351/phone.filled.dark'),
            phoneDrawing,
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages on the phone under reduced motion, P8's card over your message, P8's record on its way, "
    "when P8's record comes, "
    "then the next frame shows P8's card whole, its bars gone, nothing moving.",
    (tester) async {
      setReducedMotion(tester);
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card, under],
        },
      )..modelFollows[DecisionsPage.designPages.id] = {ModelPart.records};
      await openDesignPagesOnPhone(tester, backend);

      backend.partsCome(DecisionsPage.designPages.id, {ModelPart.records});
      await tester.pump();
      await tester.pump();

      expect(
        (
          question: opacityOf(tester, p8Question),
          bars: find.byType(CardBars).evaluate().length,
          moving: moving(tester),
        ),
        (question: 1.0, bars: 0, moving: false),
      );
    },
  );

  group(
    "Given Design pages on the phone, the decisions page's card over your message, its record on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PagesPage.backend(lines: [under])
              ..modelFollows[PagesPage.chat.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          "then the page's card stands as still bars.", (tester) async {
        await openDesignPagesOnPhone(tester, backend);

        expect(barsIn(find.byType(PageCardView)), findsOneWidget);
      });

      testWidgets("when the page's record comes, "
          "then the page's card reads Open page, its bars gone.", (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);

        await recordsCome(tester, backend);

        expect(
          (
            open: drawsIn(find.byType(PageCardView), 'Open page'),
            bars: barsIn(find.byType(PageCardView)).evaluate().length,
          ),
          (open: true, bars: 0),
        );
      });

      testWidgets("when the page's record comes, "
          'then your message under the card stands where it stood.', (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });

      testWidgets("when the page comes, P9 named on its way, "
          "then the page's card reads Open page at once, its bars gone.", (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);

        await pageComesAhead(
          tester,
          backend,
          ChatPageState(
            PagesPage.page,
            view: PagesPage.v1Bare,
            questions: [PagesPage.p9.id],
          ),
        );

        expect(
          (
            open: drawsIn(find.byType(PageCardView), 'Open page'),
            bars: barsIn(find.byType(PageCardView)).evaluate().length,
          ),
          (open: true, bars: 0),
        );
      });

      testWidgets(
        "when the page comes, P9 named on its way, and P9 comes then, "
        "then the page's card says 1 question waits on you.",
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);
          await pageComesAhead(
            tester,
            backend,
            ChatPageState(
              PagesPage.page,
              view: PagesPage.v1Bare,
              questions: [PagesPage.p9.id],
            ),
          );

          await decisionComesAfter(
            tester,
            backend,
            ChatDecision(PagesPage.p9, PagesPage.p9View),
          );

          expect(
            drawsIn(find.byType(PageCardView), '1 question waits on you'),
            isTrue,
          );
        },
      );

      testWidgets(
        "when the page comes, P9 named on its way, and P9 comes then, "
        'then your message under the card stands where it stood.',
        (tester) async {
          await openDesignPagesOnPhone(tester, backend);
          await pageComesAhead(
            tester,
            backend,
            ChatPageState(
              PagesPage.page,
              view: PagesPage.v1Bare,
              questions: [PagesPage.p9.id],
            ),
          );
          final stood = tester.getRect(underShown);

          await decisionComesAfter(
            tester,
            backend,
            ChatDecision(PagesPage.p9, PagesPage.p9View),
          );

          expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
        },
      );
    },
  );

  group(
    "Given Design pages on the phone, the picker review's card over your message, its record on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = ReviewPage.backend(lines: [under])
              ..modelFollows[ReviewPage.chat.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          "then the review's card stands as still bars.", (tester) async {
        await openDesignPagesOnPhone(tester, backend);

        expect(barsIn(find.byType(PageCardView)), findsOneWidget);
      });

      testWidgets("when the review's record comes, "
          "then the review's card reads Open review, its bars gone.", (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);

        await recordsCome(tester, backend);

        expect(
          (
            open: drawsIn(find.byType(PageCardView), 'Open review'),
            bars: barsIn(find.byType(PageCardView)).evaluate().length,
          ),
          (open: true, bars: 0),
        );
      });

      testWidgets("when the review's record comes, "
          'then your message under the card stands where it stood.', (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });
    },
  );

  testWidgets(
    'Given Design pages on the phone, the review of its work in kestrel over your message, its record on its way, '
    'when its record comes, '
    'then its bars give way to the line Its work, your message under it standing where it stood.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          folders: const [
            ReviewFolder(
              key: '',
              name: 'kestrel',
              branch: 'picker',
              base: ReviewPage.base,
              head: ReviewPage.second,
              started: true,
            ),
          ],
        ),
        lines: [under],
      )..modelFollows[ReviewPage.chat.id] = {ModelPart.records};
      await openDesignPagesOnPhone(tester, backend);
      final bars = barsIn(find.byType(PageCardView)).evaluate().length;
      final stood = tester.getRect(underShown);

      await recordsCome(tester, backend);

      expect(
        (
          barsBefore: bars,
          line: drawsIn(find.byType(PageCardView), 'Its work'),
          bars: barsIn(find.byType(PageCardView)).evaluate().length,
        ),
        (barsBefore: 1, line: true, bars: 0),
      );
      expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
    },
  );

  testWidgets(
    "Given Design pages on the phone, the decisions page's card, P9's card on that page and your message, their records on their way, the window's decisions not read yet, "
    'when their records come, '
    "then P9's card is gone, your message under it standing where it stood.",
    (tester) async {
      final backend =
          PagesPage.backend(questions: [PagesPage.p9], lines: [p9Card, under])
            ..modelFollows[PagesPage.chat.id] = {ModelPart.records}
            ..decisionsHeld = Completer<void>().future;
      await openDesignPagesOnPhone(tester, backend);
      final bars = barsIn(p9CardOf).evaluate().length;
      final stood = tester.getRect(underShown);

      await recordsCome(tester, backend);

      expect(
        (barsBefore: bars, card: p9CardOf.evaluate().length),
        (barsBefore: 1, card: 0),
      );
      expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
    },
  );

  group(
    "Given Design pages on the phone, P8's card over 60 messages of yours, the page above its turn read with its records after it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [
              DecisionsPage.p8Card,
              ...messagesAfterP8(60),
            ],
          },
        )..historyRecordsFollow = true,
      );

      testWidgets('when you scroll up to its top, '
          "then P8's card stands as still bars.", (tester) async {
        await openDesignPagesOnPhone(tester, backend);

        await scrollToTop(tester);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets("when you scroll up to its top, and the page's records come, "
          "then P8's card reads its question over Open decision.", (
        tester,
      ) async {
        await openDesignPagesOnPhone(tester, backend);
        await scrollToTop(tester);

        backend.historyRecordsCome(
          DecisionsPage.designPages.id,
          backend.historyRead[DecisionsPage.designPages.id]!.last,
        );
        await settle(tester);

        expect(
          (
            question: drawsIn(
              find.byType(DecisionCardView),
              DecisionsPage.p8.question,
            ),
            open: drawsIn(find.byType(DecisionCardView), 'Open decision'),
          ),
          (question: true, open: true),
        );
      });
    },
  );

  group(
    'Given Search on the phone, twelve days of messages, its map on its way,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = searchOver(12)
              ..modelFollows[ChatState.search.id] = {ModelPart.map},
      );

      testWidgets('when you scroll up a little, '
          'then its bar measures what is read alone.', (tester) async {
        await openSearchOnPhone(tester, backend);

        await scrollThreadUp(tester);

        expect(
          placeOf(tester).whole,
          moreOrLessEquals(ScrollPlace.of(threadScroll(tester)).whole),
        );
      });

      testWidgets(
        'when its map comes, and you scroll up a little, '
        'then its bar measures the whole chat, as many times what is read as the chat holds of it.',
        (tester) async {
          await openSearchOnPhone(tester, backend);

          backend.partsCome(ChatState.search.id, {ModelPart.map});
          await settle(tester);
          await scrollThreadUp(tester);

          // Its newest page of 50 read, of the 144 messages the map counts.
          expect(
            placeOf(tester).whole,
            moreOrLessEquals(
              ScrollPlace.of(threadScroll(tester)).whole * 144 / 50,
            ),
          );
        },
      );
    },
  );

  group('Given Round 2 on the phone, its state on its way,', () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = QuietPage.backend()
            ..modelFollows[QuietPage.round2.id] = {ModelPart.state},
    );

    testWidgets('when the chat shows, '
        'then no strip shows under its head.', (tester) async {
      await showRound2OnPhone(tester, backend);

      expect(stripWordsShown, findsNothing);
    });

    testWidgets('when its state comes, '
        'then its strip says its headline under its head.', (tester) async {
      await showRound2OnPhone(tester, backend);

      backend.partsCome(QuietPage.round2.id, {ModelPart.state});
      await deliver(tester);
      await letMotionEnd(tester);

      expect(stripWords(tester), QuietPage.headline);
    });
  });

  group('Given Sync v2 working alone on the phone, its state on its way,', () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = StatePage.backend(chats: StatePage.alone)
            ..modelFollows[StatePage.syncV2.id] = {ModelPart.state},
    );

    testWidgets('when its state is asked open, '
        'then the panel opens on still bars.', (tester) async {
      await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

      await askStateOpen(tester, StatePage.syncV2.id);

      expect(stateBars, findsOneWidget);
    });

    testWidgets('when its state is asked open, then comes, '
        'then the open panel lists its items, its bars gone.', (tester) async {
      await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);
      await askStateOpen(tester, StatePage.syncV2.id);

      backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
      await settle(tester);

      expect(
        (
          item: blockRow('Conflict resolution').evaluate().length,
          bars: stateBars.evaluate().length,
        ),
        (item: 1, bars: 0),
      );
    });

    testWidgets(
      'when its state is asked open, then comes, and half a short motion passes, '
      'then its items are fading in over the bars as they fade out.',
      (tester) async {
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);
        await askStateOpen(tester, StatePage.syncV2.id);

        backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, blockRow('Conflict resolution')),
          inExclusiveRange(0, 1),
        );
        expect(opacityOf(tester, stateBars), inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      'when its state is asked open, and it is captured in the light theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        expect(
          await captureWindow(tester, 'a351/phone.state.bars.light'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      'when its state is asked open, and it is captured in the dark theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        expect(
          await captureWindow(tester, 'a351/phone.state.bars.dark'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      'when its state is asked open, then comes, and it is captured in the light theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
        await settle(tester);

        expect(
          await captureWindow(tester, 'a351/phone.state.filled.light'),
          phoneDrawing,
        );
      },
    );

    testWidgets(
      'when its state is asked open, then comes, and it is captured in the dark theme, '
      'then the capture is the size of a phone drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
        await settle(tester);

        expect(
          await captureWindow(tester, 'a351/phone.state.filled.dark'),
          phoneDrawing,
        );
      },
    );
  });

  testWidgets(
    'Given Sync v2 working alone on the phone under reduced motion, its state on its way and asked open, '
    'when its state comes, '
    'then the next frame lists its items, its bars gone, nothing moving.',
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(chats: StatePage.alone)
        ..modelFollows[StatePage.syncV2.id] = {ModelPart.state};
      await showStatePageOnPhone(tester, backend, StatePage.syncV2.id);
      await askStateOpen(tester, StatePage.syncV2.id);

      backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
      await tester.pump();
      await tester.pump();

      expect(
        (
          item: opacityOf(tester, blockRow('Conflict resolution')),
          bars: stateBars.evaluate().length,
          moving: moving(tester),
        ),
        (item: 1.0, bars: 0, moving: false),
      );
    },
  );

  group("Given Design pages on the phone, its threads on their way,", () {
    late ThreadedBackend backend;

    setUp(
      () =>
          backend = Threaded.backend()
            ..modelFollows[Threaded.chat.id] = {ModelPart.threads},
    );

    testWidgets(
      'when New thread in its menu opens its Threads, and 600 ms pass, '
      "then its face stands over Reading the threads…, with no card.",
      (tester) async {
        await startThreadedPhone(tester, backend);

        await chooseInChatMenu(tester, 'New thread');
        await tester.pump(const Duration(milliseconds: 600));

        expect(
          (
            face: threadsFace.evaluate().length,
            says: drawsIn(threadsFace, 'Reading the threads…'),
            card: cardOf(Threaded.context).evaluate().length,
          ),
          (face: 1, says: true, card: 0),
        );
      },
    );

    testWidgets(
      'when New thread in its menu opens its Threads, and its threads come, '
      "then its Threads lists them, with no face.",
      (tester) async {
        await startThreadedPhone(tester, backend);
        await chooseInChatMenu(tester, 'New thread');
        await tester.pump(const Duration(milliseconds: 600));

        backend.partsCome(Threaded.chat.id, {ModelPart.threads});
        await settle(tester);

        expect(
          (
            face: threadsFace.evaluate().length,
            card: cardOf(Threaded.context).evaluate().length,
          ),
          (face: 0, card: 1),
        );
      },
    );
  });
}

/// Starts the app at the phone drawing's size on [backend], pushes Search
/// over Home, and lets it come to rest.
Future<void> openSearchOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}
