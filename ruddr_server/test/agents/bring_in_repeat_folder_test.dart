import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

/// A repeat bring-in names the chat's folder and kind (SPEC §8.5): one
/// naming another folder, or another kind, is refused as a session whose
/// transcript isn't in that folder is, whether the hold is live or stuck.
void main() {
  withServerpod(
    'A repeat bring-in naming another folder or kind',
    (
      sessionBuilder,
      _,
    ) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '0b0e5d9c-1717-4b1b-8b1b-${'${++sessions}'.padLeft(12, '0')}';

      /// The services on a new fake core, reading scratch homes. While
      /// [_World.loseNextRun] is set, hc takes the next `terminal.run`
      /// without answering it: a launch's answer lost.
      Future<_World> start() async {
        final homes = await OutsideHomes.create();
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core, outside: homes.sessions);
        final normal = core.onCall;
        final world = _World(homes, core, terminals);
        core.onCall = (method, params) {
          if (method == 'terminal.run' && world.loseNextRun) {
            world.loseNextRun = false;
            world.lostRun = Map.of(params);
            return FakeHcCore.noReply;
          }
          return normal(method, params);
        };
        world.agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
            minBackoff: const Duration(milliseconds: 10),
            maxBackoff: const Duration(milliseconds: 40),
          ),
          hooksDirectory: '/srv/ruddr/hooks',
          withSession: <T>(action) => action(sessionBuilder.build()),
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ),
          runTimeout: world.answer.delay,
          startLimit: world.wait.delay,
        );
        addTearDown(world.agents.close);
        await world.agents.start();
        await until(() => world.agents.gateway.connected);
        return world;
      }

      group('Given a Claude session brought in, its agent running, '
          'and another folder,', () {
        late _World world;
        late String folder;
        late String elsewhere;
        late String session;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('held-live');
          elsewhere = await world.homes.folder('elsewhere-live');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          await world.homes.claudeRuns(session);
          final agent = (await world.agents.bringIn(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder,
              session: session,
              stop: true,
            ),
          )).agent;
          await until(() => world.agents.agents.containsKey(agent.id));
        });

        test(
          'when it is brought in again naming the other folder, '
          'then it is refused as no such session there, and nothing launches.',
          () async {
            final runs = world.runs;

            final again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: elsewhere,
                  session: session,
                ),
              ),
            );

            expect(again, _noSession(session, elsewhere));
            expect(world.runs, runs);
          },
        );

        test(
          'when it is brought in again as a Codex session, '
          'then it is refused as no such session there, and nothing launches.',
          () async {
            final runs = world.runs;

            final again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: session,
                ),
              ),
            );

            expect(again, _noSession(session, folder));
            expect(world.runs, runs);
          },
        );
      });

      group('Given a Claude session whose launch hc took and never answered, '
          'its chat ended waiting for its terminal, '
          'and another folder,', () {
        late _World world;
        late String folder;
        late String elsewhere;
        late String session;

        setUpAll(() async {
          world = await start();
          folder = await world.homes.folder('held-stuck');
          elsewhere = await world.homes.folder('elsewhere-stuck');
          session = newSession();
          await world.homes.claudeSession(session, cwd: folder);
          await world.homes.claudeRuns(session);
          world.loseNextRun = true;
          final launching = world.wait.run(
            () => world.answer.run(
              () => _outcome(
                world.agents.bringIn(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    stop: true,
                  ),
                ),
              ),
            ),
          );
          await until(() => world.lostRun != null);
          world.answer.fire();
          await launching;
          await until(() => world.wait.pending);
          world.wait.fire();
          final chatId = int.parse(
            (world.lostRun!['labels'] as Map)['ruddr.chat'] as String,
          );
          await until(() => world.agents.rowOf(chatId)?.endedAt != null);
        });

        test(
          'when it is brought in again naming the other folder, '
          'then it is refused as no such session there, and nothing launches.',
          () async {
            final runs = world.runs;

            final again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: elsewhere,
                  session: session,
                ),
              ),
            );

            expect(again, _noSession(session, elsewhere));
            expect(world.runs, runs);
          },
        );

        test(
          'when it is brought in again as a Codex session, '
          'then it is refused as no such session there, and nothing launches.',
          () async {
            final runs = world.runs;

            final again = await _outcome(
              world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: folder,
                  session: session,
                ),
              ),
            );

            expect(again, _noSession(session, folder));
            expect(world.runs, runs);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The refusal of a session whose transcript isn't in [folder].
Matcher _noSession(String session, String folder) => isA<AgentException>()
    .having((error) => error.kind, 'kind', AgentErrorKind.notFound)
    .having(
      (error) => error.message,
      'message',
      'no session $session in $folder',
    );

/// A server's agents on a fake core, with scratch homes.
final class _World {
  _World(this.homes, this.core, this.terminals);

  final OutsideHomes homes;
  final FakeHcCore core;
  final FakeTerminals terminals;
  late final AgentService agents;

  /// The launch's wait for hc's answer, and then for its terminal.
  final answer = TimerGate(const Duration(hours: 1));
  final wait = TimerGate(const Duration(hours: 2));

  /// Whether hc takes the next `terminal.run` without answering it, and
  /// what that run asked.
  var loseNextRun = false;
  Map<String, Object?>? lostRun;

  /// How many times hc was asked to run a terminal.
  int get runs => core.calls.where((call) => call.$1 == 'terminal.run').length;
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
