import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// A sheet over the window goes with its control, whatever it was about to
// draw: the overlay lays it out after the control was taken out, in the same
// frame, as a note's card goes once the note is sent from its sheet (A533).

/// A desktop window whose words are [type] px, with Open in it, which opens
/// a sheet over it, or, with no [control], empty.
Widget window({required double type, required bool control}) => MaterialApp(
  theme: AppTheme.light,
  home: DefaultTextStyle(
    style: TextStyle(fontSize: type),
    child: Align(
      alignment: Alignment.topLeft,
      child: !control
          ? null
          : Popover(
              sheetWidth: 400,
              anchor: (context, toggle) =>
                  GestureDetector(onTap: toggle, child: const Text('Open')),
              panel: (context, close) => const SheetPanel(
                width: 400,
                padding: EdgeInsets.all(16),
                child: Text('Sheet'),
              ),
            ),
    ),
  ),
);

void main() {
  testWidgets(
    'Given a sheet open over a desktop window, whose words were just made larger, '
    'when its control goes, '
    'then the sheet goes with it, with no error.',
    (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      await tester.pumpWidget(window(type: 14, control: true));
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pumpWidget(window(type: 20, control: true));
      final open = find.text('Sheet').evaluate().length;

      await tester.pumpWidget(window(type: 20, control: false));
      final error = tester.takeException();
      await tester.pump();

      expect(
        (open: open, left: find.text('Sheet').evaluate().length, error: error),
        (open: 1, left: 0, error: null),
      );
    },
  );
}
