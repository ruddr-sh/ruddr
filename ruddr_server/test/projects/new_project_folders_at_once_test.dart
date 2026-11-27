import 'dart:async';

import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/projects/repositories.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../agents/support/fake_proc.dart';
import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// New project's folders come at once (S126; agents.md, They come at
/// once): a listing answers with what the last read found, while it reads
/// them again in the background, one read at a time, whose folders replace
/// them as it ends; before the first read ends, a listing waits for it; and
/// a project made leaves its repository's folder out at once. The
/// transcripts are made up, in scratch homes, and git's answers to the
/// listings are held while the test says.
void main() {
  withServerpod('New project\'s folders at once', (sessionBuilder, _) {
    group(
      'Given sessions found in the repositories "weather_app" and "sketchbook", and New project\'s folders never read, their first read, as the server starts, held on git,',
      () {
        late _World world;

        setUp(() async {
          world = await _World.start(sessionBuilder);
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000001',
            'weather_app',
            hour: 9,
          );
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000002',
            'sketchbook',
            hour: 8,
          );
          world.git.hold();
          world.found.readFolders().ignore();
        });

        test(
          'when New project\'s folders are listed and git then answers, '
          'then they answer only after that, with "weather_app" and "sketchbook".',
          () async {
            List<String>? answered;
            final listing = world.found.folders().then(
              (folders) => answered = _names(folders),
            );
            await world.git.asked;
            final beforeGit = answered;
            world.git.release();
            await listing;

            expect(
              [beforeGit, answered],
              [
                null,
                ['weather_app', 'sketchbook'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given sessions found in the repositories "weather_app" and "sketchbook", New project\'s folders listed once, a session found in the repository "radar" since, written last, and git\'s answers to the next read held,',
      () {
        late _World world;

        setUp(() async {
          world = await _World.start(sessionBuilder);
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000011',
            'weather_app',
            hour: 9,
          );
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000012',
            'sketchbook',
            hour: 8,
          );
          await world.found.folders();
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000013',
            'radar',
            hour: 10,
          );
          world.git.hold();
        });

        test(
          'when New project\'s folders are listed again, '
          'then they answer while git is held, with the last answer, "weather_app" and "sketchbook".',
          () async {
            final folders = await world.found.folders();

            expect(_names(folders), ['weather_app', 'sketchbook']);
          },
        );

        test(
          'when New project\'s folders are listed again, git answers, and the read that listing started ends, '
          'then the next listing answers "radar" first, then "weather_app" and "sketchbook".',
          () async {
            await world.found.folders();
            world.git.release();
            await world.found.readFolders();

            expect(_names(await world.found.folders()), [
              'radar',
              'weather_app',
              'sketchbook',
            ]);
          },
        );
      },
    );

    group(
      'Given sessions found in the repository "weather_app" and its worktree "forecast", in "sketchbook", and in "herdr" and its clone "herdr-copy", which stand as one, as "herdr-copy", whose folder sorts first, New project\'s folders listed once, and git\'s answers to the next read held,',
      () {
        late _World world;
        late String forecast;
        late String herdr;

        setUp(() async {
          world = await _World.start(sessionBuilder);
          final weather = await world.session(
            '5126a000-0000-4a1a-8a1a-000000000021',
            'weather_app',
            hour: 11,
          );
          forecast = await Worktrees(
            environment: scratchGit,
          ).add(weather, 'forecast');
          await world.homes.claudeSession(
            '5126a000-0000-4a1a-8a1a-000000000022',
            cwd: forecast,
            at: DateTime.utc(2026, 11, 19, 10),
          );
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000023',
            'sketchbook',
            hour: 9,
          );
          herdr = await world.session(
            '5126a000-0000-4a1a-8a1a-000000000024',
            'herdr',
            hour: 8,
          );
          await gitOrigin(herdr, 'https://github.com/example/herdr.git');
          final clone = await gitClone(herdr, name: 'herdr-copy');
          await gitOrigin(clone, 'git@github.com:example/herdr.git');
          await world.homes.claudeSession(
            '5126a000-0000-4a1a-8a1a-000000000025',
            cwd: clone,
            at: DateTime.utc(2026, 11, 19, 7),
          );
          await world.found.folders();
          world.git.hold();
        });

        test(
          'when New project makes a project of the worktree "forecast", '
          'then the next listing, while git is held, leaves "weather_app" out.',
          () async {
            await world.projects.make(forecast, name: 'Forecast');

            expect(_names(await world.found.folders()), [
              'sketchbook',
              'herdr-copy',
            ]);
          },
        );

        test(
          'when a chat\'s start in "herdr" makes its project, '
          'then the next listing, while git is held, leaves "herdr-copy" out.',
          () async {
            await world.projects.projectFor(herdr);

            expect(_names(await world.found.folders()), [
              'weather_app',
              'sketchbook',
            ]);
          },
        );

        test(
          'when New project\'s folders are listed again, New project makes a project of "sketchbook" while that listing\'s read is held, and git then answers, '
          'then the listing after that read ends still leaves "sketchbook" out.',
          () async {
            await world.found.folders();
            await world.git.asked;
            await world.projects.make(
              world.folder('sketchbook'),
              name: 'Sketches',
            );
            world.git.release();
            await world.found.readFolders();

            expect(_names(await world.found.folders()), [
              'weather_app',
              'herdr-copy',
            ]);
          },
        );
      },
    );

    group(
      'Given sessions found in "weather-copy", a clone of the repository "weather", which has none, both of one origin, and in "sketchbook", New project\'s folders listed once, and git\'s answers to the next read held,',
      () {
        late _World world;
        late String weather;

        setUp(() async {
          world = await _World.start(sessionBuilder);
          weather = await gitRepository(name: 'weather');
          await gitOrigin(weather, 'https://github.com/example/weather.git');
          final clone = await gitClone(weather, name: 'weather-copy');
          await gitOrigin(clone, 'git@github.com:example/weather.git');
          await world.homes.claudeSession(
            '5126a000-0000-4a1a-8a1a-000000000031',
            cwd: clone,
            at: DateTime.utc(2026, 11, 19, 10),
          );
          await world.session(
            '5126a000-0000-4a1a-8a1a-000000000032',
            'sketchbook',
            hour: 9,
          );
          await world.found.folders();
          world.git.hold();
        });

        test(
          'when New project makes a project of "weather", '
          'then the next listing, while git is held, leaves "weather-copy" out.',
          () async {
            await world.projects.make(weather, name: 'Weather');

            expect(_names(await world.found.folders()), ['sketchbook']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [folders]' names, in their order.
List<String> _names(List<ProjectFolder> folders) => [
  for (final folder in folders) folder.name,
];

/// The scratch homes, the projects, the chats, and the found sessions,
/// whose git answers can be held.
final class _World {
  _World._(this.homes, this.projects, this.git, this.found);

  static Future<_World> start(TestSessionBuilder sessionBuilder) async {
    final proc = await FakeProc.create();
    final homes = await OutsideHomes.create();
    final outside = OutsideSessions(
      homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
      procRoot: proc.root,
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
    final git = _HeldGit(projects.repositories);
    final found = FoundAgents(
      agents: chats.agents,
      outside: outside,
      projects: projects,
      repositories: git,
    );
    // Before the folders and the chats go: the reads that run end.
    addTearDown(() async {
      git.release();
      await found.readFolders().catchError((Object _) {});
    });
    return _World._(homes, projects, git, found);
  }

  final OutsideHomes homes;
  final ProjectService projects;
  final _HeldGit git;
  final FoundAgents found;
  final _folders = <String, String>{};

  /// A new git repository named [name], with a Claude session [id] in it
  /// written at [hour] on 2026-11-19; its folder.
  Future<String> session(String id, String name, {required int hour}) async {
    final folder = _folders[name] = await gitRepository(name: name);
    await homes.claudeSession(
      id,
      cwd: folder,
      at: DateTime.utc(2026, 11, 19, hour),
    );
    return folder;
  }

  /// The folder of the repository [session] made named [name].
  String folder(String name) => _folders[name]!;
}

/// What git says of the found sessions' folders, as [Repositories] reads
/// it, its answers on remotes waiting while the test holds them: a read
/// asks for the remotes of the repositories of no project once it knows
/// which have one, and ends after.
final class _HeldGit implements Repositories {
  _HeldGit(this._git);

  final Repositories _git;
  Completer<void>? _held;
  var _asked = Completer<void>();

  /// Holds every answer on remotes from now on, until [release].
  void hold() {
    _held ??= Completer<void>();
    _asked = Completer<void>();
  }

  /// When a read first asked for remotes since [hold].
  Future<void> get asked => _asked.future;

  /// Lets every answer held go, and those after it.
  void release() {
    _held?.complete();
    _held = null;
  }

  @override
  String get git => _git.git;

  @override
  Map<String, String>? get environment => _git.environment;

  @override
  Future<Repository?> of(String folder) => _git.of(folder);

  @override
  Future<Set<String>> remotesOf(String folder) async {
    if (_held case final held?) {
      if (!_asked.isCompleted) _asked.complete();
      await held.future;
    }
    return _git.remotesOf(folder);
  }

  @override
  Future<String?> gitHubOf(String folder) => _git.gitHubOf(folder);
}
