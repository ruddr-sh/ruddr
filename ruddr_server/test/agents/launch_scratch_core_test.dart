@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_agents.dart';

/// Launches through the real recipe, login shell included, on a scratch core
/// of the test's own, with fake agents: `dart test -P hc`.
void main() {
  withServerpod('Agents on scratch cores', (sessionBuilder, endpoints) {
    group('Given a scratch core whose login shell finds a fake Claude,', () {
      late ScratchCore core;
      late AgentService agents;

      setUpAll(() async {
        (core, agents) = await scratchAgents(sessionBuilder, talking: 'claude');
      });
      group(
        'when Claude is launched with a model and a task with spaces and quotes and reports ready,',
        () {
          late AgentView launched;
          late AgentView ready;
          late List<String> arguments;
          late Map<String, String> labels;
          late String screen;

          setUpAll(() async {
            launched = await agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: core.home,
                model: 'haiku',
                task: 'Say "hi there" and stop',
              ),
            );
            await until(
              () =>
                  agents.agents[launched.id]?.status?.state == AgentState.idle,
            );
            ready = agents.agents[launched.id]!;
            await until(
              () =>
                  agents.gateway.terminals[launched.id]?.labels.containsKey(
                    'ruddr.transcript',
                  ) ??
                  false,
            );
            labels = agents.gateway.terminals[launched.id]!.labels;
            final recorded = await File(
              '${core.home}/claude.args',
            ).readAsString();
            arguments = recorded.split('\x00')..removeLast();
            screen = await _screenOnce(
              agents,
              launched.id,
              'got: Say "hi there" and stop',
            );
          });

          test(
            'then the login shell found the fake on PATH and it got the recipe\'s arguments intact, with no task.',
            () {
              expect(arguments, [
                '--settings',
                '${Directory.current.path}/hooks/claude-settings.json',
                '--plugin-dir',
                '${Directory.current.path}/hooks/plugin',
                '--plugin-dir',
                '${Directory.current.path}/hooks/quiet',
                '--model',
                'haiku',
              ]);
            },
          );

          test('then the task was typed in once, after it was ready.', () {
            expect(screen, contains('got: Say "hi there" and stop'));
            expect(
              'got: '.allMatches(screen).length,
              1,
              reason: screen,
            );
          });

          test('then the fleet shows it ready and not stopped.', () {
            expect(
              (ready.status!.state, ready.stopped),
              (
                AgentState.idle,
                null,
              ),
            );
          });

          test(
            'then the SessionStart hook from its settings labelled its session, transcript and source.',
            () {
              expect(
                {
                  for (final key in [
                    'ruddr.session',
                    'ruddr.transcript',
                    'ruddr.source',
                  ])
                    key: labels[key],
                },
                {
                  'ruddr.session': 's-1',
                  'ruddr.transcript': '${core.home}/s-1.jsonl',
                  'ruddr.source': 'startup',
                },
              );
            },
          );

          test(
            'then the hook also left the session\'s own label with its path and source.',
            () {
              final session =
                  jsonDecode(labels['ruddr.s.s-1']!) as Map<String, Object?>;

              expect(
                (session['path'], session['source'], session['at'] is int),
                (
                  '${core.home}/s-1.jsonl',
                  'startup',
                  true,
                ),
              );
            },
          );
        },
      );
    });

    group('Given a ready Claude agent on a fresh scratch core,', () {
      late AgentService agents;
      late AgentView launched;

      setUpAll(() async {
        final (core, service) = await scratchAgents(
          sessionBuilder,
          talking: 'claude',
        );
        agents = service;
        launched = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: core.home),
        );
        await until(
          () => agents.agents[launched.id]?.status?.state == AgentState.idle,
        );
      });

      group('when a message is sent,', () {
        late int turnBefore;
        late int turnAfter;
        late String screen;

        setUpAll(() async {
          turnBefore = agents.gateway.terminals[launched.id]!.turn;
          await agents.send(launched.id, 'second line please');
          await until(
            () =>
                agents.gateway.terminals[launched.id]!.turn > turnBefore &&
                agents.agents[launched.id]!.status?.state == AgentState.done,
          );
          screen = (await agents.gateway.read(launched.id, lines: 0)).text;
          turnAfter = agents.gateway.terminals[launched.id]!.turn;
        });

        test('then the agent read it on its screen.', () {
          expect(screen, contains('got: second line please'));
        });

        test('then its turn went up as its status left working.', () {
          expect(turnAfter, greaterThan(turnBefore));
        });
      });
    });

    group('Given another ready Claude agent on a fresh scratch core,', () {
      late AgentService agents;
      late AgentView launched;

      setUpAll(() async {
        final (core, service) = await scratchAgents(
          sessionBuilder,
          talking: 'claude',
        );
        agents = service;
        launched = await agents.launch(
          LaunchRequest(kind: AgentKind.claude, cwd: core.home),
        );
        await until(
          () => agents.agents[launched.id]?.status?.state == AgentState.idle,
        );
      });

      test(
        'when it is stopped, '
        'then hc no longer has its terminal.',
        () async {
          await agents.stop(launched.id);
          await until(() => !agents.agents.containsKey(launched.id));
          Object? afterStop;
          try {
            await agents.gateway.get(launched.id);
          } on Exception catch (error) {
            afterStop = error;
          }

          expect(
            afterStop,
            isA<HcException>().having((e) => e.kind, 'kind', 'not_found'),
          );
        },
      );
    });

    group(
      'Given a scratch core whose login shell finds a silent Codex with 3 s to start,',
      () {
        late ScratchCore core;
        late AgentService agents;

        setUpAll(() async {
          (core, agents) = await scratchAgents(
            sessionBuilder,
            talking: 'claude',
            silent: 'codex',
            attentionAfter: const Duration(seconds: 3),
          );
        });

        group('when Codex is launched and reports nothing for 3 s,', () {
          late AgentView stopped;
          late String launchedId;
          late bool live;

          setUpAll(() async {
            // The fleet event that says so, watched before the launch; a
            // deadline far past the 3 s, so a loaded machine still meets it.
            final noStatus = agents
                .watchFleet()
                .firstWhere(
                  (event) => event.agent?.stopped == AgentStop.noStatus,
                )
                .timeout(const Duration(seconds: 60));
            final launched = await agents.launch(
              LaunchRequest(kind: AgentKind.codex, cwd: core.home),
            );
            launchedId = launched.id;
            stopped = (await noStatus).agent!;
            live = agents.gateway.terminals[launched.id]!.live;
          });

          test('then the fleet shows it stopped with no status.', () {
            expect(
              (stopped.id, stopped.stopped),
              (launchedId, AgentStop.noStatus),
            );
          });

          test('then it is still live in hc for you to look at.', () {
            expect(live, isTrue);
          });
        });
      },
    );

    group('Given a scratch core whose login shell finds a fake Codex,', () {
      late ScratchCore core;
      late AgentService agents;

      setUpAll(() async {
        (core, agents) = await scratchAgents(sessionBuilder, talking: 'codex');
      });

      group(
        'when Codex is launched with a model and a task starting with a dash,',
        () {
          late List<String> arguments;
          late String screen;

          setUpAll(() async {
            final launched = await agents.launch(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: core.home,
                model: 'gpt-6-luna',
                task: r'--help "a b"; $(printf unsafe)',
              ),
            );
            await until(
              () =>
                  agents.agents[launched.id]?.status?.state == AgentState.idle,
            );
            final recorded = await File(
              '${core.home}/codex.args',
            ).readAsString();
            arguments = recorded.split('\x00')..removeLast();
            screen = await _screenOnce(
              agents,
              launched.id,
              r'got: --help "a b"; $(printf unsafe)',
            );
          });

          test('then its argv holds only the launch flags.', () {
            expect(arguments, [
              '--no-daemon',
              '-c',
              'check_for_update_on_startup=false',
              '-m',
              'gpt-6-luna',
            ]);
          });

          test('then the whole task is typed once after readiness.', () {
            expect(screen, contains(r'got: --help "a b"; $(printf unsafe)'));
            expect('got: '.allMatches(screen).length, 1, reason: screen);
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

Future<(ScratchCore, AgentService)> scratchAgents(
  TestSessionBuilder sessionBuilder, {
  required String talking,
  String? silent,
  Duration attentionAfter = const Duration(seconds: 20),
}) async {
  final core = await ScratchCore.start();
  addTearDown(core.stop);
  await installFakeAgents(core, talking: talking, silent: silent);
  final agents = AgentService(
    gateway: HcGateway(
      socketPath: core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
      minBackoff: const Duration(milliseconds: 50),
      maxBackoff: const Duration(milliseconds: 500),
    ),
    hooksDirectory: '${Directory.current.path}/hooks',
    withSession: <T>(action) => action(sessionBuilder.build()),
    attentionAfter: attentionAfter,
  );
  await agents.start();
  addTearDown(agents.close);
  await until(() => agents.gateway.connected);
  return (core, agents);
}

/// [agentId]'s screen once it shows [text], or after 30 s.
Future<String> _screenOnce(
  AgentService agents,
  String agentId,
  String text,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  var screen = (await agents.screen(agentId)).text;
  while (!screen.contains(text) && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 100));
    screen = (await agents.screen(agentId)).text;
  }
  return screen;
}
