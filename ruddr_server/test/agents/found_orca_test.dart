import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/fake_orca.dart';
import 'support/fake_proc.dart';
import 'support/found_look.dart';
import 'support/outside_homes.dart';

/// Your sessions kept in Orca's worktrees, for Bring in (S123): one that
/// doesn't run says Orca too, by the worktree's name, as Orca keeps it;
/// only in a linked worktree, as a main one is its repository's own
/// folder, where any tool runs; and one that runs is placed as before.
/// Orca's worktrees are as last read, and a listing never waits on its
/// CLI. The transcripts are made up, in scratch homes, the processes in a
/// scratch `/proc`, and Orca's CLI is a stand-in.
void main() {
  withServerpod('Sessions kept in Orca', (sessionBuilder, _) {
    group(
      'Given weather_app, whose linked worktree radar Orca keeps, with a session in radar and one in weather_app\'s own folder, which Orca lists as its main worktree, neither running, and Orca\'s worktrees read,',
      () {
        const resting = '5123a000-0000-4a1a-8a1a-000000000001';
        const atHome = '5123a000-0000-4a1a-8a1a-000000000002';
        late FoundAgents found;

        setUpAll(() async {
          final world = await _World.start(
            sessionBuilder,
            repository: 'weather_app',
            worktree: 'radar',
          );
          await world.homes.claudeSession(
            resting,
            cwd: world.radar,
            firstMessage: 'Draw the radar layer',
            at: DateTime.utc(2026, 11, 18, 9),
          );
          await world.homes.claudeSession(
            atHome,
            cwd: world.weather,
            firstMessage: 'Why the forecast lags',
            at: DateTime.utc(2026, 11, 18, 8),
          );

          final orca = await fakeOrca(
            [(path: world.radar, name: 'radar')],
            mains: [(path: world.weather, name: 'weather_app')],
          );
          found = world.found(orca);
          await found.readWorktrees();
        });

        group('when they are listed,', () {
          late Map<String, FoundAgent> agents;

          setUpAll(() async {
            agents = {
              for (final repository in await found.look())
                for (final agent in repository.agents) agent.session: agent,
            };
          });

          test(
            'then the one in radar says Orca, by the worktree\'s name.',
            () {
              final agent = agents[resting]!;
              expect(
                (agent.state, agent.place, agent.placeName),
                (SessionState.notRunning, FoundPlace.orca, 'radar'),
              );
            },
          );

          test('then the one in weather_app\'s own folder says no place.', () {
            final agent = agents[atHome]!;
            expect(
              (agent.state, agent.place, agent.placeName),
              (SessionState.notRunning, null, null),
            );
          });
        });
      },
    );

    group(
      'Given a session not running in weather_app\'s linked worktree radar, and Orca\'s worktrees never read, so that a listing reads them,',
      () {
        late _CountedWorktrees worktrees;
        late FoundAgents found;

        setUpAll(() async {
          final world = await _World.start(
            sessionBuilder,
            repository: 'weather_app',
            worktree: 'radar',
          );
          await world.homes.claudeSession(
            '5123a000-0000-4a1a-8a1a-000000000006',
            cwd: world.radar,
            firstMessage: 'Draw the radar layer',
            at: DateTime.utc(2026, 11, 18, 9),
          );
          worktrees = _CountedWorktrees();
          found = world.foundReading(worktrees);
        });

        test(
          'when New project\'s folders are listed, '
          'then Orca\'s worktrees aren\'t read.',
          () async {
            await found.folders();

            expect(worktrees.reads, 0);
          },
        );
      },
    );

    group(
      'Given a session running in a terminal of yours in weather_app\'s linked worktree radar, which Orca keeps, and Orca\'s worktrees read,',
      () {
        const working = '5123a000-0000-4a1a-8a1a-000000000003';
        late FoundAgents found;

        setUpAll(() async {
          final world = await _World.start(
            sessionBuilder,
            repository: 'weather_app',
            worktree: 'radar',
          );
          await world.homes.claudeSession(
            working,
            cwd: world.radar,
            firstMessage: 'Cache the radar tiles',
            at: DateTime.utc(2026, 11, 18, 10),
          );
          await world.proc.process(5201, start: '3201');
          await world.homes.record(
            5201,
            sessionId: working,
            procStart: '3201',
            status: 'idle',
          );

          found = world.found(
            await fakeOrca([(path: world.radar, name: 'radar')]),
          );
          await found.readWorktrees();
        });

        test(
          'when it is listed, '
          'then it says Orca, by the worktree\'s name, as before.',
          () async {
            final agent = (await found.look()).single.agents.single;

            expect(
              (agent.state, agent.place, agent.placeName),
              (SessionState.runningIdle, FoundPlace.orca, 'radar'),
            );
          },
        );
      },
    );

    group(
      'Given a session not running in weather_app\'s linked worktree radar, which Orca keeps, and the server started, its read of Orca\'s worktrees still running,',
      () {
        const resting = '5123a000-0000-4a1a-8a1a-000000000004';
        late FoundAgents found;

        setUpAll(() async {
          final world = await _World.start(
            sessionBuilder,
            repository: 'weather_app',
            worktree: 'radar',
          );
          await world.homes.claudeSession(
            resting,
            cwd: world.radar,
            firstMessage: 'Draw the radar layer',
            at: DateTime.utc(2026, 11, 18, 9),
          );
          final orca = await gatedOrca([(path: world.radar, name: 'radar')]);
          found = world.found(orca.orca);
          final reading = found.readWorktrees();
          addTearDown(() async {
            await orca.open();
            await reading;
          });
        });

        test(
          'when it is listed, '
          'then it is listed at once, with no place.',
          () async {
            final agent = (await found.look()).single.agents.single;

            expect(
              (agent.state, agent.place, agent.placeName),
              (SessionState.notRunning, null, null),
            );
          },
        );
      },
    );

    group(
      'Given a session not running in weather_app\'s linked worktree radar, which Orca keeps, and a listing that answered while the server\'s read of Orca\'s worktrees still ran,',
      () {
        const resting = '5123a000-0000-4a1a-8a1a-000000000005';
        late OrcaGate orca;
        late Future<void> reading;
        late FoundAgents found;

        setUpAll(() async {
          final world = await _World.start(
            sessionBuilder,
            repository: 'weather_app',
            worktree: 'radar',
          );
          await world.homes.claudeSession(
            resting,
            cwd: world.radar,
            firstMessage: 'Draw the radar layer',
            at: DateTime.utc(2026, 11, 18, 9),
          );
          orca = await gatedOrca([(path: world.radar, name: 'radar')]);
          found = world.found(orca.orca);
          reading = found.readWorktrees();
          await found.look();
        });

        test(
          'when that read ends and Bring in\'s list is read again, '
          'then it is listed as Orca\'s, by the worktree\'s name.',
          () async {
            await orca.open();
            await reading;
            await found.readFound();
            final agent = (await found.look()).single.agents.single;

            expect(
              (agent.state, agent.place, agent.placeName),
              (SessionState.notRunning, FoundPlace.orca, 'radar'),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// A scratch world for found sessions: Claude's and Codex's homes, a
/// `/proc`, a chat world, and a [repository] with its linked [worktree].
final class _World {
  _World._(
    this.homes,
    this.proc,
    this.outside,
    this.projects,
    this.chats,
    this.weather,
    this.radar,
  );

  static Future<_World> start(
    TestSessionBuilder sessionBuilder, {
    required String repository,
    required String worktree,
  }) async {
    final proc = await FakeProc.create();
    final homes = await OutsideHomes.create();
    final outside = OutsideSessions(
      homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
      system: proc.reader,
    );
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      environment: scratchGit,
    );
    final chats = await ChatWorld.start(
      sessionBuilder,
      projects: projects,
      outside: outside,
    );
    final weather = await gitRepository(name: repository);
    final radar = await Worktrees(
      environment: scratchGit,
    ).add(weather, worktree);
    return _World._(homes, proc, outside, projects, chats, weather, radar);
  }

  final OutsideHomes homes;
  final FakeProc proc;
  final OutsideSessions outside;
  final ProjectService projects;
  final ChatWorld chats;
  final String weather;
  final String radar;

  /// The found sessions, with Orca's CLI at [orca], given long enough that
  /// no read here times out.
  FoundAgents found(String orca) => foundReading(
    OrcaWorktrees(orca: orca, timeout: const Duration(minutes: 1)),
  );

  /// The found sessions, reading Orca's worktrees through [worktrees].
  FoundAgents foundReading(OrcaWorktrees worktrees) => FoundAgents(
    agents: chats.agents,
    outside: outside,
    projects: projects,
    orca: worktrees,
  );
}

/// Orca's worktrees as a test reads them: none, each read counted as it's
/// asked, so one a listing asks shows at once, with no CLI to wait for.
final class _CountedWorktrees implements OrcaWorktrees {
  var reads = 0;

  @override
  String get orca => 'orca';

  @override
  Map<String, String>? get environment => null;

  @override
  Duration get timeout => const Duration(minutes: 1);

  @override
  Future<Map<String, String>?> list() async {
    reads++;
    return const {};
  }
}
