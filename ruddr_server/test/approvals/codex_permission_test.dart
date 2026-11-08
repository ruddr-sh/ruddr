import 'dart:io';

import 'package:command_server/src/approvals/pending_approvals.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/terminal.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

const promptScreen = '''
 Would you like to run the following command?
   ls -la
 › 1. Yes, proceed
   2. No, and tell Codex what to do differently
''';

void main() {
  test(
    'Given a Codex terminal hc has reported blocked on a permission for a '
    'minute, with no ask, '
    'when its approvals are read, '
    'then it has none: the dialog card is Claude\'s only.',
    () {
      const blockedMs = 1794038400000;
      final approvals = approvalsOf(
        const HcTerminal(
          address: 't7',
          state: 'live',
          labels: {
            'app': 'command',
            'command.agent': 'codex',
            'command.chat': '1',
          },
          status: HcStatus(
            'blocked',
            kind: 'permission',
            msg: 'approve exec: ls -la',
          ),
          statusMs: blockedMs,
          turn: 3,
        ),
        now: DateTime.fromMillisecondsSinceEpoch(blockedMs + 60000),
        dialogAfter: const Duration(seconds: 2),
      );

      expect(approvals, isEmpty);
    },
  );

  withServerpod('A Codex permission', (sessionBuilder, endpoints) {
    group('Given a watched chat whose Codex agent is working,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        final folder = await Directory.systemTemp.createTemp('work.');
        addTearDown(() => folder.delete(recursive: true));
        agent = await world.agents.launch(
          LaunchRequest(kind: AgentKind.codex, cwd: folder.path),
        );
        await until(() => world.agents.agents.containsKey(agent.id));
        world.terminals.status(agent.id, 'working');
        world.terminals.screens[agent.id] = promptScreen;
        events = [];
        final subscription = world.streams
            .watch(agent.chatId)
            .listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
      });

      group(
        'when hc reports it blocked on a permission at turn 3 with no hook '
        'asking, and an answer meant for a dialog at that turn comes,',
        () {
          late ApprovalAnswer answer;

          setUpAll(() async {
            world.terminals.status(
              agent.id,
              'blocked',
              kind: 'permission',
              msg: 'approve exec: ls -la',
              turn: 3,
            );
            await until(
              () => events.any(
                (event) => event.kind == ChatEventKind.needsAttention,
              ),
            );
            // Past the dialog's wait, so a dialog card would have come.
            await Future<void>.delayed(ApprovalWorld.dialogAfter * 3);
            answer = await world.approvals.answer(
              'dialog:${agent.id}:3',
              allow: true,
            );
          });

          test('then a needsAttention event brings its screen\'s text.', () {
            expect(
              [
                for (final event in events)
                  if (event.kind == ChatEventKind.needsAttention)
                    event.screenText,
              ],
              [promptScreen],
            );
          });

          test('then no dialog card comes, in the stream or the fleet.', () {
            expect(
              events.where((event) => event.kind == ChatEventKind.approval),
              isEmpty,
            );
            expect(world.pendingIds(agent.id), isEmpty);
          });

          test('then the answer is expired and presses nothing.', () {
            expect(answer.outcome, ApprovalOutcome.expired);
            expect(world.terminals.pressed, isEmpty);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
