import 'dart:io';

import 'package:ruddr_server/src/codex/codex_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../team/support/team_support.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/outside_homes.dart';

void main() {
  withServerpod('S100 recovery boundaries', (db, _) {
    group(
      'Given an import waiting for Codex Desktop to close across a server restart, whose new process cannot load its session,',
      () {
        late ChatWorld before;
        late OutsideHomes homes;
        late OutsideProcess desktop;
        late int chatId;
        const session = '5100c000-0000-4a1a-8a1a-000000000001';

        setUpAll(() async {
          homes = await OutsideHomes.create();
          final folder = await homes.folder('recovered-loading');
          await homes.codexRollout(session, cwd: folder);
          desktop = await OutsideProcess.start(
            holding: (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                .lockOf(session),
          );
          before = await ChatWorld.start(
            db,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          chatId = (await before.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.codex, cwd: folder, session: session),
          )).chatId;
          await until(() => before.agents.bringLine(chatId) != null);
          await before.close();
          before.terminals.nextLoads = false;
        });

        group('when the server restarts and Desktop closes,', () {
          late bool inFleet;

          setUpAll(() async {
            final after = await ChatWorld.start(
              db,
              outside: homes.sessions,
              core: before.core,
              terminals: before.terminals,
              sessionPoll: const Duration(milliseconds: 20),
            );
            await until(() => after.agents.bringLine(chatId) != null);
            after.terminals.onRun = (id) {
              after.terminals.screens[id] = 'Sign in to use Codex';
              // The resumed program fails before acquiring the session.
              after.terminals.exit(id);
            };
            Process.killPid(desktop.pid);
            await until(
              () =>
                  after.agents.agentOf(chatId) != null ||
                  after.agents.rowOf(chatId)?.endedAt != null,
            );
            inFleet = after.agents.agentOf(chatId) != null;
          });

          test(
            'then no agent that failed to load the session joins the fleet.',
            () {
              expect(inFleet, isFalse);
            },
          );
        });
      },
    );

    group(
      'Given an unheld Codex session dropped onto a coordinator still waiting for its outside Claude turn,',
      () {
        late ChatWorld world;
        late OutsideHomes homes;
        late OutsideProcess leader;
        late int memberId;
        const lead = '5100c000-0000-4a1a-8a1a-000000000002';
        const follow = '5100c000-0000-4a1a-8a1a-000000000003';

        setUpAll(() async {
          homes = await OutsideHomes.create();
          final folder = await homes.folder('waited-member');
          await homes.claudeSession(lead, cwd: folder);
          await homes.codexRollout(follow, cwd: folder);
          leader = await OutsideProcess.start();
          await homes.record(
            leader.pid,
            sessionId: lead,
            procStart: leader.procStart,
            status: 'busy',
          );
          world = await ChatWorld.start(
            db,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          final leadId = (await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: folder, session: lead),
          )).chatId;
          memberId = (await world.agents.beginBringIn(
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: folder,
              session: follow,
              coordinatorChatId: leadId,
            ),
            memberName: 'review',
          )).chatId;
          await until(() => world.agents.bringLine(memberId) != null);
        });

        group(
          'when Desktop opens the member before its coordinator comes in,',
          () {
            late ComingIn? coming;
            late List<String> resumed;

            setUpAll(() async {
              await OutsideProcess.start(
                holding:
                    (homes.sessions.storeOf(AgentKind.codex)! as CodexSessions)
                        .lockOf(follow),
              );
              final usual = world.core.onCall;
              world.core.onCall = (method, args) {
                if (method == 'terminal.run' &&
                    (args['argv'] as List).contains(follow)) {
                  world.terminals.nextLoads = false;
                }
                return usual(method, args);
              };
              await homes.record(
                leader.pid,
                sessionId: lead,
                procStart: leader.procStart,
              );
              await until(
                () =>
                    world.agents.rowOf(memberId)?.comingIn ==
                        ComingIn.onceClosed ||
                    world.agents.rowOf(memberId)?.endedAt != null ||
                    world.agents.agentOf(memberId) != null,
              );
              coming = world.agents.rowOf(memberId)?.comingIn;
              resumed = [
                for (final call in world.core.calls)
                  if (call.$1 == 'terminal.run' &&
                      (call.$2['argv'] as List).contains(follow))
                    follow,
              ];
            });

            test(
              'then the member waits for Desktop to close, with no conflicting launch.',
              () {
                expect(coming, ComingIn.onceClosed);
                expect(resumed, isEmpty);
              },
            );
          },
        );
      },
    );
    group(
      'Given a Claude session not running when dropped onto a coordinator still waiting for its outside turn,',
      () {
        late ChatWorld world;
        late OutsideHomes homes;
        late OutsideProcess leader;
        late String folder;
        late int leadId;
        late int memberId;
        const lead = '5100c000-0000-4a1a-8a1a-000000000005';
        const follow = '5100c000-0000-4a1a-8a1a-000000000006';

        setUpAll(() async {
          homes = await OutsideHomes.create();
          folder = await homes.folder('claude-starts-while-waiting');
          await homes.claudeSession(lead, cwd: folder);
          await homes.claudeSession(
            follow,
            cwd: folder,
            model: 'claude-opus-5-5',
          );
          leader = await OutsideProcess.start();
          await homes.record(
            leader.pid,
            sessionId: lead,
            procStart: leader.procStart,
            status: 'busy',
          );
          world = await ChatWorld.start(
            db,
            outside: homes.sessions,
            sessionPoll: const Duration(milliseconds: 20),
          );
          leadId = (await world.agents.beginBringIn(
            LaunchRequest(kind: AgentKind.claude, cwd: folder, session: lead),
          )).chatId;
          memberId = (await world.team.bringInDropped(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: follow,
              name: 'Review',
              coordinatorChatId: leadId,
            ),
          )).chatId;
          await until(
            () =>
                world.agents.rowOf(memberId)?.comingIn ==
                ComingIn.afterCoordinator,
          );
        });

        group(
          'when the member starts a turn outside before its coordinator comes in and then finishes it,',
          () {
            late (ComingIn?, bool, bool) whileBusy;
            late bool stopped;
            late Chat member;
            late List<Map<String, dynamic>> launches;
            late String coordinatorTerminal;

            setUpAll(() async {
              final process = await OutsideProcess.start(
                arguments: ['--effort', 'max'],
              );
              await homes.record(
                process.pid,
                sessionId: follow,
                procStart: process.procStart,
                status: 'busy',
              );
              await homes.record(
                leader.pid,
                sessionId: lead,
                procStart: leader.procStart,
              );
              await until(
                () =>
                    world.agents.rowOf(memberId)?.comingIn ==
                        ComingIn.afterTurn ||
                    world.agents.agentOf(memberId) != null,
              );
              whileBusy = (
                world.agents.rowOf(memberId)?.comingIn,
                process.running,
                world.agents.agentOf(memberId) == null,
              );
              await homes.record(
                process.pid,
                sessionId: follow,
                procStart: process.procStart,
              );
              await until(
                () =>
                    (world.agents.agentOf(memberId)?.live ?? false) &&
                    world.agents.rowOf(memberId)?.comingIn == null,
              );
              stopped = !process.running;
              member = world.agents.chat(memberId)!;
              coordinatorTerminal = world.agents.agentOf(leadId)!.id;
              launches = [
                for (final call in world.core.calls)
                  if (call.$1 == 'terminal.run' &&
                      (call.$2['argv'] as List).contains(follow))
                    call.$2,
              ];
            });

            test(
              'then it waits for the outside turn without stopping its process or starting another agent.',
              () {
                expect(whileBusy, (ComingIn.afterTurn, true, true));
              },
            );

            test(
              'then the outside process stops and its session comes in once under its coordinator with its choices.',
              () {
                expect(stopped, isTrue);
                expect(
                  (
                    member.sessionId,
                    member.coordinatorChatId,
                    member.memberName,
                    member.model,
                    member.effort,
                  ),
                  (follow, leadId, 'review', 'claude-opus-5-5', 'max'),
                );
                expect(launches, hasLength(1));
                expect(launches.single['parent'], coordinatorTerminal);
                expect(launches.single['outlive_parent'], isTrue);
              },
            );
          },
        );
      },
    );

    group(
      'Given a found Claude session already brought in as the coordinator’s member Review,',
      () {
        late ChatWorld world;
        late LaunchRequest request;
        late int member;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('repeat-member');
          const session = '5100c000-0000-4a1a-8a1a-000000000004';
          await homes.claudeSession(session, cwd: folder);
          world = await ChatWorld.start(
            db,
            outside: homes.sessions,
            projects: ProjectService(
              withSession: <T>(action) => action(db.build()),
              environment: scratchGit,
            ),
          );
          final coordinator = await coordinatorIn(world, cwd: folder);
          request = LaunchRequest(
            kind: AgentKind.claude,
            cwd: folder,
            session: session,
            name: 'Review',
            coordinatorChatId: coordinator.chatId,
          );
          member = (await world.team.bringInDropped(request)).chatId;
          await until(() => world.agents.rowOf(member)?.hcAddress != null);
        });

        group('when the same bring-in request is repeated,', () {
          BringInStart? answer;
          Object? failure;
          late int launches;

          setUpAll(() async {
            try {
              answer = await world.team.bringInDropped(request);
            } catch (error) {
              failure = error;
            }
            launches = world.core.calls
                .where(
                  (call) =>
                      call.$1 == 'terminal.run' &&
                      (call.$2['labels'] as Map)['ruddr.chat'] == '$member',
                )
                .length;
          });

          test(
            'then it returns the same live member as already in without another launch.',
            () {
              expect(failure, isNull);
              expect(
                (answer?.outcome, answer?.chatId, launches),
                (BringInOutcome.alreadyIn, member, 1),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
