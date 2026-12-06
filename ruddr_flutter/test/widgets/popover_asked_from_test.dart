import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// A sheet over the window asked open from a control of its own grows from
// that control and folds back into it, where it last stood once it's gone
// (motion.md: "They grow from what opened them and fold back into it"; A218,
// Post's one sheet in a review's pane, asked by each Post review).

/// The sheet's panel, by its words.
Finder get _panel => find.text('Asked');

/// A window with a sheet over it whose own control stands at [control],
/// asked by [asks], and, while [shown], the button at [button] that asks it
/// open from itself.
Widget _window(
  PopoverAsks asks, {
  required Alignment control,
  required Alignment button,
  required ValueNotifier<bool> shown,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Stack(
    children: [
      Align(
        alignment: control,
        child: Popover(
          sheetWidth: 400,
          asks: asks,
          anchor: (context, toggle) => const SizedBox.shrink(),
          panel: (context, close) => const SheetPanel(
            width: 400,
            padding: EdgeInsets.all(16),
            child: Text('Asked'),
          ),
        ),
      ),
      Align(
        alignment: button,
        child: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, shown, _) => shown
              ? Builder(
                  builder: (context) => TextButton(
                    onPressed: () => asks.ask(from: context),
                    child: const Text('Ask'),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ),
    ],
  ),
);

void main() {
  group(
    'Given a sheet over a desktop window whose own control stands at its top left, and a button at its bottom right that asks it open from itself,',
    () {
      late PopoverAsks asks;
      late ValueNotifier<bool> shown;

      setUp(() {
        asks = PopoverAsks();
        shown = ValueNotifier(true);
      });

      tearDown(() {
        asks.dispose();
        shown.dispose();
      });

      testWidgets('when the button is clicked and the first frame after draws, '
          'then the sheet grows from the button, its middle inside it.', (
        tester,
      ) async {
        setWindowSize(tester, const Size(1280, 800));
        await tester.pumpWidget(
          _window(
            asks,
            control: Alignment.topLeft,
            button: Alignment.bottomRight,
            shown: shown,
          ),
        );
        final button = tester.getRect(find.text('Ask'));

        await tester.tap(find.text('Ask'));
        await tester.pump();

        expect(button.contains(tester.getCenter(_panel)), isTrue);
      });

      testWidgets(
        'when the button is clicked, the sheet stands open, the button goes, a click outside closes it and the first frame after draws, '
        'then the sheet folds back to where the button stood, its middle nearer it than when open.',
        (tester) async {
          setWindowSize(tester, const Size(1280, 800));
          await tester.pumpWidget(
            _window(
              asks,
              control: Alignment.topLeft,
              button: Alignment.bottomRight,
              shown: shown,
            ),
          );
          final button = tester.getCenter(find.text('Ask'));
          await tester.tap(find.text('Ask'));
          await tester.pump();
          await tester.pump(motionLimit);
          final open = tester.getCenter(_panel);
          shown.value = false;
          await tester.pump();

          await tester.tapAt(const Offset(20, 780));
          await tester.pump();
          await tester.pump(midMotion);
          final folding = tester.getCenter(_panel);

          expect(
            (folding - button).distance < (open - button).distance,
            isTrue,
          );
        },
      );
    },
  );
}
