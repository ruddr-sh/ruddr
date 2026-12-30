import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/answered.dart';
import '../support/captures.dart';
import '../support/issue_answered.dart';
import '../support/issue_beside.dart';
import '../support/motion.dart';
import '../support/system.dart';

// Captures of an issue beside its chat (A752): #6150, given to Release notes,
// from its card and from the chip of the answer to your note on it, in a 1920
// window and at a desktop drawing's size, and given the window, light and
// dark.

/// A wide screen's window.
const _wideWindow = Size(1920, 1080);

/// Release notes with #6150's card, and an answer to your note on it.
Future<FakeBackend> _answered() => backendAnswering(
  note: 'Which berth hits it?',
  answer: 'Berth 12, on Windows alone.',
);

/// #6150 beside Release notes at your note, from the answer's chip.
Future<void> _openFromChip(WidgetTester tester, {Size? window}) async {
  await startOnReleaseNotes(tester, await _answered(), window: window);
  await tester.tap(chipNamed(issueCalled));
  await settle(tester);
}

/// #6150 beside Release notes, from its card's Open issue.
Future<void> _openFromCard(WidgetTester tester, {Size? window}) async {
  await startOnReleaseNotes(tester, await _answered(), window: window);
  await clickOpenIssue(tester);
}

void main() {
  testWidgets(
    "Given #6150 opened from its answer's chip beside Release notes in a 1920 window, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openFromChip(tester, window: _wideWindow);

      final size = await captureWindow(tester, 'issue-beside-wide.light');

      expect(size, _wideWindow);
    },
  );

  testWidgets(
    "Given #6150 opened from its answer's chip beside Release notes in a 1920 window, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openFromChip(tester, window: _wideWindow);

      final size = await captureWindow(tester, 'issue-beside-wide.dark');

      expect(size, _wideWindow);
    },
  );

  testWidgets(
    "Given #6150 opened from its card beside Release notes at a desktop drawing's size, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openFromCard(tester);

      final size = await captureWindow(tester, 'issue-beside.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given #6150 opened from its card beside Release notes at a desktop drawing's size, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openFromCard(tester);

      final size = await captureWindow(tester, 'issue-beside.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given #6150 opened from its answer's chip beside Release notes at a desktop drawing's size, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openFromChip(tester);

      final size = await captureWindow(tester, 'issue-beside-thread');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given #6150 opened from its answer's chip and given the window by its ⤢, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _openFromChip(tester, window: _wideWindow);
      await clickInIssueBar(tester, 'Expand');

      final size = await captureWindow(tester, 'issue-beside-window.light');

      expect(size, _wideWindow);
    },
  );

  testWidgets(
    "Given #6150 opened from its answer's chip and given the window by its ⤢, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _openFromChip(tester, window: _wideWindow);
      await clickInIssueBar(tester, 'Expand');

      final size = await captureWindow(tester, 'issue-beside-window.dark');

      expect(size, _wideWindow);
    },
  );
}
