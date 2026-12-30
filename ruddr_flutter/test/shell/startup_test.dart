import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show WaitFace;
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/shell/server_service.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/app.dart' show deliver;
import '../support/first_minutes.dart' show lookingUntil;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/wsl.dart';
import 'waits_for_test.dart' show statusBarGround;

// The way back from the window's foot (startup.md, *The app, on Windows*;
// design page 41, 3; A179): with no server, the app asks WSL whether it
// runs; with WSL off, the foot offers Start the WSL, and says each step on
// the way back, WSL, the server, then hc's core; a step that fails paints
// the foot in its own words, which try again; and with no core answering
// the server, the foot says so, and starts it on a click.

/// The server lost, its next try in 3 s, as the window learns from its
/// streams, and the app's ask of WSL answered.
Future<void> loseServer(WidgetTester tester, FakeBackend backend) async {
  backend.loseServer(after: const Duration(seconds: 3));
  await deliver(tester);
  await tester.pump();
}

/// Clicks [words] at the status bar's start, and lets what it asks answer.
Future<void> clickOnFoot(WidgetTester tester, String words) async {
  await tester.pump(motionLimit);
  await tester.tap(onBar(find.text(words)));
  await tester.pump();
  await tester.pump();
}

/// The server heard again, as its streams tell the window.
Future<void> reachServer(WidgetTester tester, FakeBackend backend) async {
  backend.reachServer();
  await deliver(tester);
}

