import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart' show TooltipVisibility;
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/widgets/quiet_scrollbar.dart';

import '../support/app.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/selection.dart' show paragraphOf;
import 'page_docked_test.dart' show n4Docked;
import 'page_margin_test.dart' show onScreen, twoNotesBackend, webWith;
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

// A page beside its margin (the owner, 2026-11-12: "Scroll on the margin
// panel that holds threads should work too. Put the scrollbar to the right
// of the margin panel instead of between it and the page." "The divider
// between chat and pages must be resizable as well. Same for the divider
// that will replace the scrollbar between the page and the margin threads
// panel."; L95): the line between the page and its margin shares the
// width between them as the side panel's lines do, the line between the
// chat and the panel drags with the margin beside the page, the wheel over
// the margin turns the page's own wheel (L371), and the page's one
// scrollbar is the app's, at the margin's end.

/// Where the line between the page and its margin is, halfway down it.
Offset marginLineOf(WidgetTester tester) {
  final margin = tester.getRect(theMargin);
  return Offset(margin.left, margin.center.dy);
}

/// A spot in the margin with no card on it: near its foot.
Offset marginFootOf(WidgetTester tester) {
  final margin = tester.getRect(theMargin);
  return Offset(margin.center.dx, margin.bottom - 20);
}

/// How wide [width] points are drawn, at one pixel a point.
double drawn(double width) => width * Shell.zoom;

/// How wide the margin and the page's pane are at each frame, a screen's
/// frame apart, until the motion's limit has gone by.
Future<List<({double margin, double pane})>> marginFrames(
  WidgetTester tester,
) async {
  const frame = Duration(milliseconds: 16);
  final frames = <({double margin, double pane})>[];
  for (var gone = Duration.zero; gone <= motionLimit; gone += frame) {
    await tester.pump(frame);
    frames.add((
      margin: tester.getRect(theMargin).width,
      pane: tester.getRect(find.byType(PagePane)).width,
    ));
  }
  return frames;
}

/// As wide as the margin is drawn, or as leaves the page its least in a
/// pane [pane] wide, whichever is less, but never under its own least.
Matcher besideItsPage(double pane) => moreOrLessEquals(
  math.max(
    drawn(SideWidths.marginLeast),
    math.min(drawn(SideWidths.drawnMargin), pane - drawn(SideWidths.pageLeast)),
  ),
  epsilon: 1e-6,
);

/// The page's scrollbar beside its margin.
Finder get marginBar => inPage(find.byType(QuietScrollbar));

/// Turns a mouse's wheel at [at] by [by], as Flutter's embedder makes a
/// notch of it.
Future<void> turnWheel(WidgetTester tester, Offset at, double by) async {
  final mouse = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(mouse.hover(at));
  await tester.sendEventToBinding(mouse.scroll(Offset(0, by)));
  await tester.pump();
}

