import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/files/files_service.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../agents/support/starting_agents.dart';
import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../reviews/support/work_records.dart' show claudeWrite;
import '../team/support/team_support.dart';
import '../units/support/team_reviews.dart';
import '../units/support/unit_world.dart';
import 'support/files_world.dart';

/// Files, asked while the server starts, which reads the projects before the
/// chats (S901): it waits for the chats, whose work the worktrees hold and
/// whose units' reports it reads, and never says that nobody is at work there.
void main() {
  withServerpod(
    'Files as the server starts',
    rollbackDatabase: RollbackDatabase.disabled,
    (sessionBuilder, _) {
      group(
        'Given app, where a chat wrote lib/sled.sled, and a server that starts, its projects read and its chats not yet,',
        () {
          late FilesWorld world;
          late String app;
          late int projectId;
          late Teammate chat;
          late AgentService agents;
          late FilesService files;

          setUp(() async {
            world = await FilesWorld.start(sessionBuilder);
            app = await gitRepository(name: 'app');
            await commitChanges(
              app,
              'feat: Lay the sled out',
              branch: 'main',
              at: '2026-11-20T08:00:00Z',
              files: {'lib/sled.sled': 'fn brake(speed) {}\n'},
            );
            chat = await world.chatIn(app);
            await world.chats.recordFor(chat.agent, [
              claudeWrite(
                '$app/lib/sled.sled',
                cwd: app,
                at: DateTime.utc(2026, 11, 20, 9),
              ),
            ], session: 'sled-session');
            projectId = world.projectOf(chat);
            agents = startingAgents(world.chats);
            files = FilesService(
              projects: world.chats.projects!,
              agents: agents,
              threads: world.threads,
              chatWork: world.chats.transcripts.work,
              git: ReviewGit(environment: scratchGit),
            );
            addTearDown(files.close);
          });

          test(
            'when its worktrees are asked for, and the chats are read, '
            'then app\'s says the chat at work in it.',
            () async {
              final asked = files.worktrees(projectId);
              // Read once a server that has its chats answered the same, asked
              // after it: one that waits for no chat has by then.
              await world.files.worktrees(projectId);
              await agents.load();

              final listed = await untilDone(asked, 'its worktrees');

              expect(
                {for (final each in listed) each.path: each.chats},
                {
                  app: [chat.chatId],
                },
              );
            },
          );

          test(
            'when who wrote lib/sled.sled is asked, and the chats are read, '
            'then it\'s the chat.',
            () async {
              final asked = files.writer(projectId, app, 'lib/sled.sled');
              // Read once a server that has its chats answered the same, asked
              // after it: one that waits for no chat has by then.
              await world.files.writer(projectId, app, 'lib/sled.sled');
              await agents.load();

              expect(await untilDone(asked, 'its writer'), chat.chatId);
            },
          );
        },
      );

      group(
        'Given Payments, a coordinator in the project app, whose S79 reported "# Starts", and a server that starts, its projects read and its chats not yet,',
        () {
          late AgentService agents;
          late FilesService files;
          late int projectId;
          late String folder;

          setUp(() async {
            final (
              :world,
              :coordinator,
              :implementer,
              reviewer: _,
            ) = await teamNamed(
              sessionBuilder,
              'Payments',
              settings: quietTeam,
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S79', 'How long a start takes'),
            );
            await world.watchWith(implementer, 'unit S79 is yours');
            await world.units.done(
              implementer.token,
              'S79',
              null,
              '',
              report: await world.reportSaying('# Starts\n\n2.1 s.\n'),
            );
            projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
            folder = '${world.directory}/units/${coordinator.chatId}/reports';
            agents = startingAgents(world.chats);
            files = await world.files(agents: agents);
          });

          test(
            'when the report is opened in its folder, and the chats are read, '
            'then it reads as it was handed in.',
            () async {
              final asked = files.file(projectId, folder, 'S79.r1.md');
              await agents.load();

              final opened = await untilDone(asked, 'the report');

              expect(opened.text, '# Starts\n\n2.1 s.\n');
            },
          );
        },
      );
    },
  );
}
