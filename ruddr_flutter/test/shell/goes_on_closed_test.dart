import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/clock_icon.dart';
import '../support/desktop_roots.dart';
import '../support/first_minutes.dart' show notAnsweringYet;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all_fixtures.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/refused_presses.dart' show diskFull;
import '../support/standing_sheets.dart' show toastWords;
import '../support/unreached_head.dart' show serverGoes;

// Ruddr with its window closed (platform.md, *With its window closed*; A546):
// ✕ leaves it by the clock, where it goes on calling you, once this device has
// reached a server of Ruddr's and where the desktop shows such icons; anywhere
// else ✕ ends it, as it always did.

/// Starts Ruddr in [frame] with [icon] by its clock, on Search's chat.
Future<void> startByTheClock(
  WidgetTester tester, {
  required FakeFrame frame,
  required FakeClockIcon icon,
  FakeClosedNote? note,
  FakeClosedTold? told,
  FakeBackend? backend,
  SystemNotifications? notifications,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend ?? callsBackend(),
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      ...byTheClock(icon, note: note, told: told),
      systemNotificationsProvider.overrideWithValue(notifications),
    ],
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Presses ✕, and lets what follows come.
Future<void> pressClose(WidgetTester tester) async {
  await tester.tap(findGlyph(Glyphs.close).first);
  await settle(tester);
}

/// Starts Ruddr on [chats] with its window closed and [icon] by the clock, on
/// a server that stops each agent at its step.
Future<FakeBackend> closedOn(
  WidgetTester tester,
  List<Chat> chats, {
  required ClosingFrame frame,
  required FakeClockIcon icon,
}) async {
  setDesktopDrawingSize(tester);
  final clock = drawingClock(PauseAllPage.drawnAt);
  final backend = PauseStepsPage.backend(chats, clock);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock,
    frame: frame,
    overrides: byTheClock(icon),
  );
  await settle(tester);
  frame.close();
  await settle(tester);
  return backend;
}

