import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/unsure_answers.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show failureOf;
import 'support/approval_world.dart';

/// Your answer to an agent's own dialog where hc can't tell whether it did
/// what it was asked (S750), as on a slow disk: the answer's label is asked
/// for, its key goes once, and words follow a key that may have gone only
/// where its agent is seen past its dialog.
void main() {
  withServerpod('An answer hc may have taken', (sessionBuilder, _) {
    /// What the server typed into [agentId] as words, in order.
    List<String> typedInto(ApprovalWorld world, String agentId) => [
      for (final (method, params) in world.core.calls)
        if (typing(method, params) && params['terminal'] == agentId)
          params['text']! as String,
    ];

    /// Whether a call labels a terminal with your answer at turn [turn].
    bool Function(String, Map<String, Object?>) answersTurn(int turn) =>
        (method, params) =>
            method == 'terminal.label' &&
            (params['labels']! as Map).containsKey('ruddr.dialog.$turn');

    group(
      'Given a Claude agent hc reports blocked on its own dialog at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          await world.dialogShows(agent.id);
        });

        test(
          'when you allow it, and hc keeps your answer\'s label and can\'t tell of it, '
          'then Enter is pressed in its terminal, once.',
          () async {
            nextUnsure(world.core, answersTurn(5), does: true);
            await world.approvals.answer('dialog:${agent.id}:5', allow: true);

            expect(world.terminals.pressed, ['${agent.id} enter']);
          },
        );

        group(
          'when you allow it, and hc can\'t tell of your answer\'s label and never kept it,',
          () {
            late Object? failure;

            setUp(() async {
              nextUnsure(world.core, answersTurn(5), does: false);
              failure = await failureOf(
                () =>
                    world.approvals.answer('dialog:${agent.id}:5', allow: true),
              );
            });

            test('then you\'re told it didn\'t go in.', () {
              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.unavailable,
                ),
              );
            });

            test('then no key is pressed in its terminal.', () {
              expect(world.terminals.pressed, isEmpty);
            });
          },
        );
      },
    );

    test(
      'Given an Antigravity agent hc reports blocked on its recorded dialog asking to run `touch notes.txt`, "1. Yes, run command" to "4. No, cancel", at turn 5, which asks what to do instead as 4 goes in, '
      'when you deny its card with the reason "Use a scratch file.", and hc presses 4 and can\'t tell of it, '
      'then your reason goes in, once.',
      () async {
        final world = await ApprovalWorld.start(sessionBuilder);
        final agent = await world.launch(kind: AgentKind.antigravity);
        world.terminals.screens[agent.id] =
            Kit.named('antigravity').json('screens/permission.json')['text']!
                as String;
        world.terminals.onKeys = (terminal, keys) {
          if (keys.single != '4') return;
          world.terminals.screens[terminal] =
              '● Ran (touch notes.txt)\n\n'
              'What should Antigravity CLI do instead?\n> ';
          world.terminals.status(terminal, 'working');
        };
        world.terminals.status(
          agent.id,
          'blocked',
          kind: 'permission',
          msg: 'Approve Bash: touch notes.txt',
          turn: 5,
        );
        await until(
          () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
          what: 'its card',
        );

        nextUnsure(
          world.core,
          (method, _) => method == 'terminal.keys',
          does: true,
        );
        await world.approvals.answer(
          'dialog:${agent.id}:5',
          allow: false,
          reason: 'Use a scratch file.',
        );

        expect(typedInto(world, agent.id), ['Use a scratch file.']);
      },
    );

    group(
      'Given a Grok agent hc reports blocked on its recorded dialog asking to run `printf probe > notes.txt` (screens/command.json, 2.0.15), at turn 1,',
      () {
        late ApprovalWorld world;
        late AgentView agent;

        setUp(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.grok);
          world.terminals.screens[agent.id] =
              Kit.named('grok').json('screens/command.json')['text']! as String;
          world.terminals.status(
            agent.id,
            'blocked',
            kind: 'permission',
            msg: 'Write probe text to notes.txt',
            turn: 1,
          );
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:1'),
            what: 'its card',
          );
        });

        group(
          'when you reject its card with the words "Leave that file alone.", and hc can\'t tell of the keys that open its box and never pressed them,',
          () {
            late Object? failure;

            setUp(() async {
              nextUnsure(
                world.core,
                (method, _) => method == 'terminal.keys',
                does: false,
              );
              failure = await failureOf(
                () => world.approvals.answer(
                  'dialog:${agent.id}:1',
                  allow: false,
                  reason: 'Leave that file alone.',
                ),
              );
            });

            test('then you\'re told it didn\'t go in.', () {
              expect(
                failure,
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.unavailable,
                ),
              );
            });

            test(
              'then your words go nowhere, where their Enter would choose its marked option.',
              () {
                expect(typedInto(world, agent.id), isEmpty);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
