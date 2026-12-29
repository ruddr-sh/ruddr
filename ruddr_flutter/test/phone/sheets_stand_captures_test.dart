import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/ask_once.dart';
import '../support/captures.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/pause_all.dart' show holdButton, pullHold;
import '../support/pause_steps.dart' show sheetButton;
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/standing_sheets.dart';
import '../support/system.dart';
import '../support/unreached_head.dart' show serverGoes;
import 'pause_steps_test.dart' show tapPauseAll;
import 'providers_sheet_test.dart' show resetNow;

// Captures of the phone's sheets with the PC out of reach (A570): Machine's,
// what it says as Pause all is held, Providers' with a question over it, and
// Pause all's, as it asks and as it waits for you.

/// How long the next try is away as the PC goes.
const _nextTry = Duration(hours: 1);

/// Starts on [machine] in [brightness], opens [sheet], and has the PC go.
Future<void> _showOut(
  WidgetTester tester,
  Brightness brightness,
  Machine machine,
  Future<void> Function() sheet,
) async {
  setSystemBrightness(tester, brightness);
  final backend = pairedWithStudio(machine);
  await showPhone(tester, backend);
  await sheet();
  await serverGoes(tester, backend, after: _nextTry);
}

void main() {
  testWidgets(
    "Given Machine's sheet on the phone, its PC out of reach, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showOut(
        tester,
        Brightness.light,
        MachineDrawn.pc,
        () => openMachineSheet(tester),
      );

      final size = await captureWindow(tester, 'sheet-out-machine.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Machine's sheet on the phone, its PC out of reach, Pause all held, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showOut(
        tester,
        Brightness.dark,
        MachineDrawn.pc,
        () => openMachineSheet(tester),
      );
      await pullHold(
        tester,
        inMachinePanel(holdButton('Hold to pause all')),
        kind: PointerDeviceKind.touch,
      );

      final size = await captureWindow(tester, 'sheet-out-pressed.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Providers' sheet on the phone, its PC out of reach, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showOut(
        tester,
        Brightness.light,
        ProvidersDrawn.machine,
        () => openProvidersSheet(tester),
      );

      final size = await captureWindow(tester, 'sheet-out-providers.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Reset now's question over Providers' sheet on the phone, its PC out of reach, Reset now tapped, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showOut(
        tester,
        Brightness.light,
        ProvidersDrawn.machine,
        () async {
          await openProvidersSheet(tester);
          await tapInProviders(tester, resetNow);
        },
      );
      await tapInProviders(tester, inQuestion(find.text('Reset now')));

      final size = await captureWindow(tester, 'sheet-out-question.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Pause all's question on the phone, its PC out of reach, Pause all tapped, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = await tapPauseAll(
        tester,
        PauseStepsPage.running,
        size: phoneDrawing,
      );
      await serverGoes(tester, backend, after: _nextTry);
      await tester.tap(sheetButton('Pause all'));
      await settle(tester);

      final size = await captureWindow(tester, 'sheet-out-pause-asks.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Pause all waiting for you on the phone, Retry fix's push asking Allow?, its PC out of reach, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = await tapPauseAll(tester, [
        for (final chat in PauseStepsPage.running)
          chat.id == ChatState.retryFix.id
              ? chat.copyWith(approvals: ChatState.retryFix.approvals)
              : chat,
      ], size: phoneDrawing);
      await serverGoes(tester, backend, after: _nextTry);

      final size = await captureWindow(tester, 'sheet-out-pause-waits.dark');

      expect(size, phoneDrawing);
    },
  );
}
