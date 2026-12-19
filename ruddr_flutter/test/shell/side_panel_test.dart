import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/thread.dart'
    show AgentMessage, ThreadItem;
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart'
    show BubbleView, ThreadView;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart'
    show foldShownAcross, inOption, showDecision;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

/// Where the side panel is drawn.
Rect panelOf(WidgetTester tester) => tester.getRect(find.byType(SidePanelView));

/// How wide a panel is drawn in a desktop's window, at one pixel a point:
/// its width the zoom's times, out to a whole pixel.
final drawnPanelWidth = (SideWidths.drawnPanel * Shell.zoom).roundToDouble();

/// What [finder] finds in the side panel.
Finder inPanel(Finder finder) =>
    find.descendant(of: find.byType(SidePanelView), matching: finder);

/// Where the chat's thread is drawn, across the chat.
Finder get threadOf => find.byType(ThreadView);

/// Where the window's body is drawn.
Rect bodyOf(WidgetTester tester) => tester.getRect(find.byType(WindowBody));

/// Starts the app in a desktop window [width] wide, as tall as a drawing,
/// on [frame] when given, with the card state's chats and decisions, and
/// Design pages open, [thread] in it.
Future<void> openDesignPages(
  WidgetTester tester, {
  double width = 1280,
  FakeFrame? frame,
  List<ThreadItem>? thread,
}) async {
  setWindowSize(tester, Size(width, desktopDrawing.height));
  await pumpApp(
    tester,
    backend: DecisionsPage.backend(
      threads: {DecisionsPage.designPages.id: ?thread},
    ),
    frame: frame ?? FakeFrame(),
  );
  await readDecisions(tester);
  await showChat(tester, DecisionsPage.designPages.id);
}

