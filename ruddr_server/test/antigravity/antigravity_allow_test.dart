import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Antigravity's Allow? (S259; other-agents/p12 A): its own dialog, which
/// agy tells hc as a permission it's blocked on, shows as Allow?'s card
/// after the wait Claude's own dialog has, and your answer goes in as the
/// keys its screen numbers (AntigravityProgram.dialogAnswer): `1` runs it
/// once; `4` cancels it, then your reason goes in at the question it asks
/// then, or Enter alone skips it with none.
void main() {
  withServerpod('Antigravity\'s Allow?', (sessionBuilder, _) {
    /// What the server typed into [agentId] as words, in order.
    List<String> typedInto(ApprovalWorld world, String agentId) => [
      for (final (method, params) in world.core.calls)
        if (method == 'terminal.send' && params['terminal'] == agentId)
          params['text']! as String,
    ];

    group(
      'Given an Antigravity agent hc reports blocked on its recorded dialog asking to run `touch notes.txt`, "1. Yes, run command" to "4. No, cancel", at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.antigravity);
          world.terminals.screens[agent.id] =
              Kit.named('antigravity').json('screens/permission.json')['text']!
                  as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Approve Bash: touch notes.txt',
            turn: 5,
          );
        });

        group('when its card shows,', () {
          late ApprovalRequest card;

          setUpAll(() async {
            await until(
              () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
              what: 'its card',
            );
            card = world.agents.agents[agent.id]!.pendingApprovals.single;
          });

          test('then it asks for its shell, on `touch notes.txt`.', () {
            expect(
              (card.kind, card.tool, card.summary),
              (ApprovalKind.dialog, 'Bash', 'touch notes.txt'),
            );
          });
        });

        group('when you allow its card, once it shows,', () {
          late ApprovalAnswer answer;

          setUpAll(() async {
            await until(
              () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
              what: 'its card',
            );
            answer = await world.approvals.answer(
              'dialog:${agent.id}:5',
              allow: true,
            );
          });

          test('then the answer is done, as Allow.', () {
            expect(
              (answer.outcome, answer.allow),
              (
                ApprovalOutcome.done,
                true,
              ),
            );
          });

          test('then 1 was pressed in its terminal, once.', () {
            expect(world.terminals.pressed, ['${agent.id} 1']);
          });

          test('then no words were typed into it.', () {
            expect(typedInto(world, agent.id), isEmpty);
          });
        });
      },
    );

    group(
      'Given an Antigravity agent hc reports blocked on its recorded dialog asking to run `touch notes.txt`, "1. Yes, run command" to "4. No, cancel", at turn 5, '
      'and hc refusing words to it while it reports it blocked, as hc does,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.antigravity);
          world.terminals.screens[agent.id] =
              Kit.named('antigravity').json('screens/permission.json')['text']!
                  as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Approve Bash: touch notes.txt',
            turn: 5,
          );
          world.terminals.refuseSend = 'blocked';
        });

        group(
          'when you deny its card, once it shows, with the reason "Use a scratch file.", and once 4 went in, agy tells hc it\'s working again,',
          () {
            setUpAll(() async {
              await until(
                () =>
                    world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
                what: 'its card',
              );
              final answering = world.approvals.answer(
                'dialog:${agent.id}:5',
                allow: false,
                reason: 'Use a scratch file.',
              );
              await until(
                () => world.terminals.pressed.isNotEmpty,
                what: '4',
              );
              world.terminals.refuseSend = null;
              world.terminals.status(agent.id, 'working');
              await answering;
            });

            test('then 4 was pressed in its terminal, once.', () {
              expect(world.terminals.pressed, ['${agent.id} 4']);
            });

            test(
              'then your reason was typed into it, at the question it asks then.',
              () {
                expect(typedInto(world, agent.id), ['Use a scratch file.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an Antigravity agent hc reports blocked on its recorded dialog asking to run `touch notes.txt`, "1. Yes, run command" to "4. No, cancel", at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.antigravity);
          world.terminals.screens[agent.id] =
              Kit.named('antigravity').json('screens/permission.json')['text']!
                  as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Approve Bash: touch notes.txt',
            turn: 5,
          );
        });

        group('when you deny its card, once it shows, with no reason,', () {
          setUpAll(() async {
            await until(
              () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
              what: 'its card',
            );
            await world.approvals.answer(
              'dialog:${agent.id}:5',
              allow: false,
            );
          });

          test(
            'then 4, then Enter alone, were pressed in its terminal, so it skips it.',
            () {
              expect(world.terminals.pressed, [
                '${agent.id} 4',
                '${agent.id} enter',
              ]);
            },
          );

          test('then no words were typed into it.', () {
            expect(typedInto(world, agent.id), isEmpty);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
