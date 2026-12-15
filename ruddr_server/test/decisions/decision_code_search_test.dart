import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';
import '../support/sessions.dart';

void main() {
  withServerpod('decisions by code', (sessionBuilder, endpoints) {
    group(
      'Given shell/p1, editor/p1 and release/c1 in the app project, and another project with its own shell/p1,',
      () {
        late Teammate caller;

        setUpAll(() async {
          final world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          caller = await world.coordinatorOf('app');
          final other = await world.coordinatorOf('other');

          await world.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.decisions.open(
            caller.token,
            topic: 'editor',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which preview opens?\n## A. The latest version',
          );
          await world.decisions.open(
            caller.token,
            topic: 'release',
            kind: DecisionKind.check,
            waits: false,
            markdown: '# Close the preview before installing',
          );
          await world.decisions.open(
            other.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which shade stays?\n## A. Blue',
          );
        });

        test(
          'when the agent finds P1, '
          'then every topic in its project contributes that code, newest first.',
          () async {
            final found = await endpoints.decisions.find(
              asAgent(sessionBuilder),
              caller.token,
              'P1',
            );

            expect(found, 'editor/p1 · shell/p1');
          },
        );

        test(
          'when the agent finds c1, '
          'then it finds the check by its code.',
          () async {
            final found = await endpoints.decisions.find(
              asAgent(sessionBuilder),
              caller.token,
              'c1',
            );

            expect(found, 'release/c1');
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
