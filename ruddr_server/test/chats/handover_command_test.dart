import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show failureOf, teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show codexPrompt, codexTurnEnd;
import 'support/handover_fixtures.dart';
import 'support/pause_world.dart';
import 'support/pick_fixtures.dart';
import 'support/relaunch_fixtures.dart';

/// The first message you send a chat that moves to another agent may be a
/// command (S791; other-agents.md, *A chat moves to another agent*). No agent
/// reads one under the note of the move, so the note goes in first, by itself,
/// as Ruddr's, and the command behind it as you typed it: at once where its
/// agent takes it as it works, else once the note's turn is over, as Codex's
/// `/plan` (0.180's probe).
void main() {
  withServerpod(
    'A command that moves a chat to another agent',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      late PauseWorld world;
      late String session;

      /// The note of the move from Claude, as it goes in by itself.
      String noteAlone(AgentView claude) =>
          '<ruddr-move>\n'
          'You take this chat over from Claude (Haiku), which had it since '
          '${noteClock(world.chatOf(claude.chatId).createdAt)}. The folder, the '
          'branch and the person you work for are the same.\n'
          '\n'
          'Claude\'s own transcript, with every command\'s output:\n'
          '  ${transcriptOf(world, claude)}  1 KB\n'
          'Search it for what was said and done. Never write in it.\n'
          '\n'
          'The files as they stand are right where the two differ. Read what was '
          'said now, and answer with nothing but `·`: the next message is the '
          'one that asks something of you.\n'
          '</ruddr-move>';

      /// The chat's next agent, idle, once it's in on its own session.
      Future<AgentView> nextComesIn(AgentView left, String nextSession) async =>
          movedAgentIn(
            world,
            left.chatId,
            left: left,
            session: nextSession,
            path: await newTranscript(nextSession),
          );

      /// Waits until [count] messages went into [agent].
      Future<void> wentIn(AgentView agent, int count) => until(
        () => world.typedInto(agent.id).length == count,
        what: '$count messages in the next agent',
      );

      setUp(() async {
        session = 's791-${DateTime.now().microsecondsSinceEpoch}';
        world = await PauseWorld.start(
          builder,
          roles: await teamRoles(),
          models: await listing(handoverModels),
          decisions: true,
        );
      });

      group('Given Claude in a chat, with Codex picked to take it over,', () {
        late AgentView claude;

        setUp(() async {
          claude = await claudeIn(world, session: session, state: 'idle');
          await world.agents.pickAgent(
            claude.chatId,
            NextAgent(
              agentKind: AgentKind.codex,
              runsOn: RunsOn(model: 'terra', effort: 'high'),
            ),
          );
        });

        test(
          'when you send it "/goal The build is green", and Codex comes in, '
          'then Codex is typed the note by itself, then your command as you typed it.',
          () async {
            final note = noteAlone(claude);

            await world.agents.sendToChat(
              claude.chatId,
              '/goal The build is green',
            );
            final codex = await nextComesIn(claude, '$session-next');
            await wentIn(codex, 2);

            expect(world.typedInto(codex.id), [
              note,
              '/goal The build is green',
            ]);
          },
        );

        test('when you send it "/status", which Codex keeps for its terminal, '
            'then it is refused as Codex\'s, and Claude stays.', () async {
          final refused = await failureOf(
            () => world.agents.sendToChat(claude.chatId, '/status'),
          );

          expect(
            (
              refused is AgentException ? refused.message : '$refused',
              world.agentOf(claude.chatId)?.id,
            ),
            ('status is for Codex\'s terminal', claude.id),
          );
        });

        test(
          'when you send it "Look again.", and Codex comes in, '
          'then Codex is typed one message, the note with your words at its end.',
          () async {
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            final codex = await nextComesIn(claude, '$session-next');
            await wentIn(codex, 1);

            expect(world.typedInto(codex.id), [
              allOf(
                startsWith('You take this chat over from Claude (Haiku)'),
                endsWith('\n\nLook again.'),
              ),
            ]);
          },
        );

        test(
          'when you send it "/harbor/lib/main.dart needs another look.", a path first, and Codex comes in, '
          'then Codex is typed one message, the note with your words at its end.',
          () async {
            await world.agents.sendToChat(
              claude.chatId,
              '/harbor/lib/main.dart needs another look.',
            );
            final codex = await nextComesIn(claude, '$session-next');
            await wentIn(codex, 1);

            expect(world.typedInto(codex.id), [
              allOf(
                startsWith('You take this chat over from Claude (Haiku)'),
                endsWith('\n\n/harbor/lib/main.dart needs another look.'),
              ),
            ]);
          },
        );

        test(
          'when another chat\'s agent sends it "/status can help find the problem.", and Codex comes in, '
          'then Codex is typed one mail, the note with those words in it.',
          () async {
            final tide = await world.launch();

            await world.agents.sendToChat(
              claude.chatId,
              '/status can help find the problem.',
              caller: tide.id,
            );
            final codex = await nextComesIn(claude, '$session-next');
            await wentIn(codex, 1);

            expect(world.typedInto(codex.id), [
              allOf(
                contains('You take this chat over from Claude (Haiku)'),
                contains('\n\n/status can help find the problem.'),
              ),
            ]);
          },
        );

        test(
          'when you send "/goal The build is green", hc refuses to launch Codex and you follow up after Claude returns, '
          'then Claude receives the follow-up without a handover note.',
          () async {
            final transcript = transcriptOf(world, claude);
            final answer = world.core.onCall;
            world.core.onCall = (method, params) =>
                method == 'terminal.run' &&
                    (params['argv'] as List?)?.contains('codex') == true
                ? throw FakeHcError('refused', 'no room for it')
                : answer(method, params);
            await world.agents.sendToChat(
              claude.chatId,
              '/goal The build is green',
              sendId: '$session-send',
            );
            final back = await movedAgentIn(
              world,
              claude.chatId,
              left: claude,
              session: session,
              path: transcript,
            );
            await world.agents.sendToChat(claude.chatId, 'Look again.');
            await wentIn(back, 1);

            expect(world.typedInto(back.id), ['Look again.']);
          },
        );
      });

      group(
        'Given Claude in a chat with an open decision and Codex picked to take it over,',
        () {
          late AgentView claude;
          late Decision decision;

          setUp(() async {
            claude = await claudeIn(world, session: session, state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            await world.decisions!.open(
              tokenOf(world.core, claude.chatId),
              topic: 'way',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
            );
            decision = (await Decision.db.findFirstRow(
              builder.build(),
              where: (t) => t.chatId.equals(claude.chatId),
            ))!;
          });

          test(
            'when you send "/goal The build is green", leave two notes on the decision and Codex comes in, '
            'then the notes go in after the command in the order you wrote them (review.md, When it can\'t go in).',
            () async {
              final note = noteAlone(claude);

              await world.agents.sendToChat(
                claude.chatId,
                '/goal The build is green',
              );
              await world.decisions!.note(
                decision.id!,
                version: 1,
                pin: 'A',
                text: 'Too small',
              );
              await world.decisions!.note(
                decision.id!,
                version: 1,
                pin: 'A',
                text: 'Too dark',
              );
              final codex = await nextComesIn(claude, '$session-next');
              await wentIn(codex, 3);

              expect(world.typedInto(codex.id), [
                note,
                '/goal The build is green',
                '<ruddr-watch>\n'
                    'way/p1 note n1 on A · “Too small”\n'
                    'way/p1 note n2 on A · “Too dark”\n'
                    '</ruddr-watch>',
              ]);
            },
          );
        },
      );

      test(
        'Given Claude in a chat, with Grok picked to take it over, '
        'when you send it "/harbor Which colour is the lamp?", a skill with words, and Grok comes in, '
        'then Grok is typed the note by itself, then your skill as you typed it.',
        () async {
          final claude = await claudeIn(world, session: session, state: 'idle');
          await world.agents.pickAgent(
            claude.chatId,
            NextAgent(agentKind: AgentKind.grok),
          );
          final note = noteAlone(claude);

          await world.agents.sendToChat(
            claude.chatId,
            '/harbor Which colour is the lamp?',
          );
          final grok = await nextComesIn(claude, '$session-next');
          await wentIn(grok, 2);

          expect(world.typedInto(grok.id), [
            note,
            '/harbor Which colour is the lamp?',
          ]);
        },
      );

      test(
        'Given Codex in a chat, with Claude picked to take it over, '
        'when you send it "/status", which Codex keeps for its terminal and Claude does not, and Claude comes in, '
        'then Claude is typed that command, after the note by itself.',
        () async {
          final codex = await codexIn(
            world,
            session: '$session-codex',
            state: 'idle',
          );
          await world.agents.pickAgent(
            codex.chatId,
            NextAgent(agentKind: AgentKind.claude),
          );

          await world.agents.sendToChat(codex.chatId, '/status');
          final next = await nextComesIn(codex, '$session-next');
          await wentIn(next, 2);

          expect(world.typedInto(next.id), [
            startsWith('<ruddr-move>'),
            '/status',
          ]);
        },
      );

      test(
        'Given Claude in a chat, with Antigravity picked to take it over, '
        'when you send "/goal Keep the build green" as an Antigravity skill, '
        'then Antigravity receives the handover note followed by the skill by itself.',
        () async {
          final claude = await claudeIn(world, session: session, state: 'idle');
          await world.agents.pickAgent(
            claude.chatId,
            NextAgent(agentKind: AgentKind.antigravity, model: 'flash'),
          );
          final note = noteAlone(claude);

          await world.agents.sendToChat(
            claude.chatId,
            '/goal Keep the build green',
          );
          final antigravity = await nextComesIn(claude, '$session-next');
          await wentIn(antigravity, 2);

          expect(world.typedInto(antigravity.id), [
            note,
            '/goal Keep the build green',
          ]);
        },
      );

      group(
        'Given a chat Codex took over from Claude for your "/plan Make the build green", which Codex refuses as it works, and Codex at work on the note,',
        () {
          late AgentView claude;
          late AgentView codex;
          late String path;
          late String note;

          setUp(() async {
            claude = await claudeIn(world, session: session, state: 'idle');
            await world.agents.pickAgent(
              claude.chatId,
              NextAgent(
                agentKind: AgentKind.codex,
                runsOn: RunsOn(model: 'terra', effort: 'high'),
              ),
            );
            note = noteAlone(claude);
            await world.agents.sendToChat(
              claude.chatId,
              '/plan Make the build green',
              sendId: 'plan-$session',
            );
            final nextSession = '$session-next';
            path = await newTranscript(nextSession);
            codex = await movedAgentIn(
              world,
              claude.chatId,
              left: claude,
              session: nextSession,
              path: path,
            );
            await wentIn(codex, 1);
            await appendLines(path, [
              codexPrompt('note-$session', note, DateTime.now().toUtc()),
            ]);
            await world.status(codex.id, 'working');
          });

          test(
            'when the chat is read, '
            'then the note is a line of Ruddr\'s, "What was said before, given in a message", and your command alone waits.',
            () async {
              final page = await world.transcripts.page(claude.chatId);
              final waiting = world.agents.heldOf(claude.chatId);

              expect(
                (
                  [
                    for (final item in page.items)
                      if (item.id == 'note-$session')
                        '${item.kind.name}: ${item.text}',
                  ].join('\n'),
                  waiting.map((item) => item.text).join('\n'),
                ),
                (
                  'notice: What was said before, given in a message',
                  '/plan Make the build green',
                ),
              );
            },
          );

          test('when the note\'s turn ends, '
              'then your command goes in, and not before.', () async {
            final before = world.typedInto(codex.id).length;
            await appendLines(path, [codexTurnEnd(DateTime.now().toUtc())]);
            await world.status(codex.id, 'idle');
            await wentIn(codex, 2);

            expect(
              (before, world.typedInto(codex.id).last),
              (1, '/plan Make the build green'),
            );
          });

          test(
            'when Codex\'s process ends, '
            'then the chat is Claude\'s again, and your command is back in its box, saying it couldn\'t move to Codex (other-agents.md, A move that fails).',
            () async {
              world.terminals.exit(codex.id);
              late SendFate fate;
              await until(
                () async {
                  fate = await world.agents.sendOnce.fateOf('plan-$session');
                  return fate.kind == SendFateKind.refused ||
                      world.list.rowOf(claude.chatId)?.stopped != null;
                },
                what: 'your command refused, or the chat stopped',
              );

              expect(
                [
                  world.list.rowOf(claude.chatId)!.agentKind,
                  fate.kind,
                  fate.reason,
                ],
                [
                  AgentKind.claude,
                  SendFateKind.refused,
                  'this chat couldn\'t move to Codex, as its agent didn\'t start',
                ],
              );
            },
          );

          test(
            'when the server stops and starts again, and the note\'s turn ends, '
            'then your command goes in, and the note no second time.',
            () async {
              final stopped = world;
              await stopped.close();
              world = await PauseWorld.start(
                builder,
                core: stopped.core,
                terminals: stopped.terminals,
                roles: await teamRoles(),
                models: await listing(handoverModels),
              );
              await until(
                () => world.list.rowOf(claude.chatId) != null,
                what: 'its row',
              );
              await appendLines(path, [codexTurnEnd(DateTime.now().toUtc())]);
              await world.status(codex.id, 'idle');
              await wentIn(codex, 2);

              expect(world.typedInto(codex.id), [
                note,
                '/plan Make the build green',
              ]);
            },
          );
        },
      );
    },
  );
}
