import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show ProviderScope;
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/selection.dart' show rightClick;

// A sheet over the window opened again as it folds away builds its panel
// again, as its panel builder gives it then, as a popover that floats from
// its control does (A155, round 4: Go to opened again as it closes opens
// empty). A row's menu opens once for each right-click, though what the row
// does goes and comes back, as a file's does while an agent works on it
// (A601).

/// A file's row in a desktop window, whose menu holds Mark reviewed while
/// [changes] has it hold a change.
Widget fileRow(ValueNotifier<bool> changes) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.light,
    home: Material(
      child: Center(
        child: ValueListenableBuilder(
          valueListenable: changes,
          builder: (context, holds, _) => RightClickMenu(
            enabled: holds,
            menu: (context, ref, asked) => Popover(
              openOn: asked,
              anchor: (context, toggle) => const SizedBox.shrink(),
              panel: (context, close) => MenuPanel(
                children: [MenuItem(label: 'Mark reviewed', onTap: close)],
              ),
            ),
            child: const Text('picker.dart'),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group(
    "Given a file's row whose menu a right-click opened and a pick closed, its changes gone since,",
    () {
      late ValueNotifier<bool> changes;

      setUp(() {
        changes = ValueNotifier(true);
        addTearDown(changes.dispose);
      });

      Future<void> pickThenChangesGo(WidgetTester tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await tester.pumpWidget(fileRow(changes));
        await rightClick(tester, find.text('picker.dart'));
        await settle(tester);
        await tester.tap(find.text('Mark reviewed'));
        await settle(tester);
        changes.value = false;
        await settle(tester);
      }

      testWidgets('when its changes come back, '
          'then its menu stays closed (A601).', (tester) async {
        await pickThenChangesGo(tester);

        changes.value = true;
        await settle(tester);

        expect(find.text('Mark reviewed'), findsNothing);
      });

      testWidgets('when its changes come back and it is right-clicked again, '
          'then its menu opens (A601).', (tester) async {
        await pickThenChangesGo(tester);

        changes.value = true;
        await settle(tester);
        await rightClick(tester, find.text('picker.dart'));
        await settle(tester);

        expect(find.text('Mark reviewed'), findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given a sheet over a desktop window whose panel reads its opening, '
    'when it opens, a click outside closes it, and it opens again as it folds away, '
    'then its panel reads the second opening.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      final asks = PopoverAsks();
      addTearDown(asks.dispose);
      var opening = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Align(
            alignment: Alignment.topLeft,
            child: Popover(
              sheetWidth: 400,
              asks: asks,
              anchor: (context, toggle) => const SizedBox.shrink(),
              panel: (context, close) => SheetPanel(
                width: 400,
                padding: const EdgeInsets.all(16),
                child: Text('Opening $opening'),
              ),
            ),
          ),
        ),
      );

      asks.ask();
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.tapAt(const Offset(1200, 700));
      await tester.pump();
      await tester.pump(midMotion);
      opening = 2;
      asks.ask();
      await tester.pump();

      expect(
        (
          first: find.text('Opening 1').evaluate().length,
          second: find.text('Opening 2').evaluate().length,
        ),
        (first: 0, second: 1),
      );
    },
  );
}