void main() {
  group(
    'Given Ruddr open on its server where the desktop shows icons by its clock,',
    () {
      testWidgets('when you press ✕, '
          'then its window closes, and its icon waits by the clock.', (
        tester,
      ) async {
        final frame = ClosingFrame();
        final icon = FakeClockIcon();
        await startByTheClock(tester, frame: frame, icon: icon);

        await pressClose(tester);

        expect(
          (closed: frame.closed.value, row: icon.row),
          (closed: true, row: 'Pause all'),
        );
        expect(frame.calls, isEmpty);
      });

      testWidgets('when you press ✕ for the first time on this device, '
          'then the system says that it still calls you.', (tester) async {
        final note = FakeClosedNote();
        await startByTheClock(
          tester,
          frame: ClosingFrame(),
          icon: FakeClockIcon(),
          note: note,
          told: FakeClosedTold(),
        );

        await pressClose(tester);

        expect(note.there, isTrue);
      });

      testWidgets('when you close it, open it and close it again, '
          'then the system says it once.', (tester) async {
        final icon = FakeClockIcon();
        final note = FakeClosedNote();
        await startByTheClock(
          tester,
          frame: ClosingFrame(),
          icon: icon,
          note: note,
          told: FakeClosedTold(),
        );

        await pressClose(tester);
        icon.pick(ClockPick.open);
        await settle(tester);
        await pressClose(tester);

        expect(note.times, 1);
      });
    },
  );

  group('Given Ruddr closed by the clock, words begun to Search,', () {
    late ClosingFrame frame;
    late FakeClockIcon icon;
    late FakeClosedNote note;
    late FakeBackend backend;
    late FakeNotifications notifications;

    /// Starts it, writes [words] to Search, and closes it, the first time on
    /// this device.
    Future<void> closeWith(WidgetTester tester, String words) async {
      frame = ClosingFrame();
      icon = FakeClockIcon();
      note = FakeClosedNote();
      backend = callsBackend();
      notifications = FakeNotifications();
      await startByTheClock(
        tester,
        frame: frame,
        icon: icon,
        note: note,
        told: FakeClosedTold(),
        backend: backend,
        notifications: notifications,
      );
      await writeInComposer(tester, words);
      await pressClose(tester);
    }

    testWidgets('when you click the icon, '
        'then the window is back on Search with your words in its box.', (
      tester,
    ) async {
      await closeWith(tester, 'Try it with no filter');

      icon.pick(ClockPick.open);
      await settle(tester);

      expect(frame.closed.value, isFalse);
      expect(containerOf(tester).read(openChatIdProvider), ChatState.search.id);
      expect(
        tester.widget<EditableText>(composerField).controller.text,
        'Try it with no filter',
      );
    });

    testWidgets('when the window is opened again, '
        'then neither its icon nor the notification is left.', (tester) async {
      await closeWith(tester, 'Try it with no filter');

      // As the next start of Ruddr has the runner open it.
      await frame.bringForward();
      await settle(tester);

      expect((row: icon.row, note: note.there), (row: null, note: false));
    });

    testWidgets("when Cadernos's turn ends, "
        'then the system shows the call.', (tester) async {
      await closeWith(tester, 'Try it with no filter');

      await deliverCall(tester, backend, CallsPage.cadernosFinished);

      expect(notifications.shown, [CallsPage.cadernosFinished]);
    });

    testWidgets("when you open Cadernos's call, "
        'then the window is back, on Cadernos.', (tester) async {
      await closeWith(tester, 'Try it with no filter');
      await deliverCall(tester, backend, CallsPage.cadernosFinished);

      notifications.open(CallsPage.cadernosFinished);
      await settle(tester);

      expect(frame.closed.value, isFalse);
      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatState.cadernos.id,
      );
    });

    testWidgets('when you pick Quit Ruddr in its menu, '
        'then it ends, its icon and the notification gone.', (tester) async {
      await closeWith(tester, 'Try it with no filter');

      icon.pick(ClockPick.quit);
      await settle(tester);

      expect(frame.calls, [FrameCall.quit]);
      expect((row: icon.row, note: note.there), (row: null, note: false));
    });

    testWidgets('when you pick Quit Ruddr on the notification, '
        'then it ends.', (tester) async {
      await closeWith(tester, 'Try it with no filter');

      note.pick(ClockPick.quit);
      await settle(tester);

      expect(frame.calls, [FrameCall.quit]);
    });
  });

  group('Given Ruddr closed by the clock,', () {
    testWidgets('when an agent of it starts to pause on another device, '
        "then its menu's second row says how far that is.", (tester) async {
      final icon = FakeClockIcon();
      final backend = await closedOn(
        tester,
        PauseStepsPage.running,
        frame: ClosingFrame(),
        icon: icon,
      );

      unawaited(backend.pauseAll());
      await settle(tester);

      expect(icon.row, matches(RegExp(r'^Pausing · \d+ of \d+ stopped$')));
    });

    testWidgets('when you pick Pause all, '
        'then its window opens on the sheet that asks, and nothing pauses.', (
      tester,
    ) async {
      final frame = ClosingFrame();
      final icon = FakeClockIcon();
      final backend = await closedOn(
        tester,
        PauseStepsPage.running,
        frame: frame,
        icon: icon,
      );

      icon.pick(ClockPick.pause);
      await settle(tester);

      expect(frame.closed.value, isFalse);
      expect(sheetButton('Pause all'), findsOneWidget);
      expect(backend.pauseAlls, isEmpty);
    });
  });

  testWidgets('Given every agent paused and Ruddr closed by the clock, '
      'when you pick Resume all, '
      'then they come back, its window still closed.', (tester) async {
    final frame = ClosingFrame();
    final icon = FakeClockIcon();
    final backend = await closedOn(
      tester,
      PauseStepsPage.paused,
      frame: frame,
      icon: icon,
    );
    final offered = icon.row;

    icon.pick(ClockPick.pause);
    await settle(tester);

    expect(offered, 'Resume all');
    expect(backend.resumeAlls, 1);
    expect(frame.closed.value, isTrue);
  });

  testWidgets(
    'Given every agent paused and Ruddr closed by the clock, on a PC whose full disk has its server refuse Resume all, '
    'when you pick Resume all, '
    "then its window opens, its toast saying the PC's disk is full under Resume all.",
    (tester) async {
      final frame = ClosingFrame();
      final icon = FakeClockIcon();
      final backend = await closedOn(
        tester,
        PauseStepsPage.paused,
        frame: frame,
        icon: icon,
      );
      backend.pressRefusal = diskFull;

      icon.pick(ClockPick.pause);
      await settle(tester);

      expect(tester.takeException(), diskFull);
      expect(
        {'closed': frame.closed.value, 'says': toastWords(tester)},
        {
          'closed': false,
          'says': ['Resume all', "Your PC's disk is full."],
        },
      );
    },
  );

  testWidgets(
    'Given every agent paused and Ruddr closed by the clock, the PC out of reach, '
    'when you pick Resume all, '
    "then its window opens, its toast saying This PC can't be reached, and nothing is asked.",
    (tester) async {
      final frame = ClosingFrame();
      final icon = FakeClockIcon();
      final backend = await closedOn(
        tester,
        PauseStepsPage.paused,
        frame: frame,
        icon: icon,
      );
      await serverGoes(tester, backend, after: const Duration(hours: 1));

      icon.pick(ClockPick.pause);
      await settle(tester);

      expect(
        {
          'closed': frame.closed.value,
          'says': toastWords(tester),
          'asked': backend.resumeAlls,
        },
        {
          'closed': false,
          'says': ["This PC can't be reached"],
          'asked': 0,
        },
      );
    },
  );

  testWidgets('Given a device where no server of Ruddr has answered yet, '
      'when you press ✕, '
      'then Ruddr ends.', (tester) async {
    setDesktopDrawingSize(tester);
    final frame = ClosingFrame();
    final icon = FakeClockIcon();
    await pumpApp(
      tester,
      backend: notAnsweringYet(),
      frame: frame,
      clock: drawingClock(CallsPage.at),
      overrides: [
        ...byTheClock(icon),
        changesAtStartProvider.overrideWithValue(
          const KnownChanges(awaitsServer: true),
        ),
      ],
    );
    await settle(tester);

    await pressClose(tester);

    expect(frame.calls, [FrameCall.close]);
    expect(icon.row, isNull);
  });

  testWidgets("Given a desktop that shows no icons by its clock, as Fedora's, "
      'when you press ✕, '
      'then Ruddr ends.', (tester) async {
    final frame = ClosingFrame();
    await startByTheClock(
      tester,
      frame: frame,
      icon: FakeClockIcon(shows: false),
    );

    await pressClose(tester);

    expect(frame.calls, [FrameCall.close]);
  });

  testWidgets('Given a desktop that came to show icons by its clock, '
      'when you press ✕, '
      'then the window closes, and its icon waits there.', (tester) async {
    final frame = ClosingFrame();
    final icon = FakeClockIcon(shows: false);
    await startByTheClock(tester, frame: frame, icon: icon);
    icon.shows.value = true;

    await pressClose(tester);

    expect(
      (closed: frame.closed.value, row: icon.row),
      (closed: true, row: 'Pause all'),
    );
  });

  testWidgets('Given a desktop that takes no icon after all, '
      'when you press ✕, '
      'then Ruddr ends, so that nothing runs unseen.', (tester) async {
    final frame = ClosingFrame();
    await startByTheClock(
      tester,
      frame: frame,
      icon: FakeClockIcon(takes: false),
    );

    await pressClose(tester);

    expect(frame.calls, [FrameCall.quit]);
  });

  group(
    "Given a new version started closed, the desktop's icons away as its screen is locked,",
    () {
      late ClosingFrame frame;
      late FakeClockIcon icon;
      late FakeBackend backend;
      late FakeNotifications notifications;

      setUp(() {
        frame = ClosingFrame(closed: true);
        icon = FakeClockIcon(shows: false);
        backend = callsBackend();
        notifications = FakeNotifications();
      });

      testWidgets("when Cadernos's turn ends, "
          'then Ruddr runs on, and the system shows the call.', (tester) async {
        await startByTheClock(
          tester,
          frame: frame,
          icon: icon,
          backend: backend,
          notifications: notifications,
        );

        await deliverCall(tester, backend, CallsPage.cadernosFinished);

        expect(frame.calls, isEmpty);
        expect(notifications.shown, [CallsPage.cadernosFinished]);
      });

      testWidgets('when you unlock it, '
          'then its icon is by the clock.', (tester) async {
        await startByTheClock(
          tester,
          frame: frame,
          icon: icon,
          backend: backend,
          notifications: notifications,
        );

        icon.shows.value = true;
        await settle(tester);

        expect(icon.row, 'Pause all');
      });
    },
  );

  testWidgets("Given the demo in Ruddr's window, "
      'when you press ✕, '
      'then Ruddr ends, as nothing calls you from there.', (tester) async {
    final frame = ClosingFrame();
    await startFirstRoots(
      tester,
      notAnsweringYet(),
      frame: frame,
      overrides: byTheClock(FakeClockIcon()),
    );
    await tryTheDemo(tester);

    await tester.tap(findGlyph(Glyphs.close).first);
    await tester.pump(motionLimit);

    expect(frame.calls, [FrameCall.close]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
