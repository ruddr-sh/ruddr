import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart' show drawingClock;
import '../support/captures.dart';
import '../support/computer_asleep.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart' show goThrough;
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_head_fixtures.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'compaction_test.dart' as chat;

// Captures of the phone while your computer sleeps (A669) beside design page
// 139's #phone: Home's foot, and the head of a chat, a thread and a decision,
// each asleep since 22:35 the evening before.

/// 22:35 on the evening before [day].
DateTime _eveningBefore(DateTime day) =>
    DateTime(day.year, day.month, day.day - 1, 22, 35);

/// Home on the phone, its computer asleep.
Future<void> _showHome(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = FakeBackend(
    machine: MachineDrawn.pc,
    chats: ChatState.atRest,
  );
  await showPhone(tester, backend);
  await studioSleeps(tester, backend, at: _eveningBefore(MachinePage.readAt));
}

/// Conflict resolution v2 on the phone at 07:02, as the page draws its phone,
/// its computer asleep.
Future<void> _showChat(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final now = DateTime(2026, 11, 15, 7, 2);
  final backend = PhoneHead.backend(team: 3, doors: PhoneHead.allDoors);
  await chat.openOnPhone(tester, backend, now: now, row: PhoneHead.row);
  await studioSleeps(tester, backend, at: _eveningBefore(now));
}

/// Design pages' Threads on the phone, its computer asleep.
Future<void> _showThread(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = Threaded.backend();
  await startThreadedPhone(tester, backend);
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
  await studioSleeps(tester, backend, at: _eveningBefore(threadsTime));
}

/// P8 on the phone, its computer asleep.
Future<void> _showDecision(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = DecisionsPage.backend(
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await showPhoneDecision(tester, backend, DecisionsPage.p8.id);
  await studioSleeps(
    tester,
    backend,
    at: _eveningBefore(DecisionsPage.drawnAt),
  );
}

void main() {
  testWidgets(
    "Given Home on the phone, its computer asleep, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showHome(tester, Brightness.light);

      final size = await captureWindow(tester, 'computer-asleep-home.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home on the phone, its computer asleep, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showHome(tester, Brightness.dark);

      final size = await captureWindow(tester, 'computer-asleep-home.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat on the phone, its computer asleep, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showChat(tester, Brightness.light);

      final size = await captureWindow(tester, 'computer-asleep-chat.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat on the phone, its computer asleep, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showChat(tester, Brightness.dark);

      final size = await captureWindow(tester, 'computer-asleep-chat.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's Threads on the phone, its computer asleep, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showThread(tester, Brightness.light);

      final size = await captureWindow(tester, 'computer-asleep-thread.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a chat's Threads on the phone, its computer asleep, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showThread(tester, Brightness.dark);

      final size = await captureWindow(tester, 'computer-asleep-thread.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a decision on the phone, its computer asleep, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showDecision(tester, Brightness.light);

      final size = await captureWindow(
        tester,
        'computer-asleep-decision.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a decision on the phone, its computer asleep, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _showDecision(tester, Brightness.dark);

      final size = await captureWindow(tester, 'computer-asleep-decision.dark');

      expect(size, phoneDrawing);
    },
  );
}
