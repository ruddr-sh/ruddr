import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/found_lines.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../agents/support/fake_orca.dart';
import '../agents/support/found_look.dart';
import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/found_team.dart';
import 'support/team_support.dart';

/// A coordinator lists and brings in its project's sessions on your ask
/// (S565; agents.md, *A coordinator brings in its project's sessions on
/// your ask*): `ruddr agent found` gives what its project's Bring in
/// shows, by repository, and `ruddr agent bring` brings one in as a chat
/// of its own, the way the app's Bring in does. No other project's
/// sessions reach it. The transcripts are made up, in scratch homes, and
/// Orca's CLI is a stand-in.
void main() {
  withServerpod('A coordinator\'s Bring in', (sessionBuilder, _) {
    var sessions = 0;

    /// A session id of its own for each scenario: the database is shared.
    String newSession() =>
        '5565b000-0000-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

    /// The argv of hc's latest run for chat [chatId], from its model on.
    List<String> runsOn(FoundTeam world, int chatId) {
      final argv = (runOf(world.chats.core, chatId)['argv'] as List)
          .cast<String>();
      return [
        for (final flag in ['--model', '--effort'])
          ...argv.skipWhile((arg) => arg != flag).take(2),
      ];
    }

    group(
      'Given harbor\'s coordinator, running in harbor, harbor\'s Claude sessions "Moor the ferry", not running, and "Light the pier", busy in a terminal, '
      'and tide\'s "Chart the tide", tide a project of its own, and "Sweep the deck" in deck, a repository no project holds,',
      () {
        late FoundTeam world;
        late String harbor;
        late Teammate coordinator;
        final moor = newSession();
        final light = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          harbor = await gitRepository(name: 'harbor');
          final tide = await gitRepository(name: 'tide');
          final deck = await gitRepository(name: 'deck');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          await world.projects.projectFor(tide);
          await world.homes.claudeSession(
            moor,
            cwd: harbor,
            firstMessage: 'Moor the ferry',
            at: DateTime.utc(2026, 12, 22, 9),
          );
          await world.homes.claudeSession(
            light,
            cwd: harbor,
            firstMessage: 'Light the pier',
            at: DateTime.utc(2026, 12, 22, 8),
          );
          final process = await OutsideProcess.start();
          await world.homes.record(
            process.pid,
            sessionId: light,
            procStart: process.procStart,
            status: 'busy',
          );
          await world.homes.claudeSession(
            newSession(),
            cwd: tide,
            firstMessage: 'Chart the tide',
            at: DateTime.utc(2026, 12, 22, 10),
          );
          await world.homes.claudeSession(
            newSession(),
            cwd: deck,
            firstMessage: 'Sweep the deck',
            at: DateTime.utc(2026, 12, 22, 11),
          );
          await world.find();
        });

        group('when the coordinator lists its project\'s sessions,', () {
          late ({bool inProject, List<FoundRepository> repositories}) found;

          setUpAll(() async {
            found = await world.chats.team.foundOf(coordinator.token);
          });

          test('then it lists harbor alone, by its folder.', () {
            expect(
              [
                for (final repository in found.repositories) repository.folder,
              ],
              [harbor],
            );
          });

          test(
            'then harbor\'s sessions come with their agent, title, how each runs and where, the running one first.',
            () {
              expect(
                [
                  for (final agent in found.repositories.single.agents)
                    [
                      agent.session,
                      agent.kind,
                      agent.title,
                      agent.state,
                      agent.where,
                    ],
                ],
                [
                  [
                    light,
                    AgentKind.claude,
                    'Light the pier',
                    SessionState.runningBusy,
                    FoundPlace.terminal,
                  ],
                  [
                    moor,
                    AgentKind.claude,
                    'Moor the ferry',
                    SessionState.notRunning,
                    null,
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given harbor\'s coordinator, and Bring in\'s list read before harbor\'s Claude session "Moor the ferry" was written, not running,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          final found = await world.find();
          await found.look();
          await world.homes.claudeSession(
            session,
            cwd: harbor,
            firstMessage: 'Moor the ferry',
          );
        });

        test(
          'when the coordinator lists its project\'s sessions, '
          'then it lists the session, as a read since finds it.',
          () async {
            final found = await world.chats.team.foundOf(coordinator.token);

            expect(
              [
                for (final repository in found.repositories)
                  for (final agent in repository.agents) agent.session,
              ],
              [session],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s coordinator, and harbor\'s linked worktree radar, which Orca keeps, with the Claude session "Draw the radar layer" in it, not running,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          final radar = await Worktrees(
            environment: scratchGit,
          ).add(harbor, 'radar');
          await world.homes.claudeSession(
            session,
            cwd: radar,
            firstMessage: 'Draw the radar layer',
          );
          await world.find(
            orca: await fakeOrca([(path: radar, name: 'radar')]),
          );
        });

        test(
          'when the coordinator lists its project\'s sessions, '
          'then the session\'s line says where Orca keeps it, by the worktree\'s name.',
          () async {
            final found = await world.chats.team.foundOf(coordinator.token);

            expect(
              foundLines(
                inProject: found.inProject,
                repositories: found.repositories,
              ).split('\n').last,
              '  $session · claude · Orca: radar · not running · Draw the radar layer',
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s coordinator, and harbor\'s Claude sessions "Moor the ferry", not running, on claude-opus-5-5 at xhigh, and "Coil the rope", not running,',
      () {
        late FoundTeam world;
        late String harbor;
        late Teammate coordinator;
        late String seed;
        final moor = newSession();
        final rope = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          await world.homes.claudeSession(
            moor,
            cwd: harbor,
            firstMessage: 'Moor the ferry',
            model: 'claude-opus-5-5',
            requestedModel: 'claude-opus-5-5',
            effort: 'xhigh',
          );
          await world.homes.claudeSession(
            rope,
            cwd: harbor,
            firstMessage: 'Coil the rope',
          );
          final found = await world.find();
          seed = [
            for (final repository in await found.look())
              for (final agent in repository.agents)
                if (agent.session == moor) agent.avatarSeed,
          ].single;
        });

        group('when the coordinator brings "Moor the ferry" in named ferry,', () {
          late ({BringInStart start, String shown}) brought;
          late Chat chat;
          late List<String> runs;

          setUpAll(() async {
            brought = await world.chats.team.bringFound(
              coordinator.token,
              moor,
              name: 'ferry',
            );
            final chatId = brought.start.chatId;
            await until(
              () => world.chats.core.calls.any(
                (call) =>
                    call.$1 == 'terminal.run' &&
                    (call.$2['labels'] as Map)['ruddr.chat'] == '$chatId',
              ),
              what: 'its launch',
            );
            chat = world.chats.agents.chat(chatId)!;
            runs = runsOn(world, chatId);
          });

          test('then it answers that it brought ferry in, loading.', () {
            expect(
              (brought.start.outcome, brought.start.coming, brought.shown),
              (BringInOutcome.broughtIn, ComingIn.loading, 'ferry'),
            );
          });

          test(
            'then its chat is a chat of its own in harbor\'s project, named ferry, with the face Bring in listed, holding the session.',
            () {
              expect(
                (
                  chat.coordinatorChatId,
                  chat.projectId,
                  chat.name,
                  chat.avatarSeed,
                  chat.sessionId,
                  chat.cwd,
                ),
                (
                  null,
                  world.chats.agents.chat(coordinator.chatId)!.projectId,
                  'ferry',
                  seed,
                  moor,
                  harbor,
                ),
              );
            },
          );

          test('then it resumes on the session\'s model and effort.', () {
            expect(runs, ['--model', 'claude-opus-5-5', '--effort', 'xhigh']);
          });
        });

        test(
          'when the coordinator brings "Coil the rope" in as its member rope, in the role implementer, '
          'then its member rope holds the session, in harbor, as before S565.',
          () async {
            await world.chats.team.bringInMember(
              coordinator.token,
              role: 'implementer',
              name: 'rope',
              session: rope,
              kind: AgentKind.claude,
            );
            final member = memberNamed(world.chats, coordinator.chatId, 'rope');

            expect(
              (member.sessionId, member.role, member.cwd),
              (rope, 'implementer', harbor),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s coordinator, and harbor\'s Claude session "Light the pier", busy in a process of its own,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        late OutsideProcess process;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          await world.homes.claudeSession(
            session,
            cwd: harbor,
            firstMessage: 'Light the pier',
          );
          process = await OutsideProcess.start();
          await world.homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          await world.find();
        });

        group('when the coordinator brings it in,', () {
          late BringInStart start;
          late ComingIn? row;
          late bool stillRuns;

          setUpAll(() async {
            start = (await world.chats.team.bringFound(
              coordinator.token,
              session,
            )).start;
            await until(
              () =>
                  world.chats.list.rowOf(start.chatId)?.comingIn ==
                  ComingIn.afterTurn,
              what: 'its row coming in after its turn',
            );
            row = world.chats.list.rowOf(start.chatId)!.comingIn;
            stillRuns = process.running;
          });

          test(
            'then it answers that it comes in once its turn there ends, its row saying so, the process running on.',
            () {
              expect(
                (start.coming, row, stillRuns),
                (ComingIn.afterTurn, ComingIn.afterTurn, true),
              );
            },
          );
        });
      },
    );

    group(
      'Given harbor\'s coordinator, and harbor\'s Claude session "Light the pier", busy in a process of its own, brought in by the coordinator and waiting for its turn there,',
      () {
        late FoundTeam world;
        late OutsideProcess process;
        late int chatId;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          final coordinator = await coordinatorIn(world.chats, cwd: harbor);
          await world.homes.claudeSession(
            session,
            cwd: harbor,
            firstMessage: 'Light the pier',
          );
          process = await OutsideProcess.start();
          await world.homes.record(
            process.pid,
            sessionId: session,
            procStart: process.procStart,
            status: 'busy',
          );
          await world.find();
          chatId = (await world.chats.team.bringFound(
            coordinator.token,
            session,
          )).start.chatId;
          await until(
            () =>
                world.chats.list.rowOf(chatId)?.comingIn == ComingIn.afterTurn,
            what: 'its row coming in after its turn',
          );
        });

        group('when its turn there ends,', () {
          late bool inNow;
          late ComingIn? row;

          setUpAll(() async {
            await world.homes.record(
              process.pid,
              sessionId: session,
              procStart: process.procStart,
            );
            await until(
              () => world.chats.list.rowOf(chatId)?.comingIn == null,
              what: 'its agent run here',
            );
            await until(() => !process.running, what: 'its process ended');
            inNow = world.chats.agents.agentOf(chatId)!.live;
            row = world.chats.list.rowOf(chatId)?.comingIn;
          });

          test(
            'then its process there is ended, and its chat\'s agent is in, its row coming no longer.',
            () {
              expect((process.running, inNow, row), (false, true, null));
            },
          );
        });
      },
    );

    group(
      'Given harbor\'s coordinator, and harbor\'s Codex session "Look around", open in another process, as in Codex Desktop,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          await world.homes.codexRollout(session, cwd: harbor);
          await OutsideProcess.start(
            holding: (world.outside.storeOf(AgentKind.codex)! as CodexSessions)
                .lockOf(session),
          );
          await world.find();
        });

        group('when the coordinator brings it in,', () {
          late BringInStart start;
          late ComingIn? row;
          late bool launched;

          setUpAll(() async {
            start = (await world.chats.team.bringFound(
              coordinator.token,
              session,
            )).start;
            await until(
              () =>
                  world.chats.agents.bringLine(start.chatId) != null ||
                  world.chats.agents.rowOf(start.chatId)?.hcAddress != null,
              what: 'its wait\'s line, or its agent in',
            );
            row = world.chats.list.rowOf(start.chatId)!.comingIn;
            launched =
                world.chats.agents.rowOf(start.chatId)?.hcAddress != null;
          });

          test(
            'then it answers that it comes in once you close it there, its row saying so, nothing launched here.',
            () {
              expect(
                (start.coming, row, launched),
                (ComingIn.onceClosed, ComingIn.onceClosed, false),
              );
            },
          );
        });
      },
    );

    group(
      'Given harbor\'s coordinator and its member implementer, harbor\'s Claude sessions "Moor the ferry", brought in as a chat of its own, "Coil the rope", '
      'and "Sweep the deck", whose folder in harbor went, and tide\'s "Chart the tide" and "Sound the channel", the second brought in as a chat of its own in tide, tide a project of its own, none running,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        late Teammate member;
        late int moored;
        final moor = newSession();
        final rope = newSession();
        final sweep = newSession();
        final chart = newSession();
        final sound = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          final tide = await gitRepository(name: 'tide');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          member = await startIn(world.chats, coordinator, 'implementer');
          await world.projects.projectFor(tide);
          await world.homes.claudeSession(
            moor,
            cwd: harbor,
            firstMessage: 'Moor the ferry',
          );
          await world.homes.claudeSession(
            rope,
            cwd: harbor,
            firstMessage: 'Coil the rope',
          );
          await world.homes.claudeSession(
            sweep,
            cwd: '$harbor/deck',
            firstMessage: 'Sweep the deck',
          );
          await world.homes.claudeSession(
            chart,
            cwd: tide,
            firstMessage: 'Chart the tide',
          );
          await world.homes.claudeSession(
            sound,
            cwd: tide,
            firstMessage: 'Sound the channel',
          );
          await world.find();
          await world.chats.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: tide, session: sound),
          );
          moored = (await world.chats.team.bringFound(
            coordinator.token,
            moor,
          )).start.chatId;
        });

        test(
          'when the member brings in "Coil the rope", '
          'then it is refused: a member brings in no sessions.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.bringFound(member.token, rope),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'a member brings in no sessions: ask your coordinator',
              ),
            );
          },
        );

        test(
          'when the member lists its project\'s sessions, '
          'then it is refused: a member lists none.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.foundOf(member.token),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'a member lists no sessions: ask your coordinator',
              ),
            );
          },
        );

        test(
          'when the coordinator brings in tide\'s "Chart the tide", '
          'then it is refused: its project\'s Bring in lists no such session.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.bringFound(coordinator.token, chart),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.notFound,
                'no session $chart in your project\'s Bring in: '
                '`ruddr agent found` lists them',
              ),
            );
          },
        );

        test(
          'when the coordinator brings in tide\'s "Sound the channel", which a chat of tide holds, '
          'then it is refused as one its project\'s Bring in doesn\'t list, naming no chat.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.bringFound(coordinator.token, sound),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.notFound,
                'no session $sound in your project\'s Bring in: '
                '`ruddr agent found` lists them',
              ),
            );
          },
        );

        test(
          'when the coordinator brings in "Sweep the deck", '
          'then it is refused: its project\'s Bring in lists no such session.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.bringFound(coordinator.token, sweep),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.notFound,
                'no session $sweep in your project\'s Bring in: '
                '`ruddr agent found` lists them',
              ),
            );
          },
        );

        test(
          'when the coordinator brings in "Moor the ferry" again, '
          'then it is refused: that chat holds it already.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.bringFound(coordinator.token, moor),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'session $moor is chat $moored\'s already',
              ),
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s coordinator, and harbor\'s Claude session "Moor the ferry", which stopped outside for a first bring-in, whose launch hc refused, and which Bring in lists again,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        late int failed;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorIn(world.chats, cwd: harbor);
          await world.homes.claudeSession(
            session,
            cwd: harbor,
            firstMessage: 'Moor the ferry',
          );
          final outside = await OutsideProcess.start();
          await world.homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
          );
          final found = await world.find();
          world.chats.terminals.refuseRun = 'spawn_failed';
          failed = (await world.chats.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: harbor,
              session: session,
            ),
          )).chatId;
          await until(
            () =>
                world.chats.agents.bringLine(failed)?.id.endsWith(':ended') ??
                false,
            what: 'hc\'s refusal ending the first chat',
          );
          world.chats.terminals.refuseRun = null;
          await until(
            () async => (await found.listRead()).any(
              (repository) =>
                  repository.agents.any((agent) => agent.session == session),
            ),
            what: 'the session back in Bring in',
          );
        });

        test(
          'when the coordinator brings it in, '
          'then a new chat holds the session, and its agent comes in.',
          () async {
            final brought = await world.chats.team.bringFound(
              coordinator.token,
              session,
            );
            final chatId = brought.start.chatId;
            await until(
              () => world.chats.agents.agentOf(chatId)?.live ?? false,
              what: 'its agent in',
            );

            expect(
              [chatId == failed, world.chats.agents.chat(chatId)?.sessionId],
              [false, session],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator in no project, and the Claude session "Moor the ferry" in harbor, a repository no project holds, not running,',
      () {
        late FoundTeam world;
        late Teammate coordinator;
        final session = newSession();

        setUpAll(() async {
          world = await FoundTeam.start(sessionBuilder);
          final harbor = await gitRepository(name: 'harbor');
          coordinator = await coordinatorOfNoProject(world.chats);
          await world.homes.claudeSession(
            session,
            cwd: harbor,
            firstMessage: 'Moor the ferry',
          );
          await world.find();
        });

        test(
          'when it lists its project\'s sessions, '
          'then it lists none, as in no project.',
          () async {
            final found = await world.chats.team.foundOf(coordinator.token);

            expect(
              (found.inProject, found.repositories.length),
              (false, 0),
            );
          },
        );

        test(
          'when it brings in "Moor the ferry", '
          'then it is refused: it runs in no project.',
          () async {
            final refused = await failureOf(
              () => world.chats.team.bringFound(coordinator.token, session),
            );

            expect(
              refused,
              agentError(
                AgentErrorKind.invalid,
                'you run in no project, and only a project\'s sessions come '
                'in: you bring in none',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
