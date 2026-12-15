import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/fake_languages.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// The places of the symbol at the cursor in Files, read or written, the
/// worktree's symbols by name, and the parts of a file's code its
/// language's server lacks, said once with its code (S198;
/// other-agents.md, Ten parts), so the app asks them no more: one its
/// server says it lacks, every one for a server that can't start or isn't
/// on this machine. Through Files' endpoint, the file's language sled,
/// served by the tests' fake server.
void main() {
  withServerpod('A file\'s code parts in Files', (sessionBuilder, endpoints) {
    /// lib/sled.sled: brake lets grip on line 2, lets it again on line 3
    /// from itself halved, and returns it on line 4.
    const sled =
        'fn brake(speed) {\n'
        '  let grip = speed\n'
        '  let grip = grip / 2\n'
        '  return grip\n'
        '}\n';

    /// [files], committed to a repository in a chat's project, read by
    /// Files in [languages], its endpoint's: the repository and its
    /// project.
    Future<({String app, int projectId})> inFiles(
      Languages languages,
      Map<String, String> files,
    ) async {
      final world = await FilesWorld.start(
        sessionBuilder,
        languages: languages,
      );
      RuddrServices.files = world.files;
      addTearDown(() => RuddrServices.files = null);
      final app = await gitRepository();
      await commitChanges(
        app,
        'chore: Lay the sled out',
        branch: 'main',
        at: '2026-11-25T08:00:00Z',
        files: files,
      );
      return (app: app, projectId: world.projectOf(await world.chatIn(app)));
    }

    /// A scratch folder, removed after the test or group.
    Future<String> scratch() async {
      final folder = await Directory.systemTemp.createTemp('sled.');
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    /// The code Files gives of [path] of [app] in [projectId], as it
    /// stands.
    Future<FilesCode?> codeOf(int projectId, String app, String path) async {
      final file = await endpoints.files.file(
        asOwner(sessionBuilder),
        projectId,
        app,
        path,
      );
      return endpoints.files.code(
        asOwner(sessionBuilder),
        projectId,
        app,
        path,
        file.hash!,
      );
    }

    group(
      'Given lib/sled.sled, where brake lets grip twice and returns it, its language\'s server marking a word\'s places,',
      () {
        late String app;
        late int projectId;

        setUp(() async {
          final log = '${await scratch()}/server.log';
          (:app, :projectId) = await inFiles(
            Languages([sledLanguage(log, highlights: true)]),
            {'lib/sled.sled': sled},
          );
        });

        test(
          'when the app asks for the places of grip at its first let, on line 2, '
          'then they are its two lets, written, then its use halved and its return, read.',
          () async {
            final places = await endpoints.files.places(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.sled',
              2,
              6,
            );

            expect(
              [
                for (final place in places)
                  (place.line, place.start, place.length, place.use),
              ],
              [
                (2, 6, 4, ReviewSymbolUse.write),
                (3, 6, 4, ReviewSymbolUse.write),
                (3, 13, 4, ReviewSymbolUse.read),
                (4, 9, 4, ReviewSymbolUse.read),
              ],
            );
          },
        );

        test(
          'when the app asks for the file\'s code, '
          'then it lacks no part.',
          () async {
            final code = await codeOf(projectId, app, 'lib/sled.sled');

            expect(code?.lacks, isEmpty);
          },
        );
      },
    );

    group(
      'Given lib/sled.sled, its language\'s server marking no places,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final log = '${await scratch()}/server.log';
          (:app, :projectId) = await inFiles(
            Languages([sledLanguage(log)]),
            {'lib/sled.sled': sled},
          );
        });

        test(
          'when the app asks for the file\'s code, '
          'then it lacks places alone, its symbols read: brake, from line 1 to 5.',
          () async {
            final code = await codeOf(projectId, app, 'lib/sled.sled');

            expect(
              [
                code?.lacks,
                [
                  for (final symbol in code?.symbols ?? <ReviewSymbol>[])
                    (symbol.name, symbol.line, symbol.endLine),
                ],
              ],
              [
                [ReviewCodePart.places],
                [('brake', 1, 5)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given lib/sled.sled, its language\'s server failing to give a document\'s symbols,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final log = '${await scratch()}/server.log';
          (:app, :projectId) = await inFiles(
            Languages([sledLanguage(log, failSymbols: true)]),
            {'lib/sled.sled': sled},
          );
        });

        test(
          'when the app asks for the file\'s code, '
          'then its tokens come, those of its first line fn, brake and speed among them, with no symbols.',
          () async {
            final code = await codeOf(projectId, app, 'lib/sled.sled');

            expect(
              [
                [
                  for (final token in code?.tokens ?? <ReviewToken>[])
                    if (token.line == 1)
                      (token.line, token.start, token.length),
                ],
                code?.symbols,
              ],
              [
                [(1, 0, 2), (1, 3, 5), (1, 9, 5)],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given lib/sled.sled, its language\'s server holding a document\'s symbols while .hold stands in its folder, and it there,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final log = '${await scratch()}/server.log';
          (:app, :projectId) = await inFiles(
            Languages([
              sledLanguage(
                log,
                held: (method: 'textDocument/documentSymbol', name: '.hold'),
              ),
            ]),
            {'lib/sled.sled': sled},
          );
          final hold = File('$app/.hold');
          await hold.writeAsString('');
          addTearDown(() => hold.delete());
        });

        test(
          'when the app asks for the file\'s tokens, '
          'then they come while its symbols are held, those of its first line fn, brake and speed among them.',
          () async {
            final file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.sled',
            );
            final tokens = await endpoints.files.tokens(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.sled',
              file.hash!,
            );

            expect(
              [
                for (final token in tokens)
                  if (token.line == 1) (token.line, token.start, token.length),
              ],
              [(1, 0, 2), (1, 3, 5), (1, 9, 5)],
            );
          },
        );
      },
    );

    group(
      'Given lib/sled.sled, its language\'s server a command that can\'t start,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final folder = await scratch();
          (:app, :projectId) = await inFiles(
            Languages([
              sledLanguage(
                '$folder/server.log',
              ).copyWith(command: ['$folder/no-sled-server']),
            ]),
            {'lib/sled.sled': sled},
          );
        });

        test(
          'when the app asks for the file\'s code, '
          'then it comes with no tokens and no symbols, lacking symbols and places.',
          () async {
            final code = await codeOf(projectId, app, 'lib/sled.sled');

            expect(
              [code?.tokens, code?.symbols, code?.lacks],
              [
                isEmpty,
                isEmpty,
                [ReviewCodePart.symbols, ReviewCodePart.places],
              ],
            );
          },
        );
      },
    );

    group(
      'Given web/sled.ts, in TypeScript, a language Ruddr reads, whose server isn\'t on this machine, and notes.txt, of no language,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          (:app, :projectId) = await inFiles(Languages.none, {
            'web/sled.ts': 'export const speed = 1;\n',
            'notes.txt': 'Sleds go downhill.\n',
          });
        });

        test(
          'when the app asks for web/sled.ts\'s code, '
          'then it comes with no tokens and no symbols, lacking symbols and places.',
          () async {
            final code = await codeOf(projectId, app, 'web/sled.ts');

            expect(
              [code?.tokens, code?.symbols, code?.lacks],
              [
                isEmpty,
                isEmpty,
                [ReviewCodePart.symbols, ReviewCodePart.places],
              ],
            );
          },
        );

        test(
          'when the app asks for notes.txt\'s code, '
          'then there is none, as a file of no language has no parts to lack.',
          () async {
            final code = await codeOf(projectId, app, 'notes.txt');

            expect(code, isNull);
          },
        );
      },
    );

    group(
      'Given lib/sled.sled, where brake lets grip twice and returns it, its language\'s server finding its workspace\'s symbols by name,',
      () {
        late String app;
        late int projectId;

        setUp(() async {
          final log = '${await scratch()}/server.log';
          (:app, :projectId) = await inFiles(
            Languages([sledLanguage(log, symbols: true)]),
            {'lib/sled.sled': sled},
          );
        });

        test(
          'when the app, none of its files read, looks for the symbols named "brake", '
          'then it finds none, as no server runs for it yet.',
          () async {
            final found = await endpoints.files.symbolsNamed(
              asOwner(sessionBuilder),
              projectId,
              app,
              'brake',
            );

            expect(found, isEmpty);
          },
        );

        test(
          'when the app reads lib/sled.sled\'s code, then looks for the symbols named "brake", '
          'then it finds brake, declared in lib/sled.sled on line 1.',
          () async {
            await codeOf(projectId, app, 'lib/sled.sled');
            final found = await endpoints.files.symbolsNamed(
              asOwner(sessionBuilder),
              projectId,
              app,
              'brake',
            );

            expect(
              [
                for (final symbol in found)
                  (symbol.name, symbol.place.path, symbol.place.line),
              ],
              [('brake', 'lib/sled.sled', 1)],
            );
          },
        );
      },
    );

    group(
      'Given lib/sled.sled declaring brake, then brakes, its language\'s server finding them by name, the first it finds with its kind a word, not a number, the file\'s code read,',
      () {
        late String app;
        late int projectId;

        setUpAll(() async {
          final log = '${await scratch()}/server.log';
          (:app, :projectId) = await inFiles(
            Languages([sledLanguage(log, symbols: true, oddKind: true)]),
            {
              'lib/sled.sled':
                  'fn brake() {\n'
                  '  return 0\n'
                  '}\n'
                  'fn brakes() {\n'
                  '  return 1\n'
                  '}\n',
            },
          );
          await codeOf(projectId, app, 'lib/sled.sled');
        });

        test(
          'when the app looks for the symbols named "brake", '
          'then it finds both, brake, of no kind, then brakes, a function.',
          () async {
            final found = await endpoints.files.symbolsNamed(
              asOwner(sessionBuilder),
              projectId,
              app,
              'brake',
            );

            expect(
              [for (final symbol in found) (symbol.name, symbol.kind)],
              [('brake', 0), ('brakes', 12)],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
