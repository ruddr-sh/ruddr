import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart';

import '../support/fake_api.dart';
import '../support/heard.dart';
import '../support/local_servers.dart';
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, searchRow, snapshotOf;

// What a server that stops each agent at its step tells of Pause all beside
// its chats' rows, and the switch it keeps, as the window reads and asks
// them over the wire (A492; S699, S700; shell.md, *A handbrake, not a
// button*).

void main() {
  setUpAll(reachLoopback);

  group("Given Pause all's stream,", () {
    late FakeApi api;
    late Heard<PauseAllTold?> told;

    setUp(() {
      api = FakeApi();
      told = Heard(backendOver(api).watchPauseAll());
    });

    test(
      'when the server tells that it pauses, its last agent stopping by 18:43, and that they resume after a restart, '
      'then the window reads both.',
      () async {
        await api.tellPauseAll(
          wire.PauseAllTold(
            stopsBy: DateTime.utc(2026, 12, 24, 18, 43),
            returning: [],
            resumesAfterRestart: true,
          ),
        );

        expect(told.said, [
          PauseAllTold(
            stopsBy: DateTime.utc(2026, 12, 24, 18, 43),
            resumesAfterRestart: true,
          ),
        ]);
      },
    );

    test(
      'when the server tells that chats 2 and 21 come back since a restart at 18:51, '
      'then the window reads those chats, and when it restarted.',
      () async {
        await api.tellPauseAll(
          wire.PauseAllTold(
            returning: [2, 21],
            restartedAt: DateTime.utc(2026, 12, 24, 18, 51),
            resumesAfterRestart: true,
          ),
        );

        expect(told.said, [
          PauseAllTold(
            returning: const [ChatId(2), ChatId(21)],
            restartedAt: DateTime.utc(2026, 12, 24, 18, 51),
            resumesAfterRestart: true,
          ),
        ]);
      },
    );

    test(
      'when the server tells that it holds chats 2 and 21 and would take none, '
      'then the window reads both.',
      () async {
        await api.tellPauseAll(
          wire.PauseAllTold(returning: [], holds: [2, 21], takes: []),
        );

        expect(told.said, [
          const PauseAllTold(holds: [ChatId(2), ChatId(21)], takes: []),
        ]);
      },
    );

    test('when the server tells the switch is off, '
        'then the window reads it off.', () async {
      await api.tellPauseAll(
        wire.PauseAllTold(returning: [], resumesAfterRestart: false),
      );

      expect(told.said, [const PauseAllTold(resumesAfterRestart: false)]);
    });

    test(
      'when the server tells of a pause that compacts large contexts first, '
      'then the window reads that it does, with no time to stop by.',
      () async {
        await api.tellPauseAll(
          wire.PauseAllTold(
            returning: [],
            resumesAfterRestart: true,
            compactFirst: true,
          ),
        );

        expect(told.said, [
          const PauseAllTold(resumesAfterRestart: true, compactFirst: true),
        ]);
      },
    );

    test(
      'when the server is one from S699 and before S700, which has no such switch, '
      'then the window reads the pause, with no switch.',
      () async {
        await api.tellPauseAll(
          wire.PauseAllTold(
            stopsBy: DateTime.utc(2026, 12, 24, 18, 43),
            returning: [],
          ),
        );

        expect(told.said, [
          PauseAllTold(stopsBy: DateTime.utc(2026, 12, 24, 18, 43)),
        ]);
      },
    );

    test('when the server is one from before S699, which has no such call, '
        'then the window reads none, and watches it no more.', () async {
      await api.tellPauseAll(null);

      expect(told.said, [null]);
      expect(api.pauseAllWatches, hasLength(1));
    });
  });

  test('Given a server from before S699, on the wire, '
      'when the app watches Pause all, '
      'then it hears none, and the watch ends.', () async {
    final [port] = await freePorts(1);
    await fakeRuddr(port);
    final api = ClientApi.at(Uri.parse('http://127.0.0.1:$port/'));
    addTearDown(api.close);

    final heard = await api.watchPauseAll().toList().timeout(
      const Duration(seconds: 10),
    );

    expect(heard, [null]);
  });

  group(
    'Given Search stopped by a Pause all and then resumed by itself, Retry fix still at work,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      /// The rows as they stand: Search let go, Retry fix still held.
      final rows = snapshotOf([
        searchRow(),
        retryFixRow().copyWith(inPauseAll: true, pausing: true),
      ]);
      final pausing = wire.PauseAllTold(
        stopsBy: DateTime.utc(2026, 12, 24, 18, 43),
        returning: [],
        resumesAfterRestart: true,
      );

      setUp(() async {
        api = FakeApi();
        window = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        window.listen(pauseAllProvider, (_, _) {});
        await pumpEventQueue();
        await api.tellPauseAll(pausing);
        await api.list(
          snapshotOf([
            searchRow(agentId: null).copyWith(
              inPauseAll: true,
              pausedAt: DateTime.utc(2026, 12, 24, 18, 42, 10),
            ),
            retryFixRow().copyWith(inPauseAll: true, pausing: true),
          ]),
        );
        await api.list(rows);
      });

      test('when the connection is cut, '
          'then the window still counts one of two stopped.', () async {
        await api.drop();

        final all = window.read(pauseAllProvider);
        expect(
          (all.step, all.done.length, all.counted.length),
          (PauseAllStep.pausing, 1, 2),
        );
      });

      test('when the connection is cut and the server tells the pause again, '
          'then the window still counts one of two stopped.', () async {
        await api.drop();
        await api.tellPauseAll(pausing);
        await api.list(rows);

        final all = window.read(pauseAllProvider);
        expect(
          (all.step, all.done.length, all.counted.length),
          (PauseAllStep.pausing, 1, 2),
        );
      });
    },
  );

  group('Given a server that keeps the switch,', () {
    late FakeApi api;
    late ServerBackend backend;

    setUp(() {
      api = FakeApi();
      backend = backendOver(api);
    });

    test('when you turn it off, '
        'then the server is asked to turn it off.', () async {
      await backend.setResumesAfterRestart(false);

      expect(api.calls, [
        ['setResumesAfterRestart', false],
      ]);
    });

    test("when you turn it on and the server doesn't take it, "
        "then it is refused in the server's words.", () async {
      api.resumesAfterRestartFailure = wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: 'not saved: try again',
      );

      final failure = await backend
          .setResumesAfterRestart(true)
          .then<Object?>((_) => null, onError: (Object error) => error);

      expect(
        failure,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Not saved: try again.',
        ),
      );
    });
  });
}
