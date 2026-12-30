import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart' show claudeReply;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'quiet_launch_test.dart' show pluginsIn, resumeIn;
import 'support/team_support.dart';

/// A coordinator detaches a member (S67; SPEC §8.5, Detach):
/// `ruddr agent detach <name>` makes its chat a chat of its own, out of the
/// team, in its own folder's project, with its session, history, model and
/// effort; its agent goes on as it runs, and its next launch is a chat's
/// own. And a member comes from its coordinator's project only:
/// `agent start --session` refuses a session of another project's folder.
void main() {
  withServerpod(
    'Detach',
    (sessionBuilder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e540-de7a-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

      /// The projects, as the server finds them.
      ProjectService projectsOf() => ProjectService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        environment: scratchGit,
      );

      /// A team world on [projects], reading [homes] for the sessions from
      /// outside, and the choices an agent ran with from its transcript, as
      /// the server does.
      Future<ChatWorld> worldOn(
        ProjectService projects,
        OutsideHomes homes,
      ) async {
        final world = await teamWorld(
          sessionBuilder,
          projects: projects,
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ),
        );
        world.agents.launchInTranscript = world.transcripts.launchIn;
        return world;
      }

      /// The worktree of [branch] beside [repository], made.
      Future<String> worktreeOf(String repository, String branch) =>
          Worktrees(environment: scratchGit).add(repository, branch);

      group(
        'Given a coordinator in the repository kestrel, and its member "review" running on claude-opus-5-5 at xhigh in a worktree of basalt, as a member came before S67,',
        () {
          late ProjectService projects;
          late ChatWorld world;
          late Teammate coordinator;
          late AgentView member;
          late String basalt;
          late String worktree;

          setUpAll(() async {
            projects = projectsOf();
            world = await worldOn(projects, await OutsideHomes.create());
            coordinator = await coordinatorIn(
              world,
              cwd: await gitRepository(name: 'kestrel'),
            );
            basalt = await gitRepository(name: 'basalt');
            worktree = await worktreeOf(basalt, 'general-ux-changes');
            member = await world.agents.launchMember(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: worktree,
                model: 'claude-opus-5-5',
                effort: 'xhigh',
              ),
              coordinatorChatId: coordinator.chatId,
              name: 'review',
              parent: coordinator.agent.id,
            );
            await until(
              () =>
                  world.agents.agents.containsKey(member.id) &&
                  (world.list.rowOf(coordinator.chatId)?.members?.isNotEmpty ??
                      false),
            );
          });

          group('when the coordinator detaches it,', () {
            late String line;
            late Chat chat;
            late AgentColumns state;
            late Chat stored;
            late int? basaltProject;
            late ChatListRow row;
            late List<TeamMemberView> team;
            late List<TeamMember>? members;
            late List<String> hcCalls;

            setUpAll(() async {
              final calls = world.core.calls.length;
              line = await world.team.detach(coordinator.token, 'review');
              await until(
                () =>
                    (world.list.rowOf(coordinator.chatId)?.members?.isEmpty ??
                        false) &&
                    world.list.rowOf(member.chatId)?.coordinatorChatId == null,
              );
              chat = world.agents.chat(member.chatId)!;
              state = world.agents.rowOf(member.chatId)!;
              stored = (await Chat.db.findById(
                sessionBuilder.build(),
                member.chatId,
              ))!;
              basaltProject = await projects.projectHolding(basalt);
              row = world.list.rowOf(member.chatId)!;
              team = await world.team.list(coordinator.token);
              members = world.list.rowOf(coordinator.chatId)!.members;
              hcCalls = [
                for (final (method, _) in world.core.calls.skip(calls)) method,
              ];
            });

            test('then it prints that it detached review, with its chat.', () {
              expect(line, 'detached review, chat ${member.chatId}');
            });

            test(
              'then its chat, as kept, has no coordinator and no member name, and is in basalt\'s project, as a chat started in that worktree is.',
              () {
                expect(
                  (
                    stored.coordinatorChatId,
                    stored.memberName,
                    stored.projectId,
                  ),
                  (null, null, basaltProject),
                );
                expect(
                  basaltProject,
                  isNot(world.agents.chat(coordinator.chatId)!.projectId),
                );
              },
            );

            test(
              'then its chat keeps its folder, model and effort, and its agent its terminal.',
              () {
                expect(
                  (chat.cwd, chat.model, chat.effort, state.hcAddress),
                  (
                    worktree,
                    'claude-opus-5-5',
                    'xhigh',
                    member.id,
                  ),
                );
              },
            );

            test(
              'then its agent goes on as it runs: hc stops, removes and runs nothing.',
              () {
                expect(
                  [
                    world.agents.agents[member.id]?.live,
                    hcCalls.where(
                      (method) =>
                          method == 'terminal.kill' ||
                          method == 'terminal.rm' ||
                          method == 'terminal.run',
                    ),
                  ],
                  [true, isEmpty],
                );
              },
            );

            test(
              'then the coordinator\'s team, as `agent ls` and its row list it, holds it no more.',
              () {
                expect([team, members], [isEmpty, isEmpty]);
              },
            );

            test(
              'then its row is a chat of its own, in basalt\'s project.',
              () {
                expect(
                  (row.coordinatorChatId, row.memberName, row.projectId),
                  (null, null, basaltProject),
                );
              },
            );
          });
        },
      );

      group(
        'Given a member "review" running on claude-opus-5-5 at xhigh in a worktree of basalt, which its coordinator in kestrel detached, then paused at session "s67-review",',
        () {
          late ChatWorld world;
          late AgentView member;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            final coordinator = await coordinatorIn(
              world,
              cwd: await gitRepository(name: 'kestrel'),
            );
            final worktree = await worktreeOf(
              await gitRepository(name: 'basalt'),
              'general-ux-changes',
            );
            member = await world.agents.launchMember(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: worktree,
                model: 'claude-opus-5-5',
                effort: 'xhigh',
              ),
              coordinatorChatId: coordinator.chatId,
              name: 'review',
              parent: coordinator.agent.id,
            );
            await until(() => world.agents.agents.containsKey(member.id));
            await world.team.detach(coordinator.token, 'review');
            // It holds a turn, so it's resumed (S770).
            await homes.claudeSession('s67-review', cwd: worktree);
            await world.pause(member.chatId, session: 's67-review');
          });

          group('when you resume it,', () {
            late Map<String, Object?> run;

            setUpAll(() async {
              await world.agents.resume(member.chatId);
              run = runOf(world.core, member.chatId);
            });

            test(
              'then it comes back on its session as a chat\'s own agent, loading the quiet skill too.',
              () {
                expect(
                  [resumeIn(run['argv']), pluginsIn(run['argv'])],
                  [
                    's67-review',
                    ['/srv/ruddr/hooks/plugin', '/srv/ruddr/hooks/quiet'],
                  ],
                );
              },
            );

            test('then it comes back on its model and effort.', () {
              final argv = (run['argv'] as List).cast<String>();
              expect(
                argv.skipWhile((arg) => arg != '--model').take(4).toList(),
                ['--model', 'claude-opus-5-5', '--effort', 'xhigh'],
              );
            });

            test(
              'then hc runs it as no child of the coordinator\'s terminal.',
              () {
                expect((run['no_parent'], run['parent']), (true, null));
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in kestrel whose member "server-implementer", brought in from a Claude session of a worktree of kestrel on claude-opus-5-5 at xhigh, was stopped,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late int chatId;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            final kestrel = await gitRepository(name: 'kestrel');
            coordinator = await coordinatorIn(world, cwd: kestrel);
            final session = newSession();
            await homes.claudeSession(
              session,
              cwd: await worktreeOf(kestrel, 'server-work'),
              model: 'claude-opus-5-5',
              requestedModel: 'claude-opus-5-5',
              effort: 'xhigh',
            );
            await homes.claudeRuns(session);
            chatId = (await world.team.bringInMember(
              coordinator.token,
              role: 'implementer',
              name: 'server-implementer',
              session: session,
              kind: AgentKind.claude,
              stop: true,
            )).chatId;
            await until(() => world.agents.agentOf(chatId) != null);
            await world.team.stop(coordinator.token, 'server-implementer');
            await until(() => world.agents.rowOf(chatId)?.endedAt != null);
          });

          group('when the coordinator detaches it,', () {
            late Chat chat;
            late AgentColumns state;
            late List<TeamMemberView> team;

            setUpAll(() async {
              await world.team.detach(coordinator.token, 'server-implementer');
              chat = world.agents.chat(chatId)!;
              state = world.agents.rowOf(chatId)!;
              team = await world.team.list(coordinator.token);
            });

            test(
              'then its chat is paused, no longer ended, so it can resume.',
              () {
                expect(
                  (state.endedAt, state.pausedAt == null),
                  (null, false),
                );
              },
            );

            test('then its coordinator\'s team holds it no more.', () {
              expect(
                [chat.coordinatorChatId, chat.memberName, team],
                [null, null, isEmpty],
              );
            });
          });
        },
      );

      group(
        'Given a stopped member "server-implementer", brought in from a Claude session of a worktree of kestrel on claude-opus-5-5 at xhigh, which its coordinator in kestrel detached,',
        () {
          late ChatWorld world;
          late String session;
          late int chatId;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            final kestrel = await gitRepository(name: 'kestrel');
            final coordinator = await coordinatorIn(world, cwd: kestrel);
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: await worktreeOf(kestrel, 'server-work'),
              model: 'claude-opus-5-5',
              requestedModel: 'claude-opus-5-5',
              effort: 'xhigh',
            );
            await homes.claudeRuns(session);
            chatId = (await world.team.bringInMember(
              coordinator.token,
              role: 'implementer',
              name: 'server-implementer',
              session: session,
              kind: AgentKind.claude,
              stop: true,
            )).chatId;
            await until(() => world.agents.agentOf(chatId) != null);
            await world.team.stop(coordinator.token, 'server-implementer');
            await until(() => world.agents.rowOf(chatId)?.endedAt != null);
            await world.team.detach(coordinator.token, 'server-implementer');
          });

          group('when you resume it,', () {
            late Map<String, Object?> run;

            setUpAll(() async {
              await world.agents.resume(chatId);
              run = runOf(world.core, chatId);
            });

            test(
              'then it comes back on its session as a chat\'s own agent, loading the quiet skill too.',
              () {
                expect(
                  [resumeIn(run['argv']), pluginsIn(run['argv'])],
                  [
                    session,
                    ['/srv/ruddr/hooks/plugin', '/srv/ruddr/hooks/quiet'],
                  ],
                );
              },
            );

            test('then it comes back on its model and effort.', () {
              final argv = (run['argv'] as List).cast<String>();
              expect(
                argv.skipWhile((arg) => arg != '--model').take(4).toList(),
                ['--model', 'claude-opus-5-5', '--effort', 'xhigh'],
              );
            });

            test(
              'then hc runs it as no child of the coordinator\'s terminal.',
              () {
                expect((run['no_parent'], run['parent']), (true, null));
              },
            );
          });
        },
      );

      group(
        'Given a stopped member "review" of a coordinator in kestrel, brought in from a Claude session of kestrel, which ran on in a second session after /clear,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String cleared;
          late int chatId;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            final kestrel = await gitRepository(name: 'kestrel');
            coordinator = await coordinatorIn(world, cwd: kestrel);
            final first = newSession();
            final firstPath = await homes.claudeSession(first, cwd: kestrel);
            await homes.claudeRuns(first);
            chatId = (await world.team.bringInMember(
              coordinator.token,
              role: 'reviewer',
              name: 'review',
              session: first,
              kind: AgentKind.claude,
              stop: true,
            )).chatId;
            await until(() => world.agents.agentOf(chatId) != null);
            final agent = world.agents.agentOf(chatId)!;
            await world.labelSession(
              agent.id,
              sessionId: first,
              path: firstPath,
            );
            cleared = newSession();
            await world.labelSession(
              agent.id,
              sessionId: cleared,
              path: await homes.claudeSession(cleared, cwd: kestrel),
              source: 'clear',
              at: 1794034800000,
            );
            await untilKept(world, chatId, cleared);
            await world.team.stop(coordinator.token, 'review');
            await until(() => world.agents.rowOf(chatId)?.endedAt != null);
          });

          group('when the coordinator detaches it and you resume it,', () {
            late Map<String, Object?> run;

            setUpAll(() async {
              await world.team.detach(coordinator.token, 'review');
              await world.agents.resume(chatId);
              run = runOf(world.core, chatId);
            });

            test('then it comes back on the session it ran last.', () {
              expect(resumeIn(run['argv']), cleared);
            });
          });
        },
      );

      group(
        'Given a stopped member "review" of a coordinator in kestrel, brought in from a Claude session on claude-haiku-5-5 at low, which ran on claude-opus-5-5 at xhigh before it stopped,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late int chatId;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            final kestrel = await gitRepository(name: 'kestrel');
            coordinator = await coordinatorIn(world, cwd: kestrel);
            final session = newSession();
            final path = await homes.claudeSession(
              session,
              cwd: kestrel,
              model: 'claude-haiku-5-5',
              requestedModel: 'claude-haiku-5-5',
              effort: 'low',
            );
            await homes.claudeRuns(session);
            chatId = (await world.team.bringInMember(
              coordinator.token,
              role: 'reviewer',
              name: 'review',
              session: session,
              kind: AgentKind.claude,
              stop: true,
            )).chatId;
            await until(() => world.agents.agentOf(chatId) != null);
            // Its session goes on in its transcript, past where it came in.
            await appendLines(path, [
              claudeReply(
                'went-on',
                'Done.',
                DateTime.utc(2026, 11, 7, 9),
                tokens: 1000,
                model: 'claude-opus-5-5',
                requestedModel: 'claude-opus-5-5',
                effort: 'xhigh',
              ),
            ]);
            await world.labelSession(
              world.agents.agentOf(chatId)!.id,
              sessionId: session,
              path: path,
            );
            await untilKept(world, chatId, session);
            await world.team.stop(coordinator.token, 'review');
            await until(() => world.agents.rowOf(chatId)?.endedAt != null);
          });

          group('when the coordinator detaches it and you resume it,', () {
            late List<String> argv;

            setUpAll(() async {
              await world.team.detach(coordinator.token, 'review');
              await world.agents.resume(chatId);
              argv = (runOf(world.core, chatId)['argv'] as List).cast<String>();
            });

            test(
              'then it comes back on claude-opus-5-5 at xhigh, as its session ran last.',
              () {
                expect(
                  argv.skipWhile((arg) => arg != '--model').take(4),
                  ['--model', 'claude-opus-5-5', '--effort', 'xhigh'],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in kestrel, and a Claude session that ran in a worktree of basalt,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String folder;
          late String session;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            coordinator = await coordinatorIn(
              world,
              cwd: await gitRepository(name: 'kestrel'),
            );
            folder = await worktreeOf(
              await gitRepository(name: 'basalt'),
              'general-ux-changes',
            );
            session = newSession();
            await homes.claudeSession(session, cwd: folder);
          });

          group('when the coordinator brings it in as its member "review",', () {
            late Object? refusal;
            late int runs;

            setUpAll(() async {
              refusal = await failureOf(
                () => world.team.bringInMember(
                  coordinator.token,
                  role: 'reviewer',
                  name: 'review',
                  session: session,
                  kind: AgentKind.claude,
                ),
              );
              runs = world.core.calls
                  .where((call) => call.$1 == 'terminal.run')
                  .length;
            });

            test(
              'then it is refused, saying the owner brings it in as a chat of its own.',
              () {
                expect(
                  refusal,
                  agentError(
                    AgentErrorKind.invalid,
                    'session $session runs in $folder, another project\'s: '
                    'a member comes from your project only. The owner brings '
                    'it in as a chat of its own, with the app\'s Bring in',
                  ),
                );
              },
            );

            test('then hc ran the coordinator alone.', () {
              expect(runs, 1);
            });

            test('then no chat holds the session.', () {
              expect(
                world.agents.chats.values.where(
                  (chat) => chat.sessionId == session,
                ),
                isEmpty,
              );
            });
          });
        },
      );

      group(
        'Given a coordinator in kestrel, and a Claude session that ran in a worktree of kestrel,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String session;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            world = await worldOn(projectsOf(), homes);
            final kestrel = await gitRepository(name: 'kestrel');
            coordinator = await coordinatorIn(world, cwd: kestrel);
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: await worktreeOf(kestrel, 'server-work'),
            );
          });

          test(
            'when the coordinator brings it in as its member "server-implementer", '
            'then it comes in, in the coordinator\'s project.',
            () async {
              final brought = await world.team.bringInMember(
                coordinator.token,
                role: 'implementer',
                name: 'server-implementer',
                session: session,
                kind: AgentKind.claude,
              );

              expect(
                (
                  brought.outcome,
                  world.agents.chat(brought.chatId)?.projectId,
                ),
                (
                  BringInOutcome.broughtIn,
                  world.agents.chat(coordinator.chatId)?.projectId,
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Waits until chat [chatId]'s newest transcript, as the database keeps
/// it, is [session]'s.
Future<void> untilKept(ChatWorld world, int chatId, String session) async {
  final deadline = DateTime.now().add(hangAfter);
  while (true) {
    final kept = await world.persistedTranscriptsOf(chatId);
    if (kept.isNotEmpty && kept.last.sessionId == session) return;
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('chat $chatId never kept session $session');
    }
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}