/// Opens P8 in the side panel, expanded when asked, and waits out what it
/// moves.
Future<void> showP8(WidgetTester tester, {bool expanded = false}) async {
  openDecision(tester, DecisionsPage.p8.id, expanded: expanded);
  await tester.pump();
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    'Given Design pages open in a window as wide as a drawing, '
    'when P8 opens in the side panel, '
    "then the panel stands at the window's right, as wide as a panel, from the window's top, the chat ending where it begins.",
    (tester) async {
      await openDesignPages(tester);

      await showP8(tester);

      final panel = panelOf(tester);
      expect(
        (
          panel.right,
          panel.width,
          panel.top,
          tester.getRect(find.byType(ChatArea)).right,
        ),
        (bodyOf(tester).right, drawnPanelWidth, bodyOf(tester).top, panel.left),
      );
    },
  );

  testWidgets(
    'Given Design pages open in a window narrower than the rail, the panel and a chat as wide need, '
    'when P8 opens in the side panel, '
    "then the panel takes the chat's place, from the rail's edge to the window's.",
    (tester) async {
      await openDesignPages(tester, width: const SideWidths().besideFrom - 1);

      await showP8(tester);

      expect(
        (panelOf(tester).left, panelOf(tester).right),
        (tester.getRect(find.byType(Rail)).right, bodyOf(tester).right),
      );
    },
  );

  testWidgets(
    'Given Design pages open in a window narrower than the panel needs beside the chat, with P8 in the side panel, '
    "when the window is clicked where the composer's field was, "
    'then the field takes no keys.',
    (tester) async {
      await openDesignPages(tester, width: const SideWidths().besideFrom - 1);
      final field = tester.getCenter(composerField);
      await showP8(tester);

      await tester.tapAt(field, kind: PointerDeviceKind.mouse);
      await tester.pump();

      expect(
        tester.widget<EditableText>(composerField).focusNode.hasFocus,
        isFalse,
      );
    },
  );

  testWidgets(
    "Given Design pages open in a window narrower than the panel needs beside the chat, its composer's field focused, "
    "when P8 opens in the side panel, in the chat's place, "
    'then the field gives up its focus.',
    (tester) async {
      await openDesignPages(tester, width: const SideWidths().besideFrom - 1);
      await tester.tap(composerField, kind: PointerDeviceKind.mouse);
      await tester.pump();

      await showP8(tester);

      expect(
        tester.widget<EditableText>(composerField).focusNode.hasFocus,
        isFalse,
      );
    },
  );

  // A319: the chat's column is centred as its thread lays out, so that a
  // panel's glide, which narrows the chat a step a frame, builds none of
  // its messages, and the column starts on a whole pixel at every width.
  testWidgets(
    "Given Design pages open in a full-HD window with its agent's message alone, the chat wider than its column beside a panel, "
    'when P8 opens in the side panel, and each frame of its glide passes, '
    'then none of its messages builds.',
    (tester) async {
      await openDesignPages(
        tester,
        width: 1920,
        thread: [
          ...DecisionsPage.designPagesCardThread.whereType<AgentMessage>(),
        ],
      );

      // A screen's frame apart, so that each step of the chat's width
      // lays it out, none skipped.
      final built = await buildsOf<BubbleView>(() async {
        openDecision(tester, DecisionsPage.p8.id);
        await eachFrame(tester, motionLimit, () {});
      });

      expect(built, 0);
    },
  );

  testWidgets(
    "Given Design pages open in a window as wide as a drawing with its agent's message alone, "
    'when P8 opens in the side panel, narrowing the chat to less than its column and its sides, '
    "then at each frame of its glide the chat's column starts on a whole pixel, centred in the chat.",
    (tester) async {
      await openDesignPages(
        tester,
        thread: [
          ...DecisionsPage.designPagesCardThread.whereType<AgentMessage>(),
        ],
      );

      openDecision(tester, DecisionsPage.p8.id);
      final frames = await eachFrame(tester, motionLimit, () {
        final chat = tester.getRect(threadOf);
        final column = tester.getRect(find.byType(BubbleView));
        final room = (column.left - chat.left, chat.right - column.right);
        return (
          whole: column.left == column.left.roundToDouble(),
          centred: (room.$1 - room.$2).abs() <= 1,
        );
      });

      expect(frames, everyElement((whole: true, centred: true)));
    },
  );

  testWidgets('Given P8 in the side panel beside Design pages, '
      'when Retry fix opens, then Design pages again, '
      'then the panel shows P8 again.', (tester) async {
    await openDesignPages(tester);
    await showP8(tester);

    await showChat(tester, ChatState.retryFix.id);
    await showChat(tester, DecisionsPage.designPages.id);

    expect(
      find.byWidgetPredicate(
        (widget) => widget is DecisionPane && widget.id == DecisionsPage.p8.id,
      ),
      findsOneWidget,
    );
  });

  testWidgets('Given P8 in the side panel, '
      'when it shows, '
      "then its head names kestrel and Design pages, P8's project and chat.", (
    tester,
  ) async {
    await openDesignPages(tester);

    await showP8(tester);

    expect(find.text('kestrel · Design pages'), findsOneWidget);
  });

  testWidgets(
    'Given P8 in the side panel, '
    'when its ✕ is clicked, '
    "then within motion.md's limit the panel is gone and the chat has the window's width again.",
    (tester) async {
      await openDesignPages(tester);
      await showP8(tester);

      await tester.tap(find.bySemanticsLabel('Close the panel'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          find.byType(SidePanelView).evaluate().length,
          tester.getRect(find.byType(ChatArea)).right,
        ),
        (0, bodyOf(tester).right),
      );
    },
  );

  testWidgets('Given P8 in the side panel, '
      'when Expand is clicked, '
      'then the panel covers the whole window, the rail too.', (tester) async {
    await openDesignPages(tester);
    await showP8(tester);

    await tester.tap(find.bySemanticsLabel('Expand'));
    await tester.pump();
    await settle(tester);

    expect(panelOf(tester), bodyOf(tester));
  });

  testWidgets(
    'Given P8 expanded over the window, '
    'when Collapse is clicked, '
    "then the panel stands at the window's right again, as wide as a panel.",
    (tester) async {
      await openDesignPages(tester);
      await showP8(tester, expanded: true);

      await tester.tap(find.bySemanticsLabel('Collapse'));
      await tester.pump();
      await settle(tester);

      expect(
        (panelOf(tester).right, panelOf(tester).width),
        (bodyOf(tester).right, drawnPanelWidth),
      );
    },
  );

  testWidgets('Given Design pages open, '
      'when P8 opens in the side panel, '
      "then midway the panel is sliding in from the window's right.", (
    tester,
  ) async {
    await openDesignPages(tester);
    final right = bodyOf(tester).right;

    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();
    await tester.pump(midMotion);

    expect(
      panelOf(tester).left,
      inExclusiveRange(right - drawnPanelWidth, right),
    );
  });

  testWidgets('Given Design pages open, '
      'when P8 opens in the side panel, '
      "then within motion.md's limit it stands in its place.", (tester) async {
    await openDesignPages(tester);

    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(
      (panelOf(tester).right, panelOf(tester).width),
      (bodyOf(tester).right, drawnPanelWidth),
    );
  });

  testWidgets('Given P8 in the side panel, '
      'when its ✕ is clicked, '
      "then midway the panel is sliding out to the window's right.", (
    tester,
  ) async {
    await openDesignPages(tester);
    await showP8(tester);
    final right = bodyOf(tester).right;

    await tester.tap(find.bySemanticsLabel('Close the panel'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(
      panelOf(tester).left,
      inExclusiveRange(right - drawnPanelWidth, right),
    );
  });

  testWidgets('Given P8 in the side panel, '
      'when Expand is clicked, '
      'then midway the panel is growing from its place to the window.', (
    tester,
  ) async {
    await openDesignPages(tester);
    await showP8(tester);

    await tester.tap(find.bySemanticsLabel('Expand'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(
      panelOf(tester).width,
      inExclusiveRange(SideWidths.drawnPanel, bodyOf(tester).width),
    );
  });

  testWidgets('Given P8 expanded over the window, '
      'when Collapse is clicked, '
      'then midway the panel is shrinking from the window to its place.', (
    tester,
  ) async {
    await openDesignPages(tester);
    await showP8(tester, expanded: true);

    await tester.tap(find.bySemanticsLabel('Collapse'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(
      panelOf(tester).width,
      inExclusiveRange(SideWidths.drawnPanel, bodyOf(tester).width),
    );
  });

  testWidgets('Given P8 expanded over the window, '
      'when its ✕ is clicked, '
      "then midway the panel is sliding out whole, as wide as the window.", (
    tester,
  ) async {
    await openDesignPages(tester);
    await showP8(tester, expanded: true);
    final body = bodyOf(tester);

    await tester.tap(find.bySemanticsLabel('Close the panel'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(panelOf(tester).width, body.width);
    expect(panelOf(tester).left, inExclusiveRange(body.left, body.right));
  });

  testWidgets(
    'Given P8 expanded over the window, '
    'when its ✕ is clicked, '
    "then within motion.md's limit the panel is gone and the chat has the window's width again.",
    (tester) async {
      await openDesignPages(tester);
      await showP8(tester, expanded: true);

      await tester.tap(find.bySemanticsLabel('Close the panel'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(find.byType(SidePanelView), findsNothing);
      expect(tester.getRect(find.byType(ChatArea)).right, bodyOf(tester).right);
    },
  );

  testWidgets('Given P8 expanded over the window, then closed, '
      'when P3 opens in the side panel, '
      "then it stands docked at the window's right, as wide as a panel.", (
    tester,
  ) async {
    await openDesignPages(tester);
    await showP8(tester, expanded: true);
    await tester.tap(find.bySemanticsLabel('Close the panel'));
    await tester.pump();
    await settle(tester);

    openDecision(tester, DecisionsPage.p3.id);
    await tester.pump();
    await settle(tester);

    expect(
      (panelOf(tester).right, panelOf(tester).width),
      (bodyOf(tester).right, drawnPanelWidth),
    );
  });

  testWidgets('Given P8 expanded over the window, then closed, '
      'when P8 opens expanded again, '
      'then the panel covers the whole window again.', (tester) async {
    await openDesignPages(tester);
    await showP8(tester, expanded: true);
    await tester.tap(find.bySemanticsLabel('Close the panel'));
    await tester.pump();
    await settle(tester);

    await showP8(tester, expanded: true);

    expect(panelOf(tester), bodyOf(tester));
  });

  testWidgets("Given P8 expanded over the window, its thread's column open, "
      'when its ✕ is clicked, '
      "then midway the thread's column still shows whole.", (tester) async {
    await showDecision(
      tester,
      DecisionsPage.backend(
        views: {DecisionsPage.p8.id: DecisionsPage.p8Thread},
      ),
      DecisionsPage.p8.id,
      expanded: true,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(DecisionPane),
        matching: find.widgetWithText(Button, 'Thread · 2'),
      ),
    );
    await settle(tester);
    final thread = find.descendant(
      of: find.byType(DecisionPane),
      matching: find.byType(DecisionThread),
    );
    final whole = foldShownAcross(tester, thread);

    await tester.tap(find.bySemanticsLabel('Close the panel'));
    await tester.pump();
    await tester.pump(midMotion);

    expect(foldShownAcross(tester, thread), whole);
  });

  testWidgets(
    'Given P8 at v2 in the side panel, A marked changed since the v1 you had seen, '
    'when its ✕ is clicked, '
    'then midway A is still marked changed.',
    (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(
            DecisionsPage.p8.copyWith(latestVersion: 2, seenVersion: 1),
          ),
          views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
        ),
        DecisionsPage.p8.id,
      );

      await tester.tap(find.bySemanticsLabel('Close the panel'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, inOption('A. Docked, with Expand', 'changed')),
        1,
      );
    },
  );

  testWidgets('Given P8 in the side panel, '
      'when P3 opens there, '
      'then midway P8 is fading out as P3 fades in.', (tester) async {
    await openDesignPages(tester);
    await showP8(tester);

    openDecision(tester, DecisionsPage.p3.id);
    await tester.pump();
    await tester.pump(midMotion);

    expect(
      [
        opacityOf(tester, inPanel(find.text(DecisionsPage.p8Question))),
        opacityOf(tester, inPanel(find.text(DecisionsPage.p3Question))),
      ],
      [inExclusiveRange(0, 1), inExclusiveRange(0, 1)],
    );
  });

  testWidgets('Given reduced motion, with Design pages open, '
      'when P8 opens in the side panel, '
      'then one frame puts the panel in its place, with nothing moving.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await openDesignPages(tester);

    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();

    expect(
      (panelOf(tester).right, panelOf(tester).width),
      (bodyOf(tester).right, drawnPanelWidth),
    );
    expect(tester.hasRunningAnimations, isFalse);
  });
}