void main() {
  group(
    "Given the window on Windows, its server's machine read, and WSL off, Ubuntu its default and none running,",
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl(defaultName: 'Ubuntu');
      });

      testWidgets(
        'when the server is lost, '
        "then the foot says WSL isn't running beside Start the WSL, on its own ground, and nothing starts.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );

          await loseServer(tester, backend);

          final palette = Palette.of(tester.element(statusBar));
          expect(
            (
              says: footSays(tester),
              ground: statusBarGround(tester),
              started: wsl.starts.length,
            ),
            (
              says: "WSL isn't running · Start the WSL",
              ground: palette.surface,
              started: 0,
            ),
          );
        },
      );

      testWidgets(
        'when the server is lost, Start the WSL clicked, and WSL, the server and its core each take more than half a second, '
        "then the foot says Starting WSL…, Starting the server… and Starting hc's core… in turn, then nothing, as always.",
        (tester) async {
          final starting = wsl.held = Completer();
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 600));
          final wslStep = footSays(tester);
          starting.complete();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          final serverStep = footSays(tester);
          await reachServer(tester, backend);
          await tester.pump(const Duration(milliseconds: 600));
          final coreStep = footSays(tester);
          await tellMachine(
            tester,
            backend,
            MachinePage.drawn.copyWith(coreAnswers: true),
          );

          expect(
            [wslStep, serverStep, coreStep, footSays(tester)],
            [
              'Starting WSL…',
              'Starting the server…',
              "Starting hc's core…",
              null,
            ],
          );
        },
      );

      testWidgets(
        'when the server is lost, Start the WSL clicked, and WSL, the server and its core each come within 200 ms, '
        'then the foot never says a step.',
        (tester) async {
          final starting = wsl.held = Completer();
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 200));
          final wslStep = footSays(tester);
          starting.complete();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          final serverStep = footSays(tester);
          await reachServer(tester, backend);
          await tellMachine(
            tester,
            backend,
            MachinePage.drawn.copyWith(coreAnswers: true),
          );
          await tester.pump(const Duration(milliseconds: 600));

          expect([wslStep, serverStep, footSays(tester)], [null, null, null]);
        },
      );

      testWidgets(
        'when the server is lost, Start the WSL clicked, and 600 ms pass, '
        "then Ruddr's face moves beside Starting WSL….",
        (tester) async {
          final wsl = FakeWsl(defaultName: 'Ubuntu', stopsLate: false)
            ..held = Completer();
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 600));

          final face = tester.widget<Avatar>(
            find.descendant(
              of: find.byType(FootLineView),
              matching: find.byType(Avatar),
            ),
          );
          expect(
            (says: footSays(tester), seed: face.seed, moves: face.working),
            (says: 'Starting WSL…', seed: WaitFace.ruddrSeed, moves: true),
          );
        },
      );

      testWidgets(
        'when the server is lost, Start the WSL clicked, Starting WSL… shown, and WSL then up, '
        'then the foot says Starting the server… as soon as it draws again, Starting WSL… gone at once, with no fade.',
        (tester) async {
          final starting = wsl.held = Completer();
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 600));

          starting.complete();
          await deliver(tester);

          expect(
            (
              says: footSays(tester),
              before: find.text('Starting WSL…').evaluate().length,
            ),
            (says: 'Starting the server…', before: 0),
          );
        },
      );

      testWidgets('when the server is lost and Start the WSL clicked, '
          "then WSL's default starts, as the server named no distro yet.", (
        tester,
      ) async {
        await showDesktop(
          tester,
          backend,
          overrides: [wslProvider.overrideWithValue(wsl)],
        );
        await loseServer(tester, backend);

        await clickOnFoot(tester, 'Start the WSL');

        expect(wsl.starts, [null]);
      });
    },
  );

  group(
    'Given the window on Windows, no server found on its ports as it started, its machine not read, and WSL off, Ubuntu its default,',
    () {
      late ServerNotUpYet backend;
      late FakeWsl wsl;

      setUp(() {
        backend = ServerNotUpYet();
        wsl = FakeWsl(defaultName: 'Ubuntu');
      });

      testWidgets(
        'when it shows, '
        "then the foot says WSL isn't running beside Start the WSL, before any stream to the server is lost.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );

          expect(footSays(tester), "WSL isn't running · Start the WSL");
        },
      );

      testWidgets(
        'when Start the WSL is clicked before any stream to the server is lost, and 600 ms pass, '
        'then the foot says Starting the server….',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );

          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(milliseconds: 600));

          expect(footSays(tester), 'Starting the server…');
        },
      );

      testWidgets(
        "when Ubuntu starts from elsewhere, and its server answers, its machine read with hc's core answering, before any stream to the server is lost, "
        'then the foot says nothing, as always.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
            ],
          );

          wsl.runningNow.add('Ubuntu');
          await reachServer(tester, backend);
          backend.readMachine(MachinePage.drawn.copyWith(coreAnswers: true));
          await deliver(tester);

          expect(footSays(tester), isNull);
        },
      );
    },
  );

  group(
    'Given the window on Windows, its look for a server on its ports going on still (A614), its machine not read, and WSL off, Ubuntu its default,',
    () {
      late ServerNotUpYet backend;
      late FakeWsl wsl;

      setUp(() {
        backend = ServerNotUpYet();
        wsl = FakeWsl(defaultName: 'Ubuntu');
      });

      testWidgets('when it shows, '
          'then the foot says nothing.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            wslProvider.overrideWithValue(wsl),
            lookingUntil(Completer()),
          ],
        );

        expect(footSays(tester), isNull);
      });

      testWidgets(
        'when the look ends with none found, '
        "then the foot says WSL isn't running beside Start the WSL, before any stream to the server is lost.",
        (tester) async {
          final look = Completer<Uri?>();
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl), lookingUntil(look)],
          );

          look.complete(null);
          await deliver(tester);
          await deliver(tester);

          expect(footSays(tester), "WSL isn't running · Start the WSL");
        },
      );
    },
  );

  group(
    'Given the window on Windows, its server naming Debian as the distro it runs in, WSL running Ubuntu alone, its default, and no distro kept,',
    () {
      late FakeBackend backend;
      late FakeWsl wsl;
      late KeptWsl kept;

      setUp(() {
        backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(wslDistro: 'Debian'),
        );
        wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu');
        kept = KeptWsl();
      });

      testWidgets('when the window reads its machine, '
          'then Debian is kept for the next window.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            wslProvider.overrideWithValue(wsl),
            wslFileProvider.overrideWithValue(kept),
          ],
        );

        expect(kept.distros, ['Debian']);
      });

      testWidgets('when the server is lost and Start the WSL clicked, '
          'then Debian starts.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            wslProvider.overrideWithValue(wsl),
            wslFileProvider.overrideWithValue(kept),
          ],
        );
        await loseServer(tester, backend);

        await clickOnFoot(tester, 'Start the WSL');

        expect(wsl.starts, ['Debian']);
      });
    },
  );

  group(
    'Given the window on Windows, Debian kept from an earlier window, and WSL running Ubuntu alone,',
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu');
      });

      testWidgets('when the server is lost and Start the WSL clicked, '
          'then Debian starts.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            wslProvider.overrideWithValue(wsl),
            wslDistroAtStartProvider.overrideWithValue('Debian'),
          ],
        );
        await loseServer(tester, backend);

        await clickOnFoot(tester, 'Start the WSL');

        expect(wsl.starts, ['Debian']);
      });
    },
  );

  group(
    'Given the window on Windows, its server lost, WSL off, and a start that fails, WSL saying the distribution is being updated,',
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl()
          ..failure = const WslFailed('The distribution is being updated.');
      });

      testWidgets(
        'when Start the WSL is clicked, '
        "then the foot is painted, and says it couldn't start WSL, in WSL's words.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          await clickOnFoot(tester, 'Start the WSL');

          final palette = Palette.of(tester.element(statusBar));
          expect(
            (says: footSays(tester), ground: statusBarGround(tester)),
            (
              says: "Couldn't start WSL · The distribution is being updated.",
              ground: unreachedPaint(palette, palette.surface).ground,
            ),
          );
        },
      );

      testWidgets(
        "when Start the WSL is clicked, then its words Couldn't start WSL, "
        'then WSL is asked to start again.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          await clickOnFoot(tester, 'Start the WSL');

          await clickOnFoot(tester, "Couldn't start WSL");

          expect(wsl.starts, [null, null]);
        },
      );
    },
  );

  group(
    'Given the window on Windows, its server lost, WSL off, and a start that never ends,',
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl()..held = Completer();
      });

      testWidgets(
        'when Start the WSL is clicked and 30 s pass, '
        "then the foot says it couldn't start WSL, as it didn't start in 30 s.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(seconds: 30));

          expect(
            footSays(tester),
            "Couldn't start WSL · It didn't start in 30 s.",
          );
        },
      );

      testWidgets(
        "when Start the WSL is clicked, 30 s pass, the next start ends at once, its words Couldn't start WSL are clicked, and 600 ms pass, "
        'then the foot says Starting the server….',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          await clickOnFoot(tester, 'Start the WSL');
          await tester.pump(const Duration(seconds: 30));
          wsl.held = null;

          await clickOnFoot(tester, "Couldn't start WSL");
          await tester.pump(const Duration(milliseconds: 600));

          expect(footSays(tester), 'Starting the server…');
        },
      );
    },
  );

  group(
    "Given the window on Windows, its server's machine read, and WSL frozen, answering nothing (A683),",
    () {
      late FakeBackend backend;
      late FakeWsl wsl;

      setUp(() {
        backend = FakeBackend(machine: MachinePage.drawn);
        wsl = FakeWsl(defaultName: 'Ubuntu')..silent = true;
      });

      testWidgets(
        'when the server is lost, '
        "then the foot is painted, and says WSL isn't answering, with nothing to press, its figures dimmed.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );

          await loseServer(tester, backend);

          final palette = Palette.of(tester.element(statusBar));
          expect(
            (
              says: footSays(tester),
              ground: statusBarGround(tester),
              presses: find
                  .descendant(
                    of: find.byType(FootLineView),
                    matching: find.byWidgetPredicate(
                      (widget) => widget is Button || widget is FootButton,
                    ),
                  )
                  .evaluate()
                  .length,
              dimmed: figuresDimmed(tester),
            ),
            (
              says: "WSL isn't answering",
              ground: unreachedPaint(palette, palette.surface).ground,
              presses: 0,
              dimmed: true,
            ),
          );
        },
      );

      testWidgets(
        'when the server is lost, and a minute passes, '
        "then the foot says WSL isn't answering still, and WSL is asked still.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);
          final before = wsl.asks;

          await tester.pump(const Duration(minutes: 1));

          expect(
            (says: footSays(tester), asked: wsl.asks > before),
            (says: "WSL isn't answering", asked: true),
          );
        },
      );

      testWidgets(
        'when the server is lost, and WSL answers again, with Ubuntu not running, '
        "then the foot says WSL isn't running beside Start the WSL.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          wsl.silent = false;
          await tester.pump(const Duration(minutes: 1));
          await tester.pump();

          expect(footSays(tester), "WSL isn't running · Start the WSL");
        },
      );

      testWidgets(
        "when the server is lost, and answers again, its machine read with hc's core answering, "
        'then the foot says nothing, as always, and WSL is asked no more.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [wslProvider.overrideWithValue(wsl)],
          );
          await loseServer(tester, backend);

          await reachServer(tester, backend);
          await tellMachine(
            tester,
            backend,
            MachinePage.drawn.copyWith(coreAnswers: true),
          );
          final asks = wsl.asks;
          await tester.pump(const Duration(minutes: 1));

          expect(
            (says: footSays(tester), asked: wsl.asks - asks),
            (says: null, asked: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the window on Windows, WSL running Ubuntu, and Ubuntu itself frozen, its server lost, '
    'when Ubuntu answers again, its server ended, '
    "then its server is started, and the foot goes from WSL isn't answering to Starting the server… (A683).",
    (tester) async {
      final backend = FakeBackend(machine: MachinePage.drawn);
      final wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu')
        ..answer = (_) => null;
      await showDesktop(
        tester,
        backend,
        overrides: [
          wslProvider.overrideWithValue(wsl),
          serverServiceProvider.overrideWithValue(WslServerService(wsl)),
        ],
      );
      await loseServer(tester, backend);
      final frozen = footSays(tester);

      wsl.answer = (_) => (code: 0, out: 'starts\n', err: '');
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        [frozen, footSays(tester)],
        ["WSL isn't answering", 'Starting the server…'],
      );
    },
  );

  group('Given the window on Windows and WSL running Ubuntu, its default,', () {
    late FakeBackend backend;
    late FakeWsl wsl;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
      wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu');
    });

    testWidgets('when the server is lost, '
        "then the foot says it can't reach the server, as today.", (
      tester,
    ) async {
      await showDesktop(
        tester,
        backend,
        overrides: [wslProvider.overrideWithValue(wsl)],
      );

      await loseServer(tester, backend);

      expect(footSays(tester), startsWith("Can't reach the server · since "));
    });

    testWidgets(
      "when the server is lost, WSL then stopped, and Can't reach the server clicked, "
      "then the foot says WSL isn't running beside Start the WSL.",
      (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [wslProvider.overrideWithValue(wsl)],
        );
        await loseServer(tester, backend);
        wsl.runningNow.clear();

        await clickOnFoot(tester, "Can't reach the server");

        expect(footSays(tester), "WSL isn't running · Start the WSL");
      },
    );
  });

  group(
    "Given the window on the desktop, its server answering, and hc's core not,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(coreAnswers: false),
        );
      });

      testWidgets(
        'when it shows, '
        "then the foot is painted, and says hc's core isn't running, start it, its figures dimmed.",
        (tester) async {
          await showDesktop(tester, backend);

          final palette = Palette.of(tester.element(statusBar));
          expect(
            (
              says: footSays(tester),
              ground: statusBarGround(tester),
              dimmed: figuresDimmed(tester),
            ),
            (
              says: "hc's core isn't running · start it",
              ground: unreachedPaint(palette, palette.surface).ground,
              dimmed: true,
            ),
          );
        },
      );

      testWidgets(
        "when hc's core isn't running is clicked, "
        'then the server is asked to start it, and the foot says nothing once it answers.',
        (tester) async {
          await showDesktop(tester, backend);

          await clickOnFoot(tester, "hc's core isn't running");
          await deliver(tester);

          expect((backend.coreStarts, footSays(tester)), (1, null));
        },
      );

      testWidgets(
        "when hc's core isn't running is clicked, the server's start taking longer, and 15 s pass, "
        "then the foot says again that hc's core isn't running, start it.",
        (tester) async {
          backend.coreStartHeld = Completer<void>().future;
          await showDesktop(tester, backend);

          await clickOnFoot(tester, "hc's core isn't running");
          await tester.pump(const Duration(seconds: 15));

          expect(footSays(tester), "hc's core isn't running · start it");
        },
      );
    },
  );

  group("Given the window on the desktop, its server and hc's core answering,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
      );
    });

    testWidgets(
      'when the server is lost and comes back, and 600 ms pass before its machine is read again, '
      'then the foot says nothing, as always.',
      (tester) async {
        await showDesktop(tester, backend);
        await loseServer(tester, backend);

        await reachServer(tester, backend);
        await tester.pump(const Duration(milliseconds: 600));

        expect(footSays(tester), isNull);
      },
    );

    testWidgets(
      "when the server is lost and comes back, its machine's next reading saying hc's core doesn't answer, and 600 ms pass, "
      "then the foot says Starting hc's core…, as the server starts it.",
      (tester) async {
        await showDesktop(tester, backend);
        await loseServer(tester, backend);
        await reachServer(tester, backend);

        await tellMachine(
          tester,
          backend,
          MachinePage.drawn.copyWith(coreAnswers: false),
        );
        await tester.pump(const Duration(milliseconds: 600));

        expect(footSays(tester), "Starting hc's core…");
      },
    );

    testWidgets(
      "when the server is lost and comes back, and its machine's next reading doesn't know yet whether hc's core answers, "
      'then the foot says nothing of the core.',
      (tester) async {
        await showDesktop(tester, backend);
        await loseServer(tester, backend);
        await reachServer(tester, backend);

        await tellMachine(tester, backend, MachinePage.drawn);
        await tester.pump(const Duration(milliseconds: 600));

        expect(footSays(tester), isNull);
      },
    );

    testWidgets(
      "when the server is lost and comes back, its machine's next reading not knowing yet whether hc's core answers, the one after saying it doesn't, and 600 ms pass, "
      "then the foot says Starting hc's core…, as the server starts it.",
      (tester) async {
        await showDesktop(tester, backend);
        await loseServer(tester, backend);
        await reachServer(tester, backend);

        await tellMachine(tester, backend, MachinePage.drawn);
        await tellMachine(
          tester,
          backend,
          MachinePage.drawn.copyWith(coreAnswers: false),
        );
        await tester.pump(const Duration(milliseconds: 600));

        expect(footSays(tester), "Starting hc's core…");
      },
    );
  });

  testWidgets(
    "Given the window on the desktop, its server answering, hc's core not, and the server unable to start one, as no systemd user manager answers, "
    "when hc's core isn't running is clicked, "
    "then the foot says hc's core isn't running, in the server's words.",
    (tester) async {
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: false),
      )..coreStartRefused = 'no systemd user manager answers';
      await showDesktop(tester, backend);

      await clickOnFoot(tester, "hc's core isn't running");

      expect(
        footSays(tester),
        "hc's core isn't running · no systemd user manager answers",
      );
    },
  );

  testWidgets('Given Home on the phone, WSL off, '
      'when the server is lost, '
      "then its foot says it can't reach your server, with no Start the WSL.", (
    tester,
  ) async {
    final backend = FakeBackend(machine: MachinePage.drawn);
    final wsl = FakeWsl();
    await showPhone(
      tester,
      backend,
      overrides: [wslProvider.overrideWithValue(wsl)],
    );

    await loseServer(tester, backend);

    expect(
      (
        says: find
            .descendant(
              of: find.byType(MachineFoot),
              matching: find.text("Can't reach your server"),
            )
            .evaluate()
            .length,
        start: find.text('Start the WSL').evaluate().length,
      ),
      (says: 1, start: 0),
    );
  });

  group(
    "Given Home on the phone, Studio-PC's server answering, and hc's core not,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(
            name: 'Studio-PC',
            coreAnswers: false,
          ),
        );
      });

      testWidgets(
        'when it shows, '
        "then its foot says your agents can't run now, and to open Ruddr on Studio-PC.",
        (tester) async {
          await showPhone(tester, backend);

          expect(
            [
              for (final says in [
                "Your agents can't run now.",
                'Open Ruddr on Studio-PC.',
              ])
                find
                    .descendant(
                      of: find.byType(MachineFoot),
                      matching: find.text(says),
                    )
                    .evaluate()
                    .length,
            ],
            [1, 1],
          );
        },
      );

      testWidgets("when Your agents can't run now is tapped, "
          'then the server is asked nothing, as the desktop starts it.', (
        tester,
      ) async {
        await showPhone(tester, backend);

        await tester.tap(find.text("Your agents can't run now."));
        await deliver(tester);

        expect(backend.coreStarts, 0);
      });
    },
  );
}
