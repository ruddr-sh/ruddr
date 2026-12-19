import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/system.dart';

// Resume all's sheet as design page 95 draws it (return/p1 A;
// `design/shell/return.html`): `#desk-a`, 7 of the 16 agents back and the
// rest coming back, and `#desk-back`, every agent back, the sheet gone and
// Pause all in the bar again; each in both themes.

/// The agents back on design page 95's `#desk-a`: Search with its
/// implementer and its reviewer, Home, Observações, Contagens and Design
/// pages.
final pageBack = {
  ChatState.search.id,
  const ChatId(22),
  const ChatId(23),
  ChatState.home.id,
  ChatState.observacoes.id,
  ChatState.contagens.id,
  ChatState.designPages.id,
};

/// Starts the app in a desktop window on every agent paused by Pause all,
/// on a server that brings none back yet, pulls Resume all, takes the
/// pointer away, and lets the terminals of [back] join, every agent let go.
Future<void> showReturn(WidgetTester tester, Set<ChatId> back) async {
  setDesktopDrawingSize(tester);
  final backend = await showPauseAll(
    tester,
    PauseAllPage.paused,
    backend: LateResumeAll.new,
    frame: FakeFrame(),
  );
  final press = await pressOn(tester, holdButton('Resume all'));
  await tester.pump(Motion.holdFor);
  await press.up();
  // The pointer leaves the bar's end, where Pause all comes back, so that
  // no hover or tip stands there.
  await press.moveTo(Offset.zero);
  await opens(tester);
  backend.chats = returnedOf(PauseAllPage.paused, back: back);
  await deliver(tester);
  await settle(tester);
}

void main() {
  testWidgets(
    'Given every agent paused by Pause all, Resume all pulled, and 7 of its 16 agents back, as design page 95 draws them, in the light theme, '
    'when the window is captured, '
    'then its sheet stands at Resuming all and the bar says Resuming · 7 of 16 back, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showReturn(tester, pageBack);

      final size = await captureWindow(tester, 'resume-all-a.light');

      expect(
        (
          sheet: find
              .descendant(of: pausingSheet, matching: find.text('Resuming all'))
              .evaluate()
              .length,
          says: barSays('Resuming · 7 of 16 back').evaluate().length,
          size: size,
        ),
        (sheet: 1, says: 1, size: desktopDrawing),
      );
    },
  );

  testWidgets(
    'Given every agent paused by Pause all, Resume all pulled, and 7 of its 16 agents back, as design page 95 draws them, in the dark theme, '
    'when the window is captured, '
    'then its sheet stands at Resuming all and the bar says Resuming · 7 of 16 back, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showReturn(tester, pageBack);

      final size = await captureWindow(tester, 'resume-all-a.dark');

      expect(
        (
          sheet: find
              .descendant(of: pausingSheet, matching: find.text('Resuming all'))
              .evaluate()
              .length,
          says: barSays('Resuming · 7 of 16 back').evaluate().length,
          size: size,
        ),
        (sheet: 1, says: 1, size: desktopDrawing),
      );
    },
  );

  testWidgets(
    'Given every agent paused by Pause all, Resume all pulled, and every agent back, in the light theme, '
    'when the window is captured, '
    'then no sheet stands and Pause all is in the bar again, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showReturn(tester, {
        for (final chat in PauseAllPage.paused) chat.id,
      });

      final size = await captureWindow(tester, 'resume-all-back.light');

      expect(
        (
          sheet: pausingSheet.evaluate().length,
          pauseAll: holdButton('Pause all').evaluate().length,
          size: size,
        ),
        (sheet: 0, pauseAll: 1, size: desktopDrawing),
      );
    },
  );

  testWidgets(
    'Given every agent paused by Pause all, Resume all pulled, and every agent back, in the dark theme, '
    'when the window is captured, '
    'then no sheet stands and Pause all is in the bar again, in a capture the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showReturn(tester, {
        for (final chat in PauseAllPage.paused) chat.id,
      });

      final size = await captureWindow(tester, 'resume-all-back.dark');

      expect(
        (
          sheet: pausingSheet.evaluate().length,
          pauseAll: holdButton('Pause all').evaluate().length,
          size: size,
        ),
        (sheet: 0, pauseAll: 1, size: desktopDrawing),
      );
    },
  );
}
