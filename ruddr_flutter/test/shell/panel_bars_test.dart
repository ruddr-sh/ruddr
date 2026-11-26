import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/state_strip.dart';

import '../support/app.dart';
import '../support/captures.dart' show desktopWithCodeRoom;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/quiet_fixtures.dart';
import 'side_panel_test.dart' show showP8;
import 'window_bar_test.dart' show headerRowOf, panelHeadOf;

// L99: the side panel's head and the bar under it level with the chat's
// header and its state beside them (the owner, 2026-11-13: "align these top
// bars").

/// Starts the app in a desktop window the Code door's room wider than a
/// drawing, where Design pages' head keeps one line beside the side panel
/// ([desktopWithCodeRoom]), with Design pages open, each chat's state as
/// [states] has it.
Future<void> openDesignPagesWith(
  WidgetTester tester, {
  required Map<ChatId, StateView> states,
}) => startWithPage(
  tester,
  HerdrPages.backend(states: states),
  FakePageWeb(),
  frame: FakeFrame(),
  size: desktopWithCodeRoom,
);

/// The chat's state under its header.
Rect stripOf(WidgetTester tester) => tester.getRect(
  find.descendant(of: find.byType(ChatArea), matching: find.byType(StateStrip)),
);

/// The bar under the side panel's head: its page's or its decision's.
Rect panelBarOf(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: find.byType(SidePanelView),
    matching: find.byType(PanelBar),
  ),
);

void main() {
  group('Given Where things stand open in the side panel beside Design '
      'pages, which has no state yet,', () {
    testWidgets("when Design pages' state comes, "
        "then midway the page's bar stands between where it stood and where "
        'it comes to rest.', (tester) async {
      final backend = HerdrPages.backend(states: const {});
      await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
      await openPageIn(tester, id: HerdrPages.state.id);
      final stood = panelBarOf(tester).bottom;

      backend.tellState(PagesPage.chat.id, QuietPage.atRest);
      await deliver(tester);
      await tester.pump(midMotion);
      final midway = panelBarOf(tester).bottom;
      await settle(tester);
      final rests = panelBarOf(tester).bottom;

      expect(midway, inExclusiveRange(rests, stood));
    });

    testWidgets("when Design pages' state comes, "
        "then the page's bar comes to rest within motion.md's limit.", (
      tester,
    ) async {
      final backend = HerdrPages.backend(states: const {});
      await startWithPage(tester, backend, FakePageWeb(), frame: FakeFrame());
      await openPageIn(tester, id: HerdrPages.state.id);

      backend.tellState(PagesPage.chat.id, QuietPage.atRest);
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
    });
  });

  group('Given Design pages in a desktop window, '
      'its state showing under its header,', () {
    testWidgets("when Where things stand opens under the side panel's Pages, "
        "then the panel's head ends on the line the chat's header ends on.", (
      tester,
    ) async {
      await openDesignPagesWith(
        tester,
        states: {PagesPage.chat.id: QuietPage.atRest},
      );

      await openPageIn(tester, id: HerdrPages.state.id);

      expect(panelHeadOf(tester).bottom, headerRowOf(tester).bottom);
    });

    testWidgets("when Where things stand opens under the side panel's Pages, "
        "then the page's bar ends on the line the chat's state ends on.", (
      tester,
    ) async {
      await openDesignPagesWith(
        tester,
        states: {PagesPage.chat.id: QuietPage.atRest},
      );

      await openPageIn(tester, id: HerdrPages.state.id);

      expect(panelBarOf(tester).bottom, stripOf(tester).bottom);
    });

    testWidgets("when P8 opens under the side panel's Decisions, "
        "then the panel's head ends on the line the chat's header ends on.", (
      tester,
    ) async {
      await openDesignPagesWith(
        tester,
        states: {PagesPage.chat.id: QuietPage.atRest},
      );

      await showP8(tester);

      expect(panelHeadOf(tester).bottom, headerRowOf(tester).bottom);
    });

    testWidgets("when P8 opens under the side panel's Decisions, "
        "then the decision's head ends on the line the chat's state ends on.", (
      tester,
    ) async {
      await openDesignPagesWith(
        tester,
        states: {PagesPage.chat.id: QuietPage.atRest},
      );

      await showP8(tester);

      expect(panelBarOf(tester).bottom, stripOf(tester).bottom);
    });

    testWidgets('when Where things stand opens with the window, '
        "then the page's bar keeps its own height, not the state's.", (
      tester,
    ) async {
      await openDesignPagesWith(
        tester,
        states: {PagesPage.chat.id: QuietPage.atRest},
      );

      await openPageExpanded(tester, id: HerdrPages.state.id);

      expect(panelBarOf(tester).height, isNot(stripOf(tester).height));
    });
  });

  group('Given Design pages in a desktop window, with no state,', () {
    testWidgets("when Where things stand opens under the side panel's Pages, "
        "then the panel's head ends on the line the chat's header ends on.", (
      tester,
    ) async {
      await openDesignPagesWith(tester, states: const {});

      await openPageIn(tester, id: HerdrPages.state.id);

      expect(panelHeadOf(tester).bottom, headerRowOf(tester).bottom);
    });

    testWidgets("when Where things stand opens under the side panel's Pages, "
        "then the page's bar keeps its own height, not a state's.", (
      tester,
    ) async {
      await openDesignPagesWith(tester, states: const {});

      await openPageIn(tester, id: HerdrPages.state.id);

      expect(panelBarOf(tester).height, isNot(StateStrip.height));
    });

    testWidgets("when P8 opens under the side panel's Decisions, "
        "then the panel's head ends on the line the chat's header ends on.", (
      tester,
    ) async {
      await openDesignPagesWith(tester, states: const {});

      await showP8(tester);

      expect(panelHeadOf(tester).bottom, headerRowOf(tester).bottom);
    });

    testWidgets("when P8 opens under the side panel's Decisions, "
        "then the decision's head keeps its own height, not a state's.", (
      tester,
    ) async {
      await openDesignPagesWith(tester, states: const {});

      await showP8(tester);

      expect(panelBarOf(tester).height, isNot(StateStrip.height));
    });
  });
}
