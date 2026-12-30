import 'dart:io';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_deletes.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/no_projects.dart';

/// Delete of a project (S837; small-r10/p2 A; agents.md, A project you're done
/// with): Ruddr forgets it with all it keeps of it, and touches no file of
/// yours. What another project keeps stays.
void main() {
  withServerpod('A project deleted', (builder, _) {
    group(
      'Given project atlas, a repository, with a coordinator, its decision shell/p1, its page design with your note on it, and a note of yours, '
      'and project harbor with a decision of its own,',
      () {
        late DecisionWorld world;
        late ProjectDeletes deletes;
        late String atlas;
        late Teammate lead;
        late Teammate other;
        late int projectId;

        Future<void> ask(Teammate caller) => world.decisions.open(
          caller.token,
          topic: 'shell',
          kind: DecisionKind.one,
          waits: true,
          markdown: '# Where does it go?\n## A. Beside\n## B. Below',
        );

        /// The services of a delete, as the server wires them.
        ProjectDeletes deletesOf(DecisionWorld world) => ProjectDeletes(
          projects: world.projects,
          agents: world.chats.agents,
          chats: ChatDeletes(
            agents: world.chats.agents,
            list: world.chats.list,
            transcripts: world.chats.transcripts,
            decisions: world.decisions,
          ),
          decisions: world.decisions,
        );

        setUp(() async {
          await noProjects(builder);
          world = await DecisionWorld.start(builder);
          atlas = await gitRepository(name: 'atlas');
          lead = await world.coordinatorInRepository(atlas);
          other = await world.coordinatorInRepository(
            await gitRepository(name: 'harbor'),
          );
          projectId = world.chats.agents.chat(lead.chatId)!.projectId!;
          await ask(lead);
          await ask(other);
          await writeIn(atlas, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            lead.token,
            file: '$atlas/design/index.html',
            topic: 'design',
          );
          await world.pages.note(
            (await world.pageRowsOf(lead)).single.id!,
            version: 1,
            path: '#rules',
            element: 'Rules',
            text: 'Too hard?',
          );
          await world.projects.save(
            NoteView(
              id: '7b0f2c0e-4f0a-4a53-9f0e-000000000837',
              projectId: projectId,
              title: 'Before it ships',
              text: 'The parser.',
            ),
          );
          deletes = deletesOf(world);
        });

        test('when its question counts what goes, '
            'then it says 1 chat, 1 decision, 1 page and 1 note.', () async {
          final going = await deletes.deletion(projectId);

          expect(
            (going.chats, going.decisions, going.pages, going.notes),
            (1, 1, 1, 1),
          );
        });

        test('when you delete it, '
            'then harbor alone is left, on every device.', () async {
          final told = <ProjectEvent>[];
          final watching = world.projects.watch().listen(told.add);
          addTearDown(watching.cancel);
          await until(() => told.isNotEmpty, what: 'the projects told');

          await deletes.delete(projectId);
          await pumpEventQueue();

          expect(
            [for (final project in told.last.projects!) project.name],
            ['harbor'],
          );
        });

        test(
          'when you delete it, '
          'then its coordinator\'s chat is gone, and harbor\'s stays.',
          () async {
            await deletes.delete(projectId);

            expect(
              [
                for (final each in [lead, other])
                  world.chats.agents.chat(each.chatId) != null,
              ],
              [false, true],
            );
          },
        );

        test('when you delete it, '
            'then every device is told harbor\'s decision alone.', () async {
          final told = await world.watching();

          await deletes.delete(projectId);
          await pumpEventQueue();

          expect(
            [for (final row in told.last.decisions!) row.chatId],
            [other.chatId],
          );
        });

        test(
          'when you delete it, '
          'then nothing Ruddr drew or asked for it is left on the disk.',
          () async {
            await deletes.delete(projectId);

            expect(
              [
                for (final kept in ['decisions', 'pages'])
                  await Directory(
                    '${world.directory}/$kept/$projectId',
                  ).exists(),
              ],
              [false, false],
            );
          },
        );

        test(
          'when you delete it, '
          'then its folder stays as it was, the page\'s file in it.',
          () async {
            await deletes.delete(projectId);

            expect(
              await File('$atlas/design/index.html').readAsString(),
              '<p>Drawn</p>',
            );
          },
        );

        test('when you delete it and start a chat in its folder, '
            'then that makes a project anew, with no decision.', () async {
          await deletes.delete(projectId);

          final again = await world.coordinatorInRepository(atlas);
          final made = world.chats.agents.chat(again.chatId)!.projectId!;

          final its = await world.decisions.idsOf(made);
          expect([made == projectId, its.decisions.length], [false, 0]);
        });

        test('when a stop left its delete midway, and the server starts again, '
            'then its decision is gone.', () async {
          await world.projects.leaves(projectId);

          await deletesOf(world).start();

          expect((await world.decisions.idsOf(projectId)).decisions, isEmpty);
        });

        test('when a stop left its delete midway, and the server starts again, '
            'then its chat is gone.', () async {
          await world.projects.leaves(projectId);

          await deletesOf(world).start();

          expect(world.chats.agents.chat(lead.chatId), isNull);
        });

        test('when you delete it while it\'s being renamed, '
            'then it\'s refused, saying so, and its chat stays.', () async {
          await world.projects.renaming(
            projectId,
            ProjectRenaming(name: 'atlas-next', waiting: false),
          );

          final refused = await deletes
              .delete(projectId)
              .then<String?>(
                (_) => null,
                onError: (Object error) => (error as AgentException).message,
              );

          expect(
            [refused, world.chats.agents.chat(lead.chatId) != null],
            ['atlas is being renamed: wait until that ends', true],
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
