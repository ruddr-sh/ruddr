import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// Files at an editor's speed (S148; review/p1): a file's text comes at
/// once, with its hash, its tokens after it, by that hash, none for a hash
/// that's no longer its text's, as asked or once they came; and a
/// worktree's whole tree comes in one stream, whole again as a file
/// comes, into an empty folder too, one made since, or one of ignored
/// files alone, or as git starts tracking one.
/// Through Files' endpoint, sled served by the tests' fake server.
void main() {
  withServerpod('Files\' kept files', (sessionBuilder, endpoints) {
    /// lib/held.sled, whose line 2 holds HOLD.
    const held = 'fn held {\n  let grip = HOLD\n}\n';

    /// A Files world on Files' endpoint, its language sled, served by the
    /// fake server writing its lines to [log], holding a document's tokens
    /// as [tokensHeld] says when given, each call on a document logged with
    /// [logAsks]; and app, its commit on main holding [files], in a chat's
    /// project. Returns app and its project.
    Future<(String, int)> filesOn(
      String log, {
      required Map<String, String> files,
      ({String text, String gate})? tokensHeld,
      bool logAsks = false,
    }) async {
      // Before the world, so it goes after it: a `dart` whose folder goes as
      // it starts, as the fake server in app, never answers nor ends, and
      // Files' close waited a minute for it (S821).
      final app = await gitRepository();
      await commitChanges(
        app,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-20T08:00:00Z',
        files: files,
      );
      final world = await FilesWorld.start(
        sessionBuilder,
        languages: Languages([
          sledLanguage(log, tokensHeld: tokensHeld, logAsks: logAsks),
        ]),
      );
      RuddrServices.files = world.files;
      addTearDown(() => RuddrServices.files = null);
      return (app, world.projectOf(await world.chatIn(app)));
    }

    /// Lets two listings of [app]'s watched tree come after those before:
    /// ready.txt written until the last of [events] holds it, then deleted
    /// until the last doesn't.
    Future<void> readyCameAndWent(
      String app,
      List<FilesTreeEvent> events,
    ) async {
      bool ready() =>
          events.last.entries!.any((entry) => entry.path == 'ready.txt');
      await File('$app/ready.txt').writeAsString('ready\n');
      await until(ready);
      await File('$app/ready.txt').delete();
      await until(() => !ready());
    }

    /// A scratch folder's file named [name], gone after the group.
    Future<String> scratchFile(String name) async {
      final scratch = await Directory.systemTemp.createTemp('sled.');
      addTearDown(() => scratch.delete(recursive: true));
      return '${scratch.path}/$name';
    }

    group(
      'Given app, its lib/a.sled and lib/b.sled, sled served by the fake server, logging what it\'s asked, the app watching app\'s tree, and both files\' code read once (S161),',
      () {
        late String log;
        late String app;
        late int projectId;
        late String aHash;

        /// Reads [path]'s code by [hash], as the app asks it.
        Future<void> codeOf(String path, String hash) => endpoints.files.code(
          asOwner(sessionBuilder),
          projectId,
          app,
          path,
          hash,
        );

        setUpAll(() async {
          log = await scratchFile('server.log');
          (app, projectId) = await filesOn(
            log,
            files: {
              'lib/a.sled': 'fn brake(speed) {\n  return slow(speed)\n}\n',
              'lib/b.sled': 'fn slow(grip) {\n  return 1\n}\n',
            },
            logAsks: true,
          );
          final events = <FilesTreeEvent>[];
          final watching = endpoints.files
              .watchFilesTree(asOwner(sessionBuilder), projectId, app)
              .listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          for (final path in ['lib/a.sled', 'lib/b.sled']) {
            final file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              path,
            );
            if (path == 'lib/a.sled') aHash = file.hash!;
            await codeOf(path, file.hash!);
          }
        });

        group(
          'when lib/b.sled is written anew, its server given its new text, and the app asks lib/a.sled\'s code again by its hash,',
          () {
            late int asked;

            setUpAll(() async {
              final b = Uri.file('$app/lib/b.sled').toString();
              await File(
                '$app/lib/b.sled',
              ).writeAsString('fn slow(grip) {\n  return 2\n}\n');
              await until(
                () => serverLines(log).any(
                  (line) =>
                      line.startsWith('open ') &&
                      line.split(' ')[2] == b &&
                      line.split(' ')[3] == '2',
                ),
                within: const Duration(seconds: 30),
              );
              await codeOf('lib/a.sled', aHash);
              asked = [
                for (final line in serverLines(log))
                  if (line.contains(' textDocument/semanticTokens/full ') &&
                      line.endsWith('/lib/a.sled'))
                    line,
              ].length;
            });

            test(
              'then its server is asked for lib/a.sled\'s tokens again, its worktree having moved, its text not.',
              () {
                expect(asked, 2);
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its lib/a.sled, sled served by the fake server, logging what it\'s asked,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          log = await scratchFile('server.log');
          (app, projectId) = await filesOn(
            log,
            files: {'lib/a.sled': 'fn brake(speed) {\n  return 1\n}\n'},
            logAsks: true,
          );
        });

        group('when the app shows lib/a.sled, then asks its code,', () {
          late List<String> asked;

          setUpAll(() async {
            final file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/a.sled',
            );
            await endpoints.files.code(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/a.sled',
              file.hash!,
            );
            asked = [
              for (final line in serverLines(log))
                if (line.split(' ') case [
                  'asked',
                  _,
                  final method &&
                      ('textDocument/semanticTokens/full' ||
                          'textDocument/documentSymbol'),
                  _,
                ])
                  method,
            ];
          });

          test(
            'then its server is asked for its tokens once, and for its symbols once.',
            () {
              expect(asked, [
                'textDocument/semanticTokens/full',
                'textDocument/documentSymbol',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given app, its lib/held.sled holding HOLD, whose tokens its sled server, the fake one, holds until the gate is there,',
      () {
        late String log;
        late String app;
        late int projectId;

        setUpAll(() async {
          log = await scratchFile('server.log');
          (app, projectId) = await filesOn(
            log,
            files: {'lib/held.sled': held},
            tokensHeld: (text: 'HOLD', gate: await scratchFile('gate')),
          );
        });

        group('when the app reads lib/held.sled,', () {
          late FilesFile file;

          setUpAll(() async {
            file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/held.sled',
            );
          });

          test(
            'then its text comes while its server holds its tokens, with its hash, the SHA-256 of its bytes.',
            () {
              expect(
                [file.text, file.hash, file.tokens],
                [held, '${sha256.convert(utf8.encode(held))}', isEmpty],
              );
            },
          );
        });
      },
    );

    group(
      'Given app, its lib/held.sled holding HOLD, whose tokens its sled server, the fake one, holds until the gate is there, and the file read once,',
      () {
        late String log;
        late String gate;
        late String app;
        late int projectId;
        late FilesFile file;

        setUpAll(() async {
          log = await scratchFile('server.log');
          gate = await scratchFile('gate');
          (app, projectId) = await filesOn(
            log,
            files: {'lib/held.sled': held},
            tokensHeld: (text: 'HOLD', gate: gate),
          );
          file = await endpoints.files.file(
            asOwner(sessionBuilder),
            projectId,
            app,
            'lib/held.sled',
          );
        });

        group(
          'when the app asks its code by its hash, and the gate opens,',
          () {
            late List<ReviewToken> tokens;

            setUpAll(() async {
              final asking = endpoints.files.code(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/held.sled',
                file.hash!,
              );
              await until(
                () => serverLines(
                  log,
                ).any((line) => line.startsWith('held tokens ')),
              );
              await File(gate).writeAsString('');
              tokens = (await asking)!.tokens;
            });

            test(
              'then its tokens come: line 2\'s keyword "let", and its variables "grip" and "HOLD" after it.',
              () {
                expect(
                  [
                    for (final token in tokens)
                      if (token.line == 2)
                        (token.start, token.length, token.kind),
                  ],
                  [
                    (2, 3, ReviewTokenKind.keyword),
                    (6, 4, ReviewTokenKind.variable),
                    (13, 4, ReviewTokenKind.variable),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its lib/held.sled holding HOLD, sled served by the fake server, and the file read once,',
      () {
        late String app;
        late int projectId;
        late FilesFile file;

        setUpAll(() async {
          (app, projectId) = await filesOn(
            await scratchFile('server.log'),
            files: {'lib/held.sled': held},
          );
          file = await endpoints.files.file(
            asOwner(sessionBuilder),
            projectId,
            app,
            'lib/held.sled',
          );
        });

        group(
          'when lib/held.sled is written anew, HOLD named GRIP there, and the app asks its code by the hash it had,',
          () {
            late FilesCode? code;

            setUpAll(() async {
              await File(
                '$app/lib/held.sled',
              ).writeAsString(held.replaceAll('HOLD', 'GRIP'));
              code = await endpoints.files.code(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/held.sled',
                file.hash!,
              );
            });

            test('then none comes: that hash is no longer its text\'s.', () {
              expect(code, isNull);
            });
          },
        );
      },
    );

    group(
      'Given app, its commit on main holding README.md, lib/sled.sled, lib/brakes/pads.txt and .gitignore ignoring build/,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          (app, projectId) = await filesOn(
            await scratchFile('server.log'),
            files: {
              'README.md': 'Sled\n',
              'lib/sled.sled': 'fn slow(grip) {\n}\n',
              'lib/brakes/pads.txt': 'pads\n',
              '.gitignore': 'build/\n',
            },
          );
        });

        group(
          'when the app watches its tree, and build/skis.log comes after its first, which git ignores, and lib/skis/wax.sled, in a folder of its own,',
          () {
            final events = <FilesTreeEvent>[];

            setUpAll(() async {
              final watching = endpoints.files
                  .watchFilesTree(asOwner(sessionBuilder), projectId, app)
                  .listen(events.add);
              addTearDown(watching.cancel);
              await until(() => events.isNotEmpty);
              await Directory('$app/build').create();
              await File('$app/build/skis.log').writeAsString('wax\n');
              await Directory('$app/lib/skis').create();
              await File(
                '$app/lib/skis/wax.sled',
              ).writeAsString('fn wax {\n}\n');
              await until(
                () => events.last.entries!.any(
                  (entry) => entry.path == 'lib/skis/wax.sled',
                ),
              );
            });

            test(
              'then the tree comes whole first: its folders lib and lib/brakes, before .gitignore, lib/brakes/pads.txt, lib/sled.sled and README.md.',
              () {
                expect(
                  [
                    events.first.kind,
                    [
                      for (final entry in events.first.entries!)
                        (entry.path, entry.name, entry.folder),
                    ],
                  ],
                  [
                    FilesTreeEventKind.tree,
                    [
                      ('lib', 'lib', true),
                      ('lib/brakes', 'brakes', true),
                      ('.gitignore', '.gitignore', false),
                      ('lib/brakes/pads.txt', 'pads.txt', false),
                      ('lib/sled.sled', 'sled.sled', false),
                      ('README.md', 'README.md', false),
                    ],
                  ],
                );
              },
            );

            test(
              'then it comes whole again with lib/skis and lib/skis/wax.sled, build/skis.log left out.',
              () {
                expect(
                  [
                    for (final entry in events.last.entries!)
                      (entry.path, entry.folder),
                  ],
                  [
                    ('lib', true),
                    ('lib/brakes', true),
                    ('lib/skis', true),
                    ('.gitignore', false),
                    ('lib/brakes/pads.txt', false),
                    ('lib/skis/wax.sled', false),
                    ('lib/sled.sled', false),
                    ('README.md', false),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its lib/held.sled holding HOLD, whose tokens its sled server, the fake one, holds until the gate is there, the file read once, and its code asked by its hash, held there,',
      () {
        late String app;
        late String gate;
        late Future<FilesCode?> asking;

        setUpAll(() async {
          final log = await scratchFile('server.log');
          gate = await scratchFile('gate');
          final int projectId;
          (app, projectId) = await filesOn(
            log,
            files: {'lib/held.sled': held},
            tokensHeld: (text: 'HOLD', gate: gate),
          );
          final file = await endpoints.files.file(
            asOwner(sessionBuilder),
            projectId,
            app,
            'lib/held.sled',
          );
          asking = endpoints.files.code(
            asOwner(sessionBuilder),
            projectId,
            app,
            'lib/held.sled',
            file.hash!,
          );
          await until(
            () => serverLines(
              log,
            ).any((line) => line.startsWith('held tokens ')),
          );
        });

        group(
          'when lib/held.sled is written anew, HOLD named GRIP there, and the gate opens after,',
          () {
            late FilesCode? code;

            setUpAll(() async {
              await File(
                '$app/lib/held.sled',
              ).writeAsString(held.replaceAll('HOLD', 'GRIP'));
              await File(gate).writeAsString('');
              code = await asking;
            });

            test(
              'then none comes: the hash asked is no longer its text\'s once it was read.',
              () {
                expect(code, isNull);
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its commit on main holding README.md, and lib there, a folder holding nothing,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          (app, projectId) = await filesOn(
            await scratchFile('server.log'),
            files: {'README.md': 'Sled\n'},
          );
          await Directory('$app/lib').create();
        });

        group(
          'when the app watches its tree, and lib/brake.txt comes after its first,',
          () {
            final events = <FilesTreeEvent>[];

            setUpAll(() async {
              final watching = endpoints.files
                  .watchFilesTree(asOwner(sessionBuilder), projectId, app)
                  .listen(events.add);
              addTearDown(watching.cancel);
              await until(() => events.isNotEmpty);
              await File('$app/lib/brake.txt').writeAsString('brake\n');
              await until(
                () => events.last.entries!.any(
                  (entry) => entry.path == 'lib/brake.txt',
                ),
              );
            });

            test(
              'then it comes whole again with lib and lib/brake.txt: the empty folder was watched too.',
              () {
                expect(
                  [
                    for (final entry in events.last.entries!)
                      (entry.path, entry.folder),
                  ],
                  [
                    ('lib', true),
                    ('lib/brake.txt', false),
                    ('README.md', false),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its commit on main holding README.md and .gitignore ignoring *.txt, and brake.txt there, which git ignores,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          (app, projectId) = await filesOn(
            await scratchFile('server.log'),
            files: {'README.md': 'Sled\n', '.gitignore': '*.txt\n'},
          );
          await File('$app/brake.txt').writeAsString('brake\n');
        });

        group(
          'when the app watches its tree, and git starts tracking brake.txt after its first, its bytes as they were,',
          () {
            final events = <FilesTreeEvent>[];

            setUpAll(() async {
              final watching = endpoints.files
                  .watchFilesTree(asOwner(sessionBuilder), projectId, app)
                  .listen(events.add);
              addTearDown(watching.cancel);
              await until(() => events.isNotEmpty);
              await gitIn(app, ['add', '-f', 'brake.txt']);
              await until(
                () => events.last.entries!.any(
                  (entry) => entry.path == 'brake.txt',
                ),
              );
            });

            test(
              'then it comes whole again with brake.txt: its index was followed.',
              () {
                expect(
                  [
                    for (final entry in events.last.entries!)
                      (entry.path, entry.folder),
                  ],
                  [
                    ('.gitignore', false),
                    ('brake.txt', false),
                    ('README.md', false),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its commit on main holding README.md, its tree watched, and two listings after its first come, as ready.txt came and went,',
      () {
        late String app;
        final events = <FilesTreeEvent>[];

        setUpAll(() async {
          final int projectId;
          (app, projectId) = await filesOn(
            await scratchFile('server.log'),
            files: {'README.md': 'Sled\n'},
          );
          final watching = endpoints.files
              .watchFilesTree(asOwner(sessionBuilder), projectId, app)
              .listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          await readyCameAndWent(app, events);
        });

        group(
          'when lib is made there, a folder holding nothing, then note.md, and lib/model.dart once note.md came,',
          () {
            setUpAll(() async {
              await Directory('$app/lib').create();
              await File('$app/note.md').writeAsString('Wax\n');
              await until(
                () => events.last.entries!.any(
                  (entry) => entry.path == 'note.md',
                ),
              );
              await File(
                '$app/lib/model.dart',
              ).writeAsString('class Sled {}\n');
              await until(
                () => events.last.entries!.any(
                  (entry) => entry.path == 'lib/model.dart',
                ),
              );
            });

            test(
              'then it comes whole again with lib and lib/model.dart: the folder made was watched.',
              () {
                expect(
                  [
                    for (final entry in events.last.entries!)
                      (entry.path, entry.folder),
                  ],
                  [
                    ('lib', true),
                    ('lib/model.dart', false),
                    ('note.md', false),
                    ('README.md', false),
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given app, its commit on main holding README.md and .gitignore ignoring *_generated.dart, lib there holding lib/model_generated.dart alone, which git ignores, '
      'its tree watched, and two listings after its first come, as ready.txt came and went,',
      () {
        late String app;
        final events = <FilesTreeEvent>[];

        setUpAll(() async {
          final int projectId;
          (app, projectId) = await filesOn(
            await scratchFile('server.log'),
            files: {'README.md': 'Sled\n', '.gitignore': '*_generated.dart\n'},
          );
          await Directory('$app/lib').create();
          await File(
            '$app/lib/model_generated.dart',
          ).writeAsString('// Made.\n');
          final watching = endpoints.files
              .watchFilesTree(asOwner(sessionBuilder), projectId, app)
              .listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          await readyCameAndWent(app, events);
        });

        group('when lib/model.dart comes, which git doesn\'t ignore,', () {
          setUpAll(() async {
            await File('$app/lib/model.dart').writeAsString('class Sled {}\n');
            await until(
              () => events.last.entries!.any(
                (entry) => entry.path == 'lib/model.dart',
              ),
            );
          });

          test(
            'then it comes whole again with lib and lib/model.dart: a folder of ignored files alone was watched too.',
            () {
              expect(
                [
                  for (final entry in events.last.entries!)
                    (entry.path, entry.folder),
                ],
                [
                  ('lib', true),
                  ('.gitignore', false),
                  ('lib/model.dart', false),
                  ('README.md', false),
                ],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
