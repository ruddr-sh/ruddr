import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart' show Shell;
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart' show DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/side_panel.dart'
    show SidePanelView, WindowBody;
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart' show Projects;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_fixtures.dart';
import '../support/work_fixtures.dart' show CodeWork;

// The panel keeps two widths (shell.md, *The panel keeps two widths*;
// threads-lane/p1 A): a decision's, for what holds short lines, and a wide
// one, for a page, a review and whatever else needs room, half of what's
// beside the rail until you drag it. Each is dragged by the line while what
// takes it shows, a double click brings back its own, and the panel glides
// from one to the other as what it holds changes.

/// A full-HD screen's width, 1745 of the app's points, and the window's
/// height in the captures of the lane's page.
const _window = Size(1920, 990);
final double _points = _window.width / Shell.zoom;

/// How wide the panel and the chat stand, in the app's points.
({double panel, double chat}) _widths(WidgetTester tester) => (
  panel: tester.getSize(find.byType(SidePanelView)).width,
  chat: tester.getSize(find.byType(ChatArea)).width,
);

double _panelWidth(WidgetTester tester) => _widths(tester).panel;

/// [points], to within the whole pixel the panel stands on.
Matcher _about(double points) => moreOrLessEquals(points, epsilon: 1);

/// Opens P8 in the panel, in place of what it shows, and waits it out.
Future<void> _openP8(WidgetTester tester) async {
  openDecision(tester, DecisionsPage.p8.id);
  await letPageOpen(tester);
}

/// Starts on Design pages in a window [size] large on [frame], the decisions
/// page in its panel, drawn on [web].
Future<void> _pageBeside(
  WidgetTester tester, {
  FakeFrame? frame,
  FakePageWeb? web,
  Size size = _window,
}) async {
  await startWithPage(
    tester,
    KestrelPages.backend(),
    web ?? FakePageWeb(),
    frame: frame ?? FakeFrame(),
    size: size,
  );
  await openPageIn(tester);
}

