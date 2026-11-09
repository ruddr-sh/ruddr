import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/system.dart';

/// Opens [decision] in the side panel, as its row does, expanded when
/// asked, waits out what it moves, and decodes the captures it shows, which
/// a test decodes only when asked.
Future<void> showDecision(
  WidgetTester tester,
  DecisionId decision, {
  bool expanded = false,
}) async {
  openDecision(tester, decision, expanded: expanded);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await decodeCaptures(tester);
}

/// Decodes every capture on show, so that the window draws them, and waits
/// out their fading in.
Future<void> decodeCaptures(WidgetTester tester) async {
  final images = [
    for (final element in find.byType(Image).evaluate())
      ((element.widget as Image).image, element),
  ];
  await tester.runAsync(
    () => Future.wait([
      for (final (image, element) in images) precacheImage(image, element),
    ]),
  );
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Draws a state of the decisions page in [brightness]: the window as a
/// desktop drawing at the card state's time, on [backend], [chat] open and
/// [decision] in the side panel, given the window when [expanded].
Future<void> drawDecision(
  WidgetTester tester,
  Brightness brightness, {
  required FakeBackend backend,
  required ChatId chat,
  required DecisionId decision,
  bool expanded = false,
}) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await showChat(tester, chat);
  await showDecision(tester, decision, expanded: expanded);
}

/// Scrolls the side panel's decision to its end, as the page's built
/// drawing is shot to show its commits, and waits out what it moves.
Future<void> scrollPanelToItsEnd(WidgetTester tester) async {
  await tester.drag(
    find
        .descendant(
          of: find.byType(DecisionPane),
          matching: find.byType(Scrollable),
        )
        .first,
    const Offset(0, -2000),
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

/// P8 patched to v2, as the expanded and settled states have it.
final p8Patched = DecisionsPage.p8.copyWith(latestVersion: 2);

/// P8 settled on A.
final p8Settled = DecisionsPage.p8.copyWith(
  state: DecisionState.settled,
  latestVersion: 2,
);

void main() {
  testWidgets('Given the card drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    final size = await captureWindow(tester, 'card.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the card drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    final size = await captureWindow(tester, 'card.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the expanded drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Patched),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
      expanded: true,
    );

    final size = await captureWindow(tester, 'expanded.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the expanded drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Patched),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Patched},
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
      expanded: true,
    );

    final size = await captureWindow(tester, 'expanded.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the several drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(),
      chat: DecisionsPage.brief.id,
      decision: DecisionsPage.p3.id,
    );

    final size = await captureWindow(tester, 'several.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the several drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(),
      chat: DecisionsPage.brief.id,
      decision: DecisionsPage.p3.id,
    );

    final size = await captureWindow(tester, 'several.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the embeds drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p10.id,
    );

    final size = await captureWindow(tester, 'embeds.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the embeds drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p10),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p10.id,
    );

    final size = await captureWindow(tester, 'embeds.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the goes drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p17.id,
    );

    final size = await captureWindow(tester, 'goes.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the goes drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.p17),
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p17.id,
    );

    final size = await captureWindow(tester, 'goes.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the settled drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Settled),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    final size = await captureWindow(tester, 'settled.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the settled drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Settled),
        views: {DecisionsPage.p8.id: DecisionsPage.p8Settled},
      ),
      chat: DecisionsPage.designPages.id,
      decision: DecisionsPage.p8.id,
    );

    final size = await captureWindow(tester, 'settled.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the built drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.light,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
      ),
      chat: ChatState.search.id,
      decision: DecisionsPage.rows.id,
    );

    final size = await captureWindow(tester, 'built.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the built drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawDecision(
      tester,
      Brightness.dark,
      backend: DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
      ),
      chat: ChatState.search.id,
      decision: DecisionsPage.rows.id,
    );

    final size = await captureWindow(tester, 'built.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given the built drawing scrolled to its commits in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
        ),
        chat: ChatState.search.id,
        decision: DecisionsPage.rows.id,
      );
      await scrollPanelToItsEnd(tester);

      final size = await captureWindow(tester, 'commits.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the built drawing scrolled to its commits in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          decisions: DecisionsPage.decisionsWith(DecisionsPage.rows),
        ),
        chat: ChatState.search.id,
        decision: DecisionsPage.rows.id,
      );
      await scrollPanelToItsEnd(tester);

      final size = await captureWindow(tester, 'commits.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Home with the decisions drawing on the phone in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);

      final size = await captureWindow(tester, 'decisions-home.light');

      expect(size, phoneScreen);
    },
  );

  testWidgets(
    'Given Home with the decisions drawing on the phone in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's screen.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      setWindowSize(tester, phoneScreen);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await readDecisions(tester);

      final size = await captureWindow(tester, 'decisions-home.dark');

      expect(size, phoneScreen);
    },
  );
}
