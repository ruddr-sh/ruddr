import 'dart:io';

import 'package:ruddr_server/src/languages/language_server.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';

/// Files at an editor's speed (S148; review/p1): a file asked of stays open
/// in its language's server, so a second definition sends no open and
/// waits for no analysis; it's given its file's text as that changes, with
/// no call; a worktree keeps its 20 latest open, closing the least
/// recently asked; a call is asked of the text its server holds, never
/// of an older one still there; and a file shown again after its
/// worktree's quiet, after its server was stopped for another worktree's,
/// or after its server's process ended on its own, is opened again.
/// Through Files' endpoint, sled served by the tests' fake server.
void main() {
  withServerpod('Files\' open files', (sessionBuilder, endpoints) {
    /// lib/sled.sled: "brake" calls "slow", which returns 1.
    const sled =
        'fn brake(speed) {\n'
        '  return slow(speed)\n'
        '}\n'
        'fn slow(grip) {\n'
        '  return 1\n'
        '}\n';

    /// lib/sled.sled with HOLD in "slow".
    const heldSled =
        'fn brake(speed) {\n'
        '  return slow(speed)\n'
        '}\n'
        'fn slow(grip) {\n'
        '  let held = HOLD\n'
        '}\n';

    /// A Files world on Files' endpoint, its language sled, served by the
    /// fake server writing its lines to [log], with [analyzes] and
    /// [analysisGate] when given, each document it closes too with
    /// [logCloses], holding a document's tokens as [tokensHeld] says when
    /// given, its servers made by [serve] when given; and app, its commit
    /// on main holding [files], in a chat's project. Returns the world, app
    /// and its project.
    Future<(FilesWorld, String, int)> filesOn(
      String log, {
      required Map<String, String> files,
      Duration? analyzes,
      String? analysisGate,
      bool logCloses = false,
      ({String text, String gate})? tokensHeld,
      LanguageServer Function(Language language, List<String> folders)? serve,
    }) async {
      final world = await FilesWorld.start(
        sessionBuilder,
        serve: serve,
        languages: Languages([
          sledLanguage(
            log,
            analyzes: analyzes,
            analysisGate: analysisGate,
            logCloses: logCloses,
            tokensHeld: tokensHeld,
          ),
        ]),
      );
      RuddrServices.files = world.files;
      addTearDown(() => RuddrServices.files = null);
      final app = await gitRepository();
      await commitChanges(
        app,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-20T08:00:00Z',
        files: files,
      );
      return (world, app, world.projectOf(await world.chatIn(app)));
    }

    /// The versions of the document at [uri] that the fake server's [log]
    /// says it was opened or given.
    List<String> versionsOf(String log, String uri) => [
      for (final line in serverLines(log))
        if (line.startsWith('open ') && line.split(' ')[2] == uri)
          line.split(' ')[3],
    ];

    group(
      'Given app, its lib/sled.sled, sled served by the fake server, which analyzes each document it opens until the gate is there, the gate there, '
      'and the definition of "slow" on line 2 of lib/sled.sled asked once,',
      () {
        late String log;
        late String gate;
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          await File(gate).writeAsString('');
          (_, app, projectId) = await filesOn(
            log,
            files: {'lib/sled.sled': sled},
            analyzes: const Duration(milliseconds: 50),
            analysisGate: gate,
          );
          await endpoints.files.definition(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
            2,
            10,
          );
        });

        group('when the gate is taken away and the definition is asked again,', () {
          late List<(String, int, int, int, String)> places;

          setUpAll(() async {
            await File(gate).delete();
            places = [
              for (final place in await endpoints.files.definition(
                sessionBuilder,
                projectId,
                app,
                'lib/sled.sled',
                2,
                10,
              ))
                (
                  place.path,
                  place.line,
                  place.start,
                  place.length,
                  place.text,
                ),
            ];
          });

          test(
            'then it\'s line 4 of that file, where "slow" is named, answered with no analysis waited for.',
            () {
              expect(places, [('lib/sled.sled', 4, 3, 4, 'fn slow(grip) {')]);
            },
          );

          test(
            'then its server opened lib/sled.sled once: the second definition asked it as it was open.',
            () {
              expect(
                versionsOf(log, Uri.file('$app/lib/sled.sled').toString()),
                ['1'],
              );
            },
          );
        });
      },
    );

    group(
      'Given app, its lib/sled.sled, sled served by the fake server, and the definition of "slow" on its line 2 asked once,',
      () {
        late String log;
        late String app;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          final int projectId;
          (_, app, projectId) = await filesOn(
            log,
            files: {'lib/sled.sled': sled},
          );
          await endpoints.files.definition(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
            2,
            10,
          );
        });

        group(
          'when lib/sled.sled is written anew, "slow" named "slide" there,',
          () {
            late String uri;

            setUpAll(() async {
              uri = Uri.file('$app/lib/sled.sled').toString();
              await File(
                '$app/lib/sled.sled',
              ).writeAsString(sled.replaceAll('slow', 'slide'));
              await until(() => versionsOf(log, uri).length == 2);
            });

            test(
              'then its server is given its new text, as its version 2, with no call asked of it.',
              () {
                expect(versionsOf(log, uri), ['1', '2']);
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its files lib/s1.sled to lib/s21.sled, each "fn brake(speed) {", sled served by the fake server, which writes each document it closes,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          (_, app, projectId) = await filesOn(
            log,
            files: {
              for (var number = 1; number <= 21; number++)
                'lib/s$number.sled': 'fn brake(speed) {\n  return 1\n}\n',
            },
            logCloses: true,
          );
        });

        group(
          'when the app hovers "brake" in each, from lib/s1.sled to lib/s21.sled, one after the other,',
          () {
            late List<String> closed;

            setUpAll(() async {
              for (var number = 1; number <= 21; number++) {
                await endpoints.files.hover(
                  sessionBuilder,
                  projectId,
                  app,
                  'lib/s$number.sled',
                  1,
                  4,
                );
              }
              List<String> closes() => [
                for (final line in serverLines(log))
                  if (line.startsWith('close ')) line.split(' ')[2],
              ];
              await until(() => closes().isNotEmpty);
              closed = closes();
            });

            test(
              'then its server closes lib/s1.sled alone, the least recently asked: it keeps the 20 latest open.',
              () {
                expect(closed, [Uri.file('$app/lib/s1.sled').toString()]);
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its lib/sled.sled, "slow" holding HOLD, sled served by the fake server, which holds the tokens of a text holding HOLD until the gate is there, '
      'and lib/sled.sled read, its tokens held,',
      () {
        late String log;
        late String gate;
        late String app;
        late int projectId;
        late NotedServers servers;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          gate = '${scratch.path}/gate';
          servers = NotedServers();
          (_, app, projectId) = await filesOn(
            log,
            files: {'lib/sled.sled': heldSled},
            tokensHeld: (text: 'HOLD', gate: gate),
            serve: servers.serve,
          );
          await endpoints.files.file(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
          );
          await until(
            () => serverLines(
              log,
            ).any((line) => line.startsWith('held tokens ')),
          );
        });

        group(
          'when "slow" is named "slide" there, the file read again, its server given that reading, '
          'the definition of "slide" on line 2 asked while the gate isn\'t there, its server given that too, and the gate there after,',
          () {
            late List<(String, int, int, int, String)> places;

            setUpAll(() async {
              final uri = Uri.file('$app/lib/sled.sled').toString();
              bool reading(({String call, String uri}) given) =>
                  given == (call: 'reading', uri: uri);
              await File(
                '$app/lib/sled.sled',
              ).writeAsString(heldSled.replaceAll('slow', 'slide'));
              await endpoints.files.file(
                sessionBuilder,
                projectId,
                app,
                'lib/sled.sled',
              );
              await until(() => servers.given.where(reading).length == 2);
              final before = servers.given.length;
              final defining = endpoints.files.definition(
                sessionBuilder,
                projectId,
                app,
                'lib/sled.sled',
                2,
                10,
              );
              await until(
                () => servers.given
                    .skip(before)
                    .any(
                      (given) =>
                          reading(given) ||
                          given == (call: 'definition', uri: uri),
                    ),
              );
              await File(gate).writeAsString('');
              places = [
                for (final place in await defining)
                  (
                    place.path,
                    place.line,
                    place.start,
                    place.length,
                    place.text,
                  ),
              ];
            });

            test(
              'then it\'s line 4, where "slide" is named, whole: asked of the new text, never of the old one its server still held.',
              () {
                expect(places, [
                  ('lib/sled.sled', 4, 3, 5, 'fn slide(grip) {'),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its lib/sled.sled read with its tokens, sled served by the fake server, and its worktree\'s quiet run out, which stopped that server,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          final FilesWorld world;
          (world, app, projectId) = await filesOn(
            log,
            files: {'lib/sled.sled': sled},
          );
          final file = await endpoints.files.file(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
          );
          await endpoints.files.tokens(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
            file.hash!,
          );
          // Files' quiet, then its server's (S161).
          world.timers.fireAll();
          world.serverTimers.fireAll();
          await until(
            () => serverLines(log).any((line) => line.startsWith('exit ')),
          );
        });

        group('when the app reads lib/sled.sled again,', () {
          late List<Object> opened;

          setUpAll(() async {
            final uri = Uri.file('$app/lib/sled.sled').toString();
            int starts() => serverLines(
              log,
            ).where((line) => line.startsWith('start ')).length;
            await endpoints.files.file(
              sessionBuilder,
              projectId,
              app,
              'lib/sled.sled',
            );
            await until(
              () => starts() == 2 && versionsOf(log, uri).length == 2,
            );
            opened = [starts(), versionsOf(log, uri)];
          });

          test(
            'then a server starts for it again, and it\'s opened there, though its tokens were kept: it stays open while it\'s shown.',
            () {
              expect(opened, [
                2,
                ['1', '1'],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given app, its lib/sled.sled read with its tokens, sled served by the fake server, whose process then ended on its own,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          late LanguageServer server;
          (_, app, projectId) = await filesOn(
            log,
            files: {'lib/sled.sled': sled},
            serve: (language, folders) => server = LspLanguageServer(
              language,
              root: folders.first,
              folders: folders.sublist(1),
            ),
          );
          final file = await endpoints.files.file(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
          );
          await endpoints.files.tokens(
            sessionBuilder,
            projectId,
            app,
            'lib/sled.sled',
            file.hash!,
          );
          // The fake server this scenario started, by its own process.
          Process.killPid(server.pid!, ProcessSignal.sigterm);
          await until(() => server.pid == null);
        });

        group('when the app shows lib/sled.sled again,', () {
          late List<Object> opened;

          setUpAll(() async {
            final uri = Uri.file('$app/lib/sled.sled').toString();
            int starts() => serverLines(
              log,
            ).where((line) => line.startsWith('start ')).length;
            await endpoints.files.file(
              sessionBuilder,
              projectId,
              app,
              'lib/sled.sled',
            );
            await until(
              () => starts() == 2 && versionsOf(log, uri).length == 2,
            );
            opened = [starts(), versionsOf(log, uri)];
          });

          test(
            'then a server starts for it again, and it\'s opened there, though its tokens were kept: it stays open while it\'s shown.',
            () {
              expect(opened, [
                2,
                ['1', '1'],
              ]);
            },
          );
        });
      },
    );

    group(
      'Given app and its worktrees one, two, three and four beside it, lib/sled.sled read with its tokens in each, app\'s first, sled served by the fake server, '
      'so that app\'s server was stopped, four run at most, the pool the reviews\' too,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          final scratch = await Directory.systemTemp.createTemp('sled.');
          addTearDown(() => scratch.delete(recursive: true));
          log = '${scratch.path}/server.log';
          (_, app, projectId) = await filesOn(
            log,
            files: {'lib/sled.sled': sled},
          );
          final worktrees = [app];
          for (final branch in ['one', 'two', 'three', 'four']) {
            final path = '${Directory(app).parent.path}/$branch';
            await gitIn(app, ['worktree', 'add', '-q', '-b', branch, path]);
            worktrees.add(path);
          }
          for (final worktree in worktrees) {
            final file = await endpoints.files.file(
              sessionBuilder,
              projectId,
              worktree,
              'lib/sled.sled',
            );
            await endpoints.files.tokens(
              sessionBuilder,
              projectId,
              worktree,
              'lib/sled.sled',
              file.hash!,
            );
          }
          await until(
            () => serverLines(log).any((line) => line.startsWith('exit ')),
          );
        });

        group('when the app shows app\'s lib/sled.sled again,', () {
          late List<Object> opened;

          setUpAll(() async {
            final uri = Uri.file('$app/lib/sled.sled').toString();
            int starts() => serverLines(
              log,
            ).where((line) => line.startsWith('start ')).length;
            await endpoints.files.file(
              sessionBuilder,
              projectId,
              app,
              'lib/sled.sled',
            );
            await until(
              () => starts() == 6 && versionsOf(log, uri).length == 2,
            );
            opened = [starts(), versionsOf(log, uri)];
          });

          test(
            'then a sixth server starts, and it\'s opened there: its tokens kept, it stays open while it\'s shown.',
            () {
              expect(opened, [
                6,
                ['1', '1'],
              ]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
