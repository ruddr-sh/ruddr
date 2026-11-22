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
      'Given the page "Decisions" on "design", its notes at once, with your note n1 given to its agent, and a later write n2 in its thread not, its agent paused when you wrote it,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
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
          await world.nextWatch(coordinator);
          await world.pause(
            coordinator,
            session: '5d0c7a21-0000-4000-8000-000000000157',
          );
          await world.pages.write(pageId, 'n1', 'And the App tab?');
        });

        group(
          'when the server starts again, and its agent is back and ready,',
          () {
            late String watched;
            late Page listed;

            setUpAll(() async {
              await world.restart();
              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.readyBack(coordinator.chatId);
              watched = await world.nextWatch((
                agent: back,
                chatId: coordinator.chatId,
                token: coordinator.token,
              ));
              listed = (await world.pages.watch().first).pages!.single;
            });

            test('then its agent is typed n2 alone.', () {
              expect(watched, 'design page note n2 in n1 · “And the App tab?”');
            });

            test('then the app\'s row is the page, with its title.', () {
              expect((listed.topic, listed.title), ('design', 'Decisions'));
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
