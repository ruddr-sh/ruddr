import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/answered_bar.dart';
import 'package:ruddr_flutter/src/shell/staged_tab.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/widgets/jump_button.dart';

import '../support/answered_fixtures.dart';
import '../support/app.dart';
import '../support/cut_off.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart' show startWithReview;
import '../support/semantics.dart';
import '../support/system.dart';
import 'on_its_way_test.dart' show Unwritten, open, send;
import 'scrollbar_test.dart' show threadScroll;
import 'staged_test.dart'
    show efforts, onALongThread, openSearch, pressCtrlS, tab, zoomOf;
import 'thread_view_test.dart' show bubbleRect, messages;
import 'to_the_latest_test.dart'
    show buttonShown, scrollUp, scrolledUp, toTheLatest;

// What's staged never covers what ends the thread (chat.md, *Stage a
// message, send another, bring it back*; A555): while its tab stands on the
// box, the thread keeps the tab's height at its foot, opening and folding
// with it. Up the thread, what you read stays where it is (scroll.md). The
// phone's are in test/phone/staged_foot_test.dart.

/// The words of the message nearest the middle of the open chat's thread, of
/// the forty [onALongThread] holds.
String inView(WidgetTester tester) {
  final middle = tester.getRect(find.byType(ThreadView)).center.dy;
  final shown = [
    for (var n = 1; n <= 40; n++)
      if (find.text('Message $n').evaluate().isNotEmpty) 'Message $n',
  ];
  double from(String words) =>
      (tester.getCenter(find.text(words)).dy - middle).abs();
  return shown.reduce((a, b) => from(a) <= from(b) ? a : b);
}

