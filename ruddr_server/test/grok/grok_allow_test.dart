import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../approvals/support/approval_world.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Grok's Allow? (S317; other-agents.md, Grok's column): its own dialog,
/// which it tells hc as a permission it's blocked on, shows as Allow?'s
/// card, and your answer goes in as the keys its screen numbers
/// (GrokProgram.dialogAnswer): Allow `2`, Reject `3`; a reject with your
/// words opens its own box and types them into it, past hc's block, only
/// while hc, asked again after those keys, shows that turn still blocked,
/// so its turn goes on with them (SPEC §10).
void main() {
  withServerpod('Grok\'s Allow?', (sessionBuilder, _) {
    /// Each `terminal.send` the server made into [agentId], as its text and
    /// whether it went past hc's block, in order.
    List<(String, bool)> sentInto(ApprovalWorld world, String agentId) => [
      for (final (method, params) in world.core.calls)
        if (method == 'terminal.send' && params['terminal'] == agentId)
          (params['text']! as String, params['force'] == true),
    ];

    /// Has [agent] blocked on Grok's recorded dialog asking to run
    /// `printf probe > notes.txt`, with its own words for it, at turn 1, as
    /// hc reports it (mechanics only).
    void blockedOnItsDialog(ApprovalWorld world, AgentView agent) {
      world.terminals.screens[agent.id] =
          Kit.named('grok').json('screens/permission.json')['text']! as String;
      world.terminals.status(
        agent.id,
        'blocked',
        kind: 'permission',
        msg: 'Write requested probe file',
        turn: 1,
      );
    }

    group(
      'Given a Grok agent hc reports blocked on its recorded dialog asking to run `printf probe > notes.txt`, in its words "Write requested probe file", at turn 1,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          blockedOnItsDialog(world, agent);
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:1'),
            what: 'its card',
          );
        });

        test(
          'when its card shows, '
          'then it asks in its words, naming no tool.',
          () {
            final card = world.agents.agents[agent.id]!.pendingApprovals.single;

            expect(
              (card.kind, card.tool, card.summary),
              (ApprovalKind.dialog, '?', 'Write requested probe file'),
            );
          },
        );

        test(
          'when you allow its card, '
          'then 2 is pressed in its terminal, once, and no words go in.',
          () async {
            await world.approvals.answer('dialog:${agent.id}:1', allow: true);

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} 2'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reject its card with no words, '
          'then 3 is pressed in its terminal, once, and no words go in.',
          () async {
            await world.approvals.answer('dialog:${agent.id}:1', allow: false);

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} 3'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reject its card with the words "Leave that file alone.", '
          'then Down, a key and a backspace are pressed, in one press, and your words go into its box past hc\'s block, with no empty line after them.',
          () async {
            await world.approvals.answer(
              'dialog:${agent.id}:1',
              allow: false,
              reason: 'Leave that file alone.',
            );

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} down a backspace'],
                [('Leave that file alone.', true)],
              ],
            );
          },
        );

        test(
          'when you reject its card with the words "Leave that file alone.", and its dialog moves on to turn 2 as those keys go in, '
          'then your words go nowhere, and no key follows them.',
          () async {
            world.terminals.onKeys = (terminal, keys) {
              if (keys.contains('backspace')) {
                world.terminals.status(
                  terminal,
                  'blocked',
                  kind: 'permission',
                  msg: 'Write requested probe file',
                  turn: 2,
                );
              }
            };

            await world.approvals.answer(
              'dialog:${agent.id}:1',
              allow: false,
              reason: 'Leave that file alone.',
            );

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} down a backspace'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when you reject its card with the words "Leave that file alone.", and it leaves its block at turn 1 as those keys go in, '
          'then your words go nowhere, and an empty line follows the keys.',
          () async {
            world.terminals.onKeys = (terminal, keys) {
              if (keys.contains('backspace')) {
                world.terminals.status(terminal, 'working');
              }
            };

            await world.approvals.answer(
              'dialog:${agent.id}:1',
              allow: false,
              reason: 'Leave that file alone.',
            );

            expect(
              [world.terminals.pressed, sentInto(world, agent.id)],
              [
                ['${agent.id} down a backspace', '${agent.id} enter'],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Grok agent hc reports blocked on its dialog asking to change a file, in its words "Allow Edit to /work/notes.md?", at turn 2,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Allow Edit to /work/notes.md?',
            turn: 2,
          );
        });

        test(
          'when its card shows, '
          'then it asks for Edit on /work/notes.md.',
          () async {
            await until(
              () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
              what: 'its card',
            );
            final card = world.agents.agents[agent.id]!.pendingApprovals.single;

            expect(
              (card.kind, card.tool, card.summary),
              (ApprovalKind.dialog, 'Edit', '/work/notes.md'),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
