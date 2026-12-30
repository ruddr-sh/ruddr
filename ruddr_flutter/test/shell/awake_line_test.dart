import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/awake.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show serverAddressProvider;
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/awake_line.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../support/unreached_head.dart' show serverGoes;

// What keeps the computer awake, at Machine's foot on the desktop (A668;
// design page 139's #machine; machine.md, *Awake while your agents work*).

/// The machine page's PC, Windows 11 with WSL, with [awake] told of it.
FakeBackend onWindows(MachineAwake awake) =>
    FakeBackend(machine: MachineDrawn.pc.copyWith(awake: awake));

/// The machine page's Mac, macOS 27, with [awake] told of it.
FakeBackend onMac(MachineAwake awake) =>
    FakeBackend(machine: MachineDrawn.mac.copyWith(awake: awake));

/// The machine page's Linux machine, Ubuntu 24.04, with [awake] told of it.
FakeBackend onLinux(MachineAwake awake) =>
    FakeBackend(machine: MachineDrawn.linux.copyWith(awake: awake));

/// Starts the desktop's app on [backend], and opens Machine on CPU.
Future<void> openMachineOn(WidgetTester tester, FakeBackend backend) async {
  await showDesktop(tester, backend);
  await openMachinePanel(tester, findGlyph(Glyphs.cpu));
}

