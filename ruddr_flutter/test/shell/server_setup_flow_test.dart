import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/shell/carried_server.dart';
import 'package:ruddr_flutter/src/shell/server_service.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

import '../support/app.dart' show deliver;
import '../support/calls.dart' show containerOf;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/server_service.dart';
import '../support/server_setup.dart';
import '../support/wsl.dart';
import 'startup_test.dart' show clickOnFoot, loseServer, reachServer;

// The Linux and Windows apps set up and update the server they carry
// (S282; platform.md, *The app sets up its own server at its first start*;
// startup.md): a first start that finds no server, and whose systemd has
// none, runs the carried install.sh, saying "Setting up the server…", then
// waits for the server's start; a server older than the app's, by its
// number, is installed over once a start, saying "Updating the server…"
// until it runs the app's; one that fails says so in install.sh's words,
// which try again.

/// The Linux app carrying [build], numbered [number], set up by [setup],
/// and, unless [found], finding no server as the window started.
List<Override> linuxCarrying(
  String build, {
  int? number,
  required FakeServerSetup setup,
  bool found = true,
}) => [
  carriedServerProvider.overrideWithValue(
    CarriedServer(
      build: build,
      buildNumber: number,
      folder: '/opt/ruddr/server',
    ),
  ),
  serverSetupProvider.overrideWithValue(setup),
  if (!found) serverFoundAtStartProvider.overrideWithValue(false),
];

