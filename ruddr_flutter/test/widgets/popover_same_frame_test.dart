import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart' show settle;

// What a control gives its open menu shows in the frame that gives it
// (A606), though the menu stands in an overlay entry of its own, wherever
// the control builds: as the tree builds, or as it's laid out, as a chat's
// card does, in a LayoutBuilder.

/// A control whose menu holds one item reading [says].
Widget controlSaying(ValueNotifier<String> says) =>
    ValueListenableBuilder<String>(
      valueListenable: says,
      builder: (context, words, _) => Popover(
        anchor: (context, toggle) => GestureDetector(
          onTap: toggle,
          child: const SizedBox(width: 100, height: 32, child: Text('Roles')),
        ),
        panel: (context, close) =>
            MenuPanel(children: [MenuItem(label: words)]),
      ),
    );

/// Shows [control], and opens its menu.
Future<void> openMenuOf(WidgetTester tester, Widget control) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Align(alignment: Alignment.topLeft, child: control),
    ),
  );
  await tester.tap(find.text('Roles'));
  await settle(tester);
}

void main() {
  testWidgets("Given a control's menu open on Loading, "
      'when the control gives it Reviewer, '
      'then the next frame shows Reviewer in its place.', (tester) async {
    final says = ValueNotifier('Loading');
    addTearDown(says.dispose);
    await openMenuOf(tester, controlSaying(says));

    says.value = 'Reviewer';
    await tester.pump();

    expect(
      (
        was: find.text('Loading').evaluate().length,
        now: find.text('Reviewer').evaluate().length,
      ),
      (was: 0, now: 1),
    );
  });

  testWidgets(
    'Given a menu open on Loading from a control that builds as it is laid out, '
    'when the control gives it Reviewer, '
    'then the next frame shows Reviewer in its place.',
    (tester) async {
      final says = ValueNotifier('Loading');
      addTearDown(says.dispose);
      await openMenuOf(
        tester,
        LayoutBuilder(builder: (context, _) => controlSaying(says)),
      );

      says.value = 'Reviewer';
      await tester.pump();

      expect(
        (
          was: find.text('Loading').evaluate().length,
          now: find.text('Reviewer').evaluate().length,
        ),
        (was: 0, now: 1),
      );
    },
  );
}
