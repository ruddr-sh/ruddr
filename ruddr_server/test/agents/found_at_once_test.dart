import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import '../support/scratch_files.dart' show takeAway;
import '../team/support/team_support.dart';
import 'support/found_world.dart';
import '../support/sessions.dart';

/// Bring in's list comes at once (S174): a look, `agents.found` or
/// `agents.watchFound`, answers with what the last read found, while it
/// reads the list again in the background, one read at a time, whose list
/// replaces it as it ends, and the watch tells it; before the first read
/// ends, a look waits for it; a session that starts coming in leaves it at
/// once. A read asks git of each folder once. The transcripts are made up,
/// in scratch homes, and git's answers on remotes are held while the test
/// says.
void main() {
  withServerpod('Bring in\'s list at once', (sessionBuilder, endpoints) {
    group(
      'Given sessions found in the repositories "weather_app" and "sketchbook", served by the endpoints, and Bring in\'s list never read, its first read, as the server starts, held on git,',
      () {
        late FoundWorld world;

        setUp(() async {
          world = await FoundWorld.start(sessionBuilder);
          RuddrServices.found = world.found;
          addTearDown(() => RuddrServices.found = null);
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000001',
            'weather_app',
            hour: 9,
          );
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000002',
            'sketchbook',
            hour: 8,
          );
          world.git.hold();
          world.found.readFound().ignore();
        });

        test(
          'when Bring in looks and git then answers, '
          'then the look answers only after that, with "weather_app" and "sketchbook".',
          () async {
            List<String>? answered;
            final look = endpoints.agents
                .found(asOwner(sessionBuilder))
                .then((found) => answered = _names(found));
            await world.git.asked;
            await pumpEventQueue();
            final beforeGit = answered;
            world.git.release();
            await look;

            expect(
              [beforeGit, answered],
              [
                null,
                ['weather_app', 'sketchbook'],
              ],
            );
          },
        );

        test(
          'when Bring in watches its list and git then answers, '
          'then the watch\'s first event comes only after that, a snapshot of "weather_app" and "sketchbook".',
          () async {
            final told = <FoundEvent>[];
            final watch = endpoints.agents
                .watchFound(asOwner(sessionBuilder))
                .listen(told.add);
            addTearDown(watch.cancel);
            await world.git.asked;
            await pumpEventQueue();
            final beforeGit = told.length;
            world.git.release();
            await until(() => told.isNotEmpty);

            expect(
              (beforeGit, _line(told.first)),
              (0, 'snapshot: weather_app, sketchbook'),
            );
          },
        );
      },
    );

    group(
      'Given sessions found in the repositories "weather_app" and "sketchbook", served by the endpoints, Bring in\'s list read once, a session found in the repository "radar" since, written last, and git\'s answers to the next read held,',
      () {
        late FoundWorld world;

        setUp(() async {
          world = await FoundWorld.start(sessionBuilder);
          RuddrServices.found = world.found;
          addTearDown(() => RuddrServices.found = null);
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000011',
            'weather_app',
            hour: 9,
          );
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000012',
            'sketchbook',
            hour: 8,
          );
          await world.found.list();
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000013',
            'radar',
            hour: 10,
          );
          world.git.hold();
        });

        group(
          'when Bring in looks, the read that look starts reaches git, git answers, and Bring in looks again once that read ended,',
          () {
            late List<FoundRepository> first;
            late List<FoundRepository> again;

            setUp(() async {
              first = await endpoints.agents.found(asOwner(sessionBuilder));
              await world.git.asked.timeout(hangAfter);
              world.git.release();
              await world.found.readFound();
              again = await endpoints.agents.found(asOwner(sessionBuilder));
            });

            test(
              'then the first look answers, while git is held, with the last list, "weather_app" and "sketchbook".',
              () {
                expect(_names(first), ['weather_app', 'sketchbook']);
              },
            );

            test(
              'then the look after it answers with what that read found, "radar" first, then "weather_app" and "sketchbook".',
              () {
                expect(_names(again), ['radar', 'weather_app', 'sketchbook']);
              },
            );
          },
        );

        group(
          'when Bring in watches its list, and git answers once the watch\'s snapshot came,',
          () {
            final told = <FoundEvent>[];

            setUp(() async {
              told.clear();
              final watch = endpoints.agents
                  .watchFound(asOwner(sessionBuilder))
                  .listen(told.add);
              addTearDown(watch.cancel);
              await until(() => told.isNotEmpty);
              world.git.release();
              await until(() => told.length == 3);
            });

            test(
              'then the snapshot is the last list, "weather_app" and "sketchbook".',
              () {
                expect(_line(told.first), 'snapshot: weather_app, sketchbook');
              },
            );

            test(
              'then the read the watch started tells, with no second look, "radar" first, then "weather_app" and "sketchbook".',
              () {
                expect(
                  _line(told[1]),
                  'changed: radar, weather_app, sketchbook',
                );
              },
            );

            test('then the watch tells last that its read ended.', () {
              expect(_line(told.last), 'read');
            });
          },
        );
      },
    );

    group(
      'Given sessions found in the repositories "weather_app" and "sketchbook", served by the endpoints, Bring in\'s list read once and watched, and git\'s answers to the next read held,',
      () {
        late FoundWorld world;
        final told = <FoundEvent>[];

        setUpAll(() async {
          world = await FoundWorld.start(sessionBuilder);
          RuddrServices.found = world.found;
          addTearDown(() => RuddrServices.found = null);
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000021',
            'weather_app',
            hour: 9,
          );
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000022',
            'sketchbook',
            hour: 8,
          );
          await world.found.list();
          world.git.hold();
          final watch = endpoints.agents
              .watchFound(asOwner(sessionBuilder))
              .listen(told.add);
          addTearDown(watch.cancel);
          await until(() => told.isNotEmpty);
          await world.git.asked.timeout(hangAfter);
        });

        group(
          'when the session in "weather_app" is brought in while the watch\'s read waits on git, Bring in looks, and git then answers that read,',
          () {
            late List<FoundRepository> looked;
            late List<FoundRepository> afterRead;

            setUpAll(() async {
              await world.chats.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: world.folder('weather_app'),
                  session: '5174a000-0000-4a1a-8a1a-000000000021',
                ),
              );
              looked = await endpoints.agents.found(asOwner(sessionBuilder));
              world.git.release();
              await until(
                () => told.any((event) => event.kind == FoundEventKind.read),
              );
              afterRead = await world.found.list();
            });

            test(
              'then the look, before git answered, leaves it out: "sketchbook" alone.',
              () {
                expect(_names(looked), ['sketchbook']);
              },
            );

            test(
              'then the watch tells it left at once, and nothing more but that its read ended.',
              () {
                expect(
                  [for (final event in told) _line(event)],
                  [
                    'snapshot: weather_app, sketchbook',
                    'changed: sketchbook',
                    'read',
                  ],
                );
              },
            );

            test(
              'then the list that read ended with leaves it out: "sketchbook" alone.',
              () {
                expect(_names(afterRead), ['sketchbook']);
              },
            );
          },
        );
      },
    );

    group(
      'Given sessions found in two folders of the repository "weather_app", its own and its "forecast" folder, and one in "sketchbook", through a git that notes each call,',
      () {
        late FoundWorld world;
        late File calls;

        setUp(() async {
          final git = await _notingGit();
          calls = git.calls;
          world = await FoundWorld.start(sessionBuilder, git: git.path);
          final weather = await world.session(
            '5174a000-0000-4a1a-8a1a-000000000031',
            'weather_app',
            hour: 9,
          );
          final forecast = await Directory('$weather/forecast').create();
          await world.homes.claudeSession(
            '5174a000-0000-4a1a-8a1a-000000000032',
            cwd: forecast.path,
            at: DateTime.utc(2026, 11, 19, 10),
          );
          await world.session(
            '5174a000-0000-4a1a-8a1a-000000000033',
            'sketchbook',
            hour: 8,
          );
          await gitOrigin(
            world.folder('sketchbook'),
            'https://github.com/example/sketchbook.git',
          );
        });

        test(
          'when Bring in\'s list is read, '
          'then git is asked of each folder once, and of the remotes of each repository once.',
          () async {
            await calls.writeAsString('');
            await world.found.readFound();

            final weather = world.folder('weather_app');
            final sketchbook = world.folder('sketchbook');
            // Those of this scenario's folders: the database holds other
            // scenarios' projects, which the server reads too.
            final asked = <String, int>{};
            for (final call in await calls.readAsLines()) {
              if (!call.startsWith(weather) && !call.startsWith(sketchbook)) {
                continue;
              }
              asked[call] = (asked[call] ?? 0) + 1;
            }
            expect(asked, {
              '$weather rev-parse': 1,
              '$weather/forecast rev-parse': 1,
              '$sketchbook rev-parse': 1,
              '$weather config': 1,
              '$sketchbook config': 1,
            });
          },
        );
      },
    );

    group(
      'Given a project of the repository "weather_app" and its clone "weather-copy", both of one origin, each with a session, through a git that notes each call,',
      () {
        late FoundWorld world;
        late File calls;

        setUp(() async {
          final git = await _notingGit();
          calls = git.calls;
          world = await FoundWorld.start(sessionBuilder, git: git.path);
          final weather = await world.session(
            '5174a000-0000-4a1a-8a1a-000000000041',
            'weather_app',
            hour: 9,
          );
          await gitOrigin(weather, 'https://github.com/example/weather.git');
          await world.projects.projectFor(weather);
          final clone = await gitClone(weather, name: 'weather-copy');
          await gitOrigin(clone, 'git@github.com:example/weather.git');
          await world.homes.claudeSession(
            '5174a000-0000-4a1a-8a1a-000000000042',
            cwd: clone,
            at: DateTime.utc(2026, 11, 19, 10),
          );
        });

        test(
          'when Bring in\'s list is read, '
          'then git is asked of the project\'s remotes once.',
          () async {
            await calls.writeAsString('');
            await world.found.readFound();

            final weather = world.folder('weather_app');
            expect(
              (await calls.readAsLines()).where(
                (call) => call == '$weather config',
              ),
              ['$weather config'],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [event] as a line: its kind, then its repositories' names, in their
/// order, when it has some.
String _line(FoundEvent event) => switch (event.repositories) {
  final repositories? =>
    '${event.kind.name}: ${_names(repositories).join(', ')}',
  null => event.kind.name,
};

/// [repositories]' names, in their order.
List<String> _names(List<FoundRepository> repositories) => [
  for (final repository in repositories) repository.name,
];

/// A git that notes each call's folder and command in [calls], a line
/// each, then runs git with it.
Future<({String path, File calls})> _notingGit() async {
  final folder = await Directory.systemTemp.createTemp('git.');
  addTearDown(() => takeAway(folder));
  final calls = File('${folder.path}/calls');
  final git = writeExecutable(
    '${folder.path}/git',
    '#!/bin/sh\n'
        'printf \'%s %s\\n\' "\$2" "\$3" >> \'${calls.path}\'\n'
        'exec git "\$@"\n',
  );
  return (path: git.path, calls: calls);
}
