import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
