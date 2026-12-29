import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart';

import '../support/phone.dart';
import '../support/semantics.dart';

// A screen reader that starts while the app is open hears everything as it is
// by then, not as it was when it first showed (A629): each test starts one of
// its own, so no other test here has semantics on.

/// What a button reads, and what its tip says.
typedef Says = ({String name, String tip});

/// A button in the app's root, under its tip, reading what [says] holds.
Future<void> showButton(WidgetTester tester, ValueNotifier<Says> says) =>
    pumpFrame(
      tester,
      Ground(
        child: Center(
          child: ValueListenableBuilder(
            valueListenable: says,
            builder: (context, says, _) => Tip(
              tip: says.tip,
              child: Button(label: says.name, onPressed: () {}),
            ),
          ),
        ),
      ),
    );

void main() {
  group('Given Pause, whose tip says Every agent, and no screen reader on,', () {
    late ValueNotifier<Says> says;

    setUp(() {
      says = ValueNotifier((name: 'Pause', tip: 'Every agent'));
      addTearDown(says.dispose);
    });

    testWidgets('when a screen reader starts once it shows on the desktop, '
        'then the reader hears Pause with Every agent (A629).', (tester) async {
      setWindowSize(tester, const Size(1280, 800));
      await showButton(tester, says);

      final reader = tester.ensureSemantics();
      await tester.pump();

      expect(heardOf(tester, find.text('Pause')), (
        name: 'Pause',
        tip: 'Every agent',
        off: false,
      ));
      reader.dispose();
    });

    testWidgets('when a screen reader starts once it shows on the phone, '
        'then the reader hears Pause with Every agent (A629).', (tester) async {
      setPhoneDrawingSize(tester);
      await showButton(tester, says);

      final reader = tester.ensureSemantics();
      await tester.pump();

      expect(heardOf(tester, find.text('Pause')), (
        name: 'Pause',
        tip: 'Every agent',
        off: false,
      ));
      reader.dispose();
    });

    testWidgets(
      'when it comes to read Resume, its tip All sixteen, on the desktop, and a screen reader then starts, '
      'then the reader hears Resume with All sixteen (A629).',
      (tester) async {
        setWindowSize(tester, const Size(1280, 800));
        await showButton(tester, says);

        says.value = (name: 'Resume', tip: 'All sixteen');
        await tester.pump();
        final reader = tester.ensureSemantics();
        await tester.pump();

        expect(heardOf(tester, find.text('Resume')), (
          name: 'Resume',
          tip: 'All sixteen',
          off: false,
        ));
        reader.dispose();
      },
    );

    testWidgets(
      'when it comes to read Resume, its tip All sixteen, on the phone, and a screen reader then starts, '
      'then the reader hears Resume with All sixteen (A629).',
      (tester) async {
        setPhoneDrawingSize(tester);
        await showButton(tester, says);

        says.value = (name: 'Resume', tip: 'All sixteen');
        await tester.pump();
        final reader = tester.ensureSemantics();
        await tester.pump();

        expect(heardOf(tester, find.text('Resume')), (
          name: 'Resume',
          tip: 'All sixteen',
          off: false,
        ));
        reader.dispose();
      },
    );
  });
}
