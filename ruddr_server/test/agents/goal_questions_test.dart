import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show codexPrompt, codexReply, codexTurnEnd;
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../codex/support/codex_goals.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/agent_boxes.dart';

/// The questions Codex asks of its goal, and Ruddr answers (S534; goals.md, *A
/// resume brings each back as it ran*): `Resume paused goal?`, as it resumes a
/// session whose goal stands paused, blocked or out of usage, which it draws a
/// moment after hc calls it at rest; and `Replace goal?`, over a goal set from
/// the box while one stands. Either would take a message's words as its keys
/// and its Enter as a choice. The screens are Codex 0.180's own.
void main() {
  withServerpod(
    'Codex\'s questions of its goal',
    (builder, _) {
      final resumes =
          Kit.named('codex').json('screens/goal_resume.json')['text']!
              as String;
      final replaces =
          Kit.named('codex').json('screens/goal_replace.json')['text']!
              as String;
      late CodexGoals goals;
      late PauseWorld world;
      late AgentView agent;
      late String session;

      /// How many messages had gone into the terminal as its question was
      /// answered.
      late List<int> typedAtAnswer;

      setUp(() async {
        await noEarlierChats(builder);
        goals = await CodexGoals.start();
        world = await PauseWorld.start(
          builder,
          homes: {AgentKind.codex: goals.home},
        );
        session = 's534-${DateTime.now().microsecondsSinceEpoch}';
        typedAtAnswer = [];
        world.terminals
          ..onRun = ((terminal) {
            world.terminals.screens[terminal] = codexScreen('');
          })
          ..onKeys = (terminal, _) {
            typedAtAnswer.add(world.typedInto(terminal).length);
            world.terminals.screens[terminal] = codexScreen('');
          };
      });

      /// Has the Codex that comes back ask [question] at the third read of its
      /// screen, its box drawn until then, as it draws one a moment after it
      /// rests (mechanics only).
      void asksLate(String question) {
        var reads = 0;
        world.terminals.onRead = (terminal) {
          if (terminal != agent.id && ++reads == 3) {
            world.terminals.screens[terminal] = question;
          }
        };
      }

      /// A Codex chat of [session], paused, whose goal "The build is green"
      /// stands [status], as Codex names it (mechanics only).
      Future<void> pausedWithGoal(String status) async {
        agent = await codexIn(world, session: session, state: 'idle');
        goals.put(
          session,
          objective: 'The build is green',
          status: status,
          setAt: DateTime.now().toUtc(),
        );
        await world.pauses.pause(agent.chatId);
      }

      /// Sends "Go on." to the paused chat, and waits until its agent is back
      /// and took it: that agent (mechanics only).
      Future<AgentView> backWithMessage() async {
        await world.agents.sendToChat(agent.chatId, 'Go on.');
        final back = await world.readyResumed(agent);
        await until(
          () => world.typedInto(back.id).isNotEmpty,
          what: 'the message typed',
        );
        return back;
      }

      /// Has [back], the agent that came back, take your [message] and end that
      /// turn, as its [rollout] tells it (mechanics only).
      Future<void> answered(
        AgentView back,
        String message, {
        required String rollout,
      }) async {
        await world.labelSession(
          back.id,
          sessionId: session,
          path: rollout,
          source: 'resume',
        );
        final at = DateTime.now().toUtc();
        await appendLines(rollout, [
          codexPrompt('p-$message', message, at),
          codexReply('r-$message', 'Going on.', at),
          codexTurnEnd(at),
        ]);
      }

      /// Waits until the chat's record has it at rest, every turn over and
      /// nothing of its own due, or 30 seconds (mechanics only).
      Future<void> atRest() => world.agents.until(
        agent.chatId,
        (record) => record.phase == m.AgentPhase.resting,
        timeout: const Duration(seconds: 30),
      );

      group('Given a paused Codex chat whose goal stands paused,', () {
        setUp(() => pausedWithGoal('paused'));

        group(
          'when you send "Go on.", and Codex, back, asks "Resume paused goal?" a moment after it rests,',
          () {
            late AgentView back;

            setUp(() async {
              asksLate(resumes);
              back = await backWithMessage();
            });

            test('then it is answered 2, Leave paused, once.', () {
              expect(world.terminals.pressed, ['${back.id} 2']);
            });

            test('then nothing had gone into it before its answer.', () {
              expect(typedAtAnswer, [0]);
            });

            test('then "Go on." goes in once.', () {
              expect(world.typedInto(back.id), ['Go on.']);
            });
          },
        );

        test(
          'when you resume it with no message waiting, and Codex asks "Resume paused goal?" a moment after it rests, '
          'then it is answered 2, Leave paused, and its chat stands at no dialog.',
          () async {
            asksLate(resumes);
            await world.agents.resume(agent.chatId);
            final back = await world.readyResumed(agent);
            await until(
              () => world.terminals.pressed.isNotEmpty,
              what: 'the question answered',
            );

            expect(world.terminals.pressed, ['${back.id} 2']);
            expect(world.agents.stopOf(agent.chatId), isNull);
          },
        );
      });

      test(
        'Given a paused Codex chat whose goal stands blocked, '
        'when you send "Go on.", and Codex, back, asks "Resume paused goal?" a moment after it rests, '
        'then it is answered 2, Leave paused, before "Go on." goes in once.',
        () async {
          await pausedWithGoal('blocked');
          asksLate(resumes);

          final back = await backWithMessage();

          expect(
            [world.terminals.pressed, typedAtAnswer, world.typedInto(back.id)],
            [
              ['${back.id} 2'],
              [0],
              ['Go on.'],
            ],
          );
        },
      );

      test(
        'Given a paused Codex chat whose goal stands out of usage, '
        'when you send "Go on.", and Codex, back, asks "Resume paused goal?" a moment after it rests, '
        'then it is answered 2, Leave paused, before "Go on." goes in once.',
        () async {
          await pausedWithGoal('usage_limited');
          asksLate(resumes);

          final back = await backWithMessage();

          expect(
            [world.terminals.pressed, typedAtAnswer, world.typedInto(back.id)],
            [
              ['${back.id} 2'],
              [0],
              ['Go on.'],
            ],
          );
        },
      );

      test(
        'Given a paused Codex chat whose goal its account\'s limit stopped, that limit over since, '
        'when you send "Go on.", and its agent, back, answers it, '
        'then its goal goes on after it, "/goal resume".',
        () async {
          agent = await codexIn(world, session: session, state: 'idle');
          goals.put(
            session,
            objective: 'The build is green',
            status: 'usage_limited',
            setAt: DateTime.now().toUtc(),
          );
          final rollout = transcriptOf(world, agent);
          await world.pauses.pause(agent.chatId);
          asksLate(resumes);

          final back = await backWithMessage();
          await answered(back, 'Go on.', rollout: rollout);
          await until(
            () => world.typedInto(back.id).length == 2,
            what: 'its goal going on',
          );

          expect(world.typedInto(back.id), ['Go on.', '/goal resume']);
        },
      );

      test(
        'Given a paused Codex chat whose goal was active, '
        'when you send "Go on.", and Codex comes back asking nothing, '
        'then "Go on." goes in once, with no key pressed.',
        () async {
          await pausedWithGoal('active');

          final back = await backWithMessage();

          expect(
            [world.terminals.pressed, world.typedInto(back.id)],
            [
              isEmpty,
              ['Go on.'],
            ],
          );
        },
      );

      test(
        'Given a paused Codex chat whose goal is over its budget, '
        'when you send "Go on.", and Codex comes back asking nothing, '
        'then "Go on." goes in once, with no key pressed.',
        () async {
          await pausedWithGoal('budget_limited');

          final back = await backWithMessage();

          expect(
            [world.terminals.pressed, world.typedInto(back.id)],
            [
              isEmpty,
              ['Go on.'],
            ],
          );
        },
      );

      test(
        'Given a paused Codex chat whose goal is complete, '
        'when you send "Go on.", and Codex comes back asking nothing, '
        'then "Go on." goes in once, with no key pressed.',
        () async {
          await pausedWithGoal('complete');

          final back = await backWithMessage();

          expect(
            [world.terminals.pressed, world.typedInto(back.id)],
            [
              isEmpty,
              ['Go on.'],
            ],
          );
        },
      );

      test(
        'Given a paused Codex chat whose goal was cleared, '
        'when you send "Go on.", and Codex comes back asking nothing, '
        'then "Go on." goes in once, with no key pressed.',
        () async {
          await pausedWithGoal('paused');
          goals.clear(session);

          final back = await backWithMessage();

          expect(
            [world.terminals.pressed, world.typedInto(back.id)],
            [
              isEmpty,
              ['Go on.'],
            ],
          );
        },
      );

      test(
        'Given a Codex chat back for 10 minutes, its goal paused, "Resume paused goal?" standing there as its server stopped, '
        'when the server starts again, '
        'then it is answered 2, Leave paused.',
        () async {
          agent = await codexIn(world, session: session, state: 'idle');
          goals.put(
            session,
            objective: 'The build is green',
            status: 'paused',
            setAt: DateTime.now().toUtc(),
          );
          await world.close();
          world.terminals
            ..status(
              agent.id,
              'idle',
              since: DateTime.now().subtract(const Duration(minutes: 10)),
            )
            ..screens[agent.id] = resumes;

          world = await PauseWorld.start(
            builder,
            core: world.core,
            terminals: world.terminals,
            homes: {AgentKind.codex: goals.home},
          );
          await until(
            () => world.terminals.pressed.isNotEmpty,
            what: 'the question answered',
          );

          expect(world.terminals.pressed, ['${agent.id} 2']);
        },
      );

      test(
        'Given a Codex chat whose goal stands blocked, "Replace goal?" standing there since its server typed "/goal The docs are up" and stopped, '
        'when the server starts again, '
        'then it is answered 1, Replace current goal.',
        () async {
          agent = await codexIn(world, session: session, state: 'idle');
          goals.put(
            session,
            objective: 'The build is green',
            status: 'blocked',
            setAt: DateTime.now().toUtc(),
          );
          await world.agents.sendToChat(
            agent.chatId,
            '/goal The docs are up',
            sendId: 'the-docs',
          );
          await world.close();
          world.terminals.screens[agent.id] = replaces;

          world = await PauseWorld.start(
            builder,
            core: world.core,
            terminals: world.terminals,
            homes: {AgentKind.codex: goals.home},
          );
          await until(
            () => world.terminals.pressed.isNotEmpty,
            what: 'the question answered',
          );

          expect(world.terminals.pressed, ['${agent.id} 1']);
        },
      );

      test(
        'Given a Codex chat whose goal stands blocked, "Replace goal?" standing there since you typed "/goal The docs are up" in its terminal, and its server stopped, '
        'when the server starts again and "Go on." is sent, '
        'then no key is pressed, and "Go on." waits.',
        () async {
          agent = await codexIn(world, session: session, state: 'idle');
          goals.put(
            session,
            objective: 'The build is green',
            status: 'blocked',
            setAt: DateTime.now().toUtc(),
          );
          await world.close();
          world.terminals.screens[agent.id] = replaces;

          world = await PauseWorld.start(
            builder,
            core: world.core,
            terminals: world.terminals,
            homes: {AgentKind.codex: goals.home},
          );
          final waits = await world.agents.sendToChat(agent.chatId, 'Go on.');

          expect(
            [waits, world.terminals.pressed, world.typedInto(agent.id)],
            [true, isEmpty, isEmpty],
          );
        },
      );

      group(
        'Given a resting Codex chat whose goal "The build is green" stands blocked,',
        () {
          setUp(() async {
            agent = await codexIn(world, session: session, state: 'idle');
            goals.put(
              session,
              objective: 'The build is green',
              status: 'blocked',
              setAt: DateTime.now().toUtc(),
            );
          });

          test(
            'when you set the goal "The docs are up", and Codex asks "Replace goal?" two reads of its screen later, '
            'then it is answered 1, Replace current goal, once.',
            () async {
              world.terminals.answeringSend = (terminal, text) {
                var reads = 0;
                world.terminals.onRead = (_) {
                  if (++reads == 2) {
                    world.terminals.screens[terminal] = replaces;
                  }
                };
              };
              await world.agents.sendToChat(
                agent.chatId,
                '/goal The docs are up',
              );
              await until(
                () => world.terminals.pressed.isNotEmpty,
                what: 'the question answered',
              );

              expect(world.terminals.pressed, ['${agent.id} 1']);
            },
          );

          test(
            'when you set the goal "The docs are up", Codex asks "Replace goal?" five reads of its screen later, and "And the README." is sent right behind it, '
            'then the question is answered before "And the README." goes in.',
            () async {
              world.terminals.answeringSend = (terminal, text) {
                var reads = 0;
                world.terminals
                  ..answeringSend = null
                  ..onRead = (_) {
                    if (++reads == 5) {
                      world.terminals.screens[terminal] = replaces;
                    }
                  };
              };
              await world.agents.sendToChat(
                agent.chatId,
                '/goal The docs are up',
              );
              await world.agents.sendToChat(agent.chatId, 'And the README.');
              await until(
                () => world.typedInto(agent.id).contains('And the README.'),
                what: '"And the README." typed',
              );

              expect(
                [typedAtAnswer, world.typedInto(agent.id)],
                [
                  [1],
                  ['/goal The docs are up', 'And the README.'],
                ],
              );
            },
          );

          test(
            'when you send "Go on.", '
            'then it goes in with no key pressed.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Go on.');

              expect(
                [world.terminals.pressed, world.typedInto(agent.id)],
                [
                  isEmpty,
                  ['Go on.'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Codex chat at work toward its goal, which Pause now stopped, Codex pausing the goal at its key,',
        () {
          late String rollout;

          setUp(() async {
            agent = await codexIn(world, session: session, state: 'working');
            goals.put(
              session,
              objective: 'The build is green',
              status: 'active',
              setAt: DateTime.now().toUtc(),
            );
            world.terminals.onInterrupt = (terminal) {
              goals.put(
                session,
                objective: 'The build is green',
                status: 'paused',
                setAt: DateTime.now().toUtc(),
              );
              world.terminals.status(terminal, 'idle');
            };
            rollout = transcriptOf(world, agent);
            await world.pauses.pause(agent.chatId, now: true);
          });

          test(
            'when you resume it, '
            'then its goal is put back going, "/goal resume", once.',
            () async {
              await world.agents.resume(agent.chatId);
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'its goal resumed',
              );

              expect(world.typedInto(back.id), ['/goal resume']);
            },
          );

          test(
            'when the server starts again and you resume it, '
            'then its goal is put back going, "/goal resume", once.',
            () async {
              await world.close();
              world = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                homes: {AgentKind.codex: goals.home},
              );
              await world.agents.resume(agent.chatId);
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'its goal resumed',
              );

              expect(world.typedInto(back.id), ['/goal resume']);
            },
          );

          test(
            'when you send "Go on.", and its agent, back, answers it, '
            'then its goal is put back going after it.',
            () async {
              final back = await backWithMessage();
              await answered(back, 'Go on.', rollout: rollout);
              await until(
                () => world.typedInto(back.id).length == 2,
                what: 'its goal resumed',
              );

              expect(world.typedInto(back.id), ['Go on.', '/goal resume']);
            },
          );

          test(
            'when you send "Go on.", and pause its goal again while its agent, back, answers it, '
            'then "Go on." went in alone, with no "/goal resume".',
            () async {
              final back = await backWithMessage();
              goals.put(
                session,
                objective: 'The build is green',
                status: 'paused',
                setAt: DateTime.now().toUtc(),
              );
              await answered(back, 'Go on.', rollout: rollout);
              await atRest();

              expect(world.typedInto(back.id), ['Go on.']);
            },
          );

          test(
            'when you send "Go on.", pause its goal again while its agent, back, answers it, pause the chat, and send "And the docs?", which its agent, back again, answers, '
            'then "And the docs?" went in alone, with no "/goal resume".',
            () async {
              final back = await backWithMessage();
              goals.put(
                session,
                objective: 'The build is green',
                status: 'paused',
                setAt: DateTime.now().toUtc(),
              );
              await answered(back, 'Go on.', rollout: rollout);
              await atRest();
              await world.pauses.pause(agent.chatId);

              await world.agents.sendToChat(agent.chatId, 'And the docs?');
              final again = await world.readyResumed(back);
              await until(
                () => world.typedInto(again.id).isNotEmpty,
                what: 'the second message typed',
              );
              await answered(again, 'And the docs?', rollout: rollout);
              await atRest();

              expect(world.typedInto(again.id), ['And the docs?']);
            },
          );
        },
      );

      test(
        'Given a Codex chat at work on your message, its goal paused by you before, which Pause now stopped, '
        'when you send "Go on.", and its agent, back, answers it, '
        'then "Go on." went in alone, with no "/goal resume".',
        () async {
          agent = await codexIn(world, session: session, state: 'working');
          goals.put(
            session,
            objective: 'The build is green',
            status: 'paused',
            setAt: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
          );
          world.terminals.onInterrupt = (terminal) =>
              world.terminals.status(terminal, 'idle');
          final rollout = transcriptOf(world, agent);
          await world.pauses.pause(agent.chatId, now: true);

          final back = await backWithMessage();
          await answered(back, 'Go on.', rollout: rollout);
          await atRest();

          expect(world.typedInto(back.id), ['Go on.']);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
