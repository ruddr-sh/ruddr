import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

void main() {
  withServerpod('Relaunch recovery', (builder, _) {
    // A real launch supplies the record, then the row and labels represent
    // the same agent as launched before recipe versions and tokens existed.
    Future<(PauseWorld, AgentView, String)> oldAgent({
      required String session,
      required String state,
    }) async {
      final world = await PauseWorld.start(builder);
      final agent = await claudeIn(world, session: session, state: state);
      final path =
          (world.terminals.records[agent.id]!['labels']
                  as Map)['ruddr.transcript']
              as String;
      await asLaunchedBefore(builder, world, agent);
      await world.close();
      return (world, agent, path);
    }

    group(
      'Given an old Claude agent whose turn ended, your "Go on." sent to it, and hc disconnecting before the kill of its relaunch for that takes effect,',
      () {
        late PauseWorld world;
        late AgentView old;
        late Object? Function(String, Map<String, Object?>) handle;

        setUpAll(() async {
          final (before, agent, _) = await oldAgent(
            session: 'review-kill-drop',
            state: 'done',
          );
          old = agent;
          handle = before.core.onCall;
          before.core.onCall = (method, params) async {
            if (method == 'terminal.kill' && params['terminal'] == old.id) {
              await before.core.down();
              return FakeHcCore.noReply;
            }
            return handle(method, params);
          };
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
          );
          await workFor(world, old);
          await until(
            () => !world.agents.gateway.connected,
            what: 'hc gone as its relaunch\'s kill came',
          );
        });

        group('when hc reconnects with that same live terminal,', () {
          late Chat row;
          late AgentView? replacement;

          setUpAll(() async {
            world.core.onCall = handle;
            await world.core.restart(
              seq: 0,
              terminals: world.terminals.records.values.toList(),
            );
            await until(
              () => world.agents.gateway.connected,
              what: 'hc back',
            );
            try {
              await backAgain(world, old);
            } on TimeoutException {
              // Capture the failed recovery for a direct behavioral assertion.
            }
            replacement = world.resumedAgentOf(old);
            row = (await Chat.db.findById(builder.build(), old.chatId))!;
          });

          test(
            'then its replacement arrives without a server restart or a call from you.',
            () {
              expect(replacement, isNotNull);
            },
          );

          test('then the durable relaunch and pause marks have cleared.', () {
            expect(
              (row.agentState.relaunching, row.agentState.pausing),
              (false, false),
            );
          });
        });
      },
    );

    group(
      'Given an old Claude agent whose turn ended, and hc unavailable at server startup,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          final (before, agent, _) = await oldAgent(
            session: 'review-late-core',
            state: 'done',
          );
          old = agent;
          await before.core.down();
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
            waitForCore: false,
          );
        });

        group(
          'when hc becomes available and reports that idle agent, and you send it "Go on.",',
          () {
            late AgentView? replacement;

            setUpAll(() async {
              await world.core.restart(
                seq: 0,
                terminals: world.terminals.records.values.toList(),
              );
              await until(
                () => world.agents.gateway.connected,
                what: 'hc back',
              );
              await workFor(world, old);
              try {
                await backAgain(world, old);
              } on TimeoutException {
                // The first failed connection must not disable migrations.
              }
              replacement = world.resumedAgentOf(old);
            });

            test(
              'then it follows the launch without restarting the server again.',
              () {
                expect(replacement, isNotNull);
              },
            );
          },
        );
      },
    );

    group(
      'Given an old Claude agent working on a message typed after the server started,',
      () {
        late PauseWorld world;
        late AgentView old;
        late String path;

        setUpAll(() async {
          final (before, agent, transcript) = await oldAgent(
            session: 'review-late-turn',
            state: 'working',
          );
          old = agent;
          path = transcript;
          world = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
            relaunching: true,
          );
          await rowRead(
            world.list,
            old.chatId,
            (row) => row.lastTurnEndedAt != null,
          );
          await world.agents.sendToChat(old.chatId, 'Review the parser');
        });

        group(
          'when hc reports done before the transcript tail sees the turn end, and you send it "Go on." once it does,',
          () {
            late AgentView? replacement;

            setUpAll(() async {
              await world.status(old.id, 'done');
              // The status was consumed before this write can be observed.
              await world.agents.gateway.get(old.id);
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudePrompt('new-prompt', 'Review the parser', at),
                claudeReply('new-reply', 'Reviewed.', at, tokens: 40000),
                claudeTurnEnd('new-end', at),
              ]);
              await rowRead(
                world.list,
                old.chatId,
                (row) => row.lastTurnEndedAt == at,
              );
              // Known with no other word of hc's.
              await workFor(world, old);
              try {
                await backAgain(world, old);
              } on TimeoutException {
                // No unrelated hc event should be needed to wake this work.
              }
              replacement = world.resumedAgentOf(old);
            });

            test(
              'then that message relaunches it without another hc event.',
              () {
                expect(replacement, isNotNull);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
