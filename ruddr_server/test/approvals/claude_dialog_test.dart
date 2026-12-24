import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/chats/picks.dart' show asksToSwitch;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// Claude's own dialog, Allow?'s dialog card (S31), answered by the options
/// its screen shows, never by where its cursor rests (S226; ClaudeDialog):
/// Allow chooses its option that agrees, Deny its option that refuses
/// where the cursor reaches it crossing no Yes, else Esc, its own cancel.
/// Its screens are its kit's, as hc read them on a probe's live Claude, and
/// so are the keys that probe pressed and saw take, the live run's trust
/// step (tool/live/trust.dart): Claude at its prompt after Allow's, ended,
/// the folder untrusted, after Deny's. Each dialog Ruddr reads by Claude's
/// own words is read here on 2.1.332's screen too, whose foot names its keys
/// in capitals, where 2.1.358's doesn't (S716).
void main() {
  withServerpod('Claude\'s own dialog', (sessionBuilder, endpoints) {
    final kit = Kit.named('claude');
    (ApprovalOutcome, bool?) told(ApprovalAnswer answer) =>
        (answer.outcome, answer.allow);
    List<String> keysOf(String recording) => [
      for (final key in jsonDecode(utf8.decode(kit.bytes(recording))) as List)
        key as String,
    ];

    /// The `ruddr.dialog.` labels hc holds on [agentId]'s terminal.
    List<String> dialogLabels(ApprovalWorld world, String agentId) => [
      for (final MapEntry(:key, :value)
          in (world.terminals.records[agentId]!['labels'] as Map)
              .cast<String, String>()
              .entries)
        if (key.startsWith('ruddr.dialog.')) '$key=$value',
    ];

    group(
      'Given a Claude agent hc reports blocked on its trust dialog at turn 2, its screen the dialog as Claude 2.1.358 draws it, "esc to cancel" at its foot, '
      'and its cursor rests on "No, exit", over "Yes, I trust this folder",',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.screens[agent.id] =
              kit.json('screens/trust.json')['text']! as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'trust this folder',
            turn: 2,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
            what: 'its trust dialog\'s card',
          );
        });

        test(
          'when you allow its card, '
          'then the answer is done, as Allow, Down then Enter pressed in one call, moving its cursor to "Yes, I trust this folder", the keys its probe saw bring Claude to its prompt.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:2',
              allow: true,
            );

            expect(
              [
                told(answer),
                world.terminals.pressed,
                keysOf('keys/trust_allow.json'),
              ],
              [
                (ApprovalOutcome.done, true),
                ['${agent.id} down enter'],
                ['down', 'enter'],
              ],
            );
          },
        );

        test(
          'when you deny its card, '
          'then the answer is done, as Deny, Enter pressed on "No, exit", where its cursor rests, the key its probe saw end Claude.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:2',
              allow: false,
            );

            expect(
              [
                told(answer),
                world.terminals.pressed,
                keysOf('keys/trust_deny.json'),
              ],
              [
                (ApprovalOutcome.done, false),
                ['${agent.id} enter'],
                ['enter'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent hc reports blocked on its trust dialog at turn 2, its screen the dialog as Claude 2.1.332 drew it, "Esc to cancel" at its foot, '
      'and its cursor rests on "No, exit", over "Yes, I trust this folder",',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.screens[agent.id] =
              kit.json('screens/2.1.332/trust.json')['text']! as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'trust this folder',
            turn: 2,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
            what: 'its trust dialog\'s card',
          );
        });

        test(
          'when you allow its card, '
          'then the answer is done, as Allow, Down then Enter pressed in one call, moving its cursor to "Yes, I trust this folder", the keys its probe saw bring Claude to its prompt.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:2',
              allow: true,
            );

            expect(
              [
                told(answer),
                world.terminals.pressed,
                keysOf('keys/trust_allow.json'),
              ],
              [
                (ApprovalOutcome.done, true),
                ['${agent.id} down enter'],
                ['down', 'enter'],
              ],
            );
          },
        );

        test(
          'when you deny its card, '
          'then the answer is done, as Deny, Enter pressed on "No, exit", where its cursor rests, the key its probe saw end Claude.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:2',
              allow: false,
            );

            expect(
              [
                told(answer),
                world.terminals.pressed,
                keysOf('keys/trust_deny.json'),
              ],
              [
                (ApprovalOutcome.done, false),
                ['${agent.id} enter'],
                ['enter'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent hc reports blocked on its tool prompt at turn 3, once its hook gave up, its screen the prompt as Claude 2.1.358 draws it, '
      'and its cursor rests on "1. Yes", over "2. Yes, and always allow access to …", "3. Yes, and switch to auto mode" and "4. No", "esc to cancel" under them,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.screens[agent.id] =
              kit.json('screens/permission.json')['text']! as String;
          world.block(agent.id, turn: 3, what: 'touch notes.txt');
          await world.dialogShows(agent.id);
        });

        test(
          'when you allow its card, '
          'then the answer is done, as Allow, Enter alone pressed, choosing "1. Yes" where its cursor rests.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:3',
              allow: true,
            );

            expect(
              [told(answer), world.terminals.pressed],
              [
                (ApprovalOutcome.done, true),
                ['${agent.id} enter'],
              ],
            );
          },
        );

        test(
          'when you deny its card, '
          'then the answer is done, as Deny, Esc pressed, its own cancel, its cursor never moved across a Yes to "4. No".',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:3',
              allow: false,
            );

            expect(
              [told(answer), world.terminals.pressed],
              [
                (ApprovalOutcome.done, false),
                ['${agent.id} esc'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent hc reports blocked on its tool prompt at turn 3, once its hook gave up, its screen the prompt as Claude 2.1.332 drew it, '
      'and its cursor rests on "1. Yes", over "2. Yes, and always allow access to …", "3. Yes, and switch to auto mode" and "4. No", "Esc to cancel" under them,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.screens[agent.id] =
              kit.json('screens/2.1.332/permission.json')['text']! as String;
          world.block(agent.id, turn: 3, what: 'touch notes.txt');
          await world.dialogShows(agent.id);
        });

        test(
          'when you allow its card, '
          'then the answer is done, as Allow, Enter alone pressed, choosing "1. Yes" where its cursor rests.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:3',
              allow: true,
            );

            expect(
              [told(answer), world.terminals.pressed],
              [
                (ApprovalOutcome.done, true),
                ['${agent.id} enter'],
              ],
            );
          },
        );

        test(
          'when you deny its card, '
          'then the answer is done, as Deny, Esc pressed, its own cancel, its cursor never moved across a Yes to "4. No".',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:3',
              allow: false,
            );

            expect(
              [told(answer), world.terminals.pressed],
              [
                (ApprovalOutcome.done, false),
                ['${agent.id} esc'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent hc reports blocked on its tool prompt at turn 3, once its hook gave up, its screen the prompt as Claude 2.1.358 draws it, '
      'and its cursor moved to "3. Yes, and switch to auto mode", right over "4. No", "esc to cancel" under them,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 3, what: 'touch notes.txt');
          world.terminals.screens[agent.id] =
              (kit.json('screens/permission.json')['text']! as String)
                  .replaceFirst(' ❯ 1. Yes', '   1. Yes')
                  .replaceFirst(
                    '   3. Yes, and switch to auto mode',
                    ' ❯ 3. Yes, and switch to auto mode',
                  );
          await world.dialogShows(agent.id);
        });

        test(
          'when you deny its card, '
          'then the answer is done, as Deny, Esc pressed, its own cancel, never Down then Enter off a Yes, which a lost Down would make an Allow.',
          () async {
            final answer = await world.approvals.answer(
              'dialog:${agent.id}:3',
              allow: false,
            );

            expect(
              [told(answer), world.terminals.pressed],
              [
                (ApprovalOutcome.done, false),
                ['${agent.id} esc'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Claude agent hc reports blocked on its own dialog at turn 4, its screen as hc reads it empty, no option on it,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.screens[agent.id] = '';
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'trust this folder',
            turn: 4,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:4'),
          );
        });

        group('when you allow its card,', () {
          Object? refused;

          setUpAll(() async {
            try {
              await world.approvals.answer(
                'dialog:${agent.id}:4',
                allow: true,
              );
            } on AgentException catch (error) {
              refused = (error.kind, error.message);
            }
          });

          test(
            'then the answer fails, telling you to answer it in its screen.',
            () {
              expect(refused, (
                AgentErrorKind.failed,
                'Claude\'s dialog shows no Yes to choose: answer it in its screen',
              ));
            },
          );

          test('then no key was pressed, and no answer label written.', () {
            expect(
              [world.terminals.pressed, dialogLabels(world, agent.id)],
              [isEmpty, isEmpty],
            );
          });

          test('then its card still shows.', () {
            expect(world.pendingIds(agent.id), ['dialog:${agent.id}:4']);
          });
        });
      },
    );

    test(
      'Given Claude\'s question whether to switch its model, as Claude 2.1.332 drew it, "Enter to confirm · Esc to cancel" under it, '
      'when a pick reads its screen, '
      'then it asks whether to switch.',
      () {
        final screen =
            kit.json('screens/2.1.332/switch_model.json')['text']! as String;

        expect(asksToSwitch(screen), isTrue);
      },
    );

    test(
      'Given Claude\'s trust dialog, as Claude 2.1.332 drew it, "Enter to confirm · Esc to cancel" under it, its cursor on "No, exit", '
      'when Ruddr answers it Yes for a chat you started in your home, '
      'then its keys move the cursor to "Yes, I trust this folder" and choose it.',
      () {
        final screen =
            kit.json('screens/2.1.332/trust.json')['text']! as String;

        expect(
          programOf(AgentKind.claude)!.trustQuestion!.yesOn(screen),
          ['down', 'enter'],
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
