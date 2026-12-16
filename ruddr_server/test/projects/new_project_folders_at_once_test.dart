import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../agents/support/found_world.dart';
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
        late FoundWorld world;

        setUp(() async {
          world = await FoundWorld.start(sessionBuilder);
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
        late FoundWorld world;

        setUp(() async {
          world = await FoundWorld.start(sessionBuilder);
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
      'Given sessions found in the repository "weather_app" and its worktree "forecast", in "sketchbook", and in "kestrel" and its clone "kestrel-copy", which stand as one, as "kestrel-copy", whose folder sorts first, New project\'s folders listed once, and git\'s answers to the next read held,',
      () {
        late FoundWorld world;
        late String forecast;
        late String kestrel;

        setUp(() async {
          world = await FoundWorld.start(sessionBuilder);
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
          kestrel = await world.session(
            '5126a000-0000-4a1a-8a1a-000000000024',
            'kestrel',
            hour: 8,
          );
          await gitOrigin(kestrel, 'https://github.com/example/kestrel.git');
          final clone = await gitClone(kestrel, name: 'kestrel-copy');
          await gitOrigin(clone, 'git@github.com:example/kestrel.git');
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
              'kestrel-copy',
            ]);
          },
        );

        test(
          'when a chat\'s start in "kestrel" makes its project, '
          'then the next listing, while git is held, leaves "kestrel-copy" out.',
          () async {
            await world.projects.projectFor(kestrel);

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
              'kestrel-copy',
            ]);
          },
        );
      },
    );

    group(
      'Given sessions found in "weather-copy", a clone of the repository "weather", which has none, both of one origin, and in "sketchbook", New project\'s folders listed once, and git\'s answers to the next read held,',
      () {
        late FoundWorld world;
        late String weather;

        setUp(() async {
          world = await FoundWorld.start(sessionBuilder);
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
