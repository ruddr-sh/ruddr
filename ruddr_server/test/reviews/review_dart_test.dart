import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/dart_here.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's Dart code, read by Dart's own language server (S116;
/// review.md, Built in Ruddr; SPEC §27, D15), `dart language-server` as
/// `dart` on PATH runs it, on a small scratch package: skipped where Dart
/// isn't installed.
void main() {
  final noDartHere = noDart();

  withServerpod('A review\'s Dart code', (sessionBuilder, _) {
    /// The package's lib/recorder_context.dart, its `lockUserClock`
    /// returning [returned].
    String contextReturning(String returned) =>
        '/// What a recording runs under.\n'
        'class RecorderContext {\n'
        '  RecorderContext(this.clock);\n'
        '\n'
        '  final DateTime Function() clock;\n'
        '\n'
        '  /// The clock, held for the user.\n'
        '  DateTime lockUserClock() {\n'
        '    return $returned;\n'
        '  }\n'
        '\n'
        '  DateTime now() => lockUserClock();\n'
        '}\n';

    group(
      'Given the review of the branch "utc" of the package "recorder", whose commit makes lockUserClock in lib/recorder_context.dart return clock().toUtc() rather than clock(), read by Dart\'s server,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.dart]),
          );
          final repository = await gitRepository(name: 'recorder');
          await commitChanges(
            repository,
            'chore: Lay the recorder out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'pubspec.yaml':
                  'name: recorder\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n',
              'lib/recorder_context.dart': contextReturning('clock()'),
            },
          );
          await commitChanges(
            repository,
            'fix: Hold the user\'s clock in UTC',
            branch: 'utc',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/recorder_context.dart': contextReturning(
                'clock().toUtc()',
              ),
            },
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        group('when the app reads it, and shows lib/recorder_context.dart,', () {
          late ReviewView view;
          late ReviewCode code;

          setUpAll(() async {
            final events = await world.reviewViewing(pageId);
            view = events.first.view!;
            code = (await world.reviews.code(
              pageId,
              'lib/recorder_context.dart',
            ))!;
          });

          test(
            'then its changed line\'s keyword and method come at the head as the app\'s kinds.',
            () {
              expect(
                [
                  for (final token in code.newTokens)
                    if (token.line == 9 &&
                        (token.kind == ReviewTokenKind.keyword ||
                            token.kind == ReviewTokenKind.method))
                      (token.start, token.length, token.kind),
                ],
                [
                  (4, 6, ReviewTokenKind.keyword),
                  (19, 5, ReviewTokenKind.method),
                ],
              );
            },
          );

          test('then its change\'s enclosing symbol is lockUserClock.', () {
            final change = view.files.single.changes.single;

            expect(code.symbols, {change.id: 'lockUserClock'});
          });
        });

        test(
          'when the app asks where lockUserClock, called in now at the head, is defined, '
          'then it is its name in lib/recorder_context.dart at the head, with its line.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/recorder_context.dart',
              ReviewSide.head,
              12,
              20,
            );

            expect(
              [
                for (final place in places)
                  (
                    place.path,
                    place.side,
                    place.line,
                    place.start,
                    place.length,
                    place.text,
                  ),
              ],
              [
                (
                  'lib/recorder_context.dart',
                  ReviewSide.head,
                  8,
                  11,
                  13,
                  '  DateTime lockUserClock() {',
                ),
              ],
            );
          },
        );

        test(
          'when the app asks where lockUserClock, called in now at the base, is defined, '
          'then it is its name in lib/recorder_context.dart at the base.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/recorder_context.dart',
              ReviewSide.base,
              12,
              20,
            );

            expect(
              [
                for (final place in places)
                  (place.path, place.side, place.line, place.start),
              ],
              [('lib/recorder_context.dart', ReviewSide.base, 8, 11)],
            );
          },
        );
      },
      skip: noDartHere,
    );

    group(
      'Given the review of the branch "stop" of the package "brakes", its packages got, whose commit renames slow in lib/b.dart to stop, and its call in lib/a.dart, which imports it as package:brakes/b.dart, read by Dart\'s server,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.dart]),
          );
          final repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'pubspec.yaml':
                  'name: brakes\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n',
              'lib/a.dart':
                  'import \'package:brakes/b.dart\';\n'
                  '\n'
                  'int brake() => slow();\n',
              'lib/b.dart': 'int slow() => 1;\n',
            },
          );
          await commitChanges(
            repository,
            'refactor: Say stop',
            branch: 'stop',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/a.dart':
                  'import \'package:brakes/b.dart\';\n'
                  '\n'
                  'int brake() => stop();\n',
              'lib/b.dart': 'int stop() => 1;\n',
            },
          );
          final got = await Process.run('dart', [
            'pub',
            'get',
            '--offline',
          ], workingDirectory: repository);
          if (got.exitCode != 0) throw StateError('pub get: ${got.stderr}');
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        test(
          'when the app asks where slow, called in lib/a.dart at the base, is defined, '
          'then it is slow\'s name in lib/b.dart at the base, with its line.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/a.dart',
              ReviewSide.base,
              3,
              15,
            );

            expect(
              [
                for (final place in places)
                  (
                    place.path,
                    place.side,
                    place.line,
                    place.start,
                    place.length,
                    place.text,
                  ),
              ],
              [('lib/b.dart', ReviewSide.base, 1, 4, 4, 'int slow() => 1;')],
            );
          },
        );

        test(
          'when the app asks where stop, called in lib/a.dart at the head, is defined, '
          'then it is stop\'s name in lib/b.dart at the head.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/a.dart',
              ReviewSide.head,
              3,
              15,
            );

            expect(
              [
                for (final place in places)
                  (place.path, place.side, place.line, place.text),
              ],
              [('lib/b.dart', ReviewSide.head, 1, 'int stop() => 1;')],
            );
          },
        );
      },
      skip: noDartHere,
    );

    group(
      'Given the review of the branch "stop" of the package "brakes", its packages got, whose commit renames slow in lib/b.dart to stop, and its call in lib/a.dart, which imports it as package:brakes/b.dart, read by Dart\'s server, '
      'when the app asks where stop, called in lib/a.dart at the head, is defined as the review opens, nothing asked of it before,',
      () {
        late List<ReviewPlace> places;

        setUpAll(() async {
          final world = await DecisionWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.dart]),
          );
          final repository = await gitRepository(name: 'brakes');
          await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'pubspec.yaml':
                  'name: brakes\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n',
              'lib/a.dart':
                  'import \'package:brakes/b.dart\';\n'
                  '\n'
                  'int brake() => slow();\n',
              'lib/b.dart': 'int slow() => 1;\n',
            },
          );
          await commitChanges(
            repository,
            'refactor: Say stop',
            branch: 'stop',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/a.dart':
                  'import \'package:brakes/b.dart\';\n'
                  '\n'
                  'int brake() => stop();\n',
              'lib/b.dart': 'int stop() => 1;\n',
            },
          );
          final got = await Process.run('dart', [
            'pub',
            'get',
            '--offline',
          ], workingDirectory: repository);
          if (got.exitCode != 0) throw StateError('pub get: ${got.stderr}');
          final first = await world.coordinatorInRepository(repository);

          final pageId = (await world.reviews.openForChat(first.chatId)).id!;
          places = await world.reviews.definition(
            pageId,
            'lib/a.dart',
            ReviewSide.head,
            3,
            15,
          );
        });

        test(
          'then it is stop\'s name in lib/b.dart at the head, the analysis of its package waited for (L464).',
          () {
            expect(
              [
                for (final place in places)
                  (place.path, place.side, place.line, place.text),
              ],
              [('lib/b.dart', ReviewSide.head, 1, 'int stop() => 1;')],
            );
          },
        );
      },
      skip: noDartHere,
    );

    group(
      'Given the review of the branch "double" of the package "sled", its packages got, which depends on the package "grip" in the folder ../grip beside its repository, and whose commit doubles what lib/a.dart\'s brake returns of grip, read by Dart\'s server,',
      () {
        late DecisionWorld world;
        late String grip;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            languages: const Languages([Languages.dart]),
          );
          final repository = await gitRepository(name: 'sled');
          grip = '${Directory(repository).parent.path}/grip';
          await writeIn(
            grip,
            'pubspec.yaml',
            'name: grip\n'
                'environment:\n'
                '  sdk: ^3.0.0\n',
          );
          await writeIn(grip, 'lib/grip.dart', 'int grip() => 1;\n');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-15T08:00:00Z',
            files: {
              'pubspec.yaml':
                  'name: sled\n'
                  'environment:\n'
                  '  sdk: ^3.0.0\n'
                  'dependencies:\n'
                  '  grip:\n'
                  '    path: ../grip\n',
              'lib/a.dart':
                  'import \'package:grip/grip.dart\';\n'
                  '\n'
                  'int brake() => grip();\n',
            },
          );
          await commitChanges(
            repository,
            'feat: Double the grip',
            branch: 'double',
            at: '2026-11-15T09:00:00Z',
            files: {
              'lib/a.dart':
                  'import \'package:grip/grip.dart\';\n'
                  '\n'
                  'int brake() => grip() * 2;\n',
            },
          );
          final got = await Process.run('dart', [
            'pub',
            'get',
            '--offline',
          ], workingDirectory: repository);
          if (got.exitCode != 0) throw StateError('pub get: ${got.stderr}');
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
        });

        test(
          'when the app asks where grip, called in lib/a.dart at the base, is defined, '
          'then it is grip\'s name in ../grip/lib/grip.dart, by its full path.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/a.dart',
              ReviewSide.base,
              3,
              15,
            );

            expect(
              [
                for (final place in places)
                  (place.path, place.side, place.line, place.text),
              ],
              [
                (
                  '$grip/lib/grip.dart',
                  ReviewSide.head,
                  1,
                  'int grip() => 1;',
                ),
              ],
            );
          },
        );

        test(
          'when the app asks where grip, called in lib/a.dart at the head, is defined, '
          'then it is grip\'s name in ../grip/lib/grip.dart too.',
          () async {
            final places = await world.reviews.definition(
              pageId,
              'lib/a.dart',
              ReviewSide.head,
              3,
              15,
            );

            expect(
              [for (final place in places) (place.path, place.line)],
              [('$grip/lib/grip.dart', 1)],
            );
          },
        );
      },
      skip: noDartHere,
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