void main() {
  group(
    "Given the Linux app carrying the server b7, its number 7, no server found as the window started, and systemd with no unit of the server's,",
    () {
      late ServerNotUpYet backend;
      late FakeServerSetup setup;

      setUp(() {
        backend = ServerNotUpYet();
        setup = FakeServerSetup();
      });

      testWidgets('when the window starts, '
          'then it sets the server up once, with install.sh.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: linuxCarrying('b7', number: 7, setup: setup, found: false),
        );

        expect(setup.installs, [null]);
      });

      testWidgets(
        'when the window starts while install.sh runs, and 600 ms pass, '
        'then the foot says Setting up the server….',
        (tester) async {
          setup.held = Completer();
          await showDesktop(
            tester,
            backend,
            overrides: linuxCarrying(
              'b7',
              number: 7,
              setup: setup,
              found: false,
            ),
          );

          await tester.pump(const Duration(milliseconds: 600));

          expect(footSays(tester), 'Setting up the server…');
        },
      );

      testWidgets('when install.sh ends well, and 600 ms pass, '
          'then the foot says Starting the server….', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: linuxCarrying('b7', number: 7, setup: setup, found: false),
        );

        await tester.pump(const Duration(milliseconds: 600));

        expect(footSays(tester), 'Starting the server…');
      });

      testWidgets(
        "when install.sh ends well, and the server answers, its machine read with hc's core answering, "
        'then the foot says nothing, as always.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: linuxCarrying(
              'b7',
              number: 7,
              setup: setup,
              found: false,
            ),
          );

          await reachServer(tester, backend);
          backend.readMachine(MachinePage.drawn.copyWith(coreAnswers: true));
          await deliver(tester);

          expect(footSays(tester), isNull);
        },
      );
    },
  );

  testWidgets(
    "Given the Linux app carrying the server b7, no server found as the window started, and systemd with the server's unit, as one stopped or late, "
    'when the window starts, '
    'then it sets nothing up.',
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true);

      await showDesktop(
        tester,
        ServerNotUpYet(),
        overrides: linuxCarrying('b7', number: 7, setup: setup, found: false),
      );

      expect(
        [setup.asks, setup.installs],
        [
          [null],
          <String?>[],
        ],
      );
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, and its server found as the window started, answering, running b7, '
    'when the window starts, '
    'then it asks systemd nothing, and installs nothing.',
    (tester) async {
      final setup = FakeServerSetup();
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b7',
          buildNumber: 7,
          changes: [],
        ),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );

      expect([setup.asks, setup.installs], [<String?>[], <String?>[]]);
    },
  );

  // Your data stays as Ruddr is uninstalled, and in it the port its server
  // wrote, which the app goes by as it starts: a port, and no proof of a
  // server (A554).
  group(
    "Given a Linux PC that ran Ruddr, its data there still, the server's port in it, and systemd with no unit of the server's,",
    () {
      late FakeServerSetup setup;
      late FakeServerService service;

      setUp(() {
        setup = FakeServerSetup();
        service = FakeServerService(ServerStands.unknown);
      });

      testWidgets(
        'when Ruddr is put in again after its --remove, which took its server along, and no server answers, '
        'then it sets the server up once, with install.sh (A554).',
        (tester) async {
          final backend = ServerNotUpYet();
          await showDesktop(
            tester,
            backend,
            overrides: [
              ...linuxCarrying('b9', number: 9, setup: setup),
              serverServiceProvider.overrideWithValue(service),
            ],
          );

          await loseServer(tester, backend);

          expect(setup.installs, [null]);
        },
      );

      testWidgets(
        'when Ruddr is opened again after uninstall.sh took its server out alone, and no server answers, '
        'then it sets the server up once, with install.sh (A554).',
        (tester) async {
          final backend = ServerNotUpYet();
          await showDesktop(
            tester,
            backend,
            overrides: [
              ...linuxCarrying('b7', number: 7, setup: setup),
              serverServiceProvider.overrideWithValue(service),
            ],
          );

          await loseServer(tester, backend);

          expect(setup.installs, [null]);
        },
      );
    },
  );

  testWidgets(
    "Given the Linux app on its server b7, which answered, its machine read, "
    'when uninstall.sh takes that server out with Ruddr open, '
    'then it stays out: Ruddr sets nothing up (A554).',
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true);
      final service = FakeServerService(ServerStands.unknown);
      final backend = FakeBackend(machine: MachinePage.drawn);
      await showDesktop(
        tester,
        backend,
        overrides: [
          ...linuxCarrying('b7', number: 7, setup: setup),
          serverServiceProvider.overrideWithValue(service),
        ],
      );

      setup.hasUnit = false;
      await loseServer(tester, backend);

      // Its service was asked, once, so the loss was met.
      expect(
        [service.asks, setup.installs],
        [
          [null],
          <String?>[],
        ],
      );
    },
  );

  group(
    "Given a Linux PC with Ruddr's server put in, its port in your data, and systemd with its unit,",
    () {
      late FakeServerSetup setup;

      setUp(() {
        setup = FakeServerSetup(hasUnit: true);
      });

      testWidgets('when Ruddr opens while that server runs, slow to answer, '
          'then Ruddr waits for it, and sets none up (A554).', (tester) async {
        final service = FakeServerService(ServerStands.runs);
        final backend = ServerNotUpYet();
        await showDesktop(
          tester,
          backend,
          overrides: [
            ...linuxCarrying('b7', number: 7, setup: setup),
            serverServiceProvider.overrideWithValue(service),
          ],
        );

        await loseServer(tester, backend);
        await tester.pump(const Duration(milliseconds: 600));

        expect(setup.installs, isEmpty);
        expect(footSays(tester), startsWith("Can't reach the server"));
      });

      testWidgets('when Ruddr opens once that server has ended, '
          'then systemd starts it, and none is set up (A554).', (tester) async {
        final service = FakeServerService(ServerStands.starts);
        final backend = ServerNotUpYet();
        await showDesktop(
          tester,
          backend,
          overrides: [
            ...linuxCarrying('b7', number: 7, setup: setup),
            serverServiceProvider.overrideWithValue(service),
          ],
        );

        await loseServer(tester, backend);
        await tester.pump(const Duration(milliseconds: 600));

        expect(
          (setUp: setup.installs.length, says: footSays(tester)),
          (setUp: 0, says: 'Starting the server…'),
        );
      });
    },
  );

  group(
    "Given the Linux app carrying the server b7, no server found as the window started, systemd with no unit of the server's, and install.sh failing, saying the check failed,",
    () {
      late FakeServerSetup setup;

      setUp(() {
        setup = FakeServerSetup()
          ..failure = const SetupFailed('the check failed');
      });

      testWidgets(
        'when the window starts, '
        "then the foot says Couldn't set up the server, in install.sh's words.",
        (tester) async {
          await showDesktop(
            tester,
            ServerNotUpYet(),
            overrides: linuxCarrying(
              'b7',
              number: 7,
              setup: setup,
              found: false,
            ),
          );

          expect(
            footSays(tester),
            "Couldn't set up the server · the check failed",
          );
        },
      );

      testWidgets('when the window starts, and its words are clicked, '
          'then it sets the server up again.', (tester) async {
        await showDesktop(
          tester,
          ServerNotUpYet(),
          overrides: linuxCarrying('b7', number: 7, setup: setup, found: false),
        );

        await clickOnFoot(tester, "Couldn't set up the server");

        expect(setup.installs, [null, null]);
      });
    },
  );

  group(
    'Given the Linux app carrying the server b7, its number 7, and its server answering, running b5, its number 5, its core too,',
    () {
      late FakeBackend backend;
      late FakeServerSetup setup;

      setUp(() {
        backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(coreAnswers: true),
          serverRuns: const ServerChanges(
            build: 'b5',
            buildNumber: 5,
            changes: [],
          ),
        );
        setup = FakeServerSetup(hasUnit: true);
      });

      testWidgets('when the window starts, '
          'then it installs b7 over it once.', (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: linuxCarrying('b7', number: 7, setup: setup),
        );

        expect(setup.installs, [null]);
      });

      testWidgets('and you having gone back from b7, '
          'when the window starts, '
          'then it installs nothing, and the foot says why.', (tester) async {
        setup.wentBack = true;

        await showDesktop(
          tester,
          backend,
          overrides: linuxCarrying('b7', number: 7, setup: setup),
        );

        expect(
          [setup.installs, footSays(tester)],
          [
            <String?>[],
            "Couldn't update the server · You went back from this version",
          ],
        );
      });

      testWidgets('and you having gone back from b7, '
          'when the window starts, and its words are clicked, '
          'then it installs b7.', (tester) async {
        setup.wentBack = true;
        await showDesktop(
          tester,
          backend,
          overrides: linuxCarrying('b7', number: 7, setup: setup),
        );

        await clickOnFoot(tester, "Couldn't update the server");

        expect(setup.installs, [null]);
      });

      testWidgets(
        'when the window starts, the server restarts, and comes back 10 s later running b7, '
        'then the foot says Updating the server… while it\'s away, then nothing.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: linuxCarrying('b7', number: 7, setup: setup),
          );

          backend.announceRestart();
          await loseServer(tester, backend);
          await tester.pump(const Duration(seconds: 10));
          final away = footSays(tester);
          backend.serverRuns = const ServerChanges(
            build: 'b7',
            buildNumber: 7,
            changes: [],
          );
          await reachServer(tester, backend);
          backend.relist(const []);
          await deliver(tester);

          expect([away, footSays(tester)], ['Updating the server…', null]);
        },
      );

      testWidgets(
        'when the window starts, and the server is reached again running b6, its number 6, still older, '
        'then it installs no second time.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: linuxCarrying('b7', number: 7, setup: setup),
          );

          backend.serverRuns = const ServerChanges(
            build: 'b6',
            buildNumber: 6,
            changes: [],
          );
          backend.relist(const []);
          await deliver(tester);

          expect(setup.installs, [null]);
        },
      );
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, and its server running b9, its number 9, newer, '
    'when the window starts, '
    'then it installs nothing over it.',
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true);
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b9',
          buildNumber: 9,
          changes: [],
        ),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );

      expect(setup.installs, isEmpty);
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, and its server running b5, from before builds had numbers, '
    'when the window starts, '
    'then it installs b7 over it once, as older.',
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true);
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(build: 'b5', changes: []),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );

      expect(setup.installs, [null]);
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7 with no number, built from a checkout without git, and its server running b5, its number 5, '
    'when the window starts, '
    'then it installs nothing over it.',
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true);
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b5',
          buildNumber: 5,
          changes: [],
        ),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', setup: setup),
      );

      expect(setup.installs, isEmpty);
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, its server running b5, its number 5, and install.sh failing, saying the swap failed, '
    'when the window starts, '
    "then the foot says Couldn't update the server, in install.sh's words.",
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true)
        ..failure = const SetupFailed('the swap failed');
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b5',
          buildNumber: 5,
          changes: [],
        ),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );

      expect(footSays(tester), "Couldn't update the server · the swap failed");
    },
  );

  group(
    "Given the Windows app carrying the server b7 in C:\\Ruddr\\server, no server found as the window started, WSL running Ubuntu, its default, and Ubuntu's systemd with no unit of the server's,",
    () {
      late ServerNotUpYet backend;
      late FakeWsl wsl;

      setUp(() {
        backend = ServerNotUpYet();
        wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu')
          ..answer = (command) => command.first == 'systemctl'
              ? (code: 1, out: '', err: 'No files found.\n')
              : (code: 0, out: '', err: '');
      });

      testWidgets(
        'when the window starts, '
        "then it asks WSL's default whether its systemd has the server, then runs install.sh there, once.",
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: [
              wslProvider.overrideWithValue(wsl),
              serverFoundAtStartProvider.overrideWithValue(false),
              carriedServerProvider.overrideWithValue(
                const CarriedServer(
                  build: 'b7',
                  buildNumber: 7,
                  folder: r'C:\Ruddr\server',
                ),
              ),
              serverSetupProvider.overrideWithValue(
                WslServerSetup(r'C:\Ruddr\server', wsl: wsl),
              ),
            ],
          );

          expect(
            [
              for (final (:distro, :command) in wsl.execs)
                [distro, command.first],
            ],
            [
              [null, 'systemctl'],
              [null, 'sh'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the Windows app carrying the server b7 in C:\\Ruddr\\server, no server found as the window started, WSL running Ubuntu, and Ubuntu itself frozen (A683),',
    () {
      late ServerNotUpYet backend;
      late FakeWsl wsl;
      late List<Override> carrying;

      setUp(() {
        backend = ServerNotUpYet();
        wsl = FakeWsl(running: {'Ubuntu'}, defaultName: 'Ubuntu')
          ..answer = (_) => null;
        carrying = [
          wslProvider.overrideWithValue(wsl),
          serverFoundAtStartProvider.overrideWithValue(false),
          carriedServerProvider.overrideWithValue(
            const CarriedServer(
              build: 'b7',
              buildNumber: 7,
              folder: r'C:\Ruddr\server',
            ),
          ),
          serverSetupProvider.overrideWithValue(
            WslServerSetup(r'C:\Ruddr\server', wsl: wsl),
          ),
        ];
      });

      testWidgets(
        'when the window starts, '
        "then the foot says WSL isn't answering, and no server is put in Ubuntu.",
        (tester) async {
          await showDesktop(tester, backend, overrides: carrying);

          expect(footSays(tester), "WSL isn't answering");
          // systemd's own question, and nothing of install.sh's shell.
          expect(
            {for (final ran in wsl.execs) ran.command.first},
            {'systemctl'},
          );
        },
      );

      testWidgets(
        "when the window starts, and Ubuntu answers again, its systemd with no unit of the server's, "
        'then its server is put in Ubuntu, once.',
        (tester) async {
          await showDesktop(tester, backend, overrides: carrying);
          wsl.execs.clear();

          wsl.answer = (command) => command.first == 'systemctl'
              ? (code: 1, out: '', err: 'No files found.\n')
              : (code: 0, out: '', err: '');
          await tester.pump(const Duration(seconds: 10));
          await tester.pump();

          expect(
            [for (final ran in wsl.execs) ran.command.first],
            ['systemctl', 'sh'],
          );
        },
      );
    },
  );

  group(
    "Given the Windows app carrying the server b7 in C:\\Ruddr\\server, no server found as the window started, WSL off, Ubuntu its default, and Ubuntu's systemd with no unit of the server's,",
    () {
      late ServerNotUpYet backend;
      late FakeWsl wsl;

      setUp(() {
        backend = ServerNotUpYet();
        wsl = FakeWsl(defaultName: 'Ubuntu')
          ..answer = (command) => command.first == 'systemctl'
              ? (code: 1, out: '', err: 'No files found.\n')
              : (code: 0, out: '', err: '');
      });

      testWidgets('when Start the WSL is clicked, and WSL starts, '
          'then install.sh runs in WSL\'s default once it does.', (
        tester,
      ) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            wslProvider.overrideWithValue(wsl),
            serverFoundAtStartProvider.overrideWithValue(false),
            carriedServerProvider.overrideWithValue(
              const CarriedServer(
                build: 'b7',
                buildNumber: 7,
                folder: r'C:\Ruddr\server',
              ),
            ),
            serverSetupProvider.overrideWithValue(
              WslServerSetup(r'C:\Ruddr\server', wsl: wsl),
            ),
          ],
        );

        await clickOnFoot(tester, 'Start the WSL');

        expect(
          [
            wsl.starts,
            [for (final (:command, distro: _) in wsl.execs) command.first],
          ],
          [
            [null],
            ['systemctl', 'sh'],
          ],
        );
      });
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, its server running b5, its number 5, and an install.sh that runs past the 6 minutes it has, '
    "when the window starts, 6 minutes pass, and install.sh is then stopped, saying it didn't end in 360 s, "
    "then the foot says Couldn't update the server, in those words.",
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true)..held = Completer();
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b5',
          buildNumber: 5,
          changes: [],
        ),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );
      await tester.pump(const Duration(minutes: 6));
      setup.held!.completeError(
        const SetupFailed('The installer took too long. Try again.'),
      );
      await deliver(tester);

      expect(
        footSays(tester),
        "Couldn't update the server · The installer took too long. Try again.",
      );
    },
  );

  testWidgets(
    'Given the Linux app carrying the server b7, its number 7, its server running b5, its number 5, its core answering, and an install.sh that runs, '
    'when the window starts, the server is lost while install.sh runs and comes back still running b5, as install.sh puts it back, and install.sh then fails, saying the new server didn\'t start, '
    "then the foot says Updating the server… while it's away, then Couldn't update the server, in install.sh's words.",
    (tester) async {
      final setup = FakeServerSetup(hasUnit: true)..held = Completer();
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(
          build: 'b5',
          buildNumber: 5,
          changes: [],
        ),
      );

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup),
      );
      await loseServer(tester, backend);
      await tester.pump(const Duration(seconds: 2));
      final away = footSays(tester);
      await reachServer(tester, backend);
      backend.machine = MachinePage.drawn.copyWith(coreAnswers: true);
      backend.relist(const []);
      await deliver(tester);
      setup.held!.completeError(
        const SetupFailed(
          "the new server didn't start; the service is as it was.",
        ),
      );
      await deliver(tester);

      expect(
        [away, footSays(tester)],
        [
          'Updating the server…',
          "Couldn't update the server · the new server didn't start; the service is as it was.",
        ],
      );
    },
  );

  testWidgets(
    "Given the Linux app carrying the server b7, no server found as the window started, systemd with no unit of the server's, and an install.sh that runs, "
    "when the server answers while install.sh runs, its core too, and install.sh then fails, saying the server's check failed, "
    "then the foot says Couldn't set up the server, in install.sh's words.",
    (tester) async {
      final setup = FakeServerSetup()..held = Completer();
      final backend = ServerNotUpYet();

      await showDesktop(
        tester,
        backend,
        overrides: linuxCarrying('b7', number: 7, setup: setup, found: false),
      );
      await reachServer(tester, backend);
      backend.readMachine(MachinePage.drawn.copyWith(coreAnswers: true));
      await deliver(tester);
      setup.held!.completeError(const SetupFailed("the server's check failed"));
      await deliver(tester);

      expect(
        footSays(tester),
        "Couldn't set up the server · the server's check failed",
      );
    },
  );

  testWidgets(
    'Given the Windows app carrying the server b7 in C:\\Ruddr\\server, WSL running Ubuntu, its default, and Debian, and its server running b5, its number 5, in Debian, '
    "when the server says its build before a reading of its machine names Debian, and one then does, "
    'then install.sh runs in Debian, once.',
    (tester) async {
      final backend = FakeBackend(
        serverRuns: const ServerChanges(
          build: 'b5',
          buildNumber: 5,
          changes: [],
        ),
      );
      final wsl = FakeWsl(running: {'Ubuntu', 'Debian'}, defaultName: 'Ubuntu');

      await showDesktop(
        tester,
        backend,
        overrides: [
          wslProvider.overrideWithValue(wsl),
          carriedServerProvider.overrideWithValue(
            const CarriedServer(
              build: 'b7',
              buildNumber: 7,
              folder: r'C:\Ruddr\server',
            ),
          ),
          serverSetupProvider.overrideWithValue(
            WslServerSetup(r'C:\Ruddr\server', wsl: wsl),
          ),
        ],
      );
      backend.machine = MachinePage.drawn.copyWith(
        coreAnswers: true,
        wslDistro: 'Debian',
      );
      await deliver(tester);

      expect(
        [
          for (final (:distro, :command) in wsl.execs) [distro, command.first],
        ],
        [
          ['Debian', 'sh'],
        ],
      );
    },
  );

  group(
    'Given the Linux app carrying the server b7, its number 7, its server running b5, its number 5, its core too, and install.sh failing, saying the swap failed,',
    () {
      late FakeBackend backend;
      late FakeServerSetup setup;

      setUp(() {
        backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(coreAnswers: true),
          serverRuns: const ServerChanges(
            build: 'b5',
            buildNumber: 5,
            changes: [],
          ),
        );
        setup = FakeServerSetup(hasUnit: true)
          ..failure = const SetupFailed('the swap failed');
      });

      testWidgets(
        'when the window starts, and the server is then found running b9, its number 9, as one you installed, '
        'then the foot says nothing.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: linuxCarrying('b7', number: 7, setup: setup),
          );
          backend.serverRuns = const ServerChanges(
            build: 'b9',
            buildNumber: 9,
            changes: [],
          );
          backend.relist(const []);
          await deliver(tester);

          expect(footSays(tester), isNull);
        },
      );

      testWidgets(
        'when the window starts, the server is then found running b9, its number 9, as one you installed, and the failed update is tried again, '
        'then install.sh ran only the first time.',
        (tester) async {
          await showDesktop(
            tester,
            backend,
            overrides: linuxCarrying('b7', number: 7, setup: setup),
          );
          backend.serverRuns = const ServerChanges(
            build: 'b9',
            buildNumber: 9,
            changes: [],
          );
          backend.relist(const []);
          await deliver(tester);
          containerOf(tester).read(startupProvider.notifier).update();
          await deliver(tester);

          expect(setup.installs, [null]);
        },
      );
    },
  );
}
