import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../phone/sideways_test.dart' show bars, setKeyboard;
import '../support/phone.dart';
import '../support/system.dart';

/// An Android screen 480 px tall, the least that keeps the desktop's frame
/// and its floating menus (L122).
const window = Size(914, 480);

// Own file: the first popover registers its frame callback in a fresh runtime.
void main() {
  testWidgets(
    'Given an anchor that invokes its toggle during its own first build with reduced motion, '
    'when the control moves in the next frame, '
    'then that frame already keeps the menu above the keyboard.',
    (tester) async {
      setWindowSize(tester, window);
      tester.view.padding = bars;
      tester.view.viewPadding = bars;
      setReducedMotion(tester);
      setKeyboard(tester, 200);
      var asked = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Padding(
              padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
              child: Align(
                alignment: Alignment.topLeft,
                child: Popover(
                  anchor: (context, toggle) {
                    if (!asked) {
                      asked = true;
                      toggle();
                    }
                    return const SizedBox(
                      width: 100,
                      height: 32,
                      child: Text('Menu'),
                    );
                  },
                  panel: (context, close) => MenuPanel(
                    children: [
                      for (var i = 0; i < 10; i++) MenuItem(label: 'Choice $i'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      final before = tester.getRect(find.byType(MenuPanel));

      tester.view.viewPadding = const FakeViewPadding(
        top: 64,
        left: 48,
        bottom: 20,
      );
      setKeyboard(tester, 200);
      await tester.pump();
      final after = tester.getRect(find.byType(MenuPanel));
      final error = tester.takeException();

      expect(error, isNull);
      expect(after.top, greaterThan(before.top));
      expect(after.bottom, lessThanOrEqualTo(window.height - 200));
    },
  );
}
