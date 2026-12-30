import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../chats/support/compaction_world.dart'
    show claudePermissionMode, claudeReply;
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// Bringing a session in takes what that session ran with (S48; machine.md,
/// S48's rule and answers), read once its process stopped, just before its
/// resume: the model, effort and permission mode its transcript's last
/// reply or turn context names, Claude's effort else from its stopped
/// process's command line. What the bring-in names wins.
void main() {
  withServerpod(
    'A session brought in, with its own choices',
    (builder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '0b0e5d9c-4848-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

      /// The agents on a new fake core, reading [homes].
      Future<(AgentService, FakeHcCore)> start(OutsideHomes homes) async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        FakeTerminals(core, outside: homes.sessions);
        final agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          ),
          hooksDirectory: '/srv/ruddr/hooks',
          withSession: <T>(action) => action(builder.build()),
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ),
          sessionPoll: const Duration(milliseconds: 20),
        );
        addTearDown(agents.close);
        await agents.start();
        await until(() => agents.gateway.connected);
        return (agents, core);
      }

      /// The argv of the run hc was asked for, from its first choice on.
      List<String> choicesRun(FakeHcCore core, String first) {
        final argv =
            (core.calls
                        .firstWhere((call) => call.$1 == 'terminal.run')
                        .$2['argv']
                    as List)
                .cast<String>();
        return argv.sublist(argv.indexOf(first));
      }

      group(
        'Given a Claude session that runs nowhere, whose reply asked for claude-haiku-4-5 at high, '
        'answered by claude-haiku-4-5-20251001, in permission mode acceptEdits,',
        () {
          late OutsideHomes homes;
          late String folder;
          late String session;

          setUp(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('choices');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              model: 'claude-haiku-4-5-20251001',
              requestedModel: 'claude-haiku-4-5',
              effort: 'high',
              permissionMode: 'acceptEdits',
            );
          });

          test(
            'when it is brought in naming no model or effort, and you resume it, '
            'then hc runs Claude on its claude-haiku-4-5 at high, in permission mode acceptEdits, resuming it.',
            () async {
              final (agents, core) = await start(homes);
              final brought = await agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                ),
              );
              await agents.resume(brought.agent.chatId);

              expect(choicesRun(core, '--model'), [
                '--model',
                'claude-haiku-4-5',
                '--effort',
                'high',
                '--permission-mode',
                'acceptEdits',
                '--resume',
                session,
              ]);
            },
          );

          test(
            'when it is brought in naming opus at max, and you resume it, '
            'then hc runs Claude on opus at max, in its permission mode acceptEdits, resuming it.',
            () async {
              final (agents, core) = await start(homes);
              final brought = await agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                  model: 'opus',
                  effort: 'max',
                ),
              );
              await agents.resume(brought.agent.chatId);

              expect(choicesRun(core, '--model'), [
                '--model',
                'opus',
                '--effort',
                'max',
                '--permission-mode',
                'acceptEdits',
                '--resume',
                session,
              ]);
            },
          );
        },
      );

      group(
        'Given a Claude session that runs idle outside the app in a process launched with --effort max, '
        'whose reply asked for claude-haiku-5-5 and names no effort,',
        () {
          late OutsideHomes homes;
          late String folder;
          late String session;
          late OutsideProcess outside;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('running');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              model: 'claude-haiku-5-5',
              requestedModel: 'claude-haiku-5-5',
            );
            outside = await OutsideProcess.start(
              arguments: ['--effort', 'max'],
            );
            await homes.record(
              outside.pid,
              sessionId: session,
              procStart: outside.procStart,
            );
          });

          test(
            'when it is brought in with stop, '
            'then hc runs Claude on claude-haiku-5-5 at its process\'s max, resuming it.',
            () async {
              final (agents, core) = await start(homes);
              await agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                  stop: true,
                ),
              );

              expect(choicesRun(core, '--model'), [
                '--model',
                'claude-haiku-5-5',
                '--effort',
                'max',
                '--resume',
                session,
              ]);
            },
          );
        },
      );

      group(
        'Given an outside Claude session whose transcript names haiku at low in default mode and flushes sonnet at high in plan mode as its process stops,',
        () {
          late OutsideHomes homes;
          late String folder;
          late String session;
          late AgentService agents;
          late FakeHcCore core;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('final-choices');
            session = newSession();
            final path = await homes.claudeSession(
              session,
              cwd: folder,
              model: 'claude-haiku-5-5',
              effort: 'low',
              permissionMode: 'default',
            );
            final outside = await OutsideProcess.start(
              arguments: ['--effort', 'max'],
              appendOnTerm: (
                path: path,
                text: [
                  claudeReply(
                    'flushed-reply',
                    'Ready.',
                    DateTime.utc(2026, 11, 10),
                    tokens: 40000,
                    requestedModel: 'claude-sonnet-5-5',
                    effort: 'high',
                  ),
                  claudePermissionMode('plan'),
                  '',
                ].join('\n'),
              ),
            );
            await homes.record(
              outside.pid,
              sessionId: session,
              procStart: outside.procStart,
            );
            (agents, core) = await start(homes);
          });

          group('when it is brought in with stop and no explicit choices,', () {
            late List<String> argv;

            setUpAll(() async {
              await agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: folder,
                  session: session,
                  stop: true,
                ),
              );
              argv = choicesRun(core, '--model');
            });

            test(
              'then its resume uses the final transcript choices over the old reply and command line.',
              () {
                expect(argv, [
                  '--model',
                  'claude-sonnet-5-5',
                  '--effort',
                  'high',
                  '--permission-mode',
                  'plan',
                  '--resume',
                  session,
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a Codex rollout whose turn ran gpt-6-luna at medium on on-request,',
        () {
          late OutsideHomes homes;
          late String folder;
          late String thread;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            folder = await homes.folder('codex');
            thread = newSession();
            await homes.codexRollout(
              thread,
              cwd: folder,
              turn: (
                model: 'gpt-6-luna',
                effort: 'medium',
                approvalPolicy: 'on-request',
              ),
            );
          });

          test(
            'when it is brought in naming no model or effort, and you resume it, '
            'then hc runs Codex on gpt-6-luna at medium, on on-request, resuming it in its folder.',
            () async {
              final (agents, core) = await start(homes);
              final brought = await agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: thread,
                ),
              );
              await agents.resume(brought.agent.chatId);

              expect(choicesRun(core, '-m'), [
                '-m',
                'gpt-6-luna',
                '-c',
                'model_reasoning_effort=medium',
                '-a',
                'on-request',
                '-C',
                folder,
                'resume',
                thread,
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
