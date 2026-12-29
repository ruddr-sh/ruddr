import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/pc_presence.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'live_terminal_test.dart' show openRetryFixScreen;
import 'quick_note_test.dart' show openNoteDialog;

// L596: a working agent's face rests once nobody has touched the window for
// 5 minutes, as it does while the window isn't focused, and the first touch
// moves it again (avatars.md, *Light on the GPU*).

/// The face of [ChatState.designPages] on its row, which works.
final face = find.descendant(
  of: find.ancestor(
    of: find.text('Design pages · kestrel'),
    matching: find.byType(ChatRow),
  ),
  matching: find.byType(Avatar),
);

/// A fake server whose one chat, Design pages, works.
FakeBackend designPagesAtWork() => FakeBackend(chats: [ChatState.designPages]);

/// Starts the app on [backend] in [frame], a desktop window, with the PC's
/// [presence] when given.
Future<void> startAtWork(
  WidgetTester tester, {
  required FakeFrame frame,
  FakeBackend? backend,
  PcPresence? presence,
}) => pumpApp(
  tester,
  backend: backend ?? designPagesAtWork(),
  frame: frame,
  overrides: [
    if (presence != null) pcPresenceProvider.overrideWithValue(presence),
  ],
);

/// Whether the face moves, or stands still in its ring of ink.
enum FaceIs { moving, resting }

/// Lets what just happened fade in, then reads the face over one of its
/// steps: it moves with no ring, or it stands still in its ring; anything
/// between fails.
Future<FaceIs> readFace(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(motionLimit);
  final from = riseOf(tester, face);
  await tester.pump(Motion.loopStep);
  await tester.pump(Motion.loopStep);
  final moves = riseOf(tester, face) != from;
  final ring = opacityOf(tester, inkRingOn(tester, face));
  return switch ((moves, ring)) {
    (true, 0) => FaceIs.moving,
    (false, 1) => FaceIs.resting,
    _ => throw TestFailure('It moves: $moves, its ring $ring opaque.'),
  };
}

