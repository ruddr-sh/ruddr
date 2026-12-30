import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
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
              listed = (await untilDone(
                world.pages.watch().first,
                'the pages read',
              )).pages!.single;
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

    group(
      'Given the page "Decisions" on "design", and a server that started again while its file couldn\'t be read,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late File file;
        late File away;

        /// The page as the app lists it.
        Future<Page> listed() async => (await untilDone(
          world.pages.watch().first,
          'the app\'s list of pages',
        )).pages!.singleWhere((page) => page.chatId == coordinator.chatId);

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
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
          file = File(
            '${world.pageFolderOf(coordinator, 'design')}'
            '/v1/files/design/index.html',
          );
          away = await file.rename('${file.path}.away');
          await world.restart();
        });

        test(
          'when its file can be read again, and you look at its v1, '
          'then the app lists it with its title, where it had none.',
          () async {
            final before = await listed();
            await away.rename(file.path);
            await world.pages.seen(before.id!, version: 1);
            final after = await listed();

            expect((before.title, after.title), (null, 'Decisions'));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