void main() {
  testWidgets(
    'Given a PC held awake while agents work, 3 of them at work and 1 waiting for you, '
    'when you open Machine, '
    'then its foot says so under a sun, with While agents work at its end (stay-awake/p1 A).',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3, waiting: 1));

      await openMachineOn(tester, backend);

      expect(awakeRead(tester), [
        'Awake for 3 agents at work and 1 that waits for you',
        'While agents work',
      ]);
      expect(awakeSign(tester), Glyphs.sun);
    },
  );

  testWidgets('Given a PC held awake for 1 agent that waits for you alone, '
      'when you open Machine, '
      'then its foot says "Awake for 1 agent that waits for you".', (
    tester,
  ) async {
    final backend = onWindows(const MachineAwake(waiting: 1));

    await openMachineOn(tester, backend);

    expect(awakeRead(tester).first, 'Awake for 1 agent that waits for you');
  });

  testWidgets('Given a PC held awake for 2 agents that wait for you alone, '
      'when you open Machine, '
      'then its foot says "Awake for 2 agents that wait for you".', (
    tester,
  ) async {
    final backend = onWindows(const MachineAwake(waiting: 2));

    await openMachineOn(tester, backend);

    expect(awakeRead(tester).first, 'Awake for 2 agents that wait for you');
  });

  testWidgets(
    'Given a PC held awake for 2 agents that go on by themselves, the first at 03:00, '
    'when you open Machine, '
    'then its foot says "Awake for 2 agents that resume at 03:00".',
    (tester) async {
      final backend = onWindows(
        MachineAwake(resuming: 2, resumesAt: DateTime(2026, 11, 13, 3)),
      );

      await openMachineOn(tester, backend);

      expect(
        awakeRead(tester).first,
        'Awake for 2 agents that resume at 03:00',
      );
    },
  );

  testWidgets(
    'Given a PC held awake for 3 agents at work, 1 that waits for you and 1 that goes on by itself at 03:00, '
    'when you open Machine, '
    'then its foot names all three, whole.',
    (tester) async {
      final backend = onWindows(
        MachineAwake(
          working: 3,
          waiting: 1,
          resuming: 1,
          resumesAt: DateTime(2026, 11, 13, 3),
        ),
      );

      await openMachineOn(tester, backend);

      expect(
        awakeRead(tester).first,
        'Awake for 3 agents at work, 1 that waits for you and 1 that resumes at 03:00',
      );
      expect(endingShort(tester, awakeLine), isEmpty);
    },
  );

  testWidgets('Given a PC with nothing at work, '
      'when you open Machine, '
      'then its foot says under a moon that it sleeps as Windows is set.', (
    tester,
  ) async {
    final backend = onWindows(const MachineAwake(wanted: false, held: false));

    await openMachineOn(tester, backend);

    expect(
      awakeRead(tester).first,
      'Nothing at work, so it sleeps as Windows is set',
    );
    expect(awakeSign(tester), Glyphs.moon);
  });

  testWidgets(
    'Given a PC that restarted and is held awake while what its agents left at work comes back, none of it counted yet, '
    'when you open Machine, '
    "then its foot says under a sun that it's awake while Ruddr starts.",
    (tester) async {
      await openMachineOn(tester, onWindows(const MachineAwake()));

      expect(awakeRead(tester), [
        'Awake while Ruddr starts',
        'While agents work',
      ]);
      expect(awakeSign(tester), Glyphs.sun);
    },
  );

  testWidgets('Given a Mac with nothing at work, '
      'when you open Machine, '
      'then its foot says that it sleeps as macOS is set.', (tester) async {
    final backend = onMac(const MachineAwake(wanted: false, held: false));

    await openMachineOn(tester, backend);

    expect(
      awakeRead(tester).first,
      'Nothing at work, so it sleeps as macOS is set',
    );
  });

  testWidgets('Given an Ubuntu machine with nothing at work, '
      'when you open Machine, '
      'then its foot says that it sleeps as Linux is set.', (tester) async {
    final backend = onLinux(const MachineAwake(wanted: false, held: false));

    await openMachineOn(tester, backend);

    expect(
      awakeRead(tester).first,
      'Nothing at work, so it sleeps as Linux is set',
    );
  });

  testWidgets('Given a laptop on its battery, 3 agents at work on it, '
      'when you open Machine, '
      'then its foot says under a battery that it sleeps as Windows is set.', (
    tester,
  ) async {
    final backend = onWindows(
      const MachineAwake(working: 3, held: false, onBattery: true),
    );

    await openMachineOn(tester, backend);

    expect(
      awakeRead(tester).first,
      'On battery, so it sleeps as Windows is set',
    );
    expect(awakeSign(tester), Glyphs.battery);
  });

  testWidgets('Given a PC picked to stay awake always, nothing at work, '
      'when you open Machine, '
      'then its foot says "Awake while Ruddr runs", with Always at its end.', (
    tester,
  ) async {
    final backend = onWindows(const MachineAwake(pick: AwakePick.always));

    await openMachineOn(tester, backend);

    expect(awakeRead(tester), ['Awake while Ruddr runs', 'Always']);
    expect(awakeSign(tester), Glyphs.sun);
  });

  testWidgets(
    'Given a PC picked never to be held awake, 3 agents at work, '
    'when you open Machine, '
    'then its foot says "It sleeps as Windows is set", with Never at its end.',
    (tester) async {
      final backend = onWindows(
        const MachineAwake(
          pick: AwakePick.never,
          wanted: false,
          held: false,
          working: 3,
        ),
      );

      await openMachineOn(tester, backend);

      expect(awakeRead(tester), ['It sleeps as Windows is set', 'Never']);
      expect(awakeSign(tester), Glyphs.moon);
    },
  );

  testWidgets(
    "Given a PC that should stay awake for 3 agents at work and that nothing holds, its server another computer's than the app's, "
    'when you open Machine, '
    "then its foot says that Ruddr's app is closed there.",
    (tester) async {
      await showDesktop(
        tester,
        onWindows(const MachineAwake(working: 3, held: false)),
        overrides: [
          serverAddressProvider.overrideWithValue(
            Uri.parse('http://studio-pc.tail1234.ts.net:8740'),
          ),
        ],
      );

      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      expect(
        awakeRead(tester).first,
        "Ruddr's app is closed, so it sleeps as Windows is set",
      );
    },
  );

  testWidgets(
    'Given a PC that should stay awake for 3 agents at work and that nothing holds, '
    'when you open Machine in the app on that PC, '
    'then its foot says "It sleeps as Windows is set", as the app is open.',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3, held: false));

      await openMachineOn(tester, backend);

      expect(awakeRead(tester).first, 'It sleeps as Windows is set');
    },
  );

  testWidgets(
    'Given a server from before it told what keeps its computer awake, '
    'when you open Machine, '
    'then it has no such line.',
    (tester) async {
      final backend = FakeBackend(machine: MachineDrawn.pc);

      await openMachineOn(tester, backend);

      expect(machinePanel, findsOneWidget);
      expect(awakeLine, findsNothing);
    },
  );

  testWidgets(
    'Given Machine open, its server from before it told what keeps its computer awake, '
    'when the server is updated and says it, '
    'then the line folds open, a step each frame.',
    (tester) async {
      final backend = FakeBackend(machine: MachineDrawn.pc);
      await openMachineOn(tester, backend);

      backend.tellAwake(const MachineAwake(working: 3));
      await deliver(tester);
      final heights = await eachFrame(
        tester,
        motionLimit,
        () => tester.getSize(foldAround(awakeLine)).height,
      );

      expect(heights, stepsEachFrameTo(tester.getSize(awakeLine).height));
    },
  );

  group('Given Machine open on a PC held awake for 3 agents at work,', () {
    late FakeBackend backend;

    setUp(() => backend = onWindows(const MachineAwake(working: 3)));

    testWidgets(
      'when 9 more begin to work and 1 of all waits for you, '
      'then the line says so, and neither Machine, its tiles nor the pick moves.',
      (tester) async {
        await openMachineOn(tester, backend);
        final panel = tester.getRect(machinePanel);
        final cpu = tester.getRect(inMachinePanel(find.text('CPU')));
        final pick = tester.getRect(awakePick);

        backend.tellAwake(const MachineAwake(working: 11, waiting: 1));
        await deliver(tester);

        expect(
          awakeRead(tester).first,
          'Awake for 11 agents at work and 1 that waits for you',
        );
        expect(tester.getRect(machinePanel), panel);
        expect(tester.getRect(inMachinePanel(find.text('CPU'))), cpu);
        expect(tester.getRect(awakePick), pick);
      },
    );

    testWidgets(
      'when you press its pick, '
      'then Keep it awake lists the three over the line, While an agent works ticked.',
      (tester) async {
        await openMachineOn(tester, backend);

        await openAwakePick(tester);

        expect(
          find.descendant(of: awakeMenu, matching: find.text('Keep it awake')),
          findsOneWidget,
        );
        expect(awakeItems(tester), [
          '✓ While an agent works, or waits for you',
          'Always, while Ruddr runs',
          'Never, so it sleeps as Windows is set',
        ]);
        expect(
          tester.getRect(awakeMenu).bottom,
          lessThanOrEqualTo(tester.getRect(awakePick).top),
        );
      },
    );

    testWidgets('when you pick Always and the server has yet to answer, '
        'then the menu goes, and the line says it at once.', (tester) async {
      backend.awakePicksWait.add(Completer<void>().future);
      await openMachineOn(tester, backend);

      await pickAwake(tester, 'Always, while Ruddr runs');

      expect(awakeMenu, findsNothing);
      expect(awakeRead(tester), ['Awake while Ruddr runs', 'Always']);
    });

    testWidgets('when you pick Never, '
        'then the server keeps it, for each of your devices.', (tester) async {
      await openMachineOn(tester, backend);

      await pickAwake(tester, 'Never, so it sleeps as Windows is set');

      expect(backend.machine.awake?.pick, AwakePick.never);
      expect(awakeRead(tester), ['It sleeps as Windows is set', 'Never']);
    });

    testWidgets(
      'when you pick Always, then Never before the server answers the first, '
      'then the server takes them in turn, and Never stands.',
      (tester) async {
        final first = Completer<void>();
        backend.awakePicksWait.add(first.future);
        await openMachineOn(tester, backend);
        await pickAwake(tester, 'Always, while Ruddr runs');
        await pickAwake(tester, 'Never, so it sleeps as Windows is set');

        first.complete();
        await settle(tester);

        expect(backend.awakePicksAsked, [AwakePick.always, AwakePick.never]);
        expect(awakeRead(tester), ['It sleeps as Windows is set', 'Never']);
      },
    );

    testWidgets(
      "when you pick Always and the server can't keep it, "
      'then the line says what it said before, and the toast says why, the refusal reported.',
      (tester) async {
        backend.awakePickRefusal = const Refused(
          "Ruddr's settings file can't be written",
        );
        await openMachineOn(tester, backend);

        await pickAwake(tester, 'Always, while Ruddr runs');

        expect(
          '${tester.takeException()}',
          contains("Ruddr's settings file can't be written"),
        );
        expect(toastWords(tester), ["Ruddr's settings file can't be written"]);
        expect(awakeRead(tester), [
          'Awake for 3 agents at work',
          'While agents work',
        ]);
      },
    );

    testWidgets(
      'when Always is picked on your phone while the pick is open here, '
      'then its tick goes to Always, and the line says it.',
      (tester) async {
        await openMachineOn(tester, backend);
        await openAwakePick(tester);

        backend.tellAwake(
          const MachineAwake(pick: AwakePick.always, working: 3),
        );
        await settle(tester);

        expect(awakeItems(tester), [
          'While an agent works, or waits for you',
          '✓ Always, while Ruddr runs',
          'Never, so it sleeps as Windows is set',
        ]);
        expect(awakeRead(tester), ['Awake while Ruddr runs', 'Always']);
      },
    );

    testWidgets('when the pick is open and you press Escape, '
        'then its menu alone goes, and Machine stays.', (tester) async {
      await openMachineOn(tester, backend);
      await openAwakePick(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);

      expect(awakeMenu, findsNothing);
      expect(machinePanel, findsOneWidget);
    });

    testWidgets("when the pick is open and you click Machine's name, "
        'then its menu alone goes, the pick as it was.', (tester) async {
      await openMachineOn(tester, backend);
      await openAwakePick(tester);

      await tapInMachine(tester, find.text('This PC'));
      await settle(tester);

      expect(awakeMenu, findsNothing);
      expect(machinePanel, findsOneWidget);
      expect(backend.awakePicksAsked, isEmpty);
    });

    testWidgets("when the PC can't be reached and you pick Always, "
        'then nothing is asked of it, and the toast says so.', (tester) async {
      await openMachineOn(tester, backend);
      await openAwakePick(tester);
      await serverGoes(tester, backend, after: const Duration(seconds: 4));

      await tester.tap(awakeItem('Always, while Ruddr runs'));
      await settle(tester);

      expect(backend.awakePicksAsked, isEmpty);
      expect(toastWords(tester), ["This PC can't be reached"]);
      expect(awakeRead(tester).last, 'While agents work');
    });
  });

  testWidgets(
    'Given a window 1280 by 480, too short for all of Memory in Machine, the PC held awake for 3 agents at work, '
    'when you open Machine on Memory, '
    'then its rows scroll, and the line stands at its foot, in sight under them.',
    (tester) async {
      final backend = onWindows(const MachineAwake(working: 3));

      await showDesktop(tester, backend, window: const Size(1280, 480));
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final rows = Scrollable.of(
        tester.element(inMachinePanel(find.text('AGENTS'))),
      );
      final panel = tester.getRect(machinePanel);
      final line = tester.getRect(awakeLine);
      expect(rows.position.maxScrollExtent, greaterThan(0));
      expect(panel.top, greaterThanOrEqualTo(0));
      expect(line.bottom, closeTo(panel.bottom, 1.5));
      expect(line.bottom, lessThanOrEqualTo(tester.getRect(statusBar).top));
    },
  );
}
