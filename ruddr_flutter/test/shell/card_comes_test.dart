import 'dart:async';

import 'package:flutter/widgets.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/card_comes.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/thread_landing.dart' show CardRing;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart'
    show ScrollPlace;

import '../support/app.dart' show deliver;
import '../support/captures.dart';
import '../support/card_comes.dart';
import '../support/chat_menu.dart' show chooseInChatMenu;
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/kept_chats.dart'
    show FilledChats, quietCoordinator, teamMember;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/quiet_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show cardOf, startThreaded;
import 'page_stands_for_questions_test.dart' show p9Card;
import 'scrollbar_test.dart'
    show openSearch, placeOf, scrollThreadUp, searchOver, threadScroll;

// A chat opens on its items, and each card's record comes on its own
// (A351; chat-open/p1 A, page 92; chat.md): a card stands as still bars
// until its record comes, then fills in place, its lines fading in over
// the bars, nothing under it moving; one whose record turns out a page's
// question folds away, and a review of a chat's work folds into its line;
// a page of history read as you scroll up does the same; the map and the
// state come the same way, each shown as it was until it comes.

void main() {
  readsSemantics();

  group('Given Design pages on the desktop, your message alone in its turn,', () {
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
        await openDesignPages(tester, backend);

        await turnMovesOn(tester, backend, [DecisionsPage.p8Card, under]);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      },
    );

    testWidgets(
      "when its turn moves on to P8's card over your message, P8's record following it, and P8's record comes then, "
      "then P8's card reads its question over Open decision, its bars gone.",
      (tester) async {
        await openDesignPages(tester, backend);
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
        await openDesignPages(tester, backend);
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
    'Given Design pages on the desktop, your message "Before the card." alone in its turn,',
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
          await openDesignPages(tester, backend);

          await itemsCome(tester, backend, [DecisionsPage.p8Card, under]);

          expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
        },
      );

      testWidgets(
        "when P8's card and your message under it come as new items, P8's record following them, and P8's record comes then, "
        "then P8's card reads its question over Open decision, its bars gone.",
        (tester) async {
          await openDesignPages(tester, backend);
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
          await openDesignPages(tester, backend);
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
    "Given Design pages on the desktop, P8's card over your message, P8's record on its way,",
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
        await openDesignPages(tester, backend);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets(
        "when P8's record comes, "
        "then P8's card reads its question over Open decision, its bars gone.",
        (tester) async {
          await openDesignPages(tester, backend);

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
        await openDesignPages(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });

      testWidgets("when P8's record comes, "
          "then nothing cuts the ring around P8's card, just outside it.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await recordsCome(tester, backend);

        final ring = find.byKey(CardRing.ring);
        final stands = tester.getRect(ring);
        expect(uncutOf(tester, ring).intersect(stands), stands);
      });

      testWidgets(
        "when P8's record comes, P8's agent then settles it on A, and half a motion passes, "
        "then P8's card takes the room it's drawn in, as it shrinks.",
        (tester) async {
          await openDesignPages(tester, backend);
          await recordsCome(tester, backend);

          backend.decisions = DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(state: DecisionState.settled),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            tester.getSize(find.byType(DecisionCardView)).height,
            moreOrLessEquals(tester.getSize(find.byType(CardRing)).height),
          );
        },
      );

      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openDesignPages(tester, backend);

        expect(await captureWindow(tester, 'a351/bars.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openDesignPages(tester, backend);

        expect(await captureWindow(tester, 'a351/bars.dark'), desktopDrawing);
      });

      testWidgets(
        "when P8's record comes, and it is captured in the light theme, "
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.light);
          await openDesignPages(tester, backend);

          await recordsCome(tester, backend);

          expect(
            await captureWindow(tester, 'a351/filled.light'),
            desktopDrawing,
          );
        },
      );

      testWidgets(
        "when P8's record comes, and it is captured in the dark theme, "
        'then the capture is the size of a desktop drawing.',
        (tester) async {
          setSystemBrightness(tester, Brightness.dark);
          await openDesignPages(tester, backend);

          await recordsCome(tester, backend);

          expect(
            await captureWindow(tester, 'a351/filled.dark'),
            desktopDrawing,
          );
        },
      );

      testWidgets("when P8's record comes, and half a short motion passes, "
          "then P8's question is fading in over the bars as they fade out.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        backend.partsCome(DecisionsPage.designPages.id, {ModelPart.records});
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, p8Question), inExclusiveRange(0, 1));
        expect(
          opacityOf(tester, find.byType(CardBars)),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when P8's record comes, "
          'then the card stands whole within motion.md\'s limit.', (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        backend.partsCome(DecisionsPage.designPages.id, {ModelPart.records});
        await tester.pump();
        await tester.pump();
        final moved = await settle(tester);

        expect(
          (
            within: moved <= motionLimit,
            question: opacityOf(tester, p8Question),
          ),
          (within: true, question: 1.0),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages on the desktop under reduced motion, P8's card over your message, P8's record on its way, "
    "when P8's record comes, "
    "then the next frame shows P8's card whole, its bars gone, nothing moving.",
    (tester) async {
      setReducedMotion(tester);
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card, under],
        },
      )..modelFollows[DecisionsPage.designPages.id] = {ModelPart.records};
      await openDesignPages(tester, backend);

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
    "Given Design pages on the desktop, P8's card over three messages of yours, P8's record on its way,",
    () {
      final chat = DecisionsPage.designPages.id;
      final messages = messagesAfterP8(3);
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            chat: [DecisionsPage.p8Card, ...messages],
          },
        )..modelFollows[chat] = {ModelPart.records},
      );

      testWidgets("when its turn moves on past P8's card, "
          "then P8's card still stands as still bars.", (tester) async {
        await openDesignPages(tester, backend);

        backend.tellModels(
          ChatTurnMoved(
            chat,
            ThreadPage(items: messages, before: 'above the turn'),
          ),
        );
        await settle(tester);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets(
        "when its turn moves on past P8's card, and then its records come, "
        "then P8's card reads its question over Open decision, its bars gone.",
        (tester) async {
          await openDesignPages(tester, backend);
          backend.tellModels(
            ChatTurnMoved(
              chat,
              ThreadPage(items: messages, before: 'above the turn'),
            ),
          );
          await settle(tester);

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
    },
  );

  group(
    "Given Design pages on the desktop, the card of a decision since deleted over your message, its records on their way,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: [
              DecisionCard(
                id: 'decision-card:deleted',
                at: DateTime(2026, 11, 6, 14, 31),
                decision: const DecisionId(404),
              ),
              under,
            ],
          },
        )..modelFollows[DecisionsPage.designPages.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          'then its card stands as still bars.', (tester) async {
        await openDesignPages(tester, backend);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets('when its records are all in, none of them its own, '
          'then its card draws nothing.', (tester) async {
        await openDesignPages(tester, backend);

        await recordsCome(tester, backend);

        expect(tester.getSize(find.byType(DecisionCardView)).height, 0);
      });
    },
  );

  group(
    "Given Design pages on the desktop, the decisions page's card over your message, its record on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = PagesPage.backend(lines: [under])
              ..modelFollows[PagesPage.chat.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          "then the page's card stands as still bars.", (tester) async {
        await openDesignPages(tester, backend);

        expect(barsIn(find.byType(PageCardView)), findsOneWidget);
      });

      testWidgets("when the page's record comes, "
          "then the page's card reads Open page, its bars gone.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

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
        await openDesignPages(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });

      testWidgets("when the page comes, P9 named on its way, "
          "then the page's card reads Open page at once, its bars gone.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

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
          await openDesignPages(tester, backend);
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
          await openDesignPages(tester, backend);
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
    "Given Design pages on the desktop, the picker review's card over your message, its record on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = ReviewPage.backend(lines: [under])
              ..modelFollows[ReviewPage.chat.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          "then the review's card stands as still bars.", (tester) async {
        await openDesignPages(tester, backend);

        expect(barsIn(find.byType(PageCardView)), findsOneWidget);
      });

      testWidgets("when the review's record comes, "
          "then the review's card reads Open review, its bars gone.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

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
        await openDesignPages(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });
    },
  );

  group(
    "Given Design pages on the desktop, the review of its work in kestrel over your message, its record on its way,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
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
        )..modelFollows[ReviewPage.chat.id] = {ModelPart.records},
      );

      testWidgets('when the chat shows, '
          'then the review stands as a card of still bars.', (tester) async {
        await openDesignPages(tester, backend);

        expect(barsIn(find.byType(PageCardView)), findsOneWidget);
      });

      testWidgets('when its record comes, '
          'then it reads as the line Its work, its bars gone.', (tester) async {
        await openDesignPages(tester, backend);

        await recordsCome(tester, backend);

        expect(
          (
            line: drawsIn(find.byType(PageCardView), 'Its work'),
            bars: barsIn(find.byType(PageCardView)).evaluate().length,
          ),
          (line: true, bars: 0),
        );
      });

      testWidgets('when its record comes, '
          'then your message under it stands where it stood.', (tester) async {
        await openDesignPages(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });
    },
  );

  group(
    "Given Design pages on the desktop, the decisions page's card, P9's card on that page and your message, their records on their way, the window's decisions not read yet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            PagesPage.backend(questions: [PagesPage.p9], lines: [p9Card, under])
              ..modelFollows[PagesPage.chat.id] = {ModelPart.records}
              ..decisionsHeld = Completer<void>().future,
      );

      testWidgets('when the chat shows, '
          "then P9's card stands as still bars.", (tester) async {
        await openDesignPages(tester, backend);

        expect(barsIn(p9CardOf), findsOneWidget);
      });

      testWidgets('when their records come, '
          "then P9's card is gone: its page's card stands for it.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);

        await recordsCome(tester, backend);

        expect(p9CardOf, findsNothing);
      });

      testWidgets('when their records come, and part of a motion passes, '
          "then P9's bars have folded away as far as one fold takes them.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        double room() =>
            tester.getRect(underShown).top -
            tester.getRect(find.byType(PageCardView)).bottom;
        final whole = room();

        backend.partsCome(PagesPage.chat.id, {ModelPart.records});
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final partly = room();
        await settle(tester);
        final gone = room();

        final passed =
            midMotion.inMicroseconds / Motion.full.medium.inMicroseconds;
        expect(
          (partly - gone) / (whole - gone),
          moreOrLessEquals(1 - Motion.curve.transform(passed), epsilon: .01),
        );
      });

      testWidgets('when their records come, '
          "then your message under P9's card stands where it stood.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);
        final stood = tester.getRect(underShown);

        await recordsCome(tester, backend);

        expect(tester.getRect(underShown), rectMoreOrLessEquals(stood));
      });
    },
  );

  group(
    "Given Design pages on the desktop, P8's card over 60 messages of yours, the page above its turn read with its records after it,",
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
        await openDesignPages(tester, backend);

        await scrollToTop(tester);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets("when you scroll up to its top, and the page's records come, "
          "then P8's card reads its question over Open decision.", (
        tester,
      ) async {
        await openDesignPages(tester, backend);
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

  testWidgets(
    "Given Design pages on the desktop scrolled up to P8's card, over 60 messages of yours, its record on its way with its page's, "
    'when the stream drops before they come, and opens again, '
    "then P8's card reads its question, its bars gone.",
    (tester) async {
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [
            DecisionsPage.p8Card,
            ...messagesAfterP8(60),
          ],
        },
      )..historyRecordsFollow = true;
      await openDesignPages(tester, backend);
      await scrollToTop(tester);
      final bars = barsIn(find.byType(DecisionCardView)).evaluate().length;

      backend.historyRecordsFollow = false;
      await backend.dropModels();
      await settle(tester);

      expect(
        (
          barsBefore: bars,
          question: drawsIn(
            find.byType(DecisionCardView),
            DecisionsPage.p8.question,
          ),
          bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
        ),
        (barsBefore: 1, question: true, bars: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages archived, P8's card over 60 messages of yours, the server sending each chat's history with its records after it on the streams that tell the chat, "
    'when it opens on the desktop and you scroll up to its top, '
    "then P8's card reads its question over Open decision.",
    (tester) async {
      final archived = DecisionsPage.designPages.copyWith(
        archivedAt: DateTime(2026, 11, 6, 14, 40),
      );
      final backend = FakeBackend(
        chats: [ChatState.search, archived],
        threads: {
          archived.id: [DecisionsPage.p8Card, ...messagesAfterP8(60)],
        },
        decisions: DecisionsPage.decisions,
        decisionViews: DecisionsPage.views,
      )..historyRecordsFollow = true;

      await openOnDesktop(tester, backend, archived.id);
      await scrollToTop(tester);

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
    },
  );

  testWidgets(
    "Given Design pages on the desktop, the card of a decision since deleted over 60 messages of yours, the page above its turn read with its records after it, "
    "when you scroll up, and that page's records are told in before the page itself comes, "
    'then the card draws nothing.',
    (tester) async {
      final read = Completer<void>();
      final backend = DecisionsPage.backend(
        threads: {
          DecisionsPage.designPages.id: [
            DecisionCard(
              id: 'decision-card:deleted',
              at: DateTime(2026, 11, 6, 14, 31),
              decision: const DecisionId(404),
            ),
            ...messagesAfterP8(60),
          ],
        },
      )..historyRecordsFollow = true;
      await openDesignPages(tester, backend);
      backend.threadReadsWait[DecisionsPage.designPages.id] = read.future;

      await scrollToTop(tester);
      backend.historyRecordsCome(
        DecisionsPage.designPages.id,
        backend.historyRead[DecisionsPage.designPages.id]!.last,
      );
      read.complete();
      await settle(tester);
      await scrollToTop(tester);

      expect(
        (
          card: find.byType(DecisionCardView).evaluate().length,
          bars: find.byType(CardBars).evaluate().length,
        ),
        (card: 1, bars: 0),
      );
    },
  );

  group(
    "Given a member of the quiet coordinator's team on the desktop, P8's card at the top of the fill above its turn, which its model leaves out, the fill read with its records after it,",
    () {
      late FilledChats backend;

      setUp(
        () => backend =
            FilledChats(
                chats: [ChatState.search, quietCoordinator, teamMember],
                threads: {
                  teamMember.id: [DecisionsPage.p8Card, ...messagesAfterP8(10)],
                },
                turnSize: 2,
              )
              ..decisions = DecisionsPage.decisions
              ..fills[teamMember.id] = ThreadPage(
                items: [DecisionsPage.p8Card, ...messagesAfterP8(8)],
              )
              ..historyRecordsFollow = true,
      );

      testWidgets('when it is opened, '
          "then P8's card stands as still bars.", (tester) async {
        await openOnDesktop(tester, backend, teamMember.id);

        await scrollToTop(tester);

        expect(barsIn(find.byType(DecisionCardView)), findsOneWidget);
      });

      testWidgets("when it is opened, and the fill's records come, "
          "then P8's card reads its question over Open decision.", (
        tester,
      ) async {
        await openOnDesktop(tester, backend, teamMember.id);
        await scrollToTop(tester);

        backend.fillRecordsCome(
          teamMember.id,
          backend.fillKeyOf(teamMember.id)!,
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

  testWidgets(
    "Given a member of the quiet coordinator's team on the desktop, scrolled up to P8's card at the top of the fill above its turn, its record on its way with the fill's, "
    'when the stream drops before they come, and opens again, '
    "then P8's card reads its question, its bars gone.",
    (tester) async {
      final backend =
          FilledChats(
              chats: [ChatState.search, quietCoordinator, teamMember],
              threads: {
                teamMember.id: [DecisionsPage.p8Card, ...messagesAfterP8(10)],
              },
              turnSize: 2,
            )
            ..decisions = DecisionsPage.decisions
            ..fills[teamMember.id] = ThreadPage(
              items: [DecisionsPage.p8Card, ...messagesAfterP8(8)],
            )
            ..historyRecordsFollow = true;
      await openOnDesktop(tester, backend, teamMember.id);
      await scrollToTop(tester);
      final bars = barsIn(find.byType(DecisionCardView)).evaluate().length;

      backend.historyRecordsFollow = false;
      await backend.dropModels();
      await settle(tester);

      expect(
        (
          barsBefore: bars,
          question: drawsIn(
            find.byType(DecisionCardView),
            DecisionsPage.p8.question,
          ),
          bars: barsIn(find.byType(DecisionCardView)).evaluate().length,
        ),
        (barsBefore: 1, question: true, bars: 0),
      );
    },
  );

  group(
    'Given Search on the desktop, twelve days of messages, its map on its way,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = searchOver(12)
              ..modelFollows[ChatState.search.id] = {ModelPart.map},
      );

      testWidgets('when you scroll up a little, '
          'then its bar measures what is read alone.', (tester) async {
        await openSearch(tester, backend);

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
          await openSearch(tester, backend);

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

  group('Given Round 2 on the desktop, its state on its way,', () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = QuietPage.backend()
            ..modelFollows[QuietPage.round2.id] = {ModelPart.state},
    );

    testWidgets('when the chat shows, '
        'then no strip shows under its head.', (tester) async {
      await showRound2(tester, backend);

      expect(stripWordsShown, findsNothing);
    });

    testWidgets('when its state comes, '
        'then its strip says its headline under its head.', (tester) async {
      await showRound2(tester, backend);

      backend.partsCome(QuietPage.round2.id, {ModelPart.state});
      await deliver(tester);
      await letMotionEnd(tester);

      expect(stripWords(tester), QuietPage.headline);
    });
  });

  testWidgets("Given Round 2 on the desktop, its state's strip showing, "
      'when its models come whole again, its state on its way, '
      'then its strip still says its headline.', (tester) async {
    final backend = QuietPage.backend();
    await showRound2(tester, backend);

    backend.modelFollows[QuietPage.round2.id] = {ModelPart.state};
    await backend.dropModels();
    await deliver(tester);
    await letMotionEnd(tester);

    expect(stripWords(tester), QuietPage.headline);
  });

  group('Given Sync v2 working alone on the desktop, its state on its way,', () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = StatePage.backend(chats: StatePage.alone)
            ..modelFollows[StatePage.syncV2.id] = {ModelPart.state},
    );

    testWidgets('when its state is asked open, '
        'then the panel opens on still bars.', (tester) async {
      await showStatePage(tester, backend, StatePage.syncV2.id);

      await askStateOpen(tester, StatePage.syncV2.id);

      expect(stateBars, findsOneWidget);
    });

    testWidgets('when its state is asked open, then comes, '
        'then the open panel lists its items, its bars gone.', (tester) async {
      await showStatePage(tester, backend, StatePage.syncV2.id);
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
        await showStatePage(tester, backend, StatePage.syncV2.id);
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
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        expect(
          await captureWindow(tester, 'a351/state.bars.light'),
          desktopDrawing,
        );
      },
    );

    testWidgets(
      'when its state is asked open, and it is captured in the dark theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        expect(
          await captureWindow(tester, 'a351/state.bars.dark'),
          desktopDrawing,
        );
      },
    );

    testWidgets(
      'when its state is asked open, then comes, and it is captured in the light theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
        await settle(tester);

        expect(
          await captureWindow(tester, 'a351/state.filled.light'),
          desktopDrawing,
        );
      },
    );

    testWidgets(
      'when its state is asked open, then comes, and it is captured in the dark theme, '
      'then the capture is the size of a desktop drawing.',
      (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await askStateOpen(tester, StatePage.syncV2.id);
        backend.partsCome(StatePage.syncV2.id, {ModelPart.state});
        await settle(tester);

        expect(
          await captureWindow(tester, 'a351/state.filled.dark'),
          desktopDrawing,
        );
      },
    );
  });

  testWidgets(
    'Given Sync v2 working alone on the desktop under reduced motion, its state on its way and asked open, '
    'when its state comes, '
    'then the next frame lists its items, its bars gone, nothing moving.',
    (tester) async {
      setReducedMotion(tester);
      final backend = StatePage.backend(chats: StatePage.alone)
        ..modelFollows[StatePage.syncV2.id] = {ModelPart.state};
      await showStatePage(tester, backend, StatePage.syncV2.id);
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

  group("Given Design pages on the desktop, its threads on their way,", () {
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
        await startThreaded(tester, backend);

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
        await startThreaded(tester, backend);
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

  testWidgets(
    'Given Design pages on the desktop with no threads, its Threads open from New thread in its menu, '
    'when its models come whole again, its threads on their way, and 600 ms pass, '
    'then its Threads shows no face: it had none, and has none until one comes.',
    (tester) async {
      final backend = DecisionsPage.backend();
      await openDesignPages(tester, backend);
      await chooseInChatMenu(tester, 'New thread');

      backend.modelFollows[DecisionsPage.designPages.id] = {ModelPart.threads};
      await backend.dropModels();
      await deliver(tester);
      await tester.pump(const Duration(milliseconds: 600));

      expect(threadsFace, findsNothing);
    },
  );
}
