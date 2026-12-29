import 'package:flutter/gestures.dart'
    show PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';

// What a desktop tells the server as you leave its PC (S838; calls/p4 A):
// the calls it showed with no key, click or wheel after them, by the PC's 5
// minutes or its lock, which go to your phone from there. One you touched it
// after, one that waits for you no more, and one that only finished, stay as
// they are. A bare move of the mouse is no touch.

/// Lets the desktop read the PC's presence once more, and the server hear
/// what it tells.
Future<void> readPc(WidgetTester tester) async {
  await tester.pump(presenceRead);
  await deliver(tester);
}

/// Moves the mouse in the window, no button pressed.
Future<TestGesture> moveMouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(400, 300));
  await mouse.moveTo(const Offset(420, 320));
  await tester.pump();
  return mouse;
}

/// Turns the mouse's wheel over the window.
Future<void> rollWheel(WidgetTester tester) async {
  await tester.sendEventToBinding(
    const PointerScrollEvent(
      position: Offset(400, 300),
      scrollDelta: Offset(0, 1),
    ),
  );
  await tester.pump();
}

/// The first of the keys that lock the PC, as the window hears it at once.
void holdLockKey() => HardwareKeyboard.instance.handleKeyEvent(
  const KeyDownEvent(
    physicalKey: PhysicalKeyboardKey.metaLeft,
    logicalKey: LogicalKeyboardKey.metaLeft,
    timeStamp: Duration.zero,
  ),
);

/// That key let go, once the PC is unlocked.
void letLockKeyGo() => HardwareKeyboard.instance.handleKeyEvent(
  const KeyUpEvent(
    physicalKey: PhysicalKeyboardKey.metaLeft,
    logicalKey: LogicalKeyboardKey.metaLeft,
    timeStamp: Duration.zero,
  ),
);

/// What the server last heard: whether the app is in front, the calls it
/// showed you, and those it showed nobody.
(bool, String, String) lastPlace(FakeBackend backend) {
  final place = backend.places.last;
  return (place.front, place.shown.join(','), place.unseen.join(','));
}

