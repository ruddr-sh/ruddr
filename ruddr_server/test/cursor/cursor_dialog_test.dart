import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Cursor's Allow? (S187; other-agents/p12 A): its own question, which its
/// watcher tells hc as a permission it's blocked on (`hooks/cursor/
/// allow.sh`), shows as Allow?'s card after the wait Claude's own dialog
/// has, and your answer goes in as Cursor's keys
/// (CursorProgram.dialogAnswer): `y` runs it once; `n` skips it, then your
/// reason goes in as what Cursor tells the agent instead, or Enter alone
/// skips it with none.
void main() {
  withServerpod('Cursor\'s Allow?', (sessionBuilder, _) {
    /// What the server typed into [agentId] as words, in order.
    List<String> typedInto(ApprovalWorld world, String agentId) => [
      for (final (method, params) in world.core.calls)
        if (method == 'terminal.send' && params['terminal'] == agentId)
          params['text']! as String,
    ];

    group(
      'Given a Cursor agent hc reports blocked on a permission to run `rm -rf build in .`, at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.cursor);
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'approve Shell: rm -rf build in .',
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

          test('then it asks for its shell, on `rm -rf build in .`.', () {
            expect(
              (card.kind, card.tool, card.summary),
              (ApprovalKind.dialog, 'Shell', 'rm -rf build in .'),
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

          test('then y was pressed in its terminal, once.', () {
            expect(world.terminals.pressed, ['${agent.id} y']);
          });

          test('then no words were typed into it.', () {
            expect(typedInto(world, agent.id), isEmpty);
          });
        });
      },
    );

    group(
      'Given a Cursor agent hc reports blocked on a permission to run `rm -rf build in .`, at turn 5, '
      'and hc refusing words to it while it reports it blocked, as hc does,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.cursor);
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'approve Shell: rm -rf build in .',
            turn: 5,
          );
          world.terminals.refuseSend = 'blocked';
        });

        group(
          'when you deny its card, once it shows, with the reason "Stay inside build/.", and once n went in, its watcher tells hc it\'s working again,',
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
                reason: 'Stay inside build/.',
              );
              await until(
                () => world.terminals.pressed.isNotEmpty,
                what: 'n',
              );
              world.terminals.refuseSend = null;
              world.terminals.status(agent.id, 'working');
              await answering;
            });

            test('then n was pressed in its terminal, once.', () {
              expect(world.terminals.pressed, ['${agent.id} n']);
            });

            test(
              'then your reason was typed into it, as what Cursor tells the agent instead.',
              () {
                expect(typedInto(world, agent.id), ['Stay inside build/.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Cursor agent hc reports blocked on a permission to run `rm -rf build in .`, at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.cursor);
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'approve Shell: rm -rf build in .',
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
            'then n, then Enter alone, were pressed in its terminal, so it skips it.',
            () {
              expect(world.terminals.pressed, [
                '${agent.id} n',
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
