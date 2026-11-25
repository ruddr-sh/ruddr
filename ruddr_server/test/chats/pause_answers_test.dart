import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// The calls answer at once (SPEC §21): `agents.pause` answers once the
/// pause is under way, and the chat's row carries the rest, pausing and
/// resuming; Pause now joins a pause that waits.
void main() {
  withServerpod('A pause\'s call and its row', (builder, endpoints) {
    /// [future]'s error, or null once it completes.
    Future<Object?> outcomeOf(Future<Object?> future) =>
        future.then<Object?>((_) => null, onError: (Object error) => error);

    /// Serves [world]'s agents and pauses to the endpoints until the test
    /// or group ends.
    void serve(PauseWorld world) {
      RuddrServices.agents = world.agents;
      RuddrServices.pauses = world.pauses;
      addTearDown(() {
        RuddrServices.agents = null;
        RuddrServices.pauses = null;
      });
    }

    group(
      'Given a Claude chat reporting session "pa-busy", in the turn of "Go on", served,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          serve(world);
          (agent, _) = await idleChat(world, 'pa-busy');
          await world.agents.send(agent.id, 'Go on');
          await world.status(agent.id, 'working');
        });

        group('when the app pauses it through agents.pause,', () {
          late Object? outcome;
          late bool? rowPausing;
          late bool marked;
          late List<String> calls;

          setUpAll(() async {
            outcome = await outcomeOf(
              endpoints.agents.pause(builder, agent.chatId),
            );
            await world.agents.gateway.get(agent.id);
            rowPausing = world.list.rowOf(agent.chatId)!.pausing;
            marked = (await Chat.db.findById(
              builder.build(),
              agent.chatId,
            ))!.agentState.pausing;
            calls = world.callsTo(agent.id);
          });

          test('then the call answers while its turn runs.', () {
            expect(outcome, isNull);
            expect(calls, isNot(contains('terminal.kill')));
          });

          test('then its row says pausing.', () {
            expect(rowPausing, isTrue);
          });

          test('then nothing is marked on disk while its turn runs.', () {
            expect(marked, isFalse);
          });
        });
      },
    );

    group(
      'Given a Claude chat reporting session "pa-ends", in the turn of "Go on", whose pause the app asked for,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          serve(world);
          (agent, path) = await idleChat(world, 'pa-ends');
          await world.agents.send(agent.id, 'Go on');
          await world.status(agent.id, 'working');
          await endpoints.agents.pause(builder, agent.chatId);
        });

        group('when its turn ends,', () {
          late ChatListRow row;

          setUpAll(() async {
            final at = DateTime.now().toUtc();
            await appendLines(path, [
              claudeReply('going-on', 'Going on.', at, tokens: 41000),
              claudeTurnEnd('going-on-end', at),
            ]);
            // Its pause may end the terminal at once.
            world.terminals.status(agent.id, 'idle');
            await outcomeOf(world.pauses.pause(agent.chatId));
            row = world.list.rowOf(agent.chatId)!;
          });

          test('then its row says paused, and no longer pausing.', () {
            expect((row.pausedAt != null, row.pausing), (true, false));
          });
        });
      },
    );

    group(
      'Given a Claude chat reporting session "pa-gone", in the turn of "Go on", whose pause the app asked for,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          serve(world);
          (agent, _) = await idleChat(world, 'pa-gone');
          await world.agents.send(agent.id, 'Go on');
          await world.status(agent.id, 'working');
          await endpoints.agents.pause(builder, agent.chatId);
        });

        group('when its agent ends before its turn does,', () {
          late ChatListRow row;

          setUpAll(() async {
            await world.agents.gateway.kill(agent.id);
            await until(() => world.stateOf(agent.chatId).endedAt != null);
            await outcomeOf(world.pauses.pause(agent.chatId));
            row = world.list.rowOf(agent.chatId)!;
          });

          test('then its row no longer says pausing, nor paused.', () {
            expect((row.pausing, row.pausedAt), (false, null));
          });

          test('then the server\'s log says why.', () {
            expect(
              world.logLines,
              contains(
                startsWith('chat ${agent.chatId}\'s pause didn\'t finish: '),
              ),
            );
          });
        });
      },
    );

    group('Given a server with no chat 999, served,', () {
      late PauseWorld world;

      setUpAll(() async {
        world = await PauseWorld.start(builder);
        serve(world);
      });

      test(
        'when the app pauses chat 999 through agents.pause, '
        'then it is refused at once as not found.',
        () async {
          final failure = await failureOf(
            () => endpoints.agents.pause(builder, 999),
          );

          expect(failure, agentError(AgentErrorKind.notFound, 'no chat 999'));
        },
      );
    });

    group('Given a Claude chat whose agent ended, served,', () {
      late PauseWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await PauseWorld.start(builder);
        serve(world);
        agent = await world.launch();
        await world.agents.gateway.kill(agent.id);
        await until(() => world.stateOf(agent.chatId).endedAt != null);
      });

      test(
        'when the app pauses it through agents.pause, '
        'then it is refused at once: it has no agent running.',
        () async {
          final failure = await failureOf(
            () => endpoints.agents.pause(builder, agent.chatId),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.stopped,
              'chat ${agent.chatId} has no agent running to pause',
            ),
          );
        },
      );
    });

    group(
      'Given a Claude chat paused to resume session "pa-resume", whose resume hc hasn\'t answered yet,',
      () {
        late PauseWorld world;
        late AgentView paused;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (paused, _) = await world.pausedChat('pa-resume');
          final release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final answer = world.core.onCall;
          world.core.onCall = (method, params) => method == 'terminal.run'
              ? release.future.then((_) => answer(method, params))
              : answer(method, params);
          unawaited(outcomeOf(world.agents.resume(paused.chatId)));
          await until(() => world.runsOf(paused.chatId).length == 2);
        });

        test(
          'when you read its row, '
          'then it says resuming.',
          () {
            expect(world.list.rowOf(paused.chatId)!.resuming, isTrue);
          },
        );
      },
    );

    group('Given a Claude chat paused to resume session "pa-resumed",', () {
      late PauseWorld world;
      late AgentView paused;

      setUpAll(() async {
        world = await PauseWorld.start(builder);
        (paused, _) = await world.pausedChat('pa-resumed');
      });

      group('when you resume it and its terminal joins the chat,', () {
        late ChatListRow row;

        setUpAll(() async {
          await world.agents.resume(paused.chatId);
          row = world.list.rowOf(paused.chatId)!;
        });

        test('then its row no longer says resuming, nor paused.', () {
          expect((row.resuming, row.pausedAt), (false, null));
        });
      });
    });

    group(
      'Given a Claude chat reporting session "pa-join", in the turn of "Go on", whose pause waits for its turn\'s end,',
      () {
        late PauseWorld world;
        late AgentView agent;
        late Future<Object?> waiting;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, _) = await idleChat(world, 'pa-join');
          await world.agents.send(agent.id, 'Go on');
          await world.status(agent.id, 'working');
          // Claude stops its turn at the key.
          world.terminals.onInterrupt = (address) =>
              world.terminals.status(address, 'idle');
          waiting = outcomeOf(world.pauses.pause(agent.chatId));
          await world.agents.gateway.get(agent.id);
        });

        group('when you pause it now,', () {
          late Object? now;
          late Object? first;
          late List<String> calls;
          late Chat stored;

          setUpAll(() async {
            final joining = outcomeOf(
              world.pauses.pause(agent.chatId, now: true),
            );
            try {
              await Future.wait([joining, waiting]).timeout(
                hangAfter,
              );
            } on TimeoutException {
              // Capture a pause that never interrupts or completes.
            }
            now = await joining.timeout(
              Duration.zero,
              onTimeout: () => 'still waiting',
            );
            first = await waiting.timeout(
              Duration.zero,
              onTimeout: () => 'still waiting',
            );
            calls = world.callsTo(agent.id);
            stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
          });

          test('then its turn is interrupted before its terminal ends.', () {
            expect(
              [
                for (final method in calls)
                  if (method == 'terminal.interrupt' ||
                      method == 'terminal.kill')
                    method,
              ],
              ['terminal.interrupt', 'terminal.kill'],
            );
          });

          test('then both pauses complete.', () {
            expect((now, first), (null, null));
          });

          test('then its chat is paused on disk with its session.', () {
            expect(
              (stored.agentState.pausedAt != null, stored.sessionId),
              (true, 'pa-join'),
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
