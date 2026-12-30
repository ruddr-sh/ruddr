import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

void main() {
  withServerpod('Linked decisions', (sessionBuilder, _) {
    group(
      'Given editor/p1 settled on A with its linked commit on preview and not main,',
      () {
        late DecisionWorld world;
        late Teammate caller;
        late String repository;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          caller = await world.coordinatorInRepository(repository);
          await world.decisions.open(
            caller.token,
            topic: 'editor',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Which preview opens?\n## A. The latest version',
          );
          await world.decisions.settle(caller.token, 'editor/p1', ['A']);
          final commit = await commitIn(
            repository,
            'Add the preview',
            branch: 'preview',
          );
          await world.decisions.link(caller.token, 'editor/p1', [commit]);
        });

        group(
          'when preview lands while the server is stopped and the app reconnects after its restart,',
          () {
            late DecisionEvent snapshot;
            late String shown;

            setUpAll(() async {
              await world.decisions.close();
              await landIn(repository, 'preview');
              await world.restart();

              snapshot = await untilDone(
                world.decisions.watch().first,
                'the decisions read',
              );
              shown = await world.decisions.show(caller.token, 'editor/p1');
            });

            test('then the app sees the decision as Built.', () {
              expect(snapshot.kind, DecisionEventKind.snapshot);
              expect(
                snapshot.decisions!
                    .where((row) => row.projectId == world.projectOf(caller))
                    .map((row) => [row.topic, row.code, row.state]),
                [
                  ['editor', 'p1', DecisionState.built],
                ],
              );
            });

            test(
              'then the agent reads it back as Built without another link.',
              () {
                expect(
                  shown,
                  'editor/p1 · built · v1\n'
                  '# Which preview opens?\n## A. The latest version',
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
