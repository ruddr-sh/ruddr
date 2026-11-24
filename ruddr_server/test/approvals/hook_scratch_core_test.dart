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

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// The real `PermissionRequest` hook from `hooks/claude-settings.json`, run
/// on a scratch core of the test's own where Claude's terminal is played
/// from its kit (S179; test/contract): its output byte for byte, its hook
/// run with the input it was given, where Claude ran it, and each answer
/// as Claude's probe gave it: `dart test -P hc`.
void main() {
  final player = Player(Kit.named('claude'));

  withServerpod(
    'The permission hook on a scratch core',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given a scratch core whose Claude is played from its recorded terminal, running the PermissionRequest hook from its settings,',
        () {
          late ScratchCore core;
          late AgentService agents;
          late ApprovalService approvals;
          late AgentView agent;
          late String recording;

          setUp(() async {
            core = await ScratchCore.start();
            addTearDown(core.stop);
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
          });

          /// Launches Claude, played from its terminal's recording
          /// [terminal], its hook giving up after [timeout] seconds, as
          /// that recording's probe ran it, and waits for it to rest.
          Future<void> launch(String terminal, {int? timeout}) async {
            recording = 'terminal/$terminal.jsonl';
            final bin = await Directory('${core.home}/bin').create();
            await player.terminalScript(bin.path, 'claude', recording);
            await File('${core.home}/.profile').writeAsString(
              'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n'
              '${timeout == null ? '' : 'export RUDDR_APPROVAL_TIMEOUT=$timeout\n'}',
            );
            agent = await agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: core.home),
            );
            await until(
              () => agents.agents[agent.id]?.status?.state == AgentState.idle,
            );
          }

          /// Types the recorded task into Claude, and waits for a card of
          /// [kind].
          Future<ApprovalRequest> ask({
            ApprovalKind kind = ApprovalKind.hook,
          }) async {
            await agents.send(agent.id, player.pasted(recording).single);
            ApprovalRequest? card() => agents.agents[agent.id]?.pendingApprovals
                .where((approval) => approval.kind == kind)
                .firstOrNull;
            await until(() => card() != null);
            return card()!;
          }

          /// What Claude's hook answered, once its turn ended, and the keys
          /// each of Claude's waits read.
          Future<({String decision, List<String> typed})> outcome() async {
            await until(
              () => agents.agents[agent.id]?.status?.state == AgentState.done,
            );
            return (
              decision: File('${core.home}/decision').readAsStringSync().trim(),
              typed: File('${core.home}/typed').readAsLinesSync(),
            );
          }

          Map<String, String> approvalLabels() => {
            for (final MapEntry(:key, :value)
                in agents.gateway.terminals[agent.id]!.labels.entries)
              if (key.startsWith('ruddr.ask.') ||
                  key.startsWith('ruddr.reply.') ||
                  key.startsWith('ruddr.ack.'))
                key: value,
          };

          group('when it asks to run touch notes.txt and you allow it,', () {
            late ApprovalRequest card;
            late ApprovalAnswer answer;
            late String decision;

            setUp(() async {
              await launch('allow');
              card = await ask();
              answer = await approvals.answer(card.id, allow: true);
              decision = (await outcome()).decision;
              await until(() => approvalLabels().isEmpty);
            });

            test('then its card named the tool and the command.', () {
              expect((card.tool, card.summary), ('Bash', 'touch notes.txt'));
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
              await launch('deny');
              final card = await ask();
              answer = await approvals.answer(card.id, allow: false);
              decision = (await outcome()).decision;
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
                await launch('deny_why');
                final card = await ask();
                answer = await approvals.answer(
                  card.id,
                  allow: false,
                  reason: 'Denied by your coordinator: Stay inside build/.',
                );
                decision = (await outcome()).decision;
                await until(() => approvalLabels().isEmpty);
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
            'when its hook gives up on touch later.txt and you allow Claude\'s own dialog,',
            () {
              late ApprovalRequest card;
              late int turn;
              late ApprovalAnswer answer;
              late ({String decision, List<String> typed}) told;

              setUp(() async {
                await launch('dialog', timeout: 1);
                card = await ask(kind: ApprovalKind.dialog);
                turn = agents.gateway.terminals[agent.id]!.turn;
                answer = await approvals.answer(card.id, allow: true);
                told = await outcome();
              });

              test(
                'then its card is the dialog at the turn hc reports, with the action hc names.',
                () {
                  expect(
                    (card.id, card.tool, card.summary),
                    ('dialog:${agent.id}:$turn', 'Bash', 'touch later.txt'),
                  );
                },
              );

              test('then the answer is done, as Allow.', () {
                expect(
                  (answer.outcome, answer.allow),
                  (ApprovalOutcome.done, true),
                );
              });

              test(
                'then the hook told Claude nothing, and its dialog read Enter.',
                () {
                  expect((told.decision, told.typed.last), ('', '0d'));
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
