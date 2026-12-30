import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart';
import '../support/system.dart';
import 'side_panel_test.dart'
    show bodyOf, drawnPanelWidth, openDesignPages, panelOf, showP8;

/// How wide [width] points are drawn in a desktop's window, at one pixel a
/// point: the zoom's times as many, out to a whole pixel.
double onScreen(double width) => (width * Shell.zoom).roundToDouble();

/// How wide the rail is drawn in a desktop's window, at one pixel a point.
final drawnRailWidth = onScreen(SideWidths.drawnRail);

/// A place or a width in the window's pixels, to within the zoom's floating
/// point error.
Matcher near(double value) => moreOrLessEquals(value, epsilon: 1e-9);

void main() {
  readsSemantics();

  group('Given Design pages open in a window as wide as a drawing,', () {
    testWidgets(
      'when the line between the rail and the chat is dragged 40 px left, '
      'then the rail ends 40 px further left, where the chat starts.',
      (tester) async {
        await openDesignPages(tester);
        final end = railOf(tester).right;

        await dragMouse(tester, railLineOf(tester), -40);

        expect(
          [railOf(tester).right, chatOf(tester).left],
          [near(end - 40), near(end - 40)],
        );
      },
    );

    testWidgets(
      'when the line between the rail and the chat is pressed and moved 30 px right, '
      'then while it is held the rail ends under the pointer.',
      (tester) async {
        await openDesignPages(tester);
        final line = railLineOf(tester);

        await pressAndMove(tester, line, 30);

        expect(railOf(tester).right, near(line.dx + 30));
      },
    );

    testWidgets(
      'when the line between the rail and the chat is pressed, moved 4 px left and let go, '
      'then the rail keeps its width.',
      (tester) async {
        await openDesignPages(tester);
        final width = railOf(tester).width;

        await dragMouse(tester, railLineOf(tester), -4);

        expect(railOf(tester).width, width);
      },
    );

    testWidgets(
      'when the line between the rail and the chat is dragged 300 px right, '
      'then the rail stops at its most.',
      (tester) async {
        await openDesignPages(tester);

        await dragMouse(tester, railLineOf(tester), 300);

        expect(railOf(tester).width, near(onScreen(SideWidths.railMost)));
      },
    );

    testWidgets(
      'when the line between the rail and the chat is dragged 300 px left, '
      'then the rail stops at its least.',
      (tester) async {
        await openDesignPages(tester);

        await dragMouse(tester, railLineOf(tester), -300);

        expect(railOf(tester).width, near(onScreen(SideWidths.railLeast)));
      },
    );

    testWidgets(
      'when the mouse comes to rest 2 px left of the line between the rail and the chat, '
      'then the pointer is the resize cursor.',
      (tester) async {
        await openDesignPages(tester);

        await restMouse(tester, railLineOf(tester) - const Offset(2, 0));

        expect(mouseCursor, SystemMouseCursors.resizeColumn);
      },
    );
  });

  group(
    'Given Design pages open in a window as wide as a drawing, the rail dragged 40 px narrower,',
    () {
      testWidgets(
        'when the line between the rail and the chat is double-clicked, '
        "then within motion.md's limit the rail is as wide as drawn again.",
        (tester) async {
          await openDesignPages(tester);
          await dragMouse(tester, railLineOf(tester), -40);
          final left = railOf(tester).width;

          await doubleClickAt(tester, railLineOf(tester));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [left, railOf(tester).width],
            [near(drawnRailWidth - 40), near(drawnRailWidth)],
          );
        },
      );

      testWidgets(
        'when the line between the rail and the chat is double-clicked, the mouse moving 4 px across in each click, '
        "then within motion.md's limit the rail is as wide as drawn again.",
        (tester) async {
          await openDesignPages(tester);
          await dragMouse(tester, railLineOf(tester), -40);
          final left = railOf(tester).width;

          await doubleClickAt(tester, railLineOf(tester), moving: 4);
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [left, railOf(tester).width],
            [near(drawnRailWidth - 40), near(drawnRailWidth)],
          );
        },
      );

      testWidgets(
        'when the line between the rail and the chat is double-clicked, '
        'then midway the rail is widening from where it was left to the width drawn.',
        (tester) async {
          await openDesignPages(tester);
          await dragMouse(tester, railLineOf(tester), -40);
          final left = railOf(tester).width;

          await doubleClickAt(tester, railLineOf(tester));
          await tester.pump();
          await tester.pump(midMotion);

          expect(railOf(tester).width, inExclusiveRange(left, drawnRailWidth));
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion, with Design pages open and the rail dragged 40 px narrower, '
    'when the line between the rail and the chat is double-clicked, '
    'then one frame brings the rail back to the width drawn, with nothing moving.',
    (tester) async {
      setReducedMotion(tester);
      await openDesignPages(tester);
      await dragMouse(tester, railLineOf(tester), -40);
      final left = railOf(tester).width;

      await doubleClickAt(tester, railLineOf(tester));
      final back = railOf(tester).width;
      // The mouse, left where the line was, rests on a chat's row once the
      // rail is as wide again, and the row's hover takes the frame after.
      await tester.pump();

      expect([left, back], [near(drawnRailWidth - 40), near(drawnRailWidth)]);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  group(
    'Given P8 in the side panel beside Design pages, in a window as wide as a drawing,',
    () {
      testWidgets(
        'when the line between the chat and the panel is dragged 60 px left, '
        'then the panel starts 60 px further left, where the chat ends.',
        (tester) async {
          await openDesignPages(tester);
          await showP8(tester);
          final start = panelOf(tester).left;

          await dragMouse(tester, panelLineOf(tester), -60);

          expect(
            [panelOf(tester).left, chatOf(tester).right],
            [near(start - 60), near(start - 60)],
          );
        },
      );

      testWidgets(
        'when the line between the chat and the panel is dragged 300 px left, '
        'then the panel stops at its most, which leaves the chat its least.',
        (tester) async {
          await openDesignPages(tester);
          await showP8(tester);

          await dragMouse(tester, panelLineOf(tester), -300);

          expect(
            panelOf(tester).width,
            near(
              onScreen(
                SideWidths.panelMost(
                  PanelSize.narrow,
                  rail: SideWidths.drawnRail,
                  room: (
                    pixels: desktopDrawing.width,
                    points: desktopDrawing.width / Shell.zoom,
                  ),
                ),
              ),
            ),
          );
        },
      );

      testWidgets(
        'when the line between the chat and the panel is dragged 300 px right, '
        'then the panel stops at its least.',
        (tester) async {
          await openDesignPages(tester);
          await showP8(tester);

          await dragMouse(tester, panelLineOf(tester), 300);

          expect(panelOf(tester).width, near(onScreen(SideWidths.panelLeast)));
        },
      );

      testWidgets(
        'when the mouse comes to rest 2 px right of the line between the chat and the panel, '
        'then the pointer is the resize cursor.',
        (tester) async {
          await openDesignPages(tester);
          await showP8(tester);

          await restMouse(tester, panelLineOf(tester) + const Offset(2, 0));

          expect(mouseCursor, SystemMouseCursors.resizeColumn);
        },
      );
    },
  );

  group(
    'Given P8 in the side panel beside Design pages, in a window as wide as a drawing, its panel dragged 60 px wider,',
    () {
      testWidgets(
        'when the line between the chat and the panel is double-clicked, '
        "then within motion.md's limit the panel is as wide as drawn again.",
        (tester) async {
          await openDesignPages(tester);
          await showP8(tester);
          await dragMouse(tester, panelLineOf(tester), -60);
          final left = panelOf(tester).width;

          await doubleClickAt(tester, panelLineOf(tester));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            [left, panelOf(tester).width],
            [near(drawnPanelWidth + 60), near(drawnPanelWidth)],
          );
        },
      );

      testWidgets('when Expand is clicked, and Collapse after it, '
          'then the panel is as wide as it was left again.', (tester) async {
        await openDesignPages(tester);
        await showP8(tester);
        await dragMouse(tester, panelLineOf(tester), -60);

        await tester.tap(find.bySemanticsLabel('Expand'));
        await settle(tester);
        await tester.tap(find.bySemanticsLabel('Collapse'));
        await settle(tester);

        expect(panelOf(tester).width, near(drawnPanelWidth + 60));
      });
    },
  );

  testWidgets(
    'Given Design pages open in a window 1200 px wide, narrower than the rail, the panel and the chat need as drawn, the rail dragged to its least, '
    'when P8 opens in the side panel, '
    "then it sits beside the chat at the window's right, as wide as a panel.",
    (tester) async {
      await openDesignPages(tester, width: 1200);
      await dragMouse(tester, railLineOf(tester), -300);

      await showP8(tester);

      expect(
        [panelOf(tester).right, panelOf(tester).width, chatOf(tester).right],
        [
          near(bodyOf(tester).right),
          near(drawnPanelWidth),
          near(panelOf(tester).left),
        ],
      );
    },
  );

  testWidgets(
    'Given P8 in the side panel beside Design pages in a window as wide as a drawing, its panel dragged 60 px wider, '
    'when the window narrows to 1250 px, which leaves the panel less than that beside the chat, '
    'then the panel stands beside the chat as wide as there is (threads-lane/p1 A).',
    (tester) async {
      await openDesignPages(tester);
      await showP8(tester);
      await dragMouse(tester, panelLineOf(tester), -60);

      setWindowSize(tester, Size(1250, desktopDrawing.height));
      await tester.pump();

      expect(
        [panelOf(tester).width, panelOf(tester).left],
        [
          near(
            onScreen(
              SideWidths.panelMost(
                PanelSize.narrow,
                rail: SideWidths.drawnRail,
                room: (pixels: 1250, points: 1250 / Shell.zoom),
              ),
            ),
          ),
          near(chatOf(tester).right),
        ],
      );
    },
  );

  testWidgets(
    'Given the app in a window as wide as a drawing, the rail dragged 40 px narrower, then the app closed, '
    'when the app starts again on the same window, '
    'then the rail is as narrow as it was left.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await pumpApp(tester, frame: frame);
      await dragMouse(tester, railLineOf(tester), -40);
      await tester.pumpWidget(const SizedBox());

      await pumpApp(tester, frame: frame);

      expect(railOf(tester).width, near(drawnRailWidth - 40));
    },
  );

  testWidgets(
    'Given P8 in the side panel beside Design pages, its panel dragged 60 px wider, then the app closed and started again on the same window, '
    'when P8 opens in the side panel, '
    'then the panel is as wide as it was left.',
    (tester) async {
      final frame = FakeFrame();
      await openDesignPages(tester, frame: frame);
      await showP8(tester);
      await dragMouse(tester, panelLineOf(tester), -60);
      await tester.pumpWidget(const SizedBox());
      await openDesignPages(tester, frame: frame);

      await showP8(tester);

      expect(panelOf(tester).width, near(drawnPanelWidth + 60));
    },
  );
}
