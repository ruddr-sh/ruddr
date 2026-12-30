import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/team_calls.dart' show sentLine;
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/pull_world.dart' show claudeScreen;
import '../approvals/support/approval_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// What others send an agent that waits on you, on an Allow? or a question of
/// its own, waits with it (S916), as a paused one's does (SPEC §21): it goes
/// in once you answered, each from its own sender, after what you sent
/// meanwhile, which waits there too (S755).
void main() {
  /// The words that went into each agent of [terminals] from here on, their
  /// Enter pressed, in order, as its terminal and those words.
  List<(String, String)> entered(FakeTerminals terminals) {
    final went = <(String, String)>[];
    terminals.answeringSend = (terminal, words) {
      went.add((terminal, words));
    };
    return went;
  }

  /// Waits until [count] messages [went] in.
  Future<void> taken(List<(String, String)> went, int count) =>
      until(() => went.length >= count, what: '$count messages in');

  /// [text] as it goes in from [sender]'s agent.
  String mail(AgentView sender, String text) =>
      '<hc from="${sender.id}">$text</hc>';

  /// [agent]'s Allow? is answered: its dialog leaves its screen, and hc says
  /// it's [state].
  void takesAnswer(ApprovalWorld world, AgentView agent, String state) {
    world.terminals.screens[agent.id] = claudeScreen('');
    world.terminals.status(agent.id, state, turn: state == 'idle' ? 6 : null);
  }

  /// An agent of [kind] at work on [world], ready once before its turn, as
  /// one at work was.
  Future<AgentView> atWork(ApprovalWorld world, AgentKind kind) async {
    final agent = await world.launch(kind: kind);
    for (final state in ['idle', 'working']) {
      world.terminals.status(agent.id, state);
      await world.agents.until(
        agent.chatId,
        (record) => record.liveTerminal?.status.name == state,
        timeout: hangAfter,
      );
    }
    return agent;
  }

  /// Waits until [agent]'s record has it waiting on you.
  Future<void> waitsOnYou(ApprovalWorld world, AgentView agent) =>
      world.agents.until(
        agent.chatId,
        (record) => record.waitsOnYou,
        timeout: hangAfter,
      );

  withServerpod(
    'Mail while an agent waits on you',
    (sessionBuilder, _) {
      group(
        'Given a Claude chat whose Allow? for `ls -la` waits, and "One" and "Two" sent to it by another chat,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late AgentView sender;
          late String ask;
          late List<(String, String)> went;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            world.hookTakesReplies();
            sender = await atWork(world, AgentKind.codex);
            agent = await atWork(world, AgentKind.claude);
            went = entered(world.terminals);
            world.block(agent.id, turn: 5);
            ask = await world.ask(agent.id);
            await waitsOnYou(world, agent);
            for (final text in ['One', 'Two']) {
              await world.agents.sendToChat(
                agent.chatId,
                text,
                caller: sender.id,
              );
            }
          });

          test(
            'when you allow it, '
            'then "One" and "Two" go in at work, once each, from their sender.',
            () async {
              await world.approvals.answer(ask, allow: true);
              takesAnswer(world, agent, 'working');
              await taken(went, 2);

              expect(went, [
                (agent.id, mail(sender, 'One')),
                (agent.id, mail(sender, 'Two')),
              ]);
            },
          );

          test(
            'when you deny it, which ends its turn, '
            'then "One" and "Two" go in, once each, from their sender.',
            () async {
              await world.approvals.answer(ask, allow: false);
              takesAnswer(world, agent, 'idle');
              await taken(went, 2);

              expect(went, [
                (agent.id, mail(sender, 'One')),
                (agent.id, mail(sender, 'Two')),
              ]);
            },
          );

          test(
            'when you answer it in its terminal, '
            'then "One" and "Two" go in, once each, from their sender.',
            () async {
              world.hookGivesUp(agent.id, ask);
              takesAnswer(world, agent, 'working');
              await taken(went, 2);

              expect(went, [
                (agent.id, mail(sender, 'One')),
                (agent.id, mail(sender, 'Two')),
              ]);
            },
          );

          test(
            'when you send it "Fix the parser.", then "And its tests.", and allow it, '
            'then both of yours go in first, then "One" and "Two".',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              await world.agents.sendToChat(agent.chatId, 'And its tests.');

              await world.approvals.answer(ask, allow: true);
              takesAnswer(world, agent, 'working');
              await taken(went, 4);

              expect(went, [
                (agent.id, 'Fix the parser.'),
                (agent.id, 'And its tests.'),
                (agent.id, mail(sender, 'One')),
                (agent.id, mail(sender, 'Two')),
              ]);
            },
          );

          test(
            'when you send it "Fix the parser.", the server starts again, and you allow it, '
            'then yours goes in first, then "One" and "Two", once each.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the parser.');

              final next = await world.restart();
              await waitsOnYou(next, agent);
              await next.approvals.answer(ask, allow: true);
              takesAnswer(next, agent, 'working');
              await taken(went, 3);

              expect(went, [
                (agent.id, 'Fix the parser.'),
                (agent.id, mail(sender, 'One')),
                (agent.id, mail(sender, 'Two')),
              ]);
            },
          );
        },
      );

      group('Given a Claude chat whose Allow? for `ls -la` waits,', () {
        late ApprovalWorld world;
        late AgentView agent;
        late AgentView sender;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          sender = await atWork(world, AgentKind.codex);
          agent = await atWork(world, AgentKind.claude);
          world.block(agent.id, turn: 5);
          await world.ask(agent.id);
          await waitsOnYou(world, agent);
        });

        group('when another chat sends it "One",', () {
          late bool waits;
          late String line;

          setUpAll(() async {
            waits = await world.agents.sendToChat(
              agent.chatId,
              'One',
              caller: sender.id,
            );
            line = sentLine(
              'reviewer',
              5,
              waits: world.agents.theirsWaitFor(agent.chatId),
            );
          });

          test('then it waits, and nothing is typed.', () {
            expect([waits, world.terminals.typed], [true, isEmpty]);
          });

          test('then its sender is told it waits for the owner\'s answer.', () {
            expect(
              line,
              'sent to reviewer, chat 5 · waits for the owner\'s answer',
            );
          });
        });
      });

      test(
        'Given a Codex chat whose Allow? waits in its hook, hc saying that it works, '
        'when another chat sends it "One", and you allow it, '
        'then "One" goes in only then, once.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          world.hookTakesReplies();
          final sender = await atWork(world, AgentKind.claude);
          final agent = await atWork(world, AgentKind.codex);
          final went = entered(world.terminals);
          final ask = await world.ask(agent.id);
          await waitsOnYou(world, agent);

          await world.agents.sendToChat(
            agent.chatId,
            'One',
            caller: sender.id,
          );
          final before = [...went];
          await world.approvals.answer(ask, allow: true);
          await taken(went, 1);

          expect(
            [before, went],
            [
              isEmpty,
              [(agent.id, mail(sender, 'One'))],
            ],
          );
        },
      );

      test(
        'Given a Codex chat at work, which asks for a permission that hc knows of and the server doesn\'t yet, '
        'when another chat sends it "One", and you allow it once the server knows, '
        'then "One" waits, and goes in at work.',
        () async {
          final world = await ApprovalWorld.start(sessionBuilder);
          final sender = await atWork(world, AgentKind.claude);
          final agent = await atWork(world, AgentKind.codex);
          final went = entered(world.terminals);
          world.terminals.refuseSend = 'blocked';

          final waits = await world.agents.sendToChat(
            agent.chatId,
            'One',
            caller: sender.id,
          );
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            turn: 5,
          );
          await waitsOnYou(world, agent);
          world.terminals
            ..refuseSend = null
            ..status(agent.id, 'working');
          await taken(went, 1);

          expect(
            [waits, went],
            [
              true,
              [(agent.id, mail(sender, 'One'))],
            ],
          );
        },
      );

      group(
        'Given a Claude chat at its own question, and "One" sent to it by another chat,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late AgentView sender;
          late String path;

          setUp(() async {
            world = await PauseWorld.start(sessionBuilder);
            sender = await world.launch();
            (agent, path) = await idleChat(
              world,
              's916-${DateTime.now().microsecondsSinceEpoch}',
            );
            await typedTurn(world, agent, path, 'Tune the brakes.');
            world.terminals.status(
              agent.id,
              'blocked',
              kind: 'question',
              turn: 5,
            );
            await world.agents.until(
              agent.chatId,
              (record) => record.waitsOnYou,
              timeout: hangAfter,
            );
            await world.agents.sendToChat(
              agent.chatId,
              'One',
              caller: sender.id,
            );
          });

          test(
            'when you pause it, answer its question, and resume it once its turn ended, '
            'then "One" goes into the agent that came back, once, and never into the one that left.',
            () async {
              await world.pauses.begin(agent.chatId);
              await world.status(agent.id, 'working');
              await appendLines(path, [
                claudeTurnEnd('answered', DateTime.now().toUtc()),
              ]);
              world.terminals.status(agent.id, 'idle');
              await until(
                () => world.stateOf(agent.chatId).pausedAt != null,
                what: 'its pause',
              );

              await world.agents.resume(agent.chatId);
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).contains(mail(sender, 'One')),
                what: 'the mail typed',
              );

              expect(
                [
                  world.typedInto(agent.id),
                  world
                      .typedInto(back.id)
                      .where((text) => text == mail(sender, 'One'))
                      .length,
                ],
                [
                  ['Tune the brakes.'],
                  1,
                ],
              );
            },
          );

          test(
            'when this PC restarts, which ends its question with its agent, '
            'then "One" brings it back, and goes in, once.',
            () async {
              world.terminals.stoppedByRestart(agent.id);
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).contains(mail(sender, 'One')),
                what: 'the mail typed',
              );

              expect(
                world
                    .typedInto(back.id)
                    .where((text) => text == mail(sender, 'One')),
                hasLength(1),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
