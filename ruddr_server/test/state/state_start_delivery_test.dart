import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

void main() {
  withServerpod(
    'Questions through a server restart',
    (builder, _) {
      group(
        'Given an owed question on build that hc refused while the coordinator was blocked, with the server stopped and that agent now idle,',
        () {
          late StateWorld before;
          late Teammate caller;

          setUpAll(() async {
            before = await StateWorld.start(
              builder,
              clock: DateTime(2026, 11, 9, 17),
            );
            caller = await before.coordinatorOf('restart-question');
            await before.state.set(
              caller.token,
              'build',
              title: 'Build',
              markdown: 'In review',
            );
            before.chats.terminals
              ..refuseSend = 'blocked'
              ..status(caller.agent.id, 'idle')
              ..status(caller.agent.id, 'blocked');
            await until(
              () =>
                  before.chats.agents.agents[caller.agent.id]?.status?.state ==
                  AgentState.blocked,
            );
            await before.state.ask(caller.chatId, 'build', 'Which check?');
            await until(
              () => before.logLines.any(
                (line) => line.contains("didn't take its notes"),
              ),
              what: 'hc refusing the question',
            );
            await before.decisions.close();
            await before.state.close();
            await before.chats.close();
            before.chats.terminals
              ..refuseSend = null
              ..status(caller.agent.id, 'idle');
          });

          group(
            'when the state starts, then the decisions, before the agents, as the server does,',
            () {
              late List<String> typed;
              late StateBlock stored;
              late StateBlockView shown;

              setUpAll(() async {
                final agents = AgentService(
                  gateway: HcGateway(
                    socketPath: before.chats.core.socketPath,
                    filter: ServerHc.filter,
                    requiredFeatures: ServerHc.requiredFeatures,
                  ),
                  hooksDirectory: '/srv/ruddr/hooks',
                  withSession: <T>(action) => action(builder.build()),
                );
                addTearDown(agents.close);
                final team = TeamService(
                  agents: agents,
                  worktrees: Worktrees(environment: scratchGit),
                );
                final decisions = DecisionService(
                  directory: before.directory,
                  withSession: <T>(action) => action(builder.build()),
                  team: team,
                  agents: agents,
                  environment: scratchGit,
                );
                final state = StateService(
                  directory: before.directory,
                  withSession: <T>(action) => action(builder.build()),
                  team: team,
                  agents: agents,
                  decisions: decisions,
                );
                addTearDown(state.close);
                await state.start();
                addTearDown(decisions.close);
                await decisions.start();
                await agents.start();
                await before.typedUpTo(caller, 'build', 1);
                typed = before.typedInto(caller.agent.id);
                stored = (await before.rowsOf(caller)).single;
                shown = (await state.blockOf(caller.chatId, 'build'))!;
              });

              test(
                'then the first idle snapshot delivers the question and records its receipt.',
                () {
                  expect(typed, [
                    '<ruddr-watch>\nbuild question q1 · “Which check?”\n</ruddr-watch>',
                    '<ruddr-watch>\nbuild question q1 · “Which check?”\n</ruddr-watch>',
                  ]);
                  expect(stored.typedUpTo, 1);
                },
              );

              test(
                'then the State panel opening build after delivery still shows the one original question.',
                () {
                  expect(
                    [
                      for (final entry in shown.thread)
                        (entry.id, entry.kind, entry.text),
                    ],
                    [
                      ('q1', StateEntryKind.question, 'Which check?'),
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
