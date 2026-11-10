import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/call_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

void main() {
  withServerpod('Decision end source', (sessions, _) {
    group('Given a working coordinator whose decision waits for you,', () {
      late CallWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await CallWorld.start(sessions);
        coordinator = await world.decisions.coordinatorOf('app');
        await world.statusOf(coordinator.agent, 'working');
        await world.transcriptOf(coordinator.agent);
        await world.decisions.decisions.open(
          coordinator.token,
          topic: 'parser',
          kind: DecisionKind.one,
          waits: true,
          markdown: '# Which parser?\n## A. Keep it',
        );
      });

      group(
        'when hc says done before the transcript records the turn end,',
        () {
          late List<Call> made;

          setUpAll(() async {
            await world.statusOf(coordinator.agent, 'done');
            made = await world.made();
          });

          test('then the decision has not called before the turn ends.', () {
            expect(made, isEmpty);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
