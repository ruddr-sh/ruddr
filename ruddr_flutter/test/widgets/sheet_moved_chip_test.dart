import 'package:ruddr_flutter/src/widgets/chips.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/motion.dart';
import '../support/phone.dart';

void main() {
  testWidgets('Given a sheet open on the phone over a chip that counts, '
      'when the chip moves to another place on the screen as its count goes up, '
      'then the menu shows the new count.', (tester) async {
    setPhoneDrawingSize(tester);
    final control = GlobalKey();
    final shown = ValueNotifier((moved: false, count: 0));
    addTearDown(shown.dispose);
    await pumpFrame(
      tester,
      Ground(
        child: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, value, _) {
            final popover = Popover(
              key: control,
              anchor: (context, toggle) =>
                  HeaderChip(label: 'Count ${value.count}', onTap: toggle),
              panel: (context, close) => MenuPanel(
                children: [MenuItem(label: 'Holds ${value.count}')],
              ),
            );
            return value.moved
                ? Align(alignment: Alignment.topLeft, child: popover)
                : Center(child: popover);
          },
        ),
      ),
    );
    await tester.tap(find.widgetWithText(HeaderChip, 'Count 0'));
    await settle(tester);

    shown.value = (moved: true, count: 1);
    // The chip moves, and the sheet, a route of its own, comes again after.
    await tester.pump();
    await tester.pump();

    expect(find.widgetWithText(MenuItem, 'Holds 1'), findsOneWidget);
  });
}
