import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/dart_here.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/files_world.dart';
import '../support/sessions.dart';

/// A worktree's file's symbols, the places of the symbol at the cursor,
/// and the worktree's symbols by name in Files (S198; review.md, Round 4,
/// The code), through Files' endpoint, read by Dart's own language server,
/// `dart language-server` as `dart` on PATH runs it, on a small scratch
/// package: skipped where Dart isn't installed.
void main() {
  final noDartHere = noDart();

  withServerpod('A file\'s symbols in Files', (sessionBuilder, endpoints) {
    /// The package sleds' lib/sled.dart: the class Sled, from line 2 to 11,
    /// its constructor on line 3, its field speed on line 5, read and
    /// written on line 9 by its method brake, from line 8 to 10; then the
    /// class SledRunner, its doc comment on line 13, from line 14 to 16, its
    /// field sled on line 15.
    const sled =
        '/// A sled.\n'
        'class Sled {\n'
        '  Sled(this.speed);\n'
        '\n'
        '  double speed;\n'
        '\n'
        '  /// Slows it by [by].\n'
        '  void brake(double by) {\n'
        '    speed = speed - by;\n'
        '  }\n'
        '}\n'
        '\n'
        '/// Who runs sleds.\n'
        'class SledRunner {\n'
        '  final sled = Sled(2);\n'
        '}\n';

    /// A repository holding the package sleds, its lib/sled.dart [sled], in
    /// a chat's project of [world], its package configuration written as
    /// `dart pub get` would: the repository and its project.
    Future<({String app, int projectId})> sledsIn(FilesWorld world) async {
      final app = await gitRepository();
      await commitChanges(
        app,
        'chore: Lay the sleds out',
        branch: 'main',
        at: '2026-11-25T08:00:00Z',
        files: {
          '.gitignore': '.dart_tool/\n',
          'pubspec.yaml':
              'name: sleds\n'
              'environment:\n'
              '  sdk: ^3.0.0\n',
          'lib/sled.dart': sled,
        },
      );
      final config = File('$app/.dart_tool/package_config.json');
      await config.parent.create();
      await config.writeAsString(
        '{"configVersion": 2, "packages": [{"name": "sleds", '
        '"rootUri": "../", "packageUri": "lib/", "languageVersion": "3.0"}]}\n',
      );
      return (app: app, projectId: world.projectOf(await world.chatIn(app)));
    }

    /// Files' world read in Dart, its endpoint's.
    Future<FilesWorld> dartWorld() async {
      final world = await FilesWorld.start(
        sessionBuilder,
        languages: const Languages([Languages.dart]),
      );
      RuddrServices.files = world.files;
      addTearDown(() => RuddrServices.files = null);
      return world;
    }

    /// [symbols] as the tests read them, those they hold after each, by
    /// their depth: each one's name, its kind, its span, from its line and
    /// column to its last line's and column, and its name's line, column
    /// and length.
    List<(int, String, int, (int, int, int, int), (int, int, int))> treeOf(
      List<ReviewSymbol> symbols, [
      int depth = 0,
    ]) => [
      for (final symbol in symbols) ...[
        (
          depth,
          symbol.name,
          symbol.kind,
          (symbol.line, symbol.start, symbol.endLine, symbol.end),
          (symbol.nameLine, symbol.nameStart, symbol.nameLength),
        ),
        ...treeOf(symbol.children, depth + 1),
      ],
    ];

    group(
      'Given the package sleds, whose lib/sled.dart declares the classes Sled and SledRunner, in a chat\'s project, read by Dart\'s server,',
      () {
        late String app;
        late int projectId;

        setUp(() async {
          (:app, :projectId) = await sledsIn(await dartWorld());
        });

        test(
          'when the app asks for lib/sled.dart\'s code, '
          'then its symbols come as a tree, each with its span and its name\'s: Sled holding its constructor, speed and brake, then SledRunner holding sled.',
          () async {
            final file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.dart',
            );
            final code = await endpoints.files.code(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.dart',
              file.hash!,
            );

            expect(treeOf(code!.symbols), [
              (0, 'Sled', 5, (2, 0, 11, 1), (2, 6, 4)),
              (1, 'Sled', 9, (3, 2, 3, 19), (3, 2, 4)),
              (1, 'speed', 8, (5, 9, 5, 14), (5, 9, 5)),
              (1, 'brake', 6, (8, 2, 10, 3), (8, 7, 5)),
              (0, 'SledRunner', 5, (14, 0, 16, 1), (14, 6, 10)),
              (1, 'sled', 8, (15, 8, 15, 22), (15, 8, 4)),
            ]);
          },
          skip: noDartHere,
        );

        test(
          'when the app asks for the places of speed at its declaration on line 5, '
          'then they are its four places in lib/sled.dart, in order, none told read or written, as Dart\'s server tells neither.',
          () async {
            final places = await endpoints.files.places(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.dart',
              5,
              9,
            );

            expect(
              [
                for (final place in places)
                  (place.line, place.start, place.length, place.use),
              ],
              [
                (3, 12, 5, ReviewSymbolUse.text),
                (5, 9, 5, ReviewSymbolUse.text),
                (9, 4, 5, ReviewSymbolUse.text),
                (9, 12, 5, ReviewSymbolUse.text),
              ],
            );
          },
          skip: noDartHere,
        );

        test(
          'when the app has read lib/sled.dart and looks for the symbols named "Runner", '
          'then it finds the class SledRunner alone, declared in lib/sled.dart from its doc comment\'s line, none of the SDK\'s.',
          () async {
            final file = await endpoints.files.file(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.dart',
            );
            await endpoints.files.code(
              asOwner(sessionBuilder),
              projectId,
              app,
              'lib/sled.dart',
              file.hash!,
            );
            final found = await endpoints.files.symbolsNamed(
              asOwner(sessionBuilder),
              projectId,
              app,
              'Runner',
            );

            expect(
              [
                for (final symbol in found)
                  (
                    symbol.name,
                    symbol.kind,
                    symbol.container,
                    symbol.place.path,
                    symbol.place.line,
                  ),
              ],
              [('SledRunner', 5, null, 'lib/sled.dart', 13)],
            );
          },
          skip: noDartHere,
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
