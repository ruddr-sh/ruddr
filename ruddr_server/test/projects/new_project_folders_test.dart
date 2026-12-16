import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../agents/support/fake_proc.dart';
import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// New project's folders (S106; agents.md, A project of your own): the
/// repositories on this machine with no project yet, as Bring in finds
/// them, by repository, each by its folder's name and its path. The
/// transcripts are made up, in scratch homes.
void main() {
  withServerpod('New project\'s folders', (sessionBuilder, _) {
    group(
      'Given sessions found in the repository "weather_app" and, written last, in a worktree of it; in the repository "sketchbook"; in the repository "kestrel", of a project, and in a clone of it; and in the folder "dotfiles", in no repository,',
      () {
        late String weather;
        late String sketchbook;
        late FoundAgents found;

        setUpAll(() async {
          final proc = await FakeProc.create();
          final homes = await OutsideHomes.create();
          final outside = OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
            system: proc.reader,
          );
          final projects = ProjectService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            environment: scratchGit,
          );
          final world = await ChatWorld.start(
            sessionBuilder,
            projects: projects,
            outside: outside,
          );

          weather = await gitRepository(name: 'weather_app');
          final worktree = await Worktrees(
            environment: scratchGit,
          ).add(weather, 'forecast');
          sketchbook = await gitRepository(name: 'sketchbook');
          final kestrel = await gitRepository(name: 'kestrel');
          await gitOrigin(kestrel, 'https://github.com/example/kestrel.git');
          await projects.projectFor(kestrel);
          final clone = await gitClone(kestrel, name: 'kestrel-copy');
          await gitOrigin(clone, 'git@github.com:example/kestrel.git');
          final dotfiles = await homes.folder('dotfiles');

          for (final (id, cwd, hour) in [
            ('5106a000-0000-4a1a-8a1a-000000000001', weather, 8),
            ('5106a000-0000-4a1a-8a1a-000000000002', worktree, 12),
            ('5106a000-0000-4a1a-8a1a-000000000003', sketchbook, 10),
            ('5106a000-0000-4a1a-8a1a-000000000004', kestrel, 11),
            ('5106a000-0000-4a1a-8a1a-000000000005', clone, 11),
            ('5106a000-0000-4a1a-8a1a-000000000006', dotfiles, 11),
          ]) {
            await homes.claudeSession(
              id,
              cwd: cwd,
              at: DateTime.utc(2026, 11, 14, hour),
            );
          }

          found = FoundAgents(
            agents: world.agents,
            outside: outside,
            projects: projects,
          );
        });

        test(
          'when New project\'s folders are listed, '
          'then they are "weather_app" at its top, then "sketchbook", the latest written first.',
          () async {
            final folders = await found.folders();

            expect(
              [for (final folder in folders) (folder.name, folder.folder)],
              [('weather_app', weather), ('sketchbook', sketchbook)],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
