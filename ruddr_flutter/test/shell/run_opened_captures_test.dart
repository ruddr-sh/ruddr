import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_opened.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/captures.dart';
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/opened_runs.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';

// Captures of what a click on something that runs under an agent opens (A766;
// design page 150), for the coordinator to hold to the drawings: `#open-sub`,
// `#open-cmd` and `#open-done` on the desktop at 1280 × 800, and the phone's A
// subagent, each in the light and the dark theme. The steps of each run are opened
// by a click on their last, as the page draws them.

const _map = 'Map the review pane as built';
const _lastStep = 'review_rows.dart';

/// Shows [chat] on [backend] in [brightness], on the desktop or [onPhone].
Future<void> _show(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
  Brightness brightness, {
  bool onPhone = false,
}) async {
  setSystemBrightness(tester, brightness);
  await (onPhone ? startPhoneOnHeld : startOnHeld)(tester, backend, chat: chat);
}

/// Shows `map`'s run opened from its line, its steps opened.
Future<void> _showSub(
  WidgetTester tester,
  Brightness brightness, {
  bool onPhone = false,
}) async {
  await _show(
    tester,
    OpenedRuns.atWork(),
    OpenedRuns.drawings,
    brightness,
    onPhone: onPhone,
  );
  await clickLine(tester, _map);
  await clickRun(tester, inRun(_lastStep));
}

/// Shows the oldest of Release desk's commands opened from its row.
Future<void> _showCommand(WidgetTester tester, Brightness brightness) async {
  await _show(
    tester,
    OpenedRuns.withCommand(OpenedRuns.machines()),
    OpenedRuns.desk,
    brightness,
  );
  await clickLine(tester, '8 commands running');
  await clickRun(tester, find.text(HeldPage.eight.commands.first.words!));
}

/// Shows `map`'s run once it's done, opened from its call in its agent's run, both
/// runs' steps opened.
Future<void> _showDone(WidgetTester tester, Brightness brightness) async {
  await _show(
    tester,
    HeldPage.backend(
      HeldPage.drawings(BackgroundRuns.none),
      items: OpenedRuns.thread(OpenedRuns.started),
    )..tellRun(
      OpenedRuns.drawings,
      OpenedRuns.ended(RunEnding.done),
      items: OpenedRuns.itemsAtLast,
    ),
    OpenedRuns.drawings,
    brightness,
  );
  await clickRun(tester, find.text("Extract the viewer's styles"));
  await clickRun(tester, find.text(_map));
  await clickRun(tester, inRun(_lastStep));
}

void main() {
  testWidgets(
    "Given Review drawings open, its agent at work with a subagent, its run open beside it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showSub(tester, Brightness.light);

      final size = await captureWindow(tester, 'held-open-sub.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Review drawings open, its agent at work with a subagent, its run open beside it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showSub(tester, Brightness.dark);

      final size = await captureWindow(tester, 'held-open-sub.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, one of the commands its agent left running open beside it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showCommand(tester, Brightness.light);

      final size = await captureWindow(tester, 'held-open-cmd.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Release desk open, one of the commands its agent left running open beside it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showCommand(tester, Brightness.dark);

      final size = await captureWindow(tester, 'held-open-cmd.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Review drawings open, its subagents done, one's run open beside it from its call, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDone(tester, Brightness.light);

      final size = await captureWindow(tester, 'held-open-done.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Review drawings open, its subagents done, one's run open beside it from its call, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await _showDone(tester, Brightness.dark);

      final size = await captureWindow(tester, 'held-open-done.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a subagent's run of Review drawings open on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _showSub(tester, Brightness.light, onPhone: true);

      final size = await captureWindow(tester, 'held-phone-sub.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a subagent's run of Review drawings open on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await _showSub(tester, Brightness.dark, onPhone: true);

      final size = await captureWindow(tester, 'held-phone-sub.dark');

      expect(size, phoneDrawing);
    },
  );
}
