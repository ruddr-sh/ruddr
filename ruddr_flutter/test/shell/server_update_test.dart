import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/shell/carried_server.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';

import '../backend/pairing_test.dart' show standing;
import '../backend/server_backend_test.dart' show backendOver, snapshotOf;
import '../support/app.dart' show deliver;
import '../support/fake_api.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/wsl.dart' show footSays;
import 'startup_test.dart' show loseServer, reachServer;

// A Mac app newer than its server restarts it once, from its own new
// binary (S309; run-anywhere/p1 A; startup.md, *A server restart is
// invisible unless it fails*): the server says the build it runs, and one
// that isn't the build the app carries is asked, once a start, to restart;
// the foot says "Updating the server…" until it runs the app's, and then
// nothing.

/// What the Mac app carries, as its window's start reads it.
List<Override> carrying(String build) => [
  carriedServerProvider.overrideWithValue(CarriedServer(build: build)),
];

void main() {
  group(
    "Given the Mac app carrying the server's build b2, and its server running b1, answering, its core too,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(coreAnswers: true),
          serverRuns: const ServerChanges(build: 'b1', changes: []),
        ),
      );

      testWidgets('when the window starts, '
          'then it asks the server once to restart.', (tester) async {
        await showDesktop(tester, backend, overrides: carrying('b2'));

        expect(backend.serverRestarts, 1);
      });

      testWidgets(
        'when the window starts, the server restarts, and comes back 10 s later running b2, '
        'then the foot says Updating the server… while it\'s away, then nothing.',
        (tester) async {
          await showDesktop(tester, backend, overrides: carrying('b2'));

          backend.announceRestart();
          await loseServer(tester, backend);
          await tester.pump(const Duration(seconds: 10));
          final away = footSays(tester);
          backend.serverRuns = const ServerChanges(build: 'b2', changes: []);
          await reachServer(tester, backend);
          backend.relist(const []);
          await deliver(tester);

          expect([away, footSays(tester)], ['Updating the server…', null]);
        },
      );

      testWidgets(
        'when the window starts, and the server is reached again running b3, still not the app\'s, '
        'then it asks no second time.',
        (tester) async {
          await showDesktop(tester, backend, overrides: carrying('b2'));

          backend.serverRuns = const ServerChanges(build: 'b3', changes: []);
          backend.relist(const []);
          await deliver(tester);

          expect(backend.serverRestarts, 1);
        },
      );
    },
  );

  test(
    "Given the Mac app carrying the server's build b2, with no token yet, and its server running b1, "
    "when the server says its build while the app's open claim is under way, and the claim then pairs it, "
    'then the app asks the server once to restart, with its new token.',
    () async {
      final claim = Completer<String>();
      final api = FakeApi()
        ..serverChanges = wire.ServerChanges(build: 'b1', changes: [])
        ..claimAnswers.add(claim.future);
      final backend = backendOver(api);
      final container = ProviderContainer.test(
        overrides: [
          backendProvider.overrideWithValue(backend),
          ...carrying('b2'),
        ],
      );
      await backend.startPairing(
        keep: MemoryTokens(),
        platform: TargetPlatform.macOS,
        phone: false,
      );
      container.listen(startupProvider, (_, _) {});
      await pumpEventQueue();

      api.pairingWatches.last.states.add(standing(wire.PairingStand.open));
      await pumpEventQueue();
      // The chat list's first snapshot brings the server's build, as the
      // claim is still under way.
      await api.list(snapshotOf([]));
      await pumpEventQueue();
      claim.complete('paired-mac');
      await pumpEventQueue();
      api.pairingWatches.last.states.add(standing(wire.PairingStand.paired));
      await pumpEventQueue();

      expect(api.calls.where((call) => call.first == 'restart'), [
        ['restart', 'paired-mac'],
      ]);
    },
  );

  testWidgets(
    "Given the Mac app carrying the server's build b2, and its server running b1, which won't restart, as one the app doesn't carry, "
    'when the window starts and half a second passes, '
    'then the foot says nothing.',
    (tester) async {
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(build: 'b1', changes: []),
      )..restartsServer = false;

      await showDesktop(tester, backend, overrides: carrying('b2'));
      await tester.pump(const Duration(milliseconds: 600));

      expect(footSays(tester), isNull);
    },
  );

  testWidgets(
    "Given an app carrying no server, as on Windows, and its server running b1, "
    'when the window starts, '
    'then it asks the server nothing.',
    (tester) async {
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(build: 'b1', changes: []),
      );

      await showDesktop(tester, backend);

      expect(backend.serverRestarts, 0);
    },
  );

  testWidgets(
    "Given the Mac app carrying the server's build b1, and its server running b1, "
    'when the window starts, '
    'then it asks the server nothing.',
    (tester) async {
      final backend = FakeBackend(
        machine: MachinePage.drawn.copyWith(coreAnswers: true),
        serverRuns: const ServerChanges(build: 'b1', changes: []),
      );

      await showDesktop(tester, backend, overrides: carrying('b1'));

      expect(backend.serverRestarts, 0);
    },
  );

  group(
    'Given a Mac app whose Contents/Resources/server names b2 in its config/changes.json,',
    () {
      late String app;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('carried.');
        addTearDown(() => folder.delete(recursive: true));
        app = '${folder.path}/Ruddr.app';
        await Directory('$app/Contents/MacOS').create(recursive: true);
        final changes = File(
          '$app/Contents/Resources/server/config/changes.json',
        );
        await changes.parent.create(recursive: true);
        await changes.writeAsString('{"build": "b2", "changes": []}\n');
      });

      test(
        'when its start reads the server it carries, then it carries b2.',
        () async {
          expect(
            await carriedServerOf(
              '$app/Contents/MacOS/Ruddr',
              TargetPlatform.macOS,
            ),
            const CarriedServer(build: 'b2'),
          );
        },
      );
    },
  );

  test('Given a Mac app that carries no server, '
      'when its start reads the server it carries, '
      'then there is none.', () async {
    final folder = await Directory.systemTemp.createTemp('carried.');
    addTearDown(() => folder.delete(recursive: true));

    expect(
      await carriedServerOf(
        '${folder.path}/Ruddr.app/Contents/MacOS/Ruddr',
        TargetPlatform.macOS,
      ),
      isNull,
    );
  });
}
