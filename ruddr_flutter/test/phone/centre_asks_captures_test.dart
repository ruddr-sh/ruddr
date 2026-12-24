import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/agents_page_fixtures.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'providers_sheet_test.dart' show resetNow;

// Captures of the phone's Reset now and a chat's Delete (L538), each asking
// at the screen's centre over the whole screen dimmed, in the light theme
// and the dark, at the drawing's size, for the coordinator to hold to
// Unpair's question on design page 102.

/// Design page 24's providers on the phone, Codex's account holding 2
/// resets, in [brightness], with Reset now tapped in Providers' sheet.
Future<void> askResetNow(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhone(tester, FakeBackend(machine: ProvidersDrawn.machine));
  await openProvidersSheet(tester);
  await tapInProviders(tester, resetNow);
}

/// Design page 17's chats on the phone, Triage open, in [brightness], with
/// Delete… chosen in its ⋮.
Future<void> askDelete(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showAgentsPageOnPhone(
    tester,
    AgentsPage.backend(),
    chat: AgentsPage.triage.id,
  );
  await chooseInChatMenu(tester, 'Delete…');
}

void main() {
  readsSemantics();

  testWidgets(
    "Given design page 24's providers on the phone, Codex's account holding 2 resets, in the light theme, "
    'when Reset now is tapped and the window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await askResetNow(tester, Brightness.light);

      final size = await captureWindow(tester, 'reset-now-phone-ask.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given design page 24's providers on the phone, Codex's account holding 2 resets, in the dark theme, "
    'when Reset now is tapped and the window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await askResetNow(tester, Brightness.dark);

      final size = await captureWindow(tester, 'reset-now-phone-ask.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the phone, Triage open, in the light theme, "
    'when Delete… is chosen in its ⋮ and the window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await askDelete(tester, Brightness.light);

      final size = await captureWindow(tester, 'delete-phone-ask.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats on the phone, Triage open, in the dark theme, "
    'when Delete… is chosen in its ⋮ and the window is captured, '
    'then the capture is the size of the drawing.',
    (tester) async {
      await askDelete(tester, Brightness.dark);

      final size = await captureWindow(tester, 'delete-phone-ask.dark');

      expect(size, phoneDrawing);
    },
  );
}
