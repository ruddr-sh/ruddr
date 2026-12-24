import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'decision_typed_notes_test.dart' show window;
import 'support/decision_world.dart';

/// The decisions' close waits for their writes under way (S681): each
/// writes under the server's data directory, so nothing of theirs writes
/// there once they closed.
void main() {
  withServerpod('The decisions\' close', (sessionBuilder, _) {
    group(
      'Given a coordinator opening a decision, the database holding as its row is written,',
      () {
        late DecisionWorld world;
        late HeldSessions sessions;

        setUp(() async {
          sessions = HeldSessions(sessionBuilder);
          world = await DecisionWorld.start(
            sessionBuilder,
            decisionSessions: sessions.call,
          );
          final caller = await world.coordinatorOf('app');
          sessions.hold();
          unawaited(
            world.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            ),
          );
          await sessions.held;
        });

        test(
          'when the decisions close, the database let go once they had their turn, '
          'then they close only once the decision is written.',
          () async {
            unawaited(pumpEventQueue().then((_) => sessions.release()));
            final writing = await world.decisions.close().then(
              (_) => sessions.running,
            );

            expect(writing, 0);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