void main() {
  readsSemantics();

  group(
    'Given the decisions page beside Design pages in a window of 1745 points, its panel never dragged,',
    () {
      testWidgets('when it shows, '
          'then the panel and the chat halve what the rail leaves.', (
        tester,
      ) async {
        await _pageBeside(tester);

        final (:panel, :chat) = _widths(tester);
        final half = (_points - SideWidths.drawnRail) / 2;
        expect([panel, chat], [_about(half), _about(half)]);
      });

      testWidgets(
        'when P8 opens in its place, '
        'then the panel stands as wide as a decision is drawn, the chat taking the rest.',
        (tester) async {
          await _pageBeside(tester);

          await _openP8(tester);

          final (:panel, :chat) = _widths(tester);
          expect(
            [panel, chat],
            [
              _about(SideWidths.drawnPanel),
              _about(_points - SideWidths.drawnRail - SideWidths.drawnPanel),
            ],
          );
        },
      );

      testWidgets('when P8 opens in its place, '
          'then midway the panel is on its way from the one to the other.', (
        tester,
      ) async {
        await _pageBeside(tester);
        final page = _panelWidth(tester);

        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          _panelWidth(tester),
          inExclusiveRange(SideWidths.drawnPanel + 1, page - 1),
        );
      });

      testWidgets('when P8 opens in its place, '
          'then midway P8 is laid out as wide as it stands at rest.', (
        tester,
      ) async {
        await _pageBeside(tester);

        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getSize(find.byType(DecisionPane)).width;
        await letPageOpen(tester);

        expect(midway, tester.getSize(find.byType(DecisionPane)).width);
      });

      testWidgets('when P8 opens in its place, '
          "then within motion.md's limit the panel is at rest.", (
        tester,
      ) async {
        await _pageBeside(tester);

        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await tester.pump(motionLimit);
        final there = _panelWidth(tester);
        await letPageOpen(tester);

        expect([
          there,
          _panelWidth(tester),
        ], everyElement(_about(SideWidths.drawnPanel)));
      });

      testWidgets('when P8 opens in its place and the page comes back, '
          'then the panel stands as wide as the page had it.', (tester) async {
        await _pageBeside(tester);
        final page = _panelWidth(tester);

        await _openP8(tester);
        await openPageIn(tester);

        expect(_panelWidth(tester), page);
      });

      testWidgets(
        'when P8 opens in its place and the page comes back, '
        "then the page's view was laid out at one width all along, never stretched.",
        (tester) async {
          final web = FakePageWeb();
          await _pageBeside(tester, web: web);

          await _openP8(tester);
          await openPageIn(tester);

          expect({
            for (final surface in web.surfaces)
              for (final size in surface.sizes) size.width,
          }, hasLength(1));
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion, the decisions page beside Design pages, '
    'when P8 opens in its place, '
    'then the next frame has the panel as wide as a decision is drawn, and it moves no more.',
    (tester) async {
      setReducedMotion(tester);
      await _pageBeside(tester);

      openDecision(tester, DecisionsPage.p8.id);
      await tester.pump();
      final next = _panelWidth(tester);
      await letPageOpen(tester);

      expect([
        next,
        _panelWidth(tester),
      ], everyElement(_about(SideWidths.drawnPanel)));
    },
  );

  group(
    "Given Design pages' panel dragged 120 px wider with the decisions page in it, and 44 px narrower with P8 in it,",
    () {
      late FakeFrame frame;

      setUp(() => frame = FakeFrame());

      /// Drags both, P8 showing last; how wide each stood then.
      Future<({double page, double p8})> dragBoth(WidgetTester tester) async {
        await _pageBeside(tester, frame: frame);
        await dragMouse(tester, panelLineOf(tester), -120);
        await letPageSettle(tester);
        final page = _panelWidth(tester);
        await _openP8(tester);
        await dragMouse(tester, panelLineOf(tester), 44);
        await letPageSettle(tester);
        return (page: page, p8: _panelWidth(tester));
      }

      testWidgets('when the page comes back and P8 again, '
          'then each stands as wide as it was left.', (tester) async {
        final left = await dragBoth(tester);

        await openPageIn(tester);
        final page = _panelWidth(tester);
        await _openP8(tester);

        expect((page: page, p8: _panelWidth(tester)), left);
      });

      testWidgets(
        "when the panel's line is double-clicked with P8 in it, "
        'then P8 stands as wide as a decision is drawn, and the page as wide as it was left.',
        (tester) async {
          final left = await dragBoth(tester);

          await doubleClickAt(tester, panelLineOf(tester));
          await letPageSettle(tester);
          final p8 = _panelWidth(tester);
          await openPageIn(tester);

          expect(
            [p8, _panelWidth(tester)],
            [_about(SideWidths.drawnPanel), left.page],
          );
        },
      );

      testWidgets(
        "when the page comes back and the panel's line is double-clicked, "
        'then the page takes half of what the rail leaves again, and P8 stands as wide as it was left.',
        (tester) async {
          final left = await dragBoth(tester);

          await openPageIn(tester);
          await doubleClickAt(tester, panelLineOf(tester));
          await letPageSettle(tester);
          final page = _panelWidth(tester);
          await _openP8(tester);

          expect(
            [page, _panelWidth(tester)],
            [_about((_points - SideWidths.drawnRail) / 2), left.p8],
          );
        },
      );

      testWidgets(
        'when the app closes and starts again, the page opening and then P8, '
        'then each stands as wide as it was left.',
        (tester) async {
          final left = await dragBoth(tester);

          await tester.pumpWidget(const SizedBox());
          await _pageBeside(tester, frame: frame);
          final page = _panelWidth(tester);
          await _openP8(tester);

          expect((page: page, p8: _panelWidth(tester)), left);
        },
      );
    },
  );

  group(
    'Given the decisions page beside Design pages, its panel left 1000 wide, in a window 1920 px wide,',
    () {
      Future<void> openWide(WidgetTester tester) => _pageBeside(
        tester,
        frame: FakeFrame(sideWidths: const SideWidths(panel: 1000)),
      );

      testWidgets('when the window narrows to 1400 px, '
          'then the panel stands beside the chat as wide as there is.', (
        tester,
      ) async {
        await openWide(tester);

        setWindowSize(tester, const Size(1400, 990));
        await tester.pump();

        expect(
          [
            _panelWidth(tester),
            tester.getRect(find.byType(SidePanelView)).left,
          ],
          [
            _about(
              SideWidths.panelMost(
                PanelSize.wide,
                rail: SideWidths.drawnRail,
                room: (pixels: 1400, points: 1400 / Shell.zoom),
              ),
            ),
            _about(chatOf(tester).right),
          ],
        );
      });

      testWidgets('when the window narrows to 1400 px and widens back, '
          'then the panel stands 1000 wide again.', (tester) async {
        await openWide(tester);

        setWindowSize(tester, const Size(1400, 990));
        await tester.pump();
        setWindowSize(tester, _window);
        await tester.pump();

        expect(_panelWidth(tester), _about(1000));
      });

      testWidgets(
        'when the window narrows to 1100 px, too narrow for the two at their least, '
        "then the panel takes the chat's place, from the rail's edge to the window's.",
        (tester) async {
          await openWide(tester);

          setWindowSize(tester, const Size(1100, 990));
          await tester.pump();

          final panel = tester.getRect(find.byType(SidePanelView));
          expect(
            [panel.left, panel.right],
            [_about(railOf(tester).right), _about(1100)],
          );
        },
      );
    },
  );

  group('Given Design pages in a window of 1745 points, its panel closed,', () {
    Future<void> start(WidgetTester tester) => startWithPage(
      tester,
      KestrelPages.backend(),
      FakePageWeb(),
      frame: FakeFrame(),
      size: _window,
    );

    testWidgets('when its Decisions opens, '
        'then its list stands as wide as the decisions it opens.', (
      tester,
    ) async {
      await start(tester);

      await goThrough(tester, PanelKind.decisions);

      expect(_panelWidth(tester), _about(SideWidths.drawnPanel));
    });

    testWidgets('when its Pages opens, '
        'then its list stands as wide as the pages it opens.', (tester) async {
      await start(tester);

      await goThrough(tester, PanelKind.pages);

      expect(_panelWidth(tester), _about(drawnWideIn(_points)));
    });

    testWidgets(
      'when P8 opens, closes and the decisions page opens, '
      "then from its first frame the panel comes in as wide as the page's, with no glide from P8's.",
      (tester) async {
        await start(tester);
        await _openP8(tester);
        await tester.tap(find.bySemanticsLabel('Close the panel'));
        await letPageSettle(tester);

        ProviderScope.containerOf(
          tester.element(find.byType(WindowBody)),
        ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
        await tester.pump();
        final widths = await eachFrame(
          tester,
          motionLimit,
          () => _panelWidth(tester),
        );

        expect(widths, everyElement(_about(drawnWideIn(_points))));
      },
    );
  });

  testWidgets(
    'Given Design pages, with a thread of its own, in a window of 1500 points, its panel closed, '
    'when its Threads opens, '
    'then the panel stands as wide as a decision.',
    (tester) async {
      await startWithPage(
        tester,
        PagesPage.backend(
          chatThreads: {
            PagesPage.chat.id: [Threaded.context],
          },
          threadItems: Threaded.threadItems,
        ),
        FakePageWeb(),
        frame: FakeFrame(),
        size: Size(1500 * Shell.zoom, _window.height),
      );

      await goThrough(tester, PanelKind.threads);

      expect(_panelWidth(tester), _about(SideWidths.drawnPanel));
    },
  );

  testWidgets(
    'Given Design pages, with a worktree of its own, in a window of 1745 points, its panel closed, '
    'when its Code opens, '
    'then the panel stands as wide as a page.',
    (tester) async {
      await startWithPage(
        tester,
        KestrelPages.backend()
          ..tellWork(Projects.kestrel.id, [CodeWork.designPagesWork]),
        FakePageWeb(),
        frame: FakeFrame(),
        size: _window,
      );

      await goThrough(tester, PanelKind.code);

      expect(_panelWidth(tester), _about(drawnWideIn(_points)));
    },
  );
}
