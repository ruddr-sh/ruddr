import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A page across a restart of the server (S52): its row and folder read
/// back, and each of your notes and writes still goes to its agent once.
void main() {
  withServerpod('A page across a restart', (sessionBuilder, _) {
    group(
      'Given the page "Decisions" on "design", its notes at once, with your note n1 given to its agent, and a later write n2 in its thread not,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            'design/index.html',
            '<title>Decisions</title>',
          );
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          final pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.pages.setNotes(pageId, PageNotes.atOnce);
          await world.pages.note(
            pageId,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Too hard?',
          );
          await world.decisions.nextNotes(coordinator.token);
          await world.pages.write(pageId, 'n1', 'And the App tab?');
        });

        group('when the server starts again and its agent watches,', () {
          late String watched;
          late Page listed;

          setUpAll(() async {
            await world.restart();
            watched = await world.decisions.nextNotes(coordinator.token);
            listed = (await world.pages.watch().first).pages!.single;
          });

          test('then the watch gives n2 alone.', () {
            expect(watched, 'design page note n2 in n1 · “And the App tab?”');
          });

          test('then the app\'s row is the page, with its title.', () {
            expect((listed.topic, listed.title), ('design', 'Decisions'));
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
