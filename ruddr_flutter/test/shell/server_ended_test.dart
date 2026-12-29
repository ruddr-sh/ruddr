import 'dart:async';

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart';
import 'package:ruddr_flutter/src/shell/server_service.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

import '../support/app.dart' show deliver;
import '../support/first_minutes.dart' show lookingUntil;
import '../support/keys.dart' show findTip;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/server_service.dart';
import '../support/server_setup.dart';
import '../support/wsl.dart';
import 'startup_test.dart' show clickOnFoot, loseServer, reachServer;

// Whenever Ruddr is open on the computer its server is on, that server runs
// (A539; platform.md, *macOS*): one that ended, whatever ended it, is
// started as Ruddr opens and as Ruddr loses it, by the computer's own
// service manager, the foot saying "Starting the server…" where it says
// when it tries again. One that runs, that says it's restarting, or that's
// being put in is left alone, and one you switched off in a Mac's Login
// Items stays off, the foot opening them.

/// The window on a Mac or a Linux PC, whose service manager is [service],
/// and, unless [found], finding no server as it started.
List<Override> on(FakeServerService service, {bool found = true}) => [
  serverServiceProvider.overrideWithValue(service),
  if (!found) serverFoundAtStartProvider.overrideWithValue(false),
];

void main() {
  group('Given the window on its server, which its service manager starts,', () {
    late FakeBackend backend;
    late FakeServerService service;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
      service = FakeServerService(ServerStands.starts);
    });

    testWidgets('when the server is lost, and 600 ms pass, '
        'then it was started once, and the foot says Starting the server….', (
      tester,
    ) async {
      await showDesktop(tester, backend, overrides: on(service));

      await loseServer(tester, backend);
      await tester.pump(const Duration(milliseconds: 600));

      expect(
        (asks: service.asks.length, says: footSays(tester)),
        (asks: 1, says: 'Starting the server…'),
      );
    });

    testWidgets(
      "when the server is lost and answers again, its machine read with hc's core answering, "
      'then the foot says nothing, as always.',
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));
        await loseServer(tester, backend);
        await tester.pump(const Duration(milliseconds: 600));

        await reachServer(tester, backend);
        await tellMachine(
          tester,
          backend,
          MachinePage.drawn.copyWith(coreAnswers: true),
        );

        expect(footSays(tester), isNull);
      },
    );

    testWidgets(
      'when the server is lost, and answers nothing in the 60 s it has to start, '
      "then the foot says it can't reach the server.",
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));

        await loseServer(tester, backend);
        await tester.pump(StartStep.server.within);
        await tester.pump();

        expect(footSays(tester), startsWith("Can't reach the server"));
      },
    );

    testWidgets(
      'when the server is lost, does not come in its 60 s, and the foot is clicked, '
      'then it is started again.',
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));
        await loseServer(tester, backend);
        await tester.pump(StartStep.server.within);
        await tester.pump();

        await clickOnFoot(tester, "Can't reach the server");

        expect(service.asks.length, 2);
        await reachServer(tester, backend);
      },
    );

    testWidgets("when the server says it's restarting, and stays away 59 s, "
        'then nothing starts it.', (tester) async {
      await showDesktop(tester, backend, overrides: on(service));

      backend.announceRestart();
      await loseServer(tester, backend);
      await tester.pump(Reach.restartWithin - const Duration(seconds: 1));

      expect(service.asks, isEmpty);
      await reachServer(tester, backend);
    });

    testWidgets("when the server says it's restarting, and stays away 60 s, "
        'then it is started once.', (tester) async {
      await showDesktop(tester, backend, overrides: on(service));

      backend.announceRestart();
      await loseServer(tester, backend);
      await tester.pump(Reach.restartWithin);
      await tester.pump();

      expect(service.asks.length, 1);
      await reachServer(tester, backend);
    });
  });

  testWidgets('Given a computer whose server ended, '
      'when the window starts and finds none, and 600 ms pass, '
      'then it was started once, and the foot says Starting the server….', (
    tester,
  ) async {
    final service = FakeServerService(ServerStands.starts);

    await showDesktop(
      tester,
      ServerNotUpYet(),
      overrides: on(service, found: false),
    );
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      (asks: service.asks.length, says: footSays(tester)),
      (asks: 1, says: 'Starting the server…'),
    );
  });

  group('Given the window on a server whose service manager says it runs,', () {
    late FakeBackend backend;
    late FakeServerService service;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
      service = FakeServerService(ServerStands.runs);
    });

    testWidgets('when the server is lost, and 600 ms pass, '
        "then the foot says it can't reach the server.", (tester) async {
      await showDesktop(tester, backend, overrides: on(service));

      await loseServer(tester, backend);
      await tester.pump(const Duration(milliseconds: 600));

      final says = footSays(tester);
      await reachServer(tester, backend);
      expect(says, startsWith("Can't reach the server"));
    });

    testWidgets('when the server is lost as it ends, and has ended 30 s later, '
        'then the foot says Starting the server….', (tester) async {
      await showDesktop(tester, backend, overrides: on(service));
      await loseServer(tester, backend);

      service.stands = ServerStands.starts;
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(const Duration(milliseconds: 600));

      expect(footSays(tester), 'Starting the server…');
    });
  });

  group("Given a Mac whose new server can't start, as there's no room,", () {
    late FakeBackend backend;
    late FakeServerService service;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
      service = FakeServerService(ServerStands.starts)..why = "there's no room";
    });

    testWidgets(
      'when the server is lost, started, and has said why, '
      "then the foot says that it couldn't start, and why, and its tip that a click tries again.",
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));

        await loseServer(tester, backend);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();

        expect(footSays(tester), "Couldn't start the server · there's no room");
        expect(onBar(findTip(RegExp(r'^(.*\n)?Try again$'))), findsOneWidget);
      },
    );

    testWidgets(
      'when the window opens before its look for the server ends, which then finds none, and the server says why within a second, its streams lost only then, '
      "then the foot says at once that it couldn't start, and why.",
      (tester) async {
        final notUpYet = ServerNotUpYet();
        final look = Completer<Uri?>();
        await showDesktop(
          tester,
          notUpYet,
          overrides: [
            serverServiceProvider.overrideWithValue(service),
            lookingUntil(look),
          ],
        );

        look.complete(null);
        await deliver(tester);
        await tester.pump(const Duration(seconds: 1));
        await loseServer(tester, notUpYet);

        expect(footSays(tester), "Couldn't start the server · there's no room");
      },
    );

    testWidgets("when it couldn't start and the foot is clicked, "
        'then it is started again.', (tester) async {
      await showDesktop(tester, backend, overrides: on(service));
      await loseServer(tester, backend);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      await clickOnFoot(tester, "Couldn't start the server");

      expect(service.asks.length, 2);
      await reachServer(tester, backend);
    });

    testWidgets(
      "when it couldn't start, and answers later, its machine read with hc's core answering, "
      'then the foot says nothing, as always.',
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));
        await loseServer(tester, backend);
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();

        await reachServer(tester, backend);
        await tellMachine(
          tester,
          backend,
          MachinePage.drawn.copyWith(coreAnswers: true),
        );

        expect(footSays(tester), isNull);
      },
    );
  });

  group('Given a Mac whose server you switched off in Login Items,', () {
    late FakeBackend backend;
    late FakeServerService service;

    setUp(() {
      backend = FakeBackend(machine: MachinePage.drawn);
      service = FakeServerService(ServerStands.switchedOff);
    });

    testWidgets(
      'when the server is lost, '
      "then the foot says that it's switched off in your Mac's Login Items, and its tip that a click opens them.",
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));

        await loseServer(tester, backend);

        expect(
          footSays(tester),
          "Ruddr's server is switched off · in your Mac's Login Items",
        );
        expect(
          onBar(findTip(RegExp(r'^(.*\n)?Open Login Items$'))),
          findsOneWidget,
        );
      },
    );

    testWidgets('when the server is lost and the foot clicked, '
        'then Login Items open once.', (tester) async {
      await showDesktop(tester, backend, overrides: on(service));
      await loseServer(tester, backend);

      await clickOnFoot(tester, "Ruddr's server is switched off");

      expect(service.opened, 1);
    });

    testWidgets(
      "when the server is lost, and answers once you switch it on, its machine read with hc's core answering, "
      'then the foot says nothing, as always.',
      (tester) async {
        await showDesktop(tester, backend, overrides: on(service));
        await loseServer(tester, backend);

        await reachServer(tester, backend);
        await tellMachine(
          tester,
          backend,
          MachinePage.drawn.copyWith(coreAnswers: true),
        );

        expect(footSays(tester), isNull);
      },
    );
  });

  group('Given the window on Windows, its server in Ubuntu, which ended,', () {
    late FakeBackend backend;
    late FakeServerService service;

    setUp(() {
      backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(wslDistro: 'Ubuntu'),
      );
      service = FakeServerService(ServerStands.starts);
    });

    testWidgets(
      'when the server is lost while Ubuntu runs, and 600 ms pass, '
      'then it was started once in Ubuntu, and the foot says Starting the server….',
      (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [
            ...on(service),
            wslProvider.overrideWithValue(FakeWsl(running: {'Ubuntu'})),
          ],
        );

        await loseServer(tester, backend);
        await tester.pump(const Duration(milliseconds: 600));

        expect(service.asks, ['Ubuntu']);
        expect(footSays(tester), 'Starting the server…');
      },
    );

    testWidgets(
      'when the server is lost and no distro runs, '
      'then nothing asks Ubuntu, which would start it, and the foot offers Start the WSL.',
      (tester) async {
        await showDesktop(
          tester,
          backend,
          overrides: [...on(service), wslProvider.overrideWithValue(FakeWsl())],
        );

        await loseServer(tester, backend);

        expect(service.asks, isEmpty);
        expect(footSays(tester), "WSL isn't running · Start the WSL");
      },
    );
  });

  testWidgets(
    "Given the Linux app carrying a server, and systemd with the server's unit, which ended, "
    'when the window starts and finds no server, '
    'then its unit is started, and install.sh never runs.',
    (tester) async {
      final service = FakeServerService(ServerStands.starts);
      final setup = FakeServerSetup(hasUnit: true);
      final backend = ServerNotUpYet();

      await showDesktop(
        tester,
        backend,
        overrides: [
          ...on(service, found: false),
          serverSetupProvider.overrideWithValue(setup),
        ],
      );

      expect(
        (asks: service.asks.length, installs: setup.installs.length),
        (asks: 1, installs: 0),
      );
      await deliver(tester);
    },
  );
}