void main() {
  readsSemantics();

  group('Given v1 docked beside the chat in a full-HD desktop window, P9 '
      'and your two open notes, its threads beside it,', () {
    late FakePageWeb web;
    late FakeFrame frame;

    setUp(() {
      web = webWith(n4: n4Docked);
      frame = FakeFrame();
    });

    Future<void> showThreads(WidgetTester tester) async {
      await startWithPage(
        tester,
        twoNotesBackend(),
        web,
        frame: frame,
        size: wideWindow,
      );
      await openPageIn(tester);
      await openThreads(tester);
    }

    testWidgets('when the line between the chat and the panel is dragged '
        '200 px left, '
        'then the panel is 200 px wider.', (tester) async {
      await showThreads(tester);
      final before = tester.getRect(find.byType(PagePane)).width;

      await dragMouse(tester, panelLineOf(tester), -200);
      await letPageSettle(tester);

      expect(
        tester.getRect(find.byType(PagePane)).width,
        moreOrLessEquals(before + 200, epsilon: 1),
      );
    });

    testWidgets('when the line between the chat and the panel is dragged '
        '200 px left, '
        'then the margin is as wide as it is drawn, and the page takes the '
        'rest.', (tester) async {
      await showThreads(tester);

      await dragMouse(tester, panelLineOf(tester), -200);
      await letPageSettle(tester);

      expect(
        tester.getRect(theMargin).width,
        moreOrLessEquals(drawn(SideWidths.drawnMargin), epsilon: 1),
      );
      expect(
        tester.getRect(thePage).right,
        moreOrLessEquals(tester.getRect(theMargin).left),
      );
    });

    testWidgets('when the line between the page and its margin is dragged '
        '20 px right, '
        'then the margin is 20 px narrower, and the page 20 px wider.', (
      tester,
    ) async {
      await showThreads(tester);
      final margin = tester.getRect(theMargin).width;
      final page = tester.getRect(thePage).width;

      await dragMouse(tester, marginLineOf(tester), 20);

      expect(
        tester.getRect(theMargin).width,
        moreOrLessEquals(margin - 20, epsilon: 1e-6),
      );
      expect(
        tester.getRect(thePage).width,
        moreOrLessEquals(page + 20, epsilon: 1e-6),
      );
    });

    testWidgets('when the line between the page and its margin is dragged '
        '300 px right, '
        'then the margin stops at its least.', (tester) async {
      await showThreads(tester);

      await dragMouse(tester, marginLineOf(tester), 300);

      expect(
        tester.getRect(theMargin).width,
        moreOrLessEquals(drawn(SideWidths.marginLeast)),
      );
    });

    testWidgets('when the line between the page and its margin is dragged '
        '300 px left, '
        'then the margin stops where the page keeps its least.', (
      tester,
    ) async {
      await showThreads(tester);

      await dragMouse(tester, marginLineOf(tester), -300);

      expect(
        tester.getRect(thePage).width,
        moreOrLessEquals(drawn(SideWidths.pageLeast)),
      );
    });

    testWidgets('when the line between the page and its margin is dragged '
        '20 px right, '
        'then the window keeps the margin as wide as it was left.', (
      tester,
    ) async {
      await showThreads(tester);

      await dragMouse(tester, marginLineOf(tester), 20);

      expect(
        frame.sideWidths.margin,
        moreOrLessEquals(tester.getSize(theMargin).width),
      );
    });

    testWidgets('when the line between the page and its margin is dragged '
        '20 px right and double-clicked, '
        'then within the motion limit the margin is as wide as it stood, '
        'as wide as it is drawn as far as the panel lets it.', (tester) async {
      await showThreads(tester);
      final stood = tester.getRect(theMargin).width;

      await dragMouse(tester, marginLineOf(tester), 20);
      await doubleClickAt(tester, marginLineOf(tester));
      await letPageSettle(tester);

      expect(tester.getRect(theMargin).width, moreOrLessEquals(stood));
    });

    testWidgets(
      'when the wheel turns a notch down over the margin, '
      "then the page's view is handed that notch at the page's edge beside the margin, level with the pointer, as its own wheel turns (L371).",
      (tester) async {
        await showThreads(tester);
        final pointer = marginFootOf(tester);

        await turnWheel(tester, pointer, 40);

        final page = tester.getRect(thePage);
        final turned = web.shown.wheels.single;
        // Where it was handed, in the window: the view's points from the
        // page's top left, drawn at the app's zoom, the page's last point.
        final at = page.topLeft + turned.at * Shell.zoom;
        expect(
          (
            notch: turned.scrollDelta,
            ratio: turned.ratio,
            onThePage: (at.dx - (page.right - Shell.zoom)).abs() < 1e-3,
            level: (at.dy - pointer.dy).abs() < 1e-3,
            glided: web.shown.scrolledDown.length,
          ),
          (
            notch: const Offset(0, 40),
            ratio: tester.view.devicePixelRatio,
            onThePage: true,
            level: true,
            glided: 0,
          ),
        );
      },
    );

    testWidgets("when a touchpad's fingers move 30 px up over the margin, "
        'then the page follows them at once, as far down.', (tester) async {
      await showThreads(tester);
      final pad = TestPointer(2, PointerDeviceKind.trackpad);
      final at = marginFootOf(tester);

      await tester.sendEventToBinding(pad.panZoomStart(at));
      await tester.sendEventToBinding(
        pad.panZoomUpdate(at, pan: const Offset(0, -30)),
      );
      await tester.sendEventToBinding(pad.panZoomEnd());
      await tester.pump();

      // How far down the window a pixel of the page's own is drawn.
      final pixel = onScreen(tester, const Rect.fromLTWH(0, 0, 1, 1)).height;
      final scrolled = web.shown.scrolledDown.single;
      expect(scrolled.by, moreOrLessEquals(30 / pixel));
      expect(scrolled.glides, isFalse);
    });
  });

  group('Given v1 docked beside the chat in a full-HD desktop window, three '
      'windows tall, P9 and your two open notes,', () {
    late FakePageWeb web;

    setUp(() => web = webWith(n4: n4Docked));

    Future<void> showTall(WidgetTester tester) async {
      await startWithPage(
        tester,
        twoNotesBackend(),
        web,
        frame: FakeFrame(),
        size: wideWindow,
      );
      await openPageIn(tester);
      web.shown.height = 3 * web.shown.sizes.last.height;
    }

    testWidgets('when Threads is clicked, '
        "then the page's scrollbar stands at the margin's end.", (
      tester,
    ) async {
      await showTall(tester);

      await openThreads(tester);

      expect(marginBar, findsOneWidget);
      expect(
        tester.getRect(marginBar).right,
        moreOrLessEquals(tester.getRect(theMargin).right),
      );
    });

    testWidgets('when Threads is clicked, '
        'then the page hides its own scrollbar.', (tester) async {
      await showTall(tester);

      await openThreads(tester);

      expect(web.shown.ownBars, [false]);
    });

    testWidgets('when Threads is clicked twice, '
        'then the page shows its own scrollbar again.', (tester) async {
      await showTall(tester);

      await openThreads(tester);
      await openThreads(tester);

      expect(web.shown.ownBars, [false, true]);
    });

    testWidgets('when Threads is clicked and the page scrolls a window '
        'down, '
        "then the margin's scrollbar stands as far down.", (tester) async {
      await showTall(tester);
      await openThreads(tester);

      web.shown.scrollBy(web.shown.sizes.last.height);
      await letPageSettle(tester);

      final bar = tester.widget<QuietScrollbar>(marginBar).controller;
      // As far as the window draws the page's scroll, in the bar's points.
      final scrolled = onScreen(tester, Rect.fromLTWH(0, 0, 1, web.shown.y));
      final barBox = tester.renderObject<RenderBox>(marginBar);
      expect(
        bar.position.pixels,
        moreOrLessEquals(
          barBox.globalToLocal(scrolled.bottomLeft).dy -
              barBox.globalToLocal(scrolled.topLeft).dy,
        ),
      );
      expect(bar.position.maxScrollExtent, greaterThan(bar.position.pixels));
    });

    testWidgets("when Threads is clicked and the scrollbar's thumb is "
        'dragged 100 px down, '
        'then the page scrolls down.', (tester) async {
      await showTall(tester);
      await openThreads(tester);
      // The page scrolls a little, which shows the thumb at its top, and
      // the thumb starts fading in.
      web.shown.scrollBy(10);
      await letPageSettle(tester);
      await tester.pump(midMotion);
      final bar = tester.getRect(marginBar);

      final mouse = await tester.startGesture(
        Offset(bar.center.dx, bar.top + 20),
        kind: PointerDeviceKind.mouse,
      );
      // The thumb takes the press once it is held, at once, and the drag
      // once it moves past its slop.
      await tester.pump(const Duration(milliseconds: 1));
      await mouse.moveBy(const Offset(0, 10));
      await tester.pump();
      await mouse.moveBy(const Offset(0, 90));
      await tester.pump();
      await mouse.up();
      await tester.pump();

      expect(web.shown.scrolledTo.last, greaterThan(10));
    });
  });

  group('Given v1 docked beside the chat in a full-HD desktop window, P9 '
      'and your two open notes, its threads beside it,', () {
    Future<void> showThreads(WidgetTester tester) async {
      await startWithPage(
        tester,
        twoNotesBackend(),
        webWith(n4: n4Docked),
        frame: FakeFrame(),
        size: wideWindow,
      );
      await openPageIn(tester);
      await openThreads(tester);
    }

    testWidgets('when Expand is clicked, '
        "then at each frame of the panel's way the margin is as wide as it "
        'is drawn or as leaves the page its least, whichever is less.', (
      tester,
    ) async {
      await showThreads(tester);

      await tester.tap(find.bySemanticsLabel('Expand'));
      final frames = await marginFrames(tester);

      for (final frame in frames) {
        expect(frame.margin, besideItsPage(frame.pane));
      }
    });

    testWidgets('when Expand is clicked, '
        "then within motion.md's limit the margin is as wide as it is "
        'drawn.', (tester) async {
      await showThreads(tester);

      await tester.tap(find.bySemanticsLabel('Expand'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        tester.getRect(theMargin).width,
        moreOrLessEquals(drawn(SideWidths.drawnMargin)),
      );
    });
  });

  group(
    'Given v1 given the window in a full-HD desktop window, P9 and your two open notes, its threads beside it, its panel left 472 wide,',
    () {
      Future<void> showWhole(WidgetTester tester) async {
        await startWithPage(
          tester,
          twoNotesBackend(),
          webWith(n4: n4Docked),
          frame: FakeFrame(
            sideWidths: const SideWidths(panel: SideWidths.drawnPanel),
          ),
          size: wideWindow,
        );
        await openPageIn(tester);
        await openThreads(tester);
        await tester.tap(find.bySemanticsLabel('Expand'));
        await letPageSettle(tester);
      }

      testWidgets(
        'when Collapse is clicked, '
        "then at each frame of the panel's way the margin is as wide as it is drawn or as leaves the page its least, whichever is less.",
        (tester) async {
          await showWhole(tester);

          await tester.tap(find.bySemanticsLabel('Collapse'));
          final frames = await marginFrames(tester);

          for (final frame in frames) {
            expect(frame.margin, besideItsPage(frame.pane));
          }
        },
      );

      testWidgets(
        'when Collapse is clicked, '
        "then within motion.md's limit the page beside the margin keeps its least.",
        (tester) async {
          await showWhole(tester);

          await tester.tap(find.bySemanticsLabel('Collapse'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            tester.getRect(theMargin).left - tester.getRect(thePage).left,
            moreOrLessEquals(drawn(SideWidths.pageLeast)),
          );
        },
      );
    },
  );

  group(
    'Given v1 given the window in a full-HD desktop window, its threads beside it, P9 and your two open notes,',
    () {
      late FakePageWeb web;

      setUp(() => web = webWith(n4: n4Docked));

      // Given the window, the margin stands beside the page from Threads
      // (A78).
      Future<void> showWhole(WidgetTester tester) async {
        await startWithPage(
          tester,
          twoNotesBackend(),
          web,
          frame: FakeFrame(),
          size: wideWindow,
        );
        await openPageExpanded(tester);
        await openThreads(tester);
      }

      testWidgets(
        'when the line between the page and its margin is dragged 40 px left, '
        'then the margin is 40 px wider, and the page 40 px narrower.',
        (tester) async {
          await showWhole(tester);
          final margin = tester.getRect(theMargin).width;
          final page = tester.getRect(thePage).width;

          await dragMouse(tester, marginLineOf(tester), -40);

          expect(
            tester.getRect(theMargin).width,
            moreOrLessEquals(margin + 40, epsilon: 1e-6),
          );
          expect(
            tester.getRect(thePage).width,
            moreOrLessEquals(page - 40, epsilon: 1e-6),
          );
        },
      );

      testWidgets(
        'when the line between the page and its margin is dragged 40 px left and double-clicked, '
        'then within the motion limit the margin is as wide as it is drawn.',
        (tester) async {
          await showWhole(tester);

          await dragMouse(tester, marginLineOf(tester), -40);
          await doubleClickAt(tester, marginLineOf(tester));
          await letPageSettle(tester);

          expect(
            tester.getRect(theMargin).width,
            moreOrLessEquals(drawn(SideWidths.drawnMargin)),
          );
        },
      );
    },
  );

  group('Given v2 given a full-HD window, 500 px tall, P9 open in the '
      'margin, taller than the margin,', () {
    late FakePageWeb web;

    setUp(() => web = FakePageWeb());

    Future<void> showP9(WidgetTester tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        ),
        web,
        frame: FakeFrame(),
        size: const Size(1920, 500),
      );
      await openPageExpanded(
        tester,
        shows: const PageQuestionShows(DecisionId(9)),
      );
    }

    /// P9's own scroll in the margin.
    ScrollPosition p9Scroll(WidgetTester tester) => tester
        .state<ScrollableState>(
          find
              .descendant(of: theMargin, matching: find.byType(Scrollable))
              .first,
        )
        .position;

    testWidgets('when the wheel turns a notch down over P9, '
        'then P9 scrolls down, and the page stays where it was.', (
      tester,
    ) async {
      await showP9(tester);
      final p9 = tester.getRect(
        find.descendant(of: theMargin, matching: find.byType(Scrollable)).first,
      );

      await turnWheel(tester, p9.center, 40);
      await letPageSettle(tester);

      expect(p9Scroll(tester).pixels, greaterThan(0));
      expect(web.shown.wheels, isEmpty);
    });
  });

  group(
    "Given v2 docked beside the chat in the drawing's 1,280 px window, its panel left 472 wide, P9 on it answered with A, waiting on its agent,",
    () {
      Future<void> openP9(WidgetTester tester) async {
        await startWithPage(
          tester,
          PagesPage.backend(
            row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
            view: PagesPage.v2,
            questions: [
              PagesPage.p9.copyWith(
                waitsOn: () => WaitsOn.agent,
                answered: () => const [
                  TitledOption('A', 'An overlay with its own instance'),
                ],
              ),
            ],
          ),
          FakePageWeb(),
        );
        leaveWide(tester, SideWidths.drawnPanel);
        openDecision(tester, PagesPage.p9.id);
        await letPageSettle(tester);
      }

      /// The pill in the head of the question in the margin.
      Finder headPill() => find
          .descendant(of: theMargin, matching: find.byType(DecisionPill))
          .first;

      testWidgets(
        'when P9 opens, '
        "then P9's head, in the margin, folds its pill to its dot, narrower than its words.",
        (tester) async {
          await openP9(tester);

          final pill = tester.widget<DecisionPill>(headPill());
          expect(
            tester.getSize(headPill()).width,
            lessThan(
              tester
                  .getSize(
                    find.descendant(
                      of: headPill(),
                      matching: find.text(pill.words),
                    ),
                  )
                  .width,
            ),
          );
        },
      );

      testWidgets('when P9 opens, '
          "then its pill's words are in its tip.", (tester) async {
        await openP9(tester);

        final pill = tester.widget<DecisionPill>(headPill());
        expect(
          find.descendant(
            of: theMargin,
            matching: find.byWidgetPredicate(
              (widget) => widget is Tip && widget.tip == pill.words,
            ),
          ),
          findsOneWidget,
        );
        expect(
          tester
              .widget<TooltipVisibility>(
                find.descendant(
                  of: headPill(),
                  matching: find.byType(TooltipVisibility),
                ),
              )
              .visible,
          isTrue,
        );
      });

      testWidgets('when P9 opens, '
          "then its head keeps its code and its version whole.", (
        tester,
      ) async {
        await openP9(tester);

        for (final text in [
          PagesPage.p9.codeLabel,
          'v${PagesPage.p9.latestVersion}',
        ]) {
          final shown = find.descendant(
            of: theMargin,
            matching: find.text(text),
          );
          expect(
            tester.getSize(shown.first).width,
            paragraphOf(
              tester,
              shown.first,
            ).getMaxIntrinsicWidth(double.infinity),
          );
        }
      });
    },
  );
}
