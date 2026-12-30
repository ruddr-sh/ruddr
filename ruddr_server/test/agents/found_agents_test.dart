import 'dart:io';

import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/fake_orca.dart';
import 'support/fake_proc.dart';
import 'support/found_look.dart';
import 'support/outside_homes.dart';

/// Your sessions, found by repository for Bring in (S100; agents.md, A
/// first start shows your running agents): every one no chat holds, in a
/// worktree under its repository by git's common folder and in a clone
/// under the repository of its remote, each with how it stands, where it
/// runs, its title and its face's seed. The transcripts are made up, in
/// scratch homes; the processes, in a scratch `/proc`.
void main() {
  withServerpod('Your sessions, found', (sessionBuilder, _) {
    group(
      'Given kestrel with its main, worktree and clone sessions, another repository outside every project, a held session and a missing folder,',
      () {
        const designPages = '5100a000-0000-4a1a-8a1a-000000000001';
        const reviewPages = '5100a000-0000-4a1a-8a1a-000000000002';
        const poolTest = '5100a000-0000-4a1a-8a1a-000000000003';
        const syncV2 = '5100a000-0000-4a1a-8a1a-000000000004';
        const held = '5100a000-0000-4a1a-8a1a-000000000005';
        const gone = '5100a000-0000-4a1a-8a1a-000000000006';
        late String kestrel;
        late String worktree;
        late String clone;
        late String offline;
        late int kestrelProject;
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
          kestrel = await gitRepository(name: 'kestrel');
          await gitOrigin(kestrel, 'https://github.com/example/kestrel.git');
          worktree = await Worktrees(
            environment: scratchGit,
          ).add(kestrel, 'review-pages');
          clone = await gitClone(kestrel, name: 'kestrel-copy');
          await gitOrigin(clone, 'git@github.com:example/kestrel.git');
          offline = await gitRepository(name: 'pebble_sync');
          final projects = ProjectService(
            withSession: <T>(action) => action(sessionBuilder.build()),
            environment: scratchGit,
          );
          final world = await ChatWorld.start(
            sessionBuilder,
            projects: projects,
            outside: outside,
            hcTerminals: [
              {
                ...terminalRecord('h4', labels: const {}),
                'name': '4',
                'pid': 5000,
              },
            ],
          );
          kestrelProject = (await projects.projectFor(kestrel))!;

          await homes.claudeSession(
            designPages,
            cwd: kestrel,
            firstMessage: 'Draw the design pages',
            aiTitle: 'Design pages',
            at: DateTime.utc(2026, 11, 14, 10),
          );
          await proc.process(5001, parent: 5000, start: '2001');
          await homes.record(
            5001,
            sessionId: designPages,
            procStart: '2001',
            status: 'idle',
          );

          await homes.codexRollout(
            reviewPages,
            cwd: worktree,
            firstMessage: 'Review the server pages',
            at: DateTime.utc(2026, 11, 14, 9, 30),
          );
          final lock = File(
            (outside.storeOf(AgentKind.codex)! as CodexSessions).lockOf(
              reviewPages,
            ),
          );
          await lock.create(recursive: true);
          await proc.process(
            5002,
            command: const ['codex', 'app-server', '--listen', 'unix://app'],
            holding: [lock.path],
          );

          await homes.claudeSession(
            poolTest,
            cwd: clone,
            firstMessage: 'Why the pool test flakes',
            at: DateTime.utc(2026, 11, 14, 8),
          );

          await homes.claudeSession(
            syncV2,
            cwd: offline,
            firstMessage: 'Sync v2: conflict resolution',
            at: DateTime.utc(2026, 11, 14, 9),
          );
          await proc.process(5004, start: '2004');
          await homes.record(
            5004,
            sessionId: syncV2,
            procStart: '2004',
            status: 'busy',
          );

          final transcript = await homes.claudeSession(held, cwd: kestrel);
          final agent = await world.launch();
          await world.labelSession(agent.id, sessionId: held, path: transcript);

          final went = await homes.folder('went');
          await homes.claudeSession(gone, cwd: went);
          await Directory(went).delete();

          found = FoundAgents(
            agents: world.agents,
            outside: outside,
            projects: projects,
            orca: OrcaWorktrees(
              orca: await fakeOrca([
                (
                  path:
                      '\\\\wsl.localhost\\Ubuntu${offline.replaceAll('/', '\\')}',
                  name: 'sync-v2',
                ),
              ]),
            ),
          );
          // The server's start reads Orca's worktrees (S123).
          await found.readWorktrees();
        });

        group('when they are listed twice,', () {
          late List<FoundRepository> first;
          late List<FoundRepository> second;
          late Map<String, FoundAgent> agents;

          setUpAll(() async {
            first = await found.look();
            second = await found.look();
            agents = {
              for (final repository in first)
                for (final agent in repository.agents) agent.session: agent,
            };
          });

          test(
            'then kestrel stands first, under its project\'s folder, and pebble_sync under its own, of no project.',
            () {
              expect(
                [
                  for (final repository in first)
                    (repository.name, repository.folder, repository.projectId),
                ],
                [
                  ('kestrel', kestrel, kestrelProject),
                  ('pebble_sync', offline, null),
                ],
              );
            },
          );

          test(
            'then kestrel\'s are its main worktree\'s, its worktree\'s and its clone\'s, the running first.',
            () {
              expect(
                [
                  for (final agent in first.first.agents)
                    (agent.session, agent.via, agent.folder),
                ],
                [
                  (designPages, FoundVia.main, kestrel),
                  (reviewPages, FoundVia.worktree, worktree),
                  (poolTest, FoundVia.clone, clone),
                ],
              );
            },
          );

          test(
            'then each says how it stands and where it runs: idle in kestrel\'s terminal 4, open in Codex Desktop, busy in Orca\'s sync-v2, and the clone\'s not running.',
            () {
              expect(
                {
                  for (final MapEntry(key: session, value: agent)
                      in agents.entries)
                    session: (agent.state, agent.place, agent.placeName),
                },
                {
                  designPages: (
                    SessionState.runningIdle,
                    FoundPlace.herdr,
                    '4',
                  ),
                  reviewPages: (
                    SessionState.open,
                    FoundPlace.codexDesktop,
                    null,
                  ),
                  poolTest: (SessionState.notRunning, null, null),
                  syncV2: (
                    SessionState.runningBusy,
                    FoundPlace.orca,
                    'sync-v2',
                  ),
                },
              );
            },
          );

          test(
            'then each says where it runs as any agent\'s place names it: kestrel\'s terminal, its own agent\'s app for Codex Desktop, and Orca, and the clone\'s nowhere.',
            () {
              expect(
                {
                  for (final MapEntry(key: session, value: agent)
                      in agents.entries)
                    session: agent.where,
                },
                {
                  designPages: FoundPlace.herdr,
                  reviewPages: FoundPlace.desktop,
                  poolTest: null,
                  syncV2: FoundPlace.orca,
                },
              );
            },
          );

          test(
            'then each is titled by its AI title, else its first message.',
            () {
              expect(
                {
                  for (final MapEntry(key: session, value: agent)
                      in agents.entries)
                    session: (agent.kind, agent.title),
                },
                {
                  designPages: (AgentKind.claude, 'Design pages'),
                  reviewPages: (AgentKind.codex, 'Review the server pages'),
                  poolTest: (AgentKind.claude, 'Why the pool test flakes'),
                  syncV2: (AgentKind.claude, 'Sync v2: conflict resolution'),
                },
              );
            },
          );

          test('then each has the same face\'s seed the second time.', () {
            expect(
              [
                for (final repository in second)
                  for (final agent in repository.agents) agent.avatarSeed,
              ],
              [
                for (final repository in first)
                  for (final agent in repository.agents) agent.avatarSeed,
              ],
            );
          });

          test(
            'then the session a chat holds and the one whose folder went are left out.',
            () {
              expect(
                agents.keys,
                unorderedEquals([
                  designPages,
                  reviewPages,
                  poolTest,
                  syncV2,
                ]),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
