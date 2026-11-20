@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_claude.dart';

/// The real `PermissionRequest` hook from `hooks/claude-settings.json`, run
/// by a fake Claude on a scratch core of the test's own: `dart test -P hc`.
void main() {
  withServerpod(
    'The permission hook on a scratch core',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given a Claude agent on a scratch core whose fake runs the PermissionRequest hook from its settings,',
        () {
          late ScratchCore core;
          late AgentService agents;
          late ApprovalService approvals;
          late AgentView agent;

          setUp(() async {
            core = await ScratchCore.start();
            addTearDown(core.stop);
            await installFakeClaude(core);
            agents = AgentService(
              gateway: HcGateway(
                socketPath: core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
                minBackoff: const Duration(milliseconds: 50),
                maxBackoff: const Duration(milliseconds: 500),
              ),
              hooksDirectory: '${Directory.current.path}/hooks',
              withSession: <T>(action) => action(sessionBuilder.build()),
            );
            approvals = ApprovalService(agents: agents);
            approvals.start();
            await agents.start();
            addTearDown(() async {
              await approvals.close();
              await agents.close();
            });
            await until(() => agents.gateway.connected);
            agent = await agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: core.home),
            );
            await waitFor(
              () => agents.agents[agent.id]?.status?.state == AgentState.idle,
            );
          });

          /// Has the fake ask for [command] as [name], its hook giving up
          /// after [timeout] seconds, and waits for a card of [kind].
          Future<ApprovalRequest> ask(
            String name,
            String command, {
            int timeout = 3500,
            ApprovalKind kind = ApprovalKind.hook,
          }) async {
            await agents.send(agent.id, '$name $timeout $command');
            ApprovalRequest? card() => agents.agents[agent.id]?.pendingApprovals
                .where((approval) => approval.kind == kind)
                .firstOrNull;
            await waitFor(() => card() != null);
            return card()!;
          }

          /// What the fake did with [name]'s request, once it finished the
          /// turn: the hook's output, or `dialog:` and the key it read.
          Future<String> outcome(String name) async {
            final file = File('${core.home}/$name.decision');
            await waitFor(
              () =>
                  file.existsSync() &&
                  agents.agents[agent.id]?.status?.state == AgentState.done,
            );
            return (await file.readAsString()).trim();
          }

          Map<String, String> approvalLabels() => {
            for (final MapEntry(:key, :value)
                in agents.gateway.terminals[agent.id]!.labels.entries)
              if (key.startsWith('ruddr.ask.') ||
                  key.startsWith('ruddr.reply.') ||
                  key.startsWith('ruddr.ack.'))
                key: value,
          };

          group('when it asks to run ls -la and you allow it,', () {
            late ApprovalRequest card;
            late ApprovalAnswer answer;
            late String decision;

            setUp(() async {
              card = await ask('list', 'ls -la');
              answer = await approvals.answer(card.id, allow: true);
              decision = await outcome('list');
              await waitFor(() => approvalLabels().isEmpty);
            });

            test('then its card named the tool and the command.', () {
              expect((card.tool, card.summary), ('Bash', 'ls -la'));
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

            test('then no approval label is left in hc.', () {
              expect(approvalLabels(), isEmpty);
            });
          });

          group('when it asks to run rm -rf build and you deny it,', () {
            late ApprovalAnswer answer;
            late String decision;

            setUp(() async {
              final card = await ask('remove', 'rm -rf build');
              answer = await approvals.answer(card.id, allow: false);
              decision = await outcome('remove');
            });

            test('then the answer is done, as Deny.', () {
              expect(
                (answer.outcome, answer.allow),
                (ApprovalOutcome.done, false),
              );
            });

            test('then the hook told Claude it was denied from the chat.', () {
              expect(jsonDecode(decision), {
                'hookSpecificOutput': {
                  'hookEventName': 'PermissionRequest',
                  'decision': {
                    'behavior': 'deny',
                    'message': 'Denied from the chat',
                  },
                },
              });
            });
          });

          group(
            'when it asks to run rm -rf dist and its coordinator denies it with "Stay inside build/.",',
            () {
              late ApprovalAnswer answer;
              late String decision;
              late Map<String, String> left;

              setUp(() async {
                final card = await ask('dist', 'rm -rf dist');
                answer = await approvals.answer(
                  card.id,
                  allow: false,
                  reason: 'Denied by your coordinator: Stay inside build/.',
                );
                decision = await outcome('dist');
                await waitFor(() => approvalLabels().isEmpty);
                left = {
                  for (final MapEntry(:key, :value)
                      in agents.gateway.terminals[agent.id]!.labels.entries)
                    if (key.startsWith('ruddr.why.')) key: value,
                };
              });

              test('then the answer is done, as Deny.', () {
                expect(
                  (answer.outcome, answer.allow),
                  (ApprovalOutcome.done, false),
                );
              });

              test('then the hook told Claude the coordinator\'s reason.', () {
                expect(jsonDecode(decision), {
                  'hookSpecificOutput': {
                    'hookEventName': 'PermissionRequest',
                    'decision': {
                      'behavior': 'deny',
                      'message':
                          'Denied by your coordinator: Stay inside build/.',
                    },
                  },
                });
              });

              test('then no reason label is left in hc.', () {
                expect(left, isEmpty);
              });
            },
          );

          group(
            'when its hook gives up on cat notes.txt and you allow Claude\'s own dialog,',
            () {
              late ApprovalRequest card;
              late int turn;
              late ApprovalAnswer answer;
              late String decision;

              setUp(() async {
                card = await ask(
                  'read',
                  'cat notes.txt',
                  timeout: 1,
                  kind: ApprovalKind.dialog,
                );
                turn = agents.gateway.terminals[agent.id]!.turn;
                answer = await approvals.answer(card.id, allow: true);
                decision = await outcome('read');
              });

              test(
                'then its card is the dialog at the turn hc reports, with the action hc names.',
                () {
                  expect(
                    (card.id, card.tool, card.summary),
                    ('dialog:${agent.id}:$turn', 'Bash', 'cat notes.txt'),
                  );
                },
              );

              test('then the answer is done, as Allow.', () {
                expect(
                  (answer.outcome, answer.allow),
                  (ApprovalOutcome.done, true),
                );
              });

              test('then the dialog read Enter.', () {
                expect(decision, 'dialog:0d');
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
