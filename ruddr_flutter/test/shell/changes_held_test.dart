import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

import '../backend/server_backend_test.dart' show backendOver, snapshotOf;
import '../support/fake_api.dart';

// The server's changes, kept while they stand (A461; S643's rule): each
// time the app reaches its server again, it names the changes it holds by
// the mark they came with, and the server alone says whether they stand.
// The server's own tests go on from there
// (ruddr_server/test/changes/changes_endpoint_test.dart).

/// A change of the server's, [unit]'s, which went in with [version].
wire.ServerChange changeOf(String unit, {required String version}) =>
    wire.ServerChange(
      file: '20261112192552-$unit.md',
      unit: unit,
      type: 'fix',
      text: 'Reads a message once.',
      at: DateTime.utc(2026, 11, 12, 19, 25),
      version: version,
    );

/// The marks the app named as it asked [api] what its server runs, one an
/// ask, in order; null for an ask that named none.
List<Object?> namedTo(FakeApi api) => [
  for (final call in api.calls)
    if (call.first == 'changes') call.elementAtOrNull(1),
];

/// The connection to [api]'s server drops, and the app reaches it again.
Future<void> comesBack(FakeApi api) async {
  await api.drop();
  await api.list(snapshotOf([]));
}

void main() {
  /// An app that started as [known], on [api]'s server, reached.
  Future<ProviderContainer> reached(FakeApi api, KnownChanges known) async {
    final container = ProviderContainer.test(
      overrides: [
        backendProvider.overrideWithValue(backendOver(api)),
        changesAtStartProvider.overrideWithValue(known),
      ],
    );
    container.listen(changesProvider, (_, _) {});
    await pumpEventQueue();
    await api.list(snapshotOf([]));
    return container;
  }

  group(
    "Given an app of your own install, reached by its server, which runs 88be31a, version 1.1.0-14, with S88's fix, marked m1,",
    () {
      late FakeApi api;
      late ProviderContainer app;

      setUp(() async {
        api = FakeApi()
          ..serverChanges = wire.ServerChanges(
            build: '88be31a',
            buildNumber: 812,
            version: '1.1.0-14',
            changes: [changeOf('S88', version: '1.1.0-14')],
            mark: 'm1',
          );
        app = await reached(
          api,
          KnownChanges(
            build: '5ecfe92',
            ran: [
              RanBuild(
                build: '5ecfe92',
                firstRan: DateTime(2026, 11, 12, 14, 20),
                files: const [],
              ),
            ],
          ),
        );
      });

      test(
        'when the connection drops and comes back with nothing installed between, '
        'then the app names m1, and still knows all its server runs.',
        () async {
          await comesBack(api);

          final known = app.read(changesProvider);
          expect(namedTo(api), [null, 'm1']);
          expect(
            (known.serverBuild, known.serverBuildNumber, known.serverVersion),
            ('88be31a', 812, '1.1.0-14'),
          );
          expect(
            [for (final change in known.server) change.file],
            ['20261112192552-S88.md'],
          );
        },
      );

      test(
        "when an install brings S89's fix, marked m2, while the connection is away, and it comes back twice, "
        "then the app knows S89's fix from the first time on, and names m2 the second.",
        () async {
          api.serverChanges = wire.ServerChanges(
            build: '9a1c0de',
            buildNumber: 813,
            version: '1.1.0-15',
            changes: [
              changeOf('S89', version: '1.1.0-15'),
              changeOf('S88', version: '1.1.0-14'),
            ],
            mark: 'm2',
          );
          await comesBack(api);
          await comesBack(api);

          final known = app.read(changesProvider);
          expect(namedTo(api), [null, 'm1', 'm2']);
          expect(
            [known.serverBuild, ...known.server.map((change) => change.file)],
            ['9a1c0de', '20261112192552-S89.md', '20261112192552-S88.md'],
          );
        },
      );

      test(
        'when the server goes back to one from before the marks, on 77aa11b, and the connection comes back twice, '
        'then the app takes what it says, and names no mark the second time.',
        () async {
          api.serverChanges = wire.ServerChanges.fromJson({
            '__className__': 'ServerChanges',
            'build': '77aa11b',
            'changes': <Object?>[],
          });
          await comesBack(api);
          await comesBack(api);

          final known = app.read(changesProvider);
          expect(namedTo(api), [null, 'm1', null]);
          expect([known.serverBuild, known.server], ['77aa11b', isEmpty]);
        },
      );
    },
  );

  test(
    "Given an app of a store's build, 1.1.0, reached by its server, which runs the release 1.2.0, marked m1, "
    'when the connection drops and comes back with no release between, '
    'then the app names m1, and Changes still says the server runs 1.2.0.',
    () async {
      final api = FakeApi()
        ..serverChanges = wire.ServerChanges(
          build: '88be31a',
          version: '1.2.0',
          changes: [changeOf('S88', version: '1.2.0')],
          mark: 'm1',
        );
      final app = await reached(
        api,
        KnownChanges(
          build: '5ecfe92',
          releases: [(version: '1.1.0', at: DateTime.utc(2026, 12, 20))],
        ),
      );

      await comesBack(api);

      expect(namedTo(api), [null, 'm1']);
      expect(app.read(changesProvider).serverRuns, '1.2.0');
    },
  );
}
