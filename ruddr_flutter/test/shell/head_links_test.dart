import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/decision_history.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/page_card.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/thread_landing.dart';
import 'package:ruddr_flutter/src/widgets/head_link.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone_decision.dart';
import '../support/steps_history.dart';
import '../support/system.dart';
import 'let_go_test.dart' show dragTheThumb;
import 'scrollbar_test.dart' show daysOfMessages, mapOf, takeTheThumb;

// A thing's head carries its links (navigation.md; design page 14, rule
// 8): a decision's code and topic go back to its card in the chat, ringed,
// its version opens its history, and Built in goes down to its commits; a
// page's title goes back to the card that brought it.

/// Your messages to Design pages, `Message 1` to `Message 60`, after the
/// card they follow: more than a page of 50, so that the card is on the
/// page before the newest.
final _sixtyAfter = [
  for (var n = 1; n <= 60; n++)
    YourMessage(
      id: 'm$n',
      at: DateTime(2026, 11, 6, 14, 32 + n ~/ 30, n % 30),
      text: 'Message $n',
    ),
];

/// The card state's backend, Design pages' thread P8's card and then
/// sixty messages, with Search's built P2 among the decisions.
FakeBackend _p8FarUp() => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
  threads: {
    DecisionsPage.designPages.id: [DecisionsPage.p8Card, ..._sixtyAfter],
  },
);

/// Starts the app as a desktop drawing, [size] big, on [backend], and shows
/// [chat], its decisions read.
Future<void> _startIn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat, {
  Size size = desktopDrawing,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(tester, backend: backend);
  await readDecisions(tester);
  await showChat(tester, chat);
}

/// Opens decision [id] in the side panel, as its row does, and lets it
/// slide in.
Future<void> _open(WidgetTester tester, DecisionId id) async {
  openDecision(tester, id);
  await settle(tester);
}

/// What the window holds, as its providers say.
ProviderContainer _app(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(RuddrApp)));

/// Clicks [link], and lets the thread read back to the card and land.
Future<void> _follow(WidgetTester tester, Finder link) async {
  await tester.tap(link);
  for (var page = 0; page < 3; page++) {
    await deliver(tester);
  }
  await settle(tester);
}

/// The decision's code in its head in the side panel, [code].
Finder _codeInHead(String code) =>
    find.descendant(of: find.byType(DecisionHeader), matching: find.text(code));

/// The card [card] finds in the thread, where you can click it: in view
/// and uncovered.
Finder _shown(Finder card) => card.hitTestable();

/// How opaque [card]'s ring is drawn.
double _ringOf(WidgetTester tester, Finder card) => opacityOf(
  tester,
  find.descendant(
    of: find.descendant(of: card, matching: find.byKey(CardRing.ring)),
    matching: find.byType(DecoratedBox),
  ),
);

final _p8Card = find.byType(DecisionCardView);
final _pageCard = find.byType(PageCardView);

