import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// Gives [agent]'s terminal the labels the server launched it with before
/// the rename to Ruddr, and [labels] its hooks set then.
void launchedBeforeTheRename(
  FakeTerminals terminals,
  AgentView agent, [
  Map<String, String> labels = const {},
]) {
  terminals.records[agent.id]!['labels'] = {
    'app': 'command',
    'command.agent': 'claude',
    'command.chat': '${agent.chatId}',
    ...labels,
  };
}

/// The labels the server wrote to hc on [agentId], in order, as `key=value`.
List<String> labelsWritten(ApprovalWorld world, String agentId) => [
  for (final (method, params) in world.core.calls)
    if (method == 'terminal.label' && params['terminal'] == agentId)
      for (final MapEntry(:key, :value)
          in (params['labels'] as Map).cast<String, String>().entries)
        '$key=$value',
];

/// A chat launched before the rename, blocked on Claude's own dialog at
/// turn 4, which that server answered Allow under `command.dialog.4`, and
/// the server restarted renamed.
Future<(ApprovalWorld, AgentView)> _atDialogAnsweredBeforeTheRename(
  TestSessionBuilder sessionBuilder,
) async {
  final before = await ApprovalWorld.start(sessionBuilder);
  final agent = await before.launch();
  await before.stop();
  await until(() => before.core.subscribers.isEmpty);
  before.block(agent.id, turn: 4);
  launchedBeforeTheRename(before.terminals, agent, {
    'command.dialog.4': 'allow',
  });
  return (await before.restart(), agent);
}

void main() {
  withServerpod('Asks from before the rename', (sessionBuilder, endpoints) {
    group(
      'Given a chat whose agent, launched before the rename, waits on an ask its hook made under command.ask, and the server restarted renamed,',
      () {
        late ApprovalWorld renamed;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          final before = await ApprovalWorld.start(
            sessionBuilder,
            ackWait: const Duration(seconds: 5),
          );
          agent = await before.launch();
          await before.stop();
          await until(() => before.core.subscribers.isEmpty);
          id = 'a${DateTime.now().microsecondsSinceEpoch}000';
          before.block(agent.id, turn: 1);
          launchedBeforeTheRename(before.terminals, agent, {
            'command.ask.$id': jsonEncode({'tool': 'Bash', 'what': 'ls -la'}),
          });
          renamed = await before.restart();
          await until(() => renamed.pendingIds(agent.id).contains(id));
        });

        test('when the chat is read, '
            'then its agent is in the fleet with its request.', () {
          expect(renamed.agents.agents[agent.id]?.chatId, agent.chatId);
          expect(renamed.pendingIds(agent.id), [id]);
        });

        group(
          'when you allow it and the hook, waiting on command.reply, takes the answer,',
          () {
            late ApprovalAnswer answer;
            late List<String> written;
            late Map<String, String> left;

            setUpAll(() async {
              // The hook from before the rename: it acks under command.ack,
              // and clears its ask and reply.
              renamed.terminals.onLabel = (terminal, labels) {
                final reply = labels['command.reply.$id'];
                if (reply == null || reply.isEmpty) return;
                Timer(const Duration(milliseconds: 30), () {
                  renamed.terminals.label(terminal, {
                    'command.ack.$id': reply,
                    'command.ask.$id': '',
                    'command.reply.$id': '',
                  });
                });
              };
              answer = await renamed.approvals.answer(id, allow: true);
              renamed.terminals.status(agent.id, 'working');
              await until(() => renamed.labelsOf(agent.id, id).isEmpty);
              written = labelsWritten(renamed, agent.id);
              left = renamed.labelsOf(agent.id, id);
            });

            test('then the answer is done, as Allow.', () {
              expect(
                (answer.outcome, answer.allow),
                (ApprovalOutcome.done, true),
              );
            });

            test(
              'then the server wrote the reply beside the ask, as command.reply, and removed the ack under command.ack.',
              () {
                expect(written, [
                  'app=ruddr',
                  'command.reply.$id=allow',
                  'command.ack.$id=',
                ]);
              },
            );

            test('then no label of the request is left in hc.', () {
              expect(left, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a chat whose agent, launched before the rename, asks under ruddr.ask through the new hooks, and the server restarted renamed,',
      () {
        late ApprovalWorld renamed;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          final before = await ApprovalWorld.start(sessionBuilder);
          agent = await before.launch();
          await before.stop();
          await until(() => before.core.subscribers.isEmpty);
          launchedBeforeTheRename(before.terminals, agent);
          renamed = await before.restart();
          renamed.block(agent.id, turn: 1);
          renamed.hookTakesReplies();
          id = await renamed.ask(agent.id);
        });

        test('when you allow it, '
            'then the reply goes under ruddr.reply.', () async {
          await renamed.approvals.answer(id, allow: true);

          expect(renamed.repliesWritten, [
            (agent.id, 'ruddr.reply.$id', 'allow'),
          ]);
        });
      },
    );

    group(
      'Given a chat whose agent, launched before the rename, is at a dialog the server answered then, under command.dialog at turn 4, and the server restarted renamed,',
      () {
        late ApprovalWorld renamed;
        late AgentView agent;

        setUpAll(() async {
          (renamed, agent) = await _atDialogAnsweredBeforeTheRename(
            sessionBuilder,
          );
        });

        test('when Deny is pressed on that dialog, '
            'then it was already answered, as Allow.', () async {
          final answer = await renamed.approvals.answer(
            'dialog:${agent.id}:4',
            allow: false,
          );

          expect(
            (answer.outcome, answer.allow),
            (ApprovalOutcome.alreadyAnswered, true),
          );
        });
      },
    );

    group(
      'Given a chat whose agent, launched before the rename, left a dialog the server answered then, under command.dialog at turn 4, and the server restarted renamed,',
      () {
        late ApprovalWorld renamed;
        late AgentView agent;

        setUpAll(() async {
          (renamed, agent) = await _atDialogAnsweredBeforeTheRename(
            sessionBuilder,
          );
        });

        test('when the agent moves to turn 5, '
            'then the answer is removed under command.dialog.', () async {
          renamed.terminals.status(agent.id, 'working', turn: 5);
          await until(
            () => !(renamed.terminals.records[agent.id]!['labels'] as Map)
                .containsKey('command.dialog.4'),
          );

          expect(
            labelsWritten(renamed, agent.id),
            ['app=ruddr', 'command.dialog.4='],
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
