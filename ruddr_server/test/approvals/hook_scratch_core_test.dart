@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/approvals/approval_service.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:test/test.dart';

import '../hc/support/scratch_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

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
            await _installFakeClaude(core);
            agents = AgentService(
              gateway: HcGateway(
                socketPath: core.socketPath,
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
            await _waitFor(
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
            await _waitFor(() => card() != null);
            return card()!;
          }

          /// What the fake did with [name]'s request, once it finished the
          /// turn: the hook's output, or `dialog:` and the key it read.
          Future<String> outcome(String name) async {
            final file = File('${core.home}/$name.decision');
            await _waitFor(
              () =>
                  file.existsSync() &&
                  agents.agents[agent.id]?.status?.state == AgentState.done,
            );
            return (await file.readAsString()).trim();
          }

          Map<String, String> approvalLabels() => {
            for (final MapEntry(:key, :value)
                in agents.gateway.terminals[agent.id]!.labels.entries)
              if (key.startsWith('command.ask.') ||
                  key.startsWith('command.reply.') ||
                  key.startsWith('command.ack.'))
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
              await _waitFor(() => approvalLabels().isEmpty);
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

/// Waits until [condition] holds, for up to 30 s: hooks start `jq` and `hc`.
Future<void> _waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('the condition never held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// A stand-in for `claude` on [core]'s login shell's PATH. It reports
/// `idle` through OSC 7501, then for each line `<name> <timeout> <command>`
/// it reads, blocks on a permission for Bash on the command as Claude Code
/// does, runs the `PermissionRequest` hook its `--settings` names with that
/// request and `COMMAND_APPROVAL_TIMEOUT=<timeout>`, and keeps its output in
/// `$HOME/<name>.decision`. When the hook gives no decision it shows its own
/// dialog and reads one key, kept as `dialog:` and the key's hex.
Future<void> _installFakeClaude(ScratchCore core) async {
  final bin = await Directory('${core.home}/bin').create();
  await File('${core.home}/.profile').writeAsString(
    'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
  );
  final claude = File('${bin.path}/claude');
  await claude.writeAsString(r'''
#!/bin/sh
settings=""
while [ $# -gt 0 ]; do
  case "$1" in
    --settings) settings="$2"; shift 2 ;;
    *) shift ;;
  esac
done
hook=$(jq -r '.hooks.PermissionRequest[0].hooks[0].command' "$settings")
printf '\033]7501;state=idle\007'
while IFS= read -r line; do
  name=${line%% *}; rest=${line#* }
  wait=${rest%% *}; cmd=${rest#* }
  printf '\033]7501;state=working\007'
  msg=$(printf 'approve Bash: %s' "$cmd" | base64 | tr -d '\n')
  printf '\033]7501;state=blocked:kind=permission:msg=%s\007' "$msg"
  printf 'Bash command\n  %s\nDo you want to proceed?\n' "$cmd"
  decision=$(jq -cn --arg c "$cmd" '{tool_name: "Bash", tool_input: {command: $c}}' \
    | COMMAND_APPROVAL_TIMEOUT="$wait" sh -c "$hook")
  if [ -z "$decision" ]; then
    stty raw -echo
    key=$(dd bs=1 count=1 2>/dev/null | od -An -tx1 | tr -d ' \n')
    stty sane
    decision="dialog:$key"
  fi
  printf '%s\n' "$decision" > "$HOME/$name.decision"
  printf '\033]7501;state=working\007'
  sleep 0.2
  printf '\033]7501;state=done\007'
done
''');
  await Process.run('chmod', ['+x', claude.path]);
}
