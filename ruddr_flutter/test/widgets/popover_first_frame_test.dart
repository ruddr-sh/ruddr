import 'package:command_flutter/src/theme/theme.dart';
import 'package:command_flutter/src/widgets/popover.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../phone/sideways_test.dart';
import '../support/system.dart';

// Own file: the first popover registers its frame callback in a fresh runtime.
void main() {
  testWidgets(
    'Given an anchor that invokes its toggle during its own first build with reduced motion, '
    'when the control moves in the next frame, '
    'then that frame already keeps the menu above the keyboard.',
    (tester) async {
      setSideways(tester);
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
      expect(after.bottom, lessThanOrEqualTo(sideways.height - 200));
    },
  );
}
