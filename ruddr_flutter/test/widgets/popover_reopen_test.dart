import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// A sheet over the window opened again as it folds away builds its panel
// again, as its panel builder gives it then, as a popover that floats from
// its control does (A155, round 4: Go to opened again as it closes opens
// empty).

void main() {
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
