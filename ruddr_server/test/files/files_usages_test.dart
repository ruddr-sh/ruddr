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

/// A definition's usages and implementations in Files (S162;
/// review-speed/p1, 6), the files as they stand, each place marked
/// generated as a review would set its file apart (S160), and asked in a
/// generated file too, as you edit there. Through Files' endpoint, read by
/// Dart's own language server, `dart language-server` as `dart` on PATH
/// runs it, on a small scratch package: skipped where Dart isn't
/// installed.
void main() {
  final noDartHere = noDart();

  withServerpod(
    'A definition\'s usages and implementations in Files',
    (
      sessionBuilder,
      endpoints,
    ) {
      /// [places] as the tests read them: each one's file, line, column, its
      /// line's text, and whether it's changed and generated.
      List<(String, int, int, String, bool, bool)> placesOf(
        List<ReviewPlace> places,
      ) => [
        for (final place in places)
          (
            place.path,
            place.line,
            place.start,
            place.text,
            place.changed,
            place.generated,
          ),
      ];

      group(
        'Given app, the package "brakes", whose lib/brake.dart declares the abstract class Brake, its method bite on line 4, and the function gripAt on line 8, gripAt called on line 6 of lib/disc.dart and lib/drum.dart, whose DiscBrake and DrumBrake implement bite there, and on line 5 of lib/brake.g.dart, generated, in a chat\'s project, its package configuration written, read by Dart\'s server,',
        () {
          late String app;
          late int projectId;

          setUpAll(() async {
            final world = await FilesWorld.start(
              sessionBuilder,
              languages: const Languages([Languages.dart]),
            );
            RuddrServices.files = world.files;
            addTearDown(() => RuddrServices.files = null);
            app = await gitRepository();
            await commitChanges(
              app,
              'chore: Lay the brakes out',
              branch: 'main',
              at: '2026-11-22T08:00:00Z',
              files: {
                '.gitignore': '.dart_tool/\n',
                'pubspec.yaml':
                    'name: brakes\n'
                    'environment:\n'
                    '  sdk: ^3.0.0\n',
                'lib/brake.dart':
                    '/// What slows a sled.\n'
                    'abstract class Brake {\n'
                    '  /// How hard it bites, from 0 to 1.\n'
                    '  double bite(double speed);\n'
                    '}\n'
                    '\n'
                    '/// Grip at [speed], as every brake reads it.\n'
                    'double gripAt(double speed) => speed / 2;\n',
                'lib/disc.dart':
                    'import \'brake.dart\';\n'
                    '\n'
                    '/// A disc brake.\n'
                    'class DiscBrake implements Brake {\n'
                    '  @override\n'
                    '  double bite(double speed) => gripAt(speed);\n'
                    '}\n',
                'lib/drum.dart':
                    'import \'brake.dart\';\n'
                    '\n'
                    '/// A drum brake.\n'
                    'class DrumBrake extends Brake {\n'
                    '  @override\n'
                    '  double bite(double speed) => gripAt(speed) / 2;\n'
                    '}\n',
                'lib/brake.g.dart':
                    '// GENERATED CODE - DO NOT MODIFY BY HAND\n'
                    '\n'
                    'import \'brake.dart\';\n'
                    '\n'
                    'double generatedGrip(double speed) => gripAt(speed);\n',
              },
            );
            // As `dart pub get` writes it: Dart's server finds usages in the
            // files not open only in a package it resolves.
            final config = File('$app/.dart_tool/package_config.json');
            await config.parent.create();
            await config.writeAsString(
              '{"configVersion": 2, "packages": [{"name": "brakes", '
              '"rootUri": "../", "packageUri": "lib/", "languageVersion": "3.0"}]}\n',
            );
            projectId = world.projectOf(await world.chatIn(app));
          });

          test(
            'when the app asks for the usages of gripAt at its declaration, '
            'then they are its calls in lib/brake.g.dart, generated, in lib/disc.dart and in lib/drum.dart, by their paths, none changed, its declaration left out.',
            () async {
              final places = await endpoints.files.usages(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/brake.dart',
                8,
                7,
              );

              expect(placesOf(places), [
                (
                  'lib/brake.g.dart',
                  5,
                  38,
                  'double generatedGrip(double speed) => gripAt(speed);',
                  false,
                  true,
                ),
                (
                  'lib/disc.dart',
                  6,
                  31,
                  '  double bite(double speed) => gripAt(speed);',
                  false,
                  false,
                ),
                (
                  'lib/drum.dart',
                  6,
                  31,
                  '  double bite(double speed) => gripAt(speed) / 2;',
                  false,
                  false,
                ),
              ]);
            },
            skip: noDartHere,
          );

          test(
            'when the app asks for the usages of gripAt at its call in lib/brake.g.dart, a generated file, '
            'then they are its calls there too, Files asking about a generated file, as you edit there.',
            () async {
              final places = await endpoints.files.usages(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/brake.g.dart',
                5,
                38,
              );

              expect(
                [for (final place in places) (place.path, place.line)],
                [
                  ('lib/brake.g.dart', 5),
                  ('lib/disc.dart', 6),
                  ('lib/drum.dart', 6),
                ],
              );
            },
            skip: noDartHere,
          );

          test(
            'when the app asks for the implementations of the method bite in lib/brake.dart, '
            'then they are DiscBrake\'s bite in lib/disc.dart and DrumBrake\'s in lib/drum.dart.',
            () async {
              final places = await endpoints.files.implementations(
                asOwner(sessionBuilder),
                projectId,
                app,
                'lib/brake.dart',
                4,
                9,
              );

              expect(placesOf(places), [
                (
                  'lib/disc.dart',
                  6,
                  9,
                  '  double bite(double speed) => gripAt(speed);',
                  false,
                  false,
                ),
                (
                  'lib/drum.dart',
                  6,
                  9,
                  '  double bite(double speed) => gripAt(speed) / 2;',
                  false,
                  false,
                ),
              ]);
            },
            skip: noDartHere,
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