void main() {
  group('Given an agent at work in a focused window nobody touches,', () {
    testWidgets('when just under 5 minutes pass, '
        'then its face still moves.', (tester) async {
      await startAtWork(tester, frame: FakeFrame());

      await tester.pump(awayAfter - const Duration(seconds: 2));
      final after = await readFace(tester);

      expect(after, FaceIs.moving);
    });

    testWidgets('when 5 minutes pass, '
        'then its face rests.', (tester) async {
      await startAtWork(tester, frame: FakeFrame());

      await tester.pump(awayAfter);
      final after = await readFace(tester);

      expect(after, FaceIs.resting);
    });

    testWidgets('when 5 minutes pass, '
        'then the app, which asked a frame a step, asks none.', (tester) async {
      await startAtWork(tester, frame: FakeFrame());
      await tester.pump(motionLimit);
      final before = await framesAskedOver(tester, Motion.loopStep * 2);

      await tester.pump(awayAfter);
      await tester.pump(motionLimit);
      final after = await framesAskedOver(tester, Motion.loopStep * 2);

      expect((before, after), (2, 0));
    });

    testWidgets('when 5 minutes pass with a line of its agent each minute, '
        'then its face rests.', (tester) async {
      final backend = designPagesAtWork();
      await startAtWork(tester, frame: FakeFrame(), backend: backend);

      for (var minute = 1; minute <= 5; minute++) {
        await tester.pump(const Duration(minutes: 1));
        backend.chats = [
          ChatState.designPages.copyWith(latest: 'Drew view $minute.'),
        ];
        await tester.pump();
      }
      final drawn = find.text('Drew view 5.').evaluate().length;
      final after = await readFace(tester);

      expect((drawn, after), (1, FaceIs.resting));
    });

    testWidgets('when it loses the focus after 4 minutes, has it again, '
        'and 4 more minutes pass, '
        'then its face still moves.', (tester) async {
      final frame = FakeFrame();
      await startAtWork(tester, frame: frame);

      await tester.pump(const Duration(minutes: 4));
      frame.focused.value = false;
      await tester.pump();
      frame.focused.value = true;
      await tester.pump(const Duration(minutes: 4));
      final after = await readFace(tester);

      expect(after, FaceIs.moving);
    });
  });

  group(
    'Given an agent at work in a focused window nobody has touched for 5 minutes,',
    () {
      testWidgets('when the pointer moves over it, '
          'then its face moves again.', (tester) async {
        await startAtWork(tester, frame: FakeFrame());
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: const Offset(300, 300));
        await tester.pump(awayAfter);
        final left = await readFace(tester);

        await mouse.moveTo(const Offset(310, 300));
        final after = await readFace(tester);

        expect([left, after], [FaceIs.resting, FaceIs.moving]);
      });

      testWidgets('when a button is pressed in it, '
          'then its face moves again.', (tester) async {
        await startAtWork(tester, frame: FakeFrame());
        await tester.pump(awayAfter);
        final left = await readFace(tester);

        final press = await tester.startGesture(const Offset(1, 1));
        final after = await readFace(tester);
        await press.up();

        expect([left, after], [FaceIs.resting, FaceIs.moving]);
      });

      testWidgets('when the wheel turns over it, '
          'then its face moves again.', (tester) async {
        await startAtWork(tester, frame: FakeFrame());
        await tester.pump(awayAfter);
        final left = await readFace(tester);

        await tester.sendEventToBinding(
          const PointerScrollEvent(
            position: Offset(300, 300),
            scrollDelta: Offset(0, 20),
          ),
        );
        final after = await readFace(tester);

        expect([left, after], [FaceIs.resting, FaceIs.moving]);
      });

      testWidgets('when a touchpad scrolls over it, '
          'then its face moves again.', (tester) async {
        await startAtWork(tester, frame: FakeFrame());
        await tester.pump(awayAfter);
        final left = await readFace(tester);

        await tester.trackpadFling(
          find.byType(ChatRow),
          const Offset(0, 20),
          200,
        );
        final after = await readFace(tester);

        expect([left, after], [FaceIs.resting, FaceIs.moving]);
      });

      testWidgets('when it goes behind another and comes in front, '
          'then its face moves again.', (tester) async {
        final frame = FakeFrame();
        await startAtWork(tester, frame: frame);
        await tester.pump(awayAfter);
        final left = await readFace(tester);

        frame.focused.value = false;
        await tester.pump(motionLimit);
        frame.focused.value = true;
        final after = await readFace(tester);

        expect([left, after], [FaceIs.resting, FaceIs.moving]);
      });

      testWidgets('when it goes behind another, '
          'then its face rests still.', (tester) async {
        final frame = FakeFrame();
        await startAtWork(tester, frame: frame);
        await tester.pump(awayAfter);
        final left = await readFace(tester);

        frame.focused.value = false;
        final after = await readFace(tester);

        expect([left, after], [FaceIs.resting, FaceIs.resting]);
      });
    },
  );

  testWidgets(
    "Given an agent at work beside another's terminal, nobody at the window for 5 minutes, "
    'when a key goes to the terminal, '
    'then its face moves again.',
    (tester) async {
      final backend = FakeBackend(
        chats: [ChatState.designPages, FailedState.blocked],
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await openRetryFixScreen(tester, backend);
      await tester.pump(awayAfter);
      final left = await readFace(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      final after = await readFace(tester);

      expect([left, after], [FaceIs.resting, FaceIs.moving]);
    },
  );

  testWidgets(
    'Given an agent at work beside an open note, nobody at the window for 5 minutes, '
    'when a key goes to the note, '
    'then its face moves again.',
    (tester) async {
      await startAtWork(tester, frame: FakeFrame());
      await openNoteDialog(tester);
      await tester.pump(awayAfter);
      final left = await readFace(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      final after = await readFace(tester);

      expect([left, after], [FaceIs.resting, FaceIs.moving]);
    },
  );

  // What a page's own view keeps to itself, a key typed in it on Windows,
  // reaches the app as the PC's last input alone.
  testWidgets(
    'Given an agent at work in a focused window, whose page alone is typed in, '
    'when 5 minutes pass, '
    'then its face still moves.',
    (tester) async {
      await startAtWork(
        tester,
        frame: FakeFrame(),
        presence: FakePresence(idle: const Duration(seconds: 1)),
      );

      await tester.pump(awayAfter);
      final after = await readFace(tester);

      expect(after, FaceIs.moving);
    },
  );

  testWidgets(
    'Given an agent at work in a focused window, nobody at the PC for 5 minutes, '
    'when a key goes to its page alone, '
    "then its face moves again by the PC's next reading.",
    (tester) async {
      final presence = FakePresence(idle: const Duration(minutes: 1));
      await startAtWork(tester, frame: FakeFrame(), presence: presence);
      presence.idle = awayAfter;
      await tester.pump(awayAfter);
      final left = await readFace(tester);

      presence.idle = Duration.zero;
      await tester.pump(presenceRead);
      final after = await readFace(tester);

      expect([left, after], [FaceIs.resting, FaceIs.moving]);
    },
  );

  testWidgets('Given an agent at work in a focused window, its PC in use, '
      'when its screen locks and you type at the lock, the window keeping the focus, '
      "then its face rests by the PC's next reading (A623).", (tester) async {
    final presence = FakePresence(idle: Duration.zero);
    await startAtWork(tester, frame: FakeFrame(), presence: presence);

    presence.locked = true;
    await tester.pump(presenceRead);
    final after = await readFace(tester);

    expect(after, FaceIs.resting);
  });

  testWidgets(
    'Given an agent at work in a focused window behind a locked screen, '
    'when you unlock it, '
    "then its face moves again by the PC's next reading (A623).",
    (tester) async {
      final presence = FakePresence(idle: Duration.zero)..locked = true;
      await startAtWork(tester, frame: FakeFrame(), presence: presence);
      await tester.pump(presenceRead);
      final locked = await readFace(tester);

      presence.locked = false;
      await tester.pump(presenceRead);
      final after = await readFace(tester);

      expect([locked, after], [FaceIs.resting, FaceIs.moving]);
    },
  );

  testWidgets("Given an agent at work on a desktop that tells no input's time, "
      'when 5 minutes pass with nobody at the window, '
      'then its face rests.', (tester) async {
    await startAtWork(
      tester,
      frame: FakeFrame(),
      presence: FakePresence(idle: null),
    );

    await tester.pump(awayAfter);
    final after = await readFace(tester);

    expect(after, FaceIs.resting);
  });

  testWidgets(
    'Given an agent at work under reduced motion, nobody at the window for 5 minutes, '
    'when the pointer moves over it, '
    'then its face rests still.',
    (tester) async {
      setReducedMotion(tester);
      await startAtWork(tester, frame: FakeFrame());
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(300, 300));
      await tester.pump(awayAfter);

      await mouse.moveTo(const Offset(310, 300));
      final after = await readFace(tester);

      expect(after, FaceIs.resting);
    },
  );

  group('Given an agent at work on a phone whose screen stays on,', () {
    testWidgets('when nobody touches it for 5 minutes, '
        'then its face rests.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: designPagesAtWork());

      await tester.pump(awayAfter);
      final after = await readFace(tester);

      expect(after, FaceIs.resting);
    });

    testWidgets('when nobody touches it for 5 minutes and a finger does, '
        'then its face moves again.', (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: designPagesAtWork());

      await tester.pump(awayAfter);
      final left = await readFace(tester);
      final finger = await tester.startGesture(const Offset(1, 1));
      final after = await readFace(tester);
      await finger.up();

      expect([left, after], [FaceIs.resting, FaceIs.moving]);
    });

    testWidgets('when the app leaves after 5 minutes and comes back, '
        'then its face moves again.', (tester) async {
      setPhoneDrawingSize(tester);
      addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
      await pumpApp(tester, backend: designPagesAtWork());

      await tester.pump(awayAfter);
      final left = await readFace(tester);
      await moveAppTo(tester, AppLifecycleState.paused);
      await moveAppTo(tester, AppLifecycleState.resumed);
      final after = await readFace(tester);

      expect([left, after], [FaceIs.resting, FaceIs.moving]);
    });
  });
}