void main() {
  group('Given Design pages, P8\'s card on the page before its newest, '
      'P8 open beside the chat,', () {
    testWidgets('when you click P8\'s code in its head, '
        'then P8\'s card is in view in the thread.', (tester) async {
      await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
      await _open(tester, DecisionsPage.p8.id);

      await _follow(tester, _codeInHead('P8'));

      expect(_shown(_p8Card), findsOneWidget);
    });

    testWidgets('when you click P8\'s code in its head, '
        'then P8\'s card is ringed.', (tester) async {
      await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
      await _open(tester, DecisionsPage.p8.id);

      await _follow(tester, _codeInHead('P8'));

      expect(_ringOf(tester, _p8Card), 1);
    });

    testWidgets('when you click P8\'s code and then open Search\'s '
        'decision in the panel, '
        'then P8\'s card is no longer ringed.', (tester) async {
      await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
      await _open(tester, DecisionsPage.p8.id);
      await _follow(tester, _codeInHead('P8'));

      await _open(tester, DecisionsPage.search.id);

      expect(_ringOf(tester, _p8Card), 0);
    });

    testWidgets('when you click P8\'s code and then open Search\'s '
        'decision in the panel, '
        'then P8\'s ring fades as it goes.', (tester) async {
      await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
      await _open(tester, DecisionsPage.p8.id);
      await _follow(tester, _codeInHead('P8'));

      openDecision(tester, DecisionsPage.search.id);
      await tester.pump();
      await tester.pump(midMotion);

      expect(_ringOf(tester, _p8Card), inExclusiveRange(0, 1));
    });

    testWidgets('when you click P8\'s code and then open Search\'s '
        'decision in the panel, '
        'then P8\'s ring has gone within motion\'s limit.', (tester) async {
      await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
      await _open(tester, DecisionsPage.p8.id);
      await _follow(tester, _codeInHead('P8'));

      openDecision(tester, DecisionsPage.search.id);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(_ringOf(tester, _p8Card), 0);
    });

    testWidgets('when you click P8\'s version in its head, '
        'then the panel shows P8\'s history.', (tester) async {
      await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
      await _open(tester, DecisionsPage.p8.id);

      await tester.tap(
        find.descendant(
          of: find.byType(DecisionHeader),
          matching: find.text('v1'),
        ),
      );
      await settle(tester);

      expect(find.byType(DecisionHistory), findsOneWidget);
    });
  });

  testWidgets(
    "Given Design pages' 3,000 messages read fifty a page, P8's card among the newest, P8 open beside the chat, the thread's thumb let go further up at messages on their way, "
    "when you click P8's code in its head and they come, "
    "then P8's card is in view in the thread.",
    (tester) async {
      final chat = DecisionsPage.designPages.id;
      final messages = daysOfMessages(100, perDay: 30);
      final after = messages.indexWhere(
        (each) => each.at.isAfter(DecisionsPage.p8Card.at),
      );
      final items = [...messages]..insert(after, DecisionsPage.p8Card);
      final backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
        threads: {chat: items},
      )..chatMaps[chat] = mapOf(items);
      await _startIn(tester, backend, chat);
      await _open(tester, DecisionsPage.p8.id);
      final come = Completer<void>();
      final mouse = await takeTheThumb(tester);
      await dragTheThumb(tester, mouse, share: .45);
      backend.threadReadsWait[chat] = come.future;
      await mouse.up();
      await tester.pump();
      await mouse.removePointer();

      await tester.tap(_codeInHead('P8'));
      await tester.pump();
      come.complete();
      await deliver(tester);
      await settle(tester);

      expect(_shown(_p8Card), findsOneWidget);
    },
  );

  group(
    "Given Design pages, P8's card after its first of ten turns of 1,331 steps, its history read twelve pieces a page, P8 open beside the chat,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
          threads: {
            DecisionsPage.designPages.id: stepsTurns(
              10,
              cardAfter: 1,
              card: (at) => DecisionCard(
                id: DecisionsPage.p8Card.id,
                at: at,
                decision: DecisionsPage.p8.id,
              ),
            ),
          },
        )..historyPieces = 12;
      });

      testWidgets('when you click P8\'s code in its head, '
          'then P8\'s card is in view in the thread (S598).', (tester) async {
        await _startIn(tester, backend, DecisionsPage.designPages.id);
        await _open(tester, DecisionsPage.p8.id);

        await _follow(tester, _codeInHead('P8'));

        expect(_shown(_p8Card), findsOneWidget);
      });

      testWidgets(
        'when you click P8\'s code in its head, '
        'then the thread reads back to it in three pages, each by pieces, where pages of fifty would take some 240 (S598).',
        (tester) async {
          await _startIn(tester, backend, DecisionsPage.designPages.id);
          await _open(tester, DecisionsPage.p8.id);

          await _follow(tester, _codeInHead('P8'));

          expect(
            [
              for (final asked
                  in backend.historyAsked[DecisionsPage.designPages.id]!)
                asked.pieces,
            ],
            [true, true, true],
          );
        },
      );
    },
  );

  testWidgets('Given the system\'s animations off, Design pages, P8\'s card '
      'on the page before its newest, P8 open beside the chat, '
      'when you click P8\'s code and then open Search\'s decision in the '
      'panel, '
      'then P8\'s ring has gone in one frame.', (tester) async {
    setReducedMotion(tester);
    await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
    await _open(tester, DecisionsPage.p8.id);
    await _follow(tester, _codeInHead('P8'));

    openDecision(tester, DecisionsPage.search.id);
    await tester.pump();

    expect(_ringOf(tester, _p8Card), 0);
  });

  group('Given Search open, Design pages\' P8 open in Search\'s panel, '
      'its card on the page before its newest,', () {
    testWidgets('when you click P8\'s code in its head, '
        'then Design pages opens.', (tester) async {
      await _startIn(tester, _p8FarUp(), ChatState.search.id);
      await _open(tester, DecisionsPage.p8.id);

      await _follow(tester, _codeInHead('P8'));

      expect(
        _app(tester).read(openChatIdProvider),
        DecisionsPage.designPages.id,
      );
    });

    testWidgets('when you click P8\'s code in its head, '
        'then P8\'s card is in view in Design pages\' thread, ringed.', (
      tester,
    ) async {
      await _startIn(tester, _p8FarUp(), ChatState.search.id);
      await _open(tester, DecisionsPage.p8.id);

      await _follow(tester, _codeInHead('P8'));

      expect(
        (_shown(_p8Card).evaluate().length, _ringOf(tester, _p8Card)),
        (1, 1),
      );
    });
  });

  testWidgets('Given P8 open over the whole window, its card on the page '
      'before Design pages\' newest, '
      'when you click its code in its head, '
      'then P8\'s card is in view beside the panel.', (tester) async {
    await _startIn(tester, _p8FarUp(), DecisionsPage.designPages.id);
    openDecision(tester, DecisionsPage.p8.id, expanded: true);
    await settle(tester);

    await _follow(tester, _codeInHead('P8'));

    expect(_shown(_p8Card), findsOneWidget);
  });

  testWidgets('Given a window too narrow for the panel beside the chat, '
      'P8 docked in Design pages\' place, its card on the page before the '
      'newest, '
      'when you click its code in its head, '
      'then P8\'s card is in view in the thread.', (tester) async {
    await _startIn(
      tester,
      _p8FarUp(),
      DecisionsPage.designPages.id,
      size: halfScreenWindow,
    );
    await _open(tester, DecisionsPage.p8.id);

    await _follow(tester, _codeInHead('P8'));

    expect(_shown(_p8Card), findsOneWidget);
  });

  group('Given Search\'s P2, built by three commits, newest e2a7c13,', () {
    testWidgets('when it opens beside Search, '
        'then its head says it was built in e2a7c13.', (tester) async {
      await _startIn(tester, _p8FarUp(), ChatState.search.id);

      await _open(tester, DecisionsPage.rows.id);

      expect(
        find.descendant(
          of: find.byType(DecisionHeader),
          matching: find.text('Built in e2a7c13'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when you click Built in in its head, '
        'then its commits are in view in the panel.', (tester) async {
      await _startIn(tester, _p8FarUp(), ChatState.search.id);
      await _open(tester, DecisionsPage.rows.id);

      await tester.tap(find.text('Built in e2a7c13'));
      await settle(tester);

      expect(find.text('COMMITS').hitTestable(), findsOneWidget);
    });
  });

  group('Given the decisions page beside Design pages, its card on the page '
      'before the newest,', () {
    testWidgets('when you click the page\'s title in the panel\'s head, '
        'then its card is in view in the thread.', (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(lines: _sixtyAfter), web);
      await openPageIn(tester);

      await _follow(tester, inLiveHead(find.byType(HeadLink)));

      expect(_shown(_pageCard), findsOneWidget);
    });

    testWidgets('when you click the page\'s title in the panel\'s head, '
        'then its card is ringed.', (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(lines: _sixtyAfter), web);
      await openPageIn(tester);

      await _follow(tester, inLiveHead(find.byType(HeadLink)));

      expect(_ringOf(tester, _pageCard), 1);
    });
  });

  testWidgets('Given P8 on its own screen on the phone, over Home, its card '
      'on the page before Design pages\' newest, '
      'when you tap its code and topic, '
      'then Design pages\' thread shows P8\'s card, ringed.', (tester) async {
    await showPhoneDecision(tester, _p8FarUp(), DecisionsPage.p8.id);

    await _follow(
      tester,
      find.descendant(
        of: find.byType(DecisionScreen),
        matching: find.byWidgetPredicate(
          (each) => each is HeadLink && each.label == 'Where it was asked',
        ),
      ),
    );

    expect(
      (_shown(_p8Card).evaluate().length, _ringOf(tester, _p8Card)),
      (1, 1),
    );
  });

  testWidgets('Given the decisions page over Design pages on the phone, its '
      'card on the page before the newest, '
      'when you tap the page\'s title, '
      'then Design pages\' thread shows its card, ringed.', (tester) async {
    final web = FakePageWeb();
    await startPhoneWithPage(
      tester,
      PagesPage.backend(lines: _sixtyAfter),
      web,
    );
    await showChat(tester, PagesPage.chat.id);
    await openPageIn(tester);

    await _follow(
      tester,
      find.descendant(
        of: find.byType(PagePane),
        matching: find.byType(HeadLink),
      ),
    );

    expect(
      (_shown(_pageCard).evaluate().length, _ringOf(tester, _pageCard)),
      (1, 1),
    );
  });
}
