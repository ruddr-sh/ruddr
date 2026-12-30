@Tags(['hc'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentMachine;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/subscriptions.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/server_gateway.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_agents.dart';

/// Launches through the real recipe, login shell included, on a scratch core
/// of the test's own, with each agent's CLI played from its kit's recorded
/// terminal (S183; test/contract), and a silent stand-in for one that hangs:
/// `dart test -P hc`.
void main() {
  final claude = Player(Kit.named('claude'));
  final codex = Player(Kit.named('codex'));
  const launch = 'terminal/launch.jsonl';

  withServerpod('Agents on scratch cores', (sessionBuilder, endpoints) {
    group(
      'Given a scratch core whose login shell finds Claude, played from its recorded launch,',
      () {
        late ScratchCore core;
        late AgentService agents;

        setUpAll(() async {
          (core, agents) = await scratchAgents(
            sessionBuilder,
            (core) => claude.onPath(core, 'claude', launch),
          );
        });
        group(
          'when Claude is launched with a model and a task with spaces and quotes and reports ready,',
          () {
            late AgentView launched;
            late AgentView ready;
            late List<String> arguments;
            late Map<String, String> labels;
            late String typed;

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
                    agents.agents[launched.id]?.status?.state ==
                    AgentState.idle,
              );
              ready = agents.agents[launched.id]!;
              await hcHolds(
                agents.gateway,
                address: launched.id,
                shows: (terminal) => terminal.labels.containsKey(
                  'ruddr.transcript',
                ),
              );
              labels = agents.gateway.terminals[launched.id]!.labels;
              arguments = Player.argsIn(core.home);
              typed = await _typedThroughItsTurn(
                agents,
                launched.id,
                core.home,
              );
            });

            test(
              'then the login shell found it on PATH and it got the recipe\'s arguments intact, with no task.',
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
              expect(
                'Say "hi there" and stop'.allMatches(typed).length,
                1,
                reason: typed,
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
              'then the SessionStart hook from its settings labelled the session, transcript and source Claude gave it, its transcript in the replay\'s home.',
              () {
                final given = claude.hookInput(launch, 'SessionStart');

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
                    'ruddr.session': given['session_id'],
                    'ruddr.transcript':
                        '${core.home}/${_name(given['transcript_path'])}',
                    'ruddr.source': given['source'],
                  },
                );
              },
            );

            test(
              'then the hook also left the session\'s own label with its path and source.',
              () {
                final given = claude.hookInput(launch, 'SessionStart');
                final session =
                    jsonDecode(labels['ruddr.s.${given['session_id']}']!)
                        as Map<String, Object?>;

                expect(
                  (session['path'], session['source'], session['at'] is int),
                  (
                    '${core.home}/${_name(given['transcript_path'])}',
                    given['source'],
                    true,
                  ),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a ready Claude agent on a fresh scratch core, played from its recorded launch,',
      () {
        late ScratchCore core;
        late AgentService agents;
        late AgentView launched;

        setUpAll(() async {
          (core, agents) = await scratchAgents(
            sessionBuilder,
            (core) => claude.onPath(core, 'claude', launch),
          );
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
          late String typed;

          setUpAll(() async {
            turnBefore = agents.gateway.terminals[launched.id]!.turn;
            await agents.sendToChat(launched.chatId, 'second line please');
            await hcHolds(
              agents.gateway,
              address: launched.id,
              shows: (terminal) =>
                  terminal.turn > turnBefore &&
                  agents.agents[launched.id]!.status?.state == AgentState.done,
            );
            typed = Player.typedIn(core.home);
            turnAfter = agents.gateway.terminals[launched.id]!.turn;
          });

          test('then the agent read it, once.', () {
            expect(
              'second line please'.allMatches(typed).length,
              1,
              reason: typed,
            );
          });

          test('then its turn went up as its status left working.', () {
            expect(turnAfter, greaterThan(turnBefore));
          });
        });
      },
    );

    group(
      'Given another ready Claude agent on a fresh scratch core, played from its recorded launch,',
      () {
        late AgentService agents;
        late AgentView launched;

        setUpAll(() async {
          final (core, service) = await scratchAgents(
            sessionBuilder,
            (core) => claude.onPath(core, 'claude', launch),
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
      },
    );

    group(
      'Given a scratch core whose login shell finds a silent Codex with 3 s to start,',
      () {
        late ScratchCore core;
        late AgentService agents;

        setUpAll(() async {
          (core, agents) = await scratchAgents(
            sessionBuilder,
            (core) => installSilentAgent(core, 'codex'),
            startLimit: const Duration(seconds: 3),
          );
        });

        group('when Codex is launched and reports nothing for 3 s,', () {
          late AgentStop? stopped;
          late bool live;

          setUpAll(() async {
            final launched = await agents.launch(
              LaunchRequest(kind: AgentKind.codex, cwd: core.home),
            );
            // A deadline far past the 3 s, so a loaded machine still meets it.
            await until(
              () => agents.stopOf(launched.chatId) != null,
              what: 'its start called',
            );
            stopped = agents.stopOf(launched.chatId);
            live = agents.gateway.terminals[launched.id]!.live;
          });

          test('then its chat stopped with no status.', () {
            expect(stopped, AgentStop.noStatus);
          });

          test('then it is still live in hc for you to look at.', () {
            expect(live, isTrue);
          });
        });
      },
    );

    group(
      'Given Claude, played from its recorded launch, at rest in a folder "atlas-fix-login" you removed, on a scratch core,',
      () {
        late AgentService agents;
        late AgentView launched;
        late Directory folder;

        setUp(() async {
          final ScratchCore core;
          (core, agents) = await scratchAgents(
            sessionBuilder,
            (core) => claude.onPath(core, 'claude', launch),
          );
          folder = Directory('${core.home}/atlas-fix-login');
          await folder.create();
          launched = await agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: folder.path),
          );
          await hcHolds(
            agents.gateway,
            address: launched.id,
            shows: (terminal) => terminal.labels.containsKey('ruddr.session'),
          );
          await until(
            () => agents.agents[launched.id]?.status?.state == AgentState.idle,
            what: 'Claude at rest',
          );
          await folder.delete(recursive: true);
        });

        test(
          'when it\'s started fresh, '
          'then it\'s refused, naming the folder, and its terminal runs on.',
          () async {
            await expectLater(
              agents.startFresh(launched.chatId),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'its folder is gone: ${folder.path}',
                ),
              ),
            );

            expect(agents.gateway.terminals[launched.id]!.live, isTrue);
          },
        );

        test(
          'when it\'s started fresh once the folder is back, '
          'then hc runs its new terminal.',
          () async {
            await folder.create();

            final fresh = await agents.startFresh(launched.chatId);

            expect(
              (
                fresh.id == launched.id,
                agents.gateway.terminals[fresh.id]!.live,
              ),
              (false, true),
            );
          },
        );
      },
    );

    group(
      'Given a scratch core whose login shell finds Codex, played from its recorded launch,',
      () {
        late ScratchCore core;
        late AgentService agents;

        setUpAll(() async {
          (core, agents) = await scratchAgents(
            sessionBuilder,
            (core) => codex.onPath(core, 'codex', launch),
          );
        });

        group(
          'when Codex is launched with a model and a task starting with a dash,',
          () {
            late List<String> arguments;
            late String typed;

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
                    agents.agents[launched.id]?.status?.state ==
                    AgentState.idle,
              );
              arguments = Player.argsIn(core.home);
              typed = await _typedThroughItsTurn(
                agents,
                launched.id,
                core.home,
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
              expect(
                r'--help "a b"; $(printf unsafe)'.allMatches(typed).length,
                1,
                reason: typed,
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A scratch core whose login shells find the agents [install] puts on
/// their PATH, and the agent service on it; with [subscriptions], Claude's
/// besides Main (S203), a chat on one launches with its token's file in
/// [credentials], and a new one starts on the one [startsOn] names; with
/// [projects], each chat joins its folder's (S837).
Future<(ScratchCore, AgentService)> scratchAgents(
  TestSessionBuilder sessionBuilder,
  Future<void> Function(ScratchCore core) install, {
  Duration startLimit = AgentMachine.noStatusAfter,
  Subscriptions? subscriptions,
  String? credentials,
  Future<int?> Function()? startsOn,
  ProjectService? projects,
}) async {
  final core = await ScratchCore.start();
  addTearDown(core.stop);
  await install(core);
  final agents = AgentService(
    gateway: serverGateway(core.socketPath),
    hooksDirectory: '${Directory.current.path}/hooks',
    withSession: <T>(action) => action(sessionBuilder.build()),
    startLimit: startLimit,
    credentials: credentials,
    projectOf: projects?.projectFor,
    projectHeld: projects?.projectHolding,
  );
  agents.subscriptions = subscriptions;
  if (startsOn != null) agents.startsOn = (_, {model}) => startsOn();
  await agents.start();
  addTearDown(agents.close);
  await until(() => agents.gateway.connected);
  return (core, agents);
}

/// What was typed into the played agent [agentId], in [home], once the
/// turn its task started ended: all the server typed for its launch, as
/// the agent's recording goes on only once it has read the whole task.
Future<String> _typedThroughItsTurn(
  AgentService agents,
  String agentId,
  String home,
) async {
  await hcHolds(
    agents.gateway,
    address: agentId,
    shows: (terminal) =>
        terminal.turn > 0 &&
        agents.agents[agentId]?.status?.state == AgentState.done,
    what: 'the end of the turn its task started',
  );
  return Player.typedIn(home);
}

/// The name of the file at [path].
String _name(Object? path) => '$path'.split('/').last;
