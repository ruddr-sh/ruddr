import 'dart:async';

import 'package:hc_client/testing.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A chat's agent is the terminal its record names, whatever became of the
/// one before it (S753). On a slow disk hc ends a terminal and answers that
/// it "may already have completed", as its registry's write takes too long:
/// the end goes on by what hc tells of the terminal, and the agent started
/// after it takes what's sent, makes its calls and shows alone.
void main() {
  withServerpod(
    'A chat\'s agent after the end of the one before',
    (builder, _) {
      /// hc's answer once it did what it was asked, its registry's write
      /// too slow (hc 0.1.18).
      FakeHcError unsure() => FakeHcError(
        'unavailable',
        'registry persistence timed out; the operation may already have '
            'completed',
      );

      /// Whether [chatId]'s token in [world], its latest launch's, still
      /// makes calls (mechanics only).
      Future<bool> callsGoThrough(PauseWorld world, int chatId) async {
        try {
          final caller = await world.team.callerOf(tokenOf(world.core, chatId));
          return caller.id == chatId;
        } on AgentException {
          return false;
        }
      }

      /// The terminals the fleet in [world] shows for chat [chatId]
      /// (mechanics only).
      List<String> shownOf(PauseWorld world, int chatId) => [
        for (final view in world.agents.agents.values)
          if (view.chatId == chatId) view.id,
      ];

      group(
        'Given a resting Claude chat, and hc, which ends its terminal but answers that it may already have completed,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUp(() async {
            world = await PauseWorld.start(builder);
            old = await claudeIn(world, session: 's753-kill', state: 'idle');
            final answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              final answered = await Future.value(answer(method, params));
              if (method == 'terminal.kill' && params['terminal'] == old.id) {
                throw unsure();
              }
              return answered;
            };
          });

          group('when it is started fresh and its new agent rests,', () {
            late AgentView fresh;

            setUp(() async {
              fresh = await world.agents.startFresh(old.chatId);
              await world.status(fresh.id, 'idle');
            });

            test('then the new one is its agent, and runs.', () {
              final agent = world.agents.agentOf(old.chatId);

              expect((agent?.id, agent?.live), (fresh.id, true));
            });

            test('then the new one alone shows.', () {
              expect(shownOf(world, old.chatId), [fresh.id]);
            });
          });

          test('when it is started fresh and you send it "Still there?", '
              'then the new one takes it.', () async {
            final fresh = await world.agents.startFresh(old.chatId);
            await world.status(fresh.id, 'idle');
            await world.agents.sendToChat(old.chatId, 'Still there?');

            expect(world.typedInto(fresh.id), ['Still there?']);
          });

          test('when it is started fresh and its new agent makes a call, '
              'then the call goes through.', () async {
            final fresh = await world.agents.startFresh(old.chatId);
            await world.status(fresh.id, 'idle');
            final through = await callsGoThrough(world, old.chatId);

            expect(through, isTrue);
          });

          test('when it is started fresh, '
              'then hc lets its old terminal go.', () async {
            await world.agents.startFresh(old.chatId);
            await until(
              () => !world.terminals.records.containsKey(old.id),
              what: 'its old terminal\'s removal',
            );

            expect(world.terminals.records.containsKey(old.id), isFalse);
          });
        },
      );

      test(
        'Given a resting Claude chat, and hc, which answers its first ask to end the terminal that it may already have completed, with nothing done, '
        'when it is started fresh, '
        'then the old one is ended all the same, and a new one is its agent.',
        () async {
          final world = await PauseWorld.start(
            builder,
            stopWait: const Duration(milliseconds: 200),
          );
          final old = await claudeIn(
            world,
            session: 's753-nothing-done',
            state: 'idle',
          );
          final answer = world.core.onCall;
          var asked = 0;
          world.core.onCall = (method, params) {
            if (method == 'terminal.kill' &&
                params['terminal'] == old.id &&
                ++asked == 1) {
              throw unsure();
            }
            return answer(method, params);
          };

          final fresh = await world.agents.startFresh(old.chatId);

          expect(
            [
              fresh.id == old.id,
              world.agents.agentOf(old.chatId)?.id,
              world.terminals.records[old.id]?['state'],
            ],
            [false, fresh.id, isNot('live')],
          );
        },
      );

      test(
        'Given a resting Claude chat, and hc, which refuses its first ask to end the terminal, '
        'when it is started fresh, '
        'then the old one is ended all the same, and a new one is its agent.',
        () async {
          final world = await PauseWorld.start(
            builder,
            stopWait: const Duration(milliseconds: 200),
          );
          final old = await claudeIn(world, session: 's753-no', state: 'idle');
          final answer = world.core.onCall;
          var asked = 0;
          world.core.onCall = (method, params) {
            if (method == 'terminal.kill' &&
                params['terminal'] == old.id &&
                ++asked == 1) {
              throw FakeHcError('internal', 'cannot end it');
            }
            return answer(method, params);
          };

          final fresh = await world.agents.startFresh(old.chatId);

          expect(
            [
              fresh.id == old.id,
              world.agents.agentOf(old.chatId)?.id,
              world.terminals.records[old.id]?['state'],
            ],
            [false, fresh.id, isNot('live')],
          );
        },
      );

      test(
        'Given a resting Claude chat whose program outlives hc\'s first end of it, which answers yes, '
        'when it is started fresh, '
        'then the old one is ended again, and a new one is its agent.',
        () async {
          final world = await PauseWorld.start(
            builder,
            stopWait: const Duration(milliseconds: 200),
          );
          final old = await claudeIn(
            world,
            session: 's753-outlives',
            state: 'idle',
          );
          final answer = world.core.onCall;
          var asked = 0;
          world.core.onCall = (method, params) {
            final record = world.terminals.records[params['terminal']];
            if (params['terminal'] != old.id || record?['state'] != 'live') {
              return answer(method, params);
            }
            if (method == 'terminal.kill' && ++asked == 1) return record;
            if (method == 'terminal.rm') {
              throw FakeHcError('live', '${old.id} is still running');
            }
            return answer(method, params);
          };

          final fresh = await world.agents.startFresh(old.chatId);

          expect(
            [
              fresh.id == old.id,
              world.agents.agentOf(old.chatId)?.id,
              world.terminals.records[old.id]?['state'],
            ],
            [false, fresh.id, isNot('live')],
          );
        },
      );

      test(
        'Given a resting Claude chat, and hc, which refuses its first ask to end the terminal, '
        'when it is paused, '
        'then its terminal is ended all the same, and the chat is paused.',
        () async {
          final world = await PauseWorld.start(
            builder,
            stopWait: const Duration(milliseconds: 200),
          );
          final agent = await claudeIn(
            world,
            session: 's753-pause-no',
            state: 'idle',
          );
          final answer = world.core.onCall;
          var asked = 0;
          world.core.onCall = (method, params) {
            if (method == 'terminal.kill' &&
                params['terminal'] == agent.id &&
                ++asked == 1) {
              throw FakeHcError('internal', 'cannot end it');
            }
            return answer(method, params);
          };

          await world.pauses.pause(agent.chatId);
          await until(
            () => world.agents.rowOf(agent.chatId)?.pausedAt != null,
            what: 'the chat to be paused',
          );

          expect(
            (
              world.agents.agentOf(agent.chatId),
              world.terminals.records[agent.id]?['state'] == 'live',
            ),
            (null, false),
          );
        },
      );

      group(
        'Given a resting Claude chat, and hc, which refuses the first removal of its terminal once that ended,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              stopWait: const Duration(milliseconds: 200),
            );
            old = await claudeIn(world, session: 's753-refused', state: 'idle');
            final answer = world.core.onCall;
            var asked = 0;
            world.core.onCall = (method, params) {
              if (method == 'terminal.rm' &&
                  params['terminal'] == old.id &&
                  ++asked == 1) {
                throw FakeHcError('internal', 'cannot remove it');
              }
              return answer(method, params);
            };
          });

          test('when it is started fresh, '
              'then the new one is its agent, and shows alone.', () async {
            final fresh = await world.agents.startFresh(old.chatId);

            expect(
              [
                world.agents.agentOf(old.chatId)?.id,
                ...shownOf(world, old.chatId),
              ],
              [fresh.id, fresh.id],
            );
          });

          test('when it is started fresh and hc is asked again, '
              'then it lets the old terminal go.', () async {
            await world.agents.startFresh(old.chatId);
            await until(
              () => !world.terminals.records.containsKey(old.id),
              what: 'its old terminal\'s removal',
            );

            expect(world.terminals.records.containsKey(old.id), isFalse);
          });
        },
      );

      group(
        'Given a resting Claude chat, and hc, which removes its ended terminal, answers that it may already have completed, and tells of the removal later,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUp(() async {
            world = await PauseWorld.start(builder);
            old = await claudeIn(world, session: 's753-late', state: 'idle');
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method != 'terminal.rm' || params['terminal'] != old.id) {
                return answer(method, params);
              }
              if (world.terminals.records.remove(old.id) == null) {
                throw FakeHcError('not_found', 'no ${old.id}');
              }
              world.core.terminals = world.terminals.records.values.toList();
              throw unsure();
            };
          });

          test(
            'when it is started fresh, and hc tells of the old one\'s removal before the new one\'s first report, '
            'then the new one is its agent, and shows alone.',
            () async {
              final fresh = await world.agents.startFresh(old.chatId);
              world.terminals.push(old.id, 'removed', <String, Object?>{});
              await world.status(fresh.id, 'idle');

              expect(
                [
                  world.agents.agentOf(old.chatId)?.id,
                  ...shownOf(world, old.chatId),
                ],
                [fresh.id, fresh.id],
              );
            },
          );

          test(
            'when it is started fresh, its new agent works and rests, and hc tells of the old one\'s removal only then, '
            'then the new one is its agent still, and takes "Still there?".',
            () async {
              final fresh = await world.agents.startFresh(old.chatId);
              await world.status(fresh.id, 'working');
              await world.status(fresh.id, 'idle');
              world.terminals.push(old.id, 'removed', <String, Object?>{});
              await until(
                () => !world.agents.gateway.terminals.containsKey(old.id),
                what: 'its old terminal gone from hc\'s mirror',
              );
              await world.agents.sendToChat(old.chatId, 'Still there?');

              expect(
                (
                  world.agents.agentOf(old.chatId)?.id,
                  world.typedInto(fresh.id).join(),
                ),
                (fresh.id, 'Still there?'),
              );
            },
          );
        },
      );

      group(
        'Given a resting Claude chat, and hc, which keeps its terminal once that ended and answers the launch after it late,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUp(() async {
            world = await PauseWorld.start(builder);
            old = await claudeIn(world, session: 's753-slow', state: 'idle');
            final answered = Completer<void>();
            final answer = world.core.onCall;
            world.core.onCall = (method, params) async {
              if (method == 'terminal.rm' && params['terminal'] == old.id) {
                throw FakeHcError('internal', 'cannot remove it');
              }
              final result = await Future.value(answer(method, params));
              if (method == 'terminal.run') {
                await untilDone(answered.future, 'the launch to be answered');
              }
              return result;
            };
            addTearDown(answered.complete);
          });

          test(
            'when it is started fresh and its new agent makes a call before the launch is answered, '
            'then the call goes through.',
            () async {
              unawaited(
                world.agents
                    .startFresh(old.chatId)
                    .then<void>((_) {}, onError: (Object _) {}),
              );
              await until(
                () => world.agents.agents.values.any(
                  (view) =>
                      view.chatId == old.chatId &&
                      view.live &&
                      view.id != old.id,
                ),
                what: 'the new agent in the fleet',
              );
              final through = await callsGoThrough(world, old.chatId);

              expect(through, isTrue);
            },
          );
        },
      );

      test(
        'Given a resting Claude chat, and a second agent on it, which hc refused to end, '
        'when that one ends by itself long after, '
        'then hc lets its terminal go, and the chat\'s own agent alone shows.',
        () async {
          final world = await PauseWorld.start(builder);
          final own = await claudeIn(
            world,
            session: 's753-long',
            state: 'idle',
          );
          final answer = world.core.onCall;
          var refused = false;
          world.core.onCall = (method, params) {
            if (method == 'terminal.kill' && params['terminal'] == 't90') {
              refused = true;
              throw FakeHcError('internal', 'cannot end it');
            }
            return answer(method, params);
          };
          final second = {
            ...world.terminals.records[own.id]!,
            'address': 't90',
          };
          world.terminals.records['t90'] = second;
          world.core.terminals = world.terminals.records.values.toList();
          world.terminals.push('t90', 'created', second);
          await until(
            () => refused,
            what: 'hc to refuse the second one\'s end',
          );

          world.terminals.finish('t90', reason: 'exited');
          await until(
            () => !world.terminals.records.containsKey('t90'),
            what: 'the second one\'s removal',
          );

          expect(shownOf(world, own.chatId), [own.id]);
        },
      );

      group(
        'Given a Claude chat whose agent rests, and its terminal before, ended, still in hc, as a server before left it,',
        () {
          late PauseWorld world;
          late AgentView old;
          late AgentView fresh;

          setUp(() async {
            final before = await PauseWorld.start(builder);
            old = await claudeIn(before, session: 's753-left', state: 'idle');
            final kept = {...before.terminals.records[old.id]!};
            fresh = await before.agents.startFresh(old.chatId);
            await before.status(fresh.id, 'idle');
            await before.close();
            // Ahead of the new one, as hc lists them in the order they came.
            final records = {...before.terminals.records};
            before.terminals.records
              ..clear()
              ..addAll({
                old.id: {
                  ...kept,
                  'state': 'finished',
                  'reason': 'killed',
                  'status': null,
                },
                ...records,
              });
            before.core.terminals = before.terminals.records.values.toList();
            world = before;
          });

          test(
            'when the server starts, '
            'then its agent is the one that rests, and shows alone.',
            () async {
              final next = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );

              expect(
                [
                  next.agents.agentOf(old.chatId)?.id,
                  ...shownOf(next, old.chatId),
                ],
                [fresh.id, fresh.id],
              );
            },
          );

          test('when the server starts, '
              'then hc lets the one before go.', () async {
            await PauseWorld.start(
              builder,
              core: world.core,
              terminals: world.terminals,
            );
            await until(
              () => !world.terminals.records.containsKey(old.id),
              what: 'the terminal before\'s removal',
            );

            expect(
              [
                for (final id in [old.id, fresh.id])
                  world.terminals.records.containsKey(id),
              ],
              [false, true],
            );
          });

          test('when the server starts and its agent makes a call, '
              'then the call goes through.', () async {
            final next = await PauseWorld.start(
              builder,
              core: world.core,
              terminals: world.terminals,
            );
            final through = await callsGoThrough(next, old.chatId);

            expect(through, isTrue);
          });
        },
      );

      test(
        'Given a resting Claude chat being started fresh, its old terminal ended and still in hc as the server stops, '
        'when the server starts again, '
        'then a new one is its agent, and shows alone.',
        () async {
          final before = await PauseWorld.start(builder);
          final old = await claudeIn(
            before,
            session: 's753-stopped',
            state: 'idle',
          );
          final answer = before.core.onCall;
          before.core.onCall = (method, params) {
            if (method == 'terminal.rm' && params['terminal'] == old.id) {
              throw FakeHcError('internal', 'cannot remove it');
            }
            return answer(method, params);
          };
          await before.stopBeforeLaunch(old.chatId, () async {
            unawaited(
              before.agents
                  .startFresh(old.chatId)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
          });
          before.core.onCall = answer;

          final next = await PauseWorld.start(
            builder,
            core: before.core,
            terminals: before.terminals,
          );
          await until(
            () => next.agents.agentOf(old.chatId)?.live ?? false,
            what: 'the chat\'s agent to run',
          );
          final agent = next.agents.agentOf(old.chatId)!.id;

          expect(
            [agent == old.id, shownOf(next, old.chatId)],
            [
              false,
              [agent],
            ],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