void main() {
  final checkId = '${CallsPage.screenCheck.id}';

  testWidgets(
    "Given the desktop app in front on Search's chat, Observações's check in its toast, "
    'when 5 minutes pass with no key or click, '
    'then the server hears you left, and that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);

      await tester.pump(awayAfter);
      await readPc(tester);

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, "
    'when 5 minutes pass with no key or click, '
    'then no place told the server you were in front with a call shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);

      await tester.pump(awayAfter);
      await readPc(tester);

      expect(
        backend.places.where((place) => place.front && place.unseen.isNotEmpty),
        isEmpty,
      );
    },
  );

  testWidgets(
    "Given the desktop app in front on Search's chat, which its own decision called in, "
    'when 5 minutes pass with no key or click, '
    'then the server hears that nobody read it there.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(
        tester,
        backend,
        shownAs(CallsPage.searchDecision, CallShow.toast),
      );

      await tester.pump(awayAfter);
      await readPc(tester);

      expect(lastPlace(backend), (false, '', '${CallsPage.searchDecision.id}'));
    },
  );

  testWidgets("Given Observações's check in the desktop's toast, "
      'when the PC locks a minute later, '
      'then the server hears that the check was shown to nobody.', (
    tester,
  ) async {
    final backend = callsBackend();
    final pc = AgingPresence();
    await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
    await tester.pump(const Duration(seconds: 1));
    await deliverCall(tester, backend, CallsPage.screenCheck);

    await tester.pump(const Duration(minutes: 1));
    pc.locked = true;
    await readPc(tester);

    expect(lastPlace(backend), (false, '', checkId));
  });

  testWidgets(
    "Given Observações's check in the desktop's toast, "
    'when you lock the PC by its keys a minute later, a reading coming between the keys and the lock, '
    'then the server hears that the check was shown to nobody all the same.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(const Duration(minutes: 1));

      pc.asItReads = () {
        holdLockKey();
        pc.use();
      };
      await readPc(tester);
      pc.locked = true;
      await readPc(tester);
      letLockKeyGo();

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets("Given Observações's check in the desktop's toast, "
      'when you turn the wheel over the window at the fourth minute, and leave for 5, '
      'then the server hears that the check was shown to you.', (tester) async {
    final backend = callsBackend();
    final pc = AgingPresence();
    await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
    await tester.pump(const Duration(seconds: 1));
    await deliverCall(tester, backend, CallsPage.screenCheck);

    await tester.pump(const Duration(minutes: 4));
    pc.use();
    await rollWheel(tester);
    await tester.pump(awayAfter);
    await readPc(tester);

    expect(lastPlace(backend), (false, checkId, ''));
  });

  testWidgets(
    "Given Observações's check in the desktop's toast, "
    'when the mouse only moves in the window at the fourth minute, and 5 more pass, '
    'then the server hears that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);

      await tester.pump(const Duration(minutes: 4));
      pc.use();
      final mouse = await moveMouse(tester);
      await tester.pump(awayAfter);
      await readPc(tester);
      await mouse.removePointer();

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, "
    'when the mouse only moves away to another screen, where the PC alone tells of it, and the PC locks a minute later, '
    'then the server hears that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);

      final mouse = await moveMouse(tester);
      await mouse.removePointer();
      await tester.pump(const Duration(seconds: 1));
      pc.use();
      await tester.pump(const Duration(minutes: 1));
      pc.locked = true;
      await readPc(tester);

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, the mouse on another screen since the app started, "
    'when it only moves there, where the PC alone tells of it, and the PC locks a minute later, '
    'then the server hears that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);

      await tester.pump(const Duration(seconds: 30));
      pc.use();
      await tester.pump(const Duration(minutes: 1));
      pc.locked = true;
      await readPc(tester);

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, and 20 agents that finished in it after, "
    'when 5 minutes pass with no key or click, '
    'then the server hears that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);
      for (var finished = 0; finished < 20; finished++) {
        await deliverCall(
          tester,
          backend,
          shownAs(
            CallsPage.cadernosFinished,
            CallShow.toast,
            id: 1000 + finished,
          ),
        );
      }

      await tester.pump(awayAfter);
      await readPc(tester);

      expect(backend.places.last.unseen, [CallsPage.screenCheck.id]);
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, the mouse resting over the window, "
    "when you type in a page's own view at the fourth minute, which the PC alone tells of, and leave for 5, "
    'then the server hears that the check was shown to you.',
    (tester) async {
      final backend = callsBackend();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
      final mouse = await moveMouse(tester);
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);

      await tester.pump(const Duration(minutes: 4));
      pc.use();
      await tester.pump(awayAfter);
      await readPc(tester);
      await mouse.removePointer();

      expect(lastPlace(backend), (false, checkId, ''));
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, "
    'when another window takes the focus with no key or click, and 5 minutes pass, '
    'then the server hears that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final frame = FakeFrame();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: frame, presence: pc);
      await tester.pump(const Duration(seconds: 10));
      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(const Duration(seconds: 10));

      frame.focused.value = false;
      await tester.pump(awayAfter);
      await readPc(tester);

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets(
    "Given Observações's check in the desktop's toast, and another window that took the focus with no key or click, "
    'when the mouse only moves there a minute later, and 5 pass, '
    'then the server hears that the check was shown to nobody.',
    (tester) async {
      final backend = callsBackend();
      final frame = FakeFrame();
      final pc = AgingPresence();
      await startOnSearch(tester, backend, frame: frame, presence: pc);
      await tester.pump(const Duration(seconds: 10));
      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(const Duration(seconds: 10));
      frame.focused.value = false;

      await tester.pump(const Duration(minutes: 1));
      pc.use();
      await tester.pump(awayAfter);
      await readPc(tester);

      expect(lastPlace(backend), (false, '', checkId));
    },
  );

  testWidgets("Given Observações's check in the desktop's toast, "
      'when you go on in another window, and leave the PC from there, '
      'then the server hears that the check was shown to you.', (tester) async {
    final backend = callsBackend();
    final frame = FakeFrame();
    final pc = AgingPresence();
    await startOnSearch(tester, backend, frame: frame, presence: pc);
    await tester.pump(const Duration(seconds: 10));
    await deliverCall(tester, backend, CallsPage.screenCheck);
    await tester.pump(const Duration(seconds: 10));

    pc.use();
    frame.focused.value = false;
    await tester.pump(awayAfter);
    await readPc(tester);

    expect(lastPlace(backend), (false, checkId, ''));
  });

  testWidgets("Given Retry fix's Allow? in the desktop's toast, "
      'when you answer it on the phone, and 5 minutes pass on the PC with no key or click, '
      'then the server hears of nothing shown to nobody.', (tester) async {
    final backend = callsBackend();
    final pc = AgingPresence();
    await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
    await tester.pump(const Duration(seconds: 1));
    await deliverCall(tester, backend, CallsPage.retryPush);

    backend.chats = [
      for (final chat in backend.chats)
        chat.id == ChatState.retryFix.id
            ? chat.copyWith(approvals: const [])
            : chat,
    ];
    await tester.pump(awayAfter);
    await readPc(tester);

    expect(backend.places.last.unseen, isEmpty);
  });

  testWidgets("Given Cadernos's finished turn in the desktop's toast, "
      'when 5 minutes pass with no key or click, '
      'then the server hears of nothing shown to nobody: it only finished.', (
    tester,
  ) async {
    final backend = callsBackend();
    final pc = AgingPresence();
    await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
    await tester.pump(const Duration(seconds: 1));
    await deliverCall(
      tester,
      backend,
      shownAs(CallsPage.cadernosFinished, CallShow.toast),
    );

    await tester.pump(awayAfter);
    await readPc(tester);

    expect(lastPlace(backend), (false, '${CallsPage.cadernosFinished.id}', ''));
  });

  testWidgets(
    "Given Observações's check shown to nobody on the PC you left, "
    "when the server passes it on, and it comes to the desktop as its notification, "
    'then the desktop shows it, and says no more that nobody saw it.',
    (tester) async {
      final backend = callsBackend();
      final notifications = FakeNotifications();
      final pc = AgingPresence();
      await startOnSearch(
        tester,
        backend,
        frame: FakeFrame(),
        notifications: notifications,
        presence: pc,
      );
      await tester.pump(const Duration(seconds: 1));
      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(awayAfter);
      await readPc(tester);

      await deliverCall(
        tester,
        backend,
        shownAs(CallsPage.screenCheck, CallShow.notification),
      );

      expect(
        [for (final call in notifications.shown) call.id],
        [CallsPage.screenCheck.id],
      );
      expect(backend.places.last.unseen, isEmpty);
    },
  );

  testWidgets("Given Observações's check shown to nobody on the PC you left, "
      'when you are back before it went, and the server calls it there again, '
      'then its toast shows again.', (tester) async {
    final backend = callsBackend();
    final pc = AgingPresence();
    await startOnSearch(tester, backend, frame: FakeFrame(), presence: pc);
    await tester.pump(const Duration(seconds: 1));
    await deliverCall(tester, backend, CallsPage.screenCheck);
    await tester.pump(awayAfter);
    await readPc(tester);

    pc.use();
    await readPc(tester);
    await deliverCall(tester, backend, CallsPage.screenCheck);
    await tester.pump(motionLimit);

    expect(onToast(find.text('Open')), findsOneWidget);
    expect(lastPlace(backend), (true, checkId, ''));
  });
}
