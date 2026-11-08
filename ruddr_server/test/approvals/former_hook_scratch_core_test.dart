@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/hc/gateway.dart';
import 'package:test/test.dart';

import '../hc/support/scratch_core.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_claude.dart';

/// The hooks a server launched Claude with before the rename to Ruddr, as
/// they were then: an agent's `PermissionRequest` hook already running at
/// the switch keeps running this script.
final hooksBeforeTheRename =
    '${Directory.current.path}/test/approvals/fixtures/hooks_before_rename';

/// A hook from before the rename, waiting across the switch on a scratch core
/// of the test's own: `dart test -P hc`.
void main() {
  withServerpod(
    'A hook waiting across the rename on a scratch core',
    (sessionBuilder, endpoints) {
      group(
        'Given a fake Claude the server launched before the rename, whose hook from then asked to run ls -la, and that server stopped,',
        () {
          late ScratchCore core;
          late int chatId;
          late String address;

          setUpAll(() async {
            core = await ScratchCore.start();
            addTearDown(core.stop);
            await installFakeClaude(core);
            final session = sessionBuilder.build();
            var chat = await Chat.db.insertRow(
              session,
              Chat(
                agentKind: AgentKind.claude,
                cwd: core.home,
                createdAt: DateTime.now().toUtc(),
                avatarSeed: 'as56',
              ),
            );
            // The server from before the rename, as it launched Claude.
            final before = HcGateway(
              socketPath: core.socketPath,
              filter: const {'app': 'command'},
              formerFilter: null,
            );
            before.start();
            await waitFor(() => before.connected);
            final launched = await before.run(
              argv: [
                ...LaunchRecipe.loginShell,
                'claude',
                '--settings',
                '$hooksBeforeTheRename/claude-settings.json',
              ],
              cwd: core.home,
              env: {
                'COMMAND_AGENT': '1',
                'COMMAND_HOOKS': hooksBeforeTheRename,
              },
              labels: {
                'app': 'command',
                'command.agent': 'claude',
                'command.chat': '${chat.id}',
              },
            );
            chatId = chat.id!;
            address = launched.address;
            chat = await Chat.db.updateRow(
              session,
              chat.copyWith(hcAddress: address),
            );
            await waitFor(
              () => before.terminals[address]?.status?.state == 'idle',
            );
            await before.send(address, 'list 3500 ls -la');
            await waitFor(
              () =>
                  before.terminals[address]?.labels.keys.any(
                    (key) => key.startsWith('ruddr.ask.'),
                  ) ??
                  false,
            );
            await before.stop();
          });

          group('when the renamed server starts and you allow the request,', () {
            late ApprovalRequest card;
            late ApprovalAnswer answer;
            late String decision;
            late Map<String, Object?> labels;

            setUpAll(() async {
              final agents = AgentService(
                gateway: HcGateway(
                  socketPath: core.socketPath,
                  minBackoff: const Duration(milliseconds: 50),
                  maxBackoff: const Duration(milliseconds: 500),
                ),
                hooksDirectory: '${Directory.current.path}/hooks',
                withSession: <T>(action) => action(sessionBuilder.build()),
              );
              final approvals = ApprovalService(agents: agents);
              approvals.start();
              await agents.start();
              addTearDown(() async {
                await approvals.close();
                await agents.close();
              });
              await waitFor(
                () =>
                    agents.agents[address]?.pendingApprovals.isNotEmpty ??
                    false,
              );
              card = agents.agents[address]!.pendingApprovals.single;
              answer = await approvals.answer(card.id, allow: true);
              final file = File('${core.home}/list.decision');
              await waitFor(file.existsSync);
              decision = (await file.readAsString()).trim();
              await waitFor(
                () => agents.gateway.terminals[address]!.labels.keys.every(
                  (key) => !key.startsWith('ruddr.ack.'),
                ),
              );
              labels =
                  (await core.hc(['get', address]))['labels']
                      as Map<String, Object?>;
            });

            test('then the chat showed the hook\'s request.', () {
              expect(
                (card.kind, card.tool, card.summary),
                (
                  ApprovalKind.hook,
                  'Bash',
                  'ls -la',
                ),
              );
            });

            test('then the answer is done, as Allow.', () {
              expect(
                (answer.outcome, answer.allow),
                (ApprovalOutcome.done, true),
              );
            });

            test('then the hook told Claude to allow it.', () {
              expect(jsonDecode(decision), {
                'hookSpecificOutput': {
                  'hookEventName': 'PermissionRequest',
                  'decision': {'behavior': 'allow'},
                },
              });
            });

            test(
              'then hc holds the agent in the renamed scope, with the chat it had and no label of the request left.',
              () {
                expect(labels, {
                  'app': 'ruddr',
                  'command.agent': 'claude',
                  'command.chat': '$chatId',
                });
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
