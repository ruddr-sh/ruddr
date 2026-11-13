import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/new_chat_runs_on_test.dart' show chooseRole, tapInCard;
import '../shell/own_default_test.dart' show serverLists;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart';
import 'picker_test.dart' show startDesk;

// A new chat on its agent's own default, as the server names it (S98;
// picker.md, *A new chat*, p2), beside design page 12's new chat states:
// in no role, its card on Claude's own and on Codex's; and while the server
// knows no agent's own.

/// Design page 12's new chat, opened from Design pages, on [backend], in
/// no role, its third chip's card open.
Future<void> drawNoRole(
  WidgetTester tester,
  Brightness brightness,
  FakeBackend backend,
) async {
  await startDesk(tester, brightness, backend);
  await tapPlus(tester);
  await tester.pump(motionLimit);
  await tester.pump();
  await chooseRole(tester, 'Coordinator', 'No role');
  await openRunsOn(tester);
}

/// The server's lists naming Claude's own Opus · high and Codex's own terra
/// · high, on design page 12's backend.
FakeBackend ownsBackend() =>
    PickerPage.backend(PickerPage.designPages)
      ..models = serverLists(
        claude: wire.RunsOn(model: 'Opus', effort: 'high'),
        codex: wire.RunsOn(model: 'terra', effort: 'high'),
      );

/// The new chat in no role, its card on Claude's own.
Future<void> drawOwnClaude(WidgetTester tester, Brightness brightness) =>
    drawNoRole(tester, brightness, ownsBackend());

/// The new chat in no role, its card on Codex's own.
Future<void> drawOwnCodex(WidgetTester tester, Brightness brightness) async {
  await drawNoRole(tester, brightness, ownsBackend());
  await tapInCard(tester, 'Codex');
}

/// The new chat in no role, its card open while the server knows no agent's
/// own.
Future<void> drawOwnNone(WidgetTester tester, Brightness brightness) =>
    drawNoRole(
      tester,
      brightness,
      PickerPage.backend(PickerPage.designPages)..models = serverLists(),
    );

void main() {
  testWidgets("Given a new chat in no role on Claude's own in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOwnClaude(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-own-claude.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a new chat in no role on Claude's own in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOwnClaude(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-own-claude.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a new chat in no role on Codex's own in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOwnCodex(tester, Brightness.light);

    final size = await captureWindow(tester, 'picker-own-codex.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a new chat in no role on Codex's own in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawOwnCodex(tester, Brightness.dark);

    final size = await captureWindow(tester, 'picker-own-codex.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given a new chat in no role, the server knowing no agent's own, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawOwnNone(tester, Brightness.light);

      final size = await captureWindow(tester, 'picker-own-none.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a new chat in no role, the server knowing no agent's own, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawOwnNone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'picker-own-none.dark');

      expect(size, desktopDrawing);
    },
  );
}
