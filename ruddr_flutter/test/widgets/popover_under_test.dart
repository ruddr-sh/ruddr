import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// A menu under its control stands on the one placer, Floating (A71): it
// keeps inside the window on both axes.

/// A desktop window.
const window = Size(1280, 800);

/// Draws a menu's control, 32 px wide, [right] px from the window's right
/// edge, at its top, and the menu it opens under it.
Future<void> pumpControl(WidgetTester tester, {required double right}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Align(
          alignment: Alignment.topRight,
          child: Padding(
            padding: EdgeInsets.only(right: right, top: 20),
            child: Popover(
              anchor: (context, toggle) => GestureDetector(
                onTap: toggle,
                child: const SizedBox(
                  width: 32,
                  height: 24,
                  child: Text('Menu'),
                ),
              ),
              panel: (context, close) => const MenuPanel(
                width: 216,
                children: [MenuItem(label: 'Choice')],
              ),
            ),
          ),
        ),
      ),
    );

/// Draws a control 24 px tall, its foot [over] px over a 1280 x 800 window's
/// foot, and the menu of three lines it opens, First to Third.
Future<void> pumpControlOver(WidgetTester tester, {required double over}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: EdgeInsets.only(left: 20, bottom: over),
            child: Popover(
              anchor: (context, toggle) => GestureDetector(
                onTap: toggle,
                child: const SizedBox(
                  width: 32,
                  height: 24,
                  child: Text('Menu'),
                ),
              ),
              panel: (context, close) => const MenuPanel(
                width: 216,
                children: [
                  MenuItem(label: 'First'),
                  MenuItem(label: 'Second'),
                  MenuItem(label: 'Third'),
                ],
              ),
            ),
          ),
        ),
      ),
    );

/// Whether [label]'s line stands whole in the menu, and the menu in the
/// window.
bool lineWhole(WidgetTester tester, String label) {
  final menu = tester.getRect(find.byType(MenuPanel));
  final line = tester.getRect(find.widgetWithText(MenuItem, label));
  return menu.expandToInclude(line) == menu &&
      (Offset.zero & window).expandToInclude(menu) == Offset.zero & window;
}

void main() {
  testWidgets(
    "Given a menu's control 40 px from a desktop window's right edge, "
    'when it opens, '
    'then its menu stands inside the window.',
    (tester) async {
      setWindowSize(tester, window);
      await pumpControl(tester, right: 8);

      await tester.tap(find.text('Menu'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (Offset.zero & window).contains(
          tester.getRect(find.byType(MenuPanel)).topRight,
        ),
        true,
      );
    },
  );

  testWidgets(
    "Given a menu's control 26 px over the foot of a desktop window 1280 x 800, "
    'when it opens, '
    'then its three lines stand whole over the control (L708).',
    (tester) async {
      setWindowSize(tester, window);
      await pumpControlOver(tester, over: 26);

      await tester.tap(find.text('Menu'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          first: lineWhole(tester, 'First'),
          last: lineWhole(tester, 'Third'),
          over:
              tester.getRect(find.byType(MenuPanel)).bottom <=
              tester.getRect(find.text('Menu')).top,
        ),
        (first: true, last: true, over: true),
      );
    },
  );

  testWidgets(
    "Given a menu's control 600 px over the foot of a desktop window 1280 x 800, "
    'when it opens, '
    'then its three lines stand whole under the control.',
    (tester) async {
      setWindowSize(tester, window);
      await pumpControlOver(tester, over: 600);

      await tester.tap(find.text('Menu'));
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          first: lineWhole(tester, 'First'),
          last: lineWhole(tester, 'Third'),
          under:
              tester.getRect(find.byType(MenuPanel)).top >=
              tester.getRect(find.text('Menu')).bottom,
        ),
        (first: true, last: true, under: true),
      );
    },
  );
}
