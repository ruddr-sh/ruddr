import 'dart:async';

import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/state_world.dart';

/// The state's close waits for its writes under way (S681): each writes
/// under the server's data directory, so nothing of its writes there once
/// it closed.
void main() {
  withServerpod('The state\'s close', (sessionBuilder, _) {
    group(
      'Given a coordinator writing its block plan, the database holding as its row is written,',
      () {
        late StateWorld world;
        late HeldSessions sessions;

        setUp(() async {
          sessions = HeldSessions(sessionBuilder);
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime.utc(2026, 12, 7, 12),
            stateSessions: sessions.call,
          );
          final coordinator = await world.coordinatorOf('app');
          sessions.hold();
          unawaited(
            world.state.set(
              coordinator.token,
              'plan',
              title: 'The plan',
              markdown: 'Two rounds left',
            ),
          );
          await sessions.held;
        });

        test('when the state closes, the database let go once it had its turn, '
            'then it closes only once the block is written.', () async {
          unawaited(pumpEventQueue().then((_) => sessions.release()));
          final writing = await world.state.close().then(
            (_) => sessions.running,
          );

          expect(writing, 0);
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