void main() {
  readsSemantics();

  group(
    "Given Search open on the desktop, On the picker's card, keep the efforts on one row. staged,",
    () {
      testWidgets('when B it is. is sent with the server out of reach, '
          'then Cancel under it stands clear of the tab.', (tester) async {
        final backend = CutOff(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        )..stageElsewhere(ChatState.search.id, efforts);
        await pumpApp(
          tester,
          backend: backend,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        await showChat(tester, ChatState.search.id);
        backend.goAway();

        await send(tester, 'B it is.');
        await settle(tester);

        expect(
          tester.getRect(find.text('Cancel')).bottom,
          lessThanOrEqualTo(tester.getRect(tab).top),
        );
      });

      testWidgets(
        'when B it is. is sent and its agent has written nothing of it 10 s later, '
        'then Send again under it stands clear of the tab.',
        (tester) async {
          await open(
            tester,
            Unwritten(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: ChatState.searchThread},
            )..stageElsewhere(ChatState.search.id, efforts),
            ChatState.search.id,
          );

          await send(tester, 'B it is.');
          await tester.pump(const Duration(seconds: 10));
          await settle(tester);

          expect(
            tester.getRect(find.text('Send again')).bottom,
            lessThanOrEqualTo(tester.getRect(tab).top),
          );
        },
      );
    },
  );

  group(
    "Given Search open on the desktop at the foot of a long thread, its box holding On the picker's card, keep the efforts on one row.,",
    () {
      testWidgets(
        'when you press Ctrl+S, '
        "then the latest message goes up by the tab's height, still at the foot.",
        (tester) async {
          await openSearch(tester, onALongThread(), words: efforts);
          final stood = bubbleRect(tester, 'Message 40').bottom;

          await pressCtrlS(tester);
          await settle(tester);

          expect(
            stood - bubbleRect(tester, 'Message 40').bottom,
            moreOrLessEquals(
              StagedTab.heightOf(tester.element(tab)) * zoomOf(tester),
              epsilon: 1,
            ),
          );
          expect(buttonShown(tester), 0);
        },
      );

      testWidgets(
        'when you press Ctrl+S, '
        'then the latest message glides up with the tab, a step each frame.',
        (tester) async {
          await openSearch(tester, onALongThread(), words: efforts);

          await pressCtrlS(tester);
          final stands = await eachFrame(
            tester,
            motionLimit,
            () => bubbleRect(tester, 'Message 40').bottom,
          );

          expect(
            stands,
            stepsEachFrameTo(bubbleRect(tester, 'Message 40').bottom),
          );
        },
      );

      testWidgets('when you press Ctrl+S, and again to bring it back, '
          'then the latest message stands where it stood.', (tester) async {
        await openSearch(tester, onALongThread(), words: efforts);
        final stood = bubbleRect(tester, 'Message 40');

        await pressCtrlS(tester);
        await settle(tester);
        await pressCtrlS(tester);
        await settle(tester);

        expect(bubbleRect(tester, 'Message 40'), stood);
      });
    },
  );

  testWidgets(
    "Given Search open on the desktop at the foot of a long thread, its box holding On the picker's card, keep the efforts on one row., the system asking for no animations, "
    'when you press Ctrl+S, '
    'then one frame after, the latest message stands clear of the tab, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, onALongThread(), words: efforts);

      await pressCtrlS(tester);
      await tester.pump();

      expect(
        bubbleRect(tester, 'Message 40').bottom,
        lessThanOrEqualTo(tester.getRect(tab).top),
      );
      expect(moving(tester), isFalse);
    },
  );

  testWidgets(
    "Given Search open on the desktop scrolled up a long thread, its box holding On the picker's card, keep the efforts on one row., "
    'when you press Ctrl+S, and again to bring it back, '
    'then what you read stays where it is, each frame of both.',
    (tester) async {
      await openSearch(tester, onALongThread(), words: efforts);
      await scrollUp(tester, 900);
      final read = inView(tester);
      final stood = bubbleRect(tester, read).top;

      await pressCtrlS(tester);
      final staging = await eachFrame(
        tester,
        motionLimit,
        () => bubbleRect(tester, read).top,
      );
      await pressCtrlS(tester);
      final back = await eachFrame(
        tester,
        motionLimit,
        () => bubbleRect(tester, read).top,
      );

      expect([
        ...staging,
        ...back,
      ], everyElement(moreOrLessEquals(stood, epsilon: .5)));
    },
  );

  testWidgets(
    "Given Search open on the desktop on a long thread, On the picker's card, keep the efforts on one row. staged, scrolled up 10 px from its end, "
    'when you press Ctrl+S to bring it back, '
    'then the thread is at its end, with no button to the latest.',
    (tester) async {
      await openSearch(tester, onALongThread([efforts]));
      threadScroll(tester).jumpTo(10);
      await settle(tester);

      await pressCtrlS(tester);
      await settle(tester);

      expect(
        (up: scrolledUp(tester), button: buttonShown(tester)),
        (up: 0, button: 0),
      );
    },
  );

  testWidgets(
    "Given Design pages open, its agent's answer to your note named on the bar over its box, "
    "when another device stages On the picker's card, keep the efforts on one row. there, "
    'then the newest line stands as far above the bar as it stood.',
    (tester) async {
      final backend = AnsweredChat.backend(
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 40)),
      );
      await startWithReview(tester, backend);
      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
      await letPageSettle(tester);
      double over() =>
          tester.getRect(find.byType(AnsweredBar)).top -
          tester.getRect(find.text('Your note on Decisions page')).bottom;
      final stood = over();

      backend.stageElsewhere(AnsweredChat.chat.id, efforts);
      await deliver(tester);
      await settle(tester);

      expect(tab, findsOneWidget);
      expect(over(), moreOrLessEquals(stood, epsilon: .5));
    },
  );

  testWidgets(
    "Given Design pages open at the foot of a long thread, On the picker's card, keep the efforts on one row. staged, "
    'when its agent answers your note, '
    'then the latest message stands as far above the bar that names the answer as it stood above the tab.',
    (tester) async {
      final backend =
          AnsweredChat.backend(
              clock: Clock.fixed(DateTime(2026, 11, 6, 14, 40)),
            )
            ..write(AnsweredChat.chat.id, messages(40))
            ..stageElsewhere(AnsweredChat.chat.id, efforts);
      await startWithReview(tester, backend);
      final stood =
          tester.getRect(tab).top - bubbleRect(tester, 'Message 40').bottom;

      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
      await letPageSettle(tester);

      expect(
        tester.getRect(find.byType(AnsweredBar)).top -
            bubbleRect(tester, 'Message 40').bottom,
        moreOrLessEquals(stood, epsilon: 1),
      );
    },
  );

  testWidgets(
    "Given Design pages open scrolled up a long thread, its agent's answer to your note named on the bar over its box, "
    "when another device stages On the picker's card, keep the efforts on one row. there, "
    'then the button to the latest stands as far above the bar as it stood.',
    (tester) async {
      final backend = AnsweredChat.backend(
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 40)),
      )..write(AnsweredChat.chat.id, messages(40));
      await startWithReview(tester, backend);
      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
      await letPageSettle(tester);
      await scrollUp(tester, 900);
      final latest = find.ancestor(
        of: toTheLatest,
        matching: find.byType(JumpButton),
      );
      double over() =>
          tester.getRect(find.byType(AnsweredBar)).top -
          tester.getRect(latest).bottom;
      final stood = over();

      backend.stageElsewhere(AnsweredChat.chat.id, efforts);
      await deliver(tester);
      await settle(tester);

      expect(tab, findsOneWidget);
      expect(over(), moreOrLessEquals(stood, epsilon: .5));
    },
  );

  testWidgets(
    "Given Design pages open scrolled up a long thread, its agent's answer to your note named on the bar over its box, "
    "when another device stages On the picker's card, keep the efforts on one row. there, and discards it, "
    'then what you read stays where it is, each frame of both.',
    (tester) async {
      final backend = AnsweredChat.backend(
        clock: Clock.fixed(DateTime(2026, 11, 6, 14, 40)),
      )..write(AnsweredChat.chat.id, messages(40));
      await startWithReview(tester, backend);
      backend.replyInPageNote(PagesPage.id, 'n1', AnsweredChat.pageReply);
      await letPageSettle(tester);
      await scrollUp(tester, 900);
      final read = inView(tester);
      final stood = bubbleRect(tester, read).top;

      final draft = backend.stageElsewhere(AnsweredChat.chat.id, efforts);
      final staging = await eachFrame(
        tester,
        motionLimit,
        () => bubbleRect(tester, read).top,
      );
      backend.discardElsewhere(AnsweredChat.chat.id, draft.staged.single.id);
      final discarding = await eachFrame(
        tester,
        motionLimit,
        () => bubbleRect(tester, read).top,
      );

      expect([
        ...staging,
        ...discarding,
      ], everyElement(moreOrLessEquals(stood, epsilon: .5)));
    },
  );
}
