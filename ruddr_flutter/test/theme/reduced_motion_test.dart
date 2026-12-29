import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart' show RuddrApp;
import 'package:ruddr_flutter/src/theme/reduced_motion.dart';

import '../shell/side_panel_test.dart' show bodyOf, panelOf;
import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/decision_fixtures.dart';
import '../support/desktop_roots.dart';
import '../support/first_minutes.dart';
import '../support/motion.dart';
import '../support/system.dart';

// Reduced motion holds whichever system asks for it (motion.md, *The rules*;
// L694): Windows and a Mac tell the app's own runner, which here is the
// channel it answers and tells on. An iPhone's is in
// ../phone/reduced_motion_iphone_test.dart.

const onWindows = TargetPlatformVariant({TargetPlatform.windows});
const onAMac = TargetPlatformVariant({TargetPlatform.macOS});

/// Starts Ruddr as `main` does, going by what the runner says of motion, with
/// Design pages open in its window.
Future<void> openDesignPages(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: DecisionsPage.backend(),
    frame: FakeFrame(),
    motion: await SystemMotion.start(),
  );
  await readDecisions(tester);
  await showChat(tester, DecisionsPage.designPages.id);
}

/// Whether the side panel stands in its place, at the window's end, and
/// whether anything moves.
({bool inPlace, bool moving}) panelStands(WidgetTester tester) => (
  inPlace: panelOf(tester).right == bodyOf(tester).right,
  moving: moving(tester),
);

void main() {
  group('Given Windows with its Animation effects off as Ruddr opens,', () {
    testWidgets(
      'when P8 opens in the side panel, '
      'then the next frame has the panel in its place, with nothing moving.',
      (tester) async {
        answerSystemMotion(tester, reduced: true);
        await openDesignPages(tester);

        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();

        expect(panelStands(tester), (inPlace: true, moving: false));
      },
      variant: onWindows,
    );

    testWidgets('when you turn them on and P8 opens in the side panel, '
        'then midway the panel is sliding in.', (tester) async {
      answerSystemMotion(tester, reduced: true);
      await openDesignPages(tester);

      await tellSystemMotion(tester, reduced: false);
      await tester.pump();
      openDecision(tester, DecisionsPage.p8.id);
      await tester.pump();
      await tester.pump(midMotion);

      expect(panelStands(tester), (inPlace: false, moving: true));
    }, variant: onWindows);

    testWidgets('when Try a demo is clicked in its first minutes, '
        'then the next frame has the demo whole, the stop behind it gone.', (
      tester,
    ) async {
      answerSystemMotion(tester, reduced: true);
      await startFirstRoots(
        tester,
        notAnsweringYet(),
        motion: await SystemMotion.start(),
      );

      await tester.tap(tryDemo);
      await tester.pump();

      expect(
        (
          demo: opacityOf(tester, find.byType(RuddrApp)),
          first: firstMinutes.evaluate().length,
        ),
        (demo: 1.0, first: 0),
      );
    }, variant: onWindows);
  });

  testWidgets('Given Ruddr open on Windows, its Animation effects on, '
      'when you turn them off and P8 opens in the side panel, '
      'then the next frame has the panel in its place, with nothing moving.', (
    tester,
  ) async {
    answerSystemMotion(tester, reduced: false);
    await openDesignPages(tester);

    await tellSystemMotion(tester, reduced: true);
    await tester.pump();
    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();

    expect(panelStands(tester), (inPlace: true, moving: false));
  }, variant: onWindows);

  testWidgets('Given a Mac with Reduce motion on as Ruddr opens, '
      'when P8 opens in the side panel, '
      'then the next frame has the panel in its place, with nothing moving.', (
    tester,
  ) async {
    answerSystemMotion(tester, reduced: true);
    await openDesignPages(tester);

    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();

    expect(panelStands(tester), (inPlace: true, moving: false));
  }, variant: onAMac);

  testWidgets('Given Ruddr open on a Mac, its Reduce motion off, '
      'when you turn it on and P8 opens in the side panel, '
      'then the next frame has the panel in its place, with nothing moving.', (
    tester,
  ) async {
    answerSystemMotion(tester, reduced: false);
    await openDesignPages(tester);

    await tellSystemMotion(tester, reduced: true);
    await tester.pump();
    openDecision(tester, DecisionsPage.p8.id);
    await tester.pump();

    expect(panelStands(tester), (inPlace: true, moving: false));
  }, variant: onAMac);
}
