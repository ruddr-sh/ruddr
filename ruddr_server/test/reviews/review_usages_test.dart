import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../languages/support/dart_here.dart';
import '../team/support/team_support.dart';
import '../github/support/fake_github.dart';
import 'support/review_repos.dart';

/// A definition's usages and implementations in a review (S162;
/// review-speed/p1, 6; page 4's peek), and the marks every place a review's
/// language gives takes: whether the review changes its line, and whether
/// its file is generated (S160). Read by Dart's own language server,
/// `dart language-server` as `dart` on PATH runs it, on a small scratch
/// package: skipped where Dart isn't installed.
void main() {
  final noDartHere = noDart();

  withServerpod(
    'A definition\'s usages and implementations in a review',
    (
      sessionBuilder,
      _,
    ) {
      /// The package's lib/brake.dart: the abstract class Brake, its method
      /// bite on line 4, and the function gripAt on line 8, dividing speed by
      /// [by].
      String brakeDividingBy(int by) =>
          '/// What slows a sled.\n'
          'abstract class Brake {\n'
          '  /// How hard it bites, from 0 to 1.\n'
          '  double bite(double speed);\n'
          '}\n'
          '\n'
          '/// Grip at [speed], as every brake reads it.\n'
          'double gripAt(double speed) => speed / $by;\n';

      /// The package's lib/drum.dart: DrumBrake, extending Brake, its bite on
      /// line 6 returning [returned].
      String drumReturning(String returned) =>
          'import \'brake.dart\';\n'
          '\n'
          '/// A drum brake.\n'
          'class DrumBrake extends Brake {\n'
          '  @override\n'
          '  double bite(double speed) => $returned;\n'
          '}\n';

      /// The package brakes in a new repository, on main: lib/brake.dart's
      /// gripAt dividing by [mainDivisor], called on line 6 of lib/disc.dart
      /// and of lib/drum.dart, whose bite returns [drumOnMain], and on line 5
      /// of lib/brake.g.dart, generated, with [alsoOnMain]; and the branch
      /// "pads", whose commit has gripAt divide by [padsDivisor] and drum's
      /// bite return [drumOnPads], and, given [generatedOnPads], generatedGrip
      /// return it, with [alsoOnPads]. The package is at the repository's
      /// root, or in its folder [package], its pubspec.yaml there unless
      /// [alsoOnMain] holds it. Its package configuration is written as `dart
      /// pub get` would, which git ignores, but with [configured] false:
      /// Dart's server finds usages in the files not open only in a package
      /// it resolves. Returns the repository.
      Future<String> brakesOnPads({
        required int mainDivisor,
        required String drumOnMain,
        required int padsDivisor,
        required String drumOnPads,
        String? generatedOnPads,
        String package = '',
        Map<String, String> alsoOnMain = const {},
        Map<String, String> alsoOnPads = const {},
        bool configured = true,
      }) async {
        final at = package.isEmpty ? '' : '$package/';
        final repository = await gitRepository(name: 'brakes');
        await commitChanges(
          repository,
          'chore: Lay the brakes out',
          branch: 'main',
          at: '2026-11-22T08:00:00Z',
          files: {
            '.gitignore': '.dart_tool/\n',
            '${at}pubspec.yaml':
                'name: brakes\n'
                'environment:\n'
                '  sdk: ^3.0.0\n',
            '${at}lib/brake.dart': brakeDividingBy(mainDivisor),
            '${at}lib/disc.dart':
                'import \'brake.dart\';\n'
                '\n'
                '/// A disc brake.\n'
                'class DiscBrake implements Brake {\n'
                '  @override\n'
                '  double bite(double speed) => gripAt(speed);\n'
                '}\n',
            '${at}lib/drum.dart': drumReturning(drumOnMain),
            '${at}lib/brake.g.dart':
                '// GENERATED CODE - DO NOT MODIFY BY HAND\n'
                '\n'
                'import \'brake.dart\';\n'
                '\n'
                'double generatedGrip(double speed) => gripAt(speed);\n',
            ...alsoOnMain,
          },
        );
        await commitChanges(
          repository,
          'fix: Fit softer pads',
          branch: 'pads',
          at: '2026-11-22T09:00:00Z',
          files: {
            '${at}lib/brake.dart': brakeDividingBy(padsDivisor),
            '${at}lib/drum.dart': drumReturning(drumOnPads),
            if (generatedOnPads != null)
              '${at}lib/brake.g.dart':
                  '// GENERATED CODE - DO NOT MODIFY BY HAND\n'
                  '\n'
                  'import \'brake.dart\';\n'
                  '\n'
                  'double generatedGrip(double speed) => $generatedOnPads;\n',
            ...alsoOnPads,
          },
        );
        if (!configured) return repository;
        final config = File('$repository/.dart_tool/package_config.json');
        await config.parent.create();
        await config.writeAsString(
          '{"configVersion": 2, "packages": [{"name": "brakes", '
          '"rootUri": "../", "packageUri": "lib/", "languageVersion": "3.0"}]}\n',
        );
        return repository;
      }

      /// [places] as the tests read them: each one's file, end, line, column,
      /// its line's text, and whether it's changed and generated.
      List<(String, ReviewSide, int, int, String, bool, bool)> placesOf(
        List<ReviewPlace> places,
      ) => [
        for (final place in places)
          (
            place.path,
            place.side,
            place.line,
            place.start,
            place.text,
            place.changed,
            place.generated,
          ),
      ];

      /// The PR [number] of acme/brakes, as GitHub tells it, from
      /// [repository]'s branch "pads" onto its main, opened as a review in
      /// Ruddr's own clone of the repository, read in [languages], a device
      /// following it: its world and its page's id.
      Future<(DecisionWorld, int)> openPull(
        String repository, {
        required int number,
        required Languages languages,
      }) async {
        final bare = await bareRepository();
        await pushTo(repository, bare, 'main', 'refs/heads/main');
        await pushTo(repository, bare, 'pads', 'refs/pull/$number/head');
        Future<String> tipOf(String branch) async => (await Process.run(
          'git',
          ['rev-parse', branch],
          workingDirectory: repository,
        )).stdout.toString().trim();
        final gh = await FakeGh.make(token: 'gho_reviews');
        final github = await FakeGitHub.start(
          token: 'gho_reviews',
          login: 'you',
        );
        github
          ..put('/repos/acme/brakes/pulls/$number', {
            'number': number,
            'title': 'Fit softer pads',
            'head': {
              'sha': await tipOf('pads'),
              'ref': 'pads',
              'repo': {'clone_url': bare},
            },
            'base': {
              'sha': await tipOf('main'),
              'ref': 'main',
              'repo': {'clone_url': bare},
            },
          }, modified: DateTime.utc(2026, 11, 22, 9))
          ..putList(
            '/repos/acme/brakes/pulls/$number/commits',
            [],
            modified: DateTime.utc(2026, 11, 22, 9),
          );
        final world = await DecisionWorld.start(
          sessionBuilder,
          github: clientOf(github, gh, now: DateTime.now, log: <String>[]),
          languages: languages,
        );
        final coordinator = await world.coordinatorOf('desk');
        await world.reviews.openFor(
          coordinator.token,
          'https://github.com/acme/brakes/pull/$number',
        );
        final pageId = (await world.pageRowsOf(coordinator)).single.id!;
        await world.reviewViewing(pageId);
        return (world, pageId);
      }

      /// Review [pageId]'s worktree.
      Future<String> worktreeOf(int pageId) async =>
          (await Review.db.findFirstRow(
            sessionBuilder.build(),
            where: (t) => t.pageId.equals(pageId),
          ))!.worktree!;

      /// What git says changed in review [pageId]'s worktree among the files
      /// it doesn't ignore, tracked or not: empty for none.
      Future<String> changesOf(int pageId) async => (await Process.run('git', [
        'status',
        '--porcelain',
        '--untracked-files=all',
      ], workingDirectory: await worktreeOf(pageId))).stdout.toString();

      group(
        'Given the review of the branch "pads" of the package "brakes", whose commit has gripAt in lib/brake.dart divide by 3 rather than 2 and bite in lib/drum.dart return gripAt(speed) / 2 rather than gripAt(speed), gripAt called in lib/disc.dart and lib/brake.g.dart too, generated, read by Dart\'s server, a device following it,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              languages: const Languages([Languages.dart]),
            );
            final repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed) / 2',
            );
            final coordinator = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            await world.reviewViewing(pageId);
          });

          test(
            'when the app asks for the usages of gripAt at its declaration at the head, '
            'then they are its calls in lib/brake.g.dart, generated, in lib/disc.dart, and in lib/drum.dart, on a line the review adds, by their paths, its declaration left out.',
            () async {
              final places = await world.reviews.usages(
                pageId,
                'lib/brake.dart',
                ReviewSide.head,
                8,
                7,
              );

              expect(placesOf(places), [
                (
                  'lib/brake.g.dart',
                  ReviewSide.head,
                  5,
                  38,
                  'double generatedGrip(double speed) => gripAt(speed);',
                  false,
                  true,
                ),
                (
                  'lib/disc.dart',
                  ReviewSide.head,
                  6,
                  31,
                  '  double bite(double speed) => gripAt(speed);',
                  false,
                  false,
                ),
                (
                  'lib/drum.dart',
                  ReviewSide.head,
                  6,
                  31,
                  '  double bite(double speed) => gripAt(speed) / 2;',
                  true,
                  false,
                ),
              ]);
            },
            skip: noDartHere,
          );

          test(
            'when the app asks for the implementations of the class Brake at the head, '
            'then they are DiscBrake in lib/disc.dart and DrumBrake in lib/drum.dart, neither line changed.',
            () async {
              final places = await world.reviews.implementations(
                pageId,
                'lib/brake.dart',
                ReviewSide.head,
                2,
                15,
              );

              expect(placesOf(places), [
                (
                  'lib/disc.dart',
                  ReviewSide.head,
                  4,
                  6,
                  'class DiscBrake implements Brake {',
                  false,
                  false,
                ),
                (
                  'lib/drum.dart',
                  ReviewSide.head,
                  4,
                  6,
                  'class DrumBrake extends Brake {',
                  false,
                  false,
                ),
              ]);
            },
            skip: noDartHere,
          );

          test(
            'when the app asks where gripAt, called on lib/drum.dart\'s added line, is defined at the head, '
            'then it is its declaration in lib/brake.dart, on a line the review adds.',
            () async {
              final places = await world.reviews.definition(
                pageId,
                'lib/drum.dart',
                ReviewSide.head,
                6,
                31,
              );

              expect(placesOf(places), [
                (
                  'lib/brake.dart',
                  ReviewSide.head,
                  8,
                  7,
                  'double gripAt(double speed) => speed / 3;',
                  true,
                  false,
                ),
              ]);
            },
            skip: noDartHere,
          );

          test(
            'when the app asks for the usages of gripAt at its call in lib/brake.g.dart, a generated file, '
            'then none come, the review never asking its server about a generated file.',
            () async {
              final places = await world.reviews.usages(
                pageId,
                'lib/brake.g.dart',
                ReviewSide.head,
                5,
                38,
              );

              expect(places, isEmpty);
            },
            skip: noDartHere,
          );
        },
      );

      group(
        'Given the review of the branch "pads" of the package "brakes", whose commit has gripAt in lib/brake.dart divide by 3 rather than 2 and bite in lib/drum.dart return gripAt(speed) / 2 rather than gripAt(speed), gripAt called in lib/disc.dart and lib/brake.g.dart too, generated, read by Dart\'s server, a device following it, and nothing asked at its base yet,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              languages: const Languages([Languages.dart]),
            );
            final repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed) / 2',
            );
            final coordinator = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            await world.reviewViewing(pageId);
          });

          group(
            'when the app asks for the usages of gripAt at its declaration at the base,',
            () {
              late List<ReviewPlace> places;
              late bool writtenBefore;
              late bool writtenAfter;

              setUpAll(() async {
                bool written() {
                  final bases = Directory(
                    '${world.directory}/reviews/bases/$pageId',
                  );
                  return bases.existsSync() && bases.listSync().isNotEmpty;
                }

                writtenBefore = written();
                places = await world.reviews.usages(
                  pageId,
                  'lib/brake.dart',
                  ReviewSide.base,
                  8,
                  7,
                );
                writtenAfter = written();
              });

              test(
                'then they are its calls at the base, lib/drum.dart\'s on a line the review removes.',
                () {
                  expect(placesOf(places), [
                    (
                      'lib/brake.g.dart',
                      ReviewSide.base,
                      5,
                      38,
                      'double generatedGrip(double speed) => gripAt(speed);',
                      false,
                      true,
                    ),
                    (
                      'lib/disc.dart',
                      ReviewSide.base,
                      6,
                      31,
                      '  double bite(double speed) => gripAt(speed);',
                      false,
                      false,
                    ),
                    (
                      'lib/drum.dart',
                      ReviewSide.base,
                      6,
                      31,
                      '  double bite(double speed) => gripAt(speed);',
                      true,
                      false,
                    ),
                  ]);
                },
                skip: noDartHere,
              );

              test(
                'then the review\'s base, none before the ask, is written for it, as a definition there writes it.',
                () {
                  expect((writtenBefore, writtenAfter), (false, true));
                },
                skip: noDartHere,
              );
            },
          );
        },
      );

      group(
        'Given the review of the branch "pads" of the package "brakes", whose commit has gripAt in lib/brake.dart divide by 3 rather than 2 and generatedGrip in lib/brake.g.dart, generated, return gripAt(speed) / 2 rather than gripAt(speed) on its line 5, read by Dart\'s server, a device following it,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              languages: const Languages([Languages.dart]),
            );
            final repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              generatedOnPads: 'gripAt(speed) / 2',
            );
            final coordinator = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            await world.reviewViewing(pageId);
          });

          test(
            'when the app asks for the usages of gripAt at its declaration at the head, '
            'then its call in lib/brake.g.dart is on a line the review changes, generated.',
            () async {
              final places = await world.reviews.usages(
                pageId,
                'lib/brake.dart',
                ReviewSide.head,
                8,
                7,
              );

              expect(
                placesOf([
                  for (final place in places)
                    if (place.path == 'lib/brake.g.dart') place,
                ]),
                [
                  (
                    'lib/brake.g.dart',
                    ReviewSide.head,
                    5,
                    38,
                    'double generatedGrip(double speed) => gripAt(speed) / 2;',
                    true,
                    true,
                  ),
                ],
              );
            },
            skip: noDartHere,
          );
        },
      );

      group(
        'Given the review of the PR acme/brakes#7 of the package "brakes", its branch "pads", whose commit has gripAt in lib/brake.dart divide by 3 rather than 2, gripAt called in lib/disc.dart and lib/drum.dart, read in Ruddr\'s own clone of the repository, where no `dart pub get` ever ran, by Dart\'s server, a device following it,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUpAll(() async {
            final repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              configured: false,
            );
            (world, pageId) = await openPull(
              repository,
              number: 7,
              languages: const Languages([Languages.dart]),
            );
          });

          group(
            'when the app asks for the usages of gripAt at its declaration at the head,',
            () {
              late List<ReviewPlace> places;
              late String changes;

              setUpAll(() async {
                places = await world.reviews.usages(
                  pageId,
                  'lib/brake.dart',
                  ReviewSide.head,
                  8,
                  7,
                );
                changes = await changesOf(pageId);
              });

              test(
                'then they are its calls in lib/brake.g.dart, lib/disc.dart and lib/drum.dart, the clone\'s package configured for its server.',
                () {
                  expect(
                    [for (final place in places) place.path],
                    ['lib/brake.g.dart', 'lib/disc.dart', 'lib/drum.dart'],
                  );
                },
                skip: noDartHere,
              );

              test(
                'then no file git doesn\'t ignore changed there for it, the pubspec.lock its `dart pub get` wrote taken out.',
                () {
                  expect(changes, isEmpty);
                },
                skip: noDartHere,
              );
            },
          );
        },
      );

      group(
        'Given the PR acme/brakes#8 of a Dart workspace, whose root pubspec.yaml lists the package "brakes" at packages/brakes as its member and whose pubspec.lock git tracks there, its branch "pads" adding the package "support" to the member\'s dependencies, read in Ruddr\'s own clone of the repository, where no `dart pub get` ever ran, by Dart\'s server,',
        () {
          late String repository;

          setUpAll(() async {
            repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              package: 'packages/brakes',
              alsoOnMain: {
                'pubspec.yaml':
                    'name: shop\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    'workspace: [packages/brakes]\n',
                'pubspec.lock':
                    '# Generated by pub\n'
                    '# See https://dart.dev/tools/pub/glossary#lockfile\n'
                    'packages: {}\n'
                    'sdks:\n'
                    '  dart: ">=3.6.0 <4.0.0"\n',
                'packages/brakes/pubspec.yaml':
                    'name: brakes\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    'resolution: workspace\n',
                'support/pubspec.yaml':
                    'name: support\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n',
              },
              alsoOnPads: {
                'packages/brakes/pubspec.yaml':
                    'name: brakes\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    'resolution: workspace\n'
                    'dependencies:\n'
                    '  support:\n'
                    '    path: ../../support\n',
              },
              configured: false,
            );
          });

          group(
            'when you open its review, and the app asks for the usages of gripAt at its declaration in packages/brakes/lib/brake.dart at the head,',
            () {
              late List<ReviewPlace> places;
              late String changes;

              setUpAll(() async {
                final (world, pageId) = await openPull(
                  repository,
                  number: 8,
                  languages: const Languages([Languages.dart]),
                );
                places = await world.reviews.usages(
                  pageId,
                  'packages/brakes/lib/brake.dart',
                  ReviewSide.head,
                  8,
                  7,
                );
                changes = await changesOf(pageId);
              });

              test(
                'then they are its calls in packages/brakes/lib/brake.g.dart, disc.dart and drum.dart, the member configured through its workspace.',
                () {
                  expect(
                    [for (final place in places) place.path],
                    [
                      'packages/brakes/lib/brake.g.dart',
                      'packages/brakes/lib/disc.dart',
                      'packages/brakes/lib/drum.dart',
                    ],
                  );
                },
                skip: noDartHere,
              );

              test(
                'then no file git doesn\'t ignore changed there for it, the workspace\'s pubspec.lock as git holds it.',
                () {
                  expect(changes, isEmpty);
                },
                skip: noDartHere,
              );
            },
          );
        },
      );

      group(
        'Given the PR acme/brakes#9 of the package "brakes", which holds the package "extra" of its own at packages/extra, whose lib/caller.dart calls target of lib/source.dart through `package:extra/source.dart`, its branch "pads" having gripAt in lib/brake.dart divide by 3 rather than 2 and target return 2 rather than 1, read in Ruddr\'s own clone of the repository, where no `dart pub get` ever ran, by Dart\'s server, a device following it,',
        () {
          late DecisionWorld world;
          late int pageId;

          setUpAll(() async {
            final repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              alsoOnMain: {
                'packages/extra/pubspec.yaml':
                    'name: extra\n'
                    'environment:\n'
                    '  sdk: ^3.0.0\n',
                'packages/extra/lib/source.dart': 'int target() => 1;\n',
                'packages/extra/lib/caller.dart':
                    'import \'package:extra/source.dart\';\n'
                    '\n'
                    'int caller() => target();\n',
              },
              alsoOnPads: {
                'packages/extra/lib/source.dart': 'int target() => 2;\n',
              },
              configured: false,
            );
            (world, pageId) = await openPull(
              repository,
              number: 9,
              languages: const Languages([Languages.dart]),
            );
          });

          test(
            'when the app asks for the usages of target at its declaration at the head, '
            'then it is its call in packages/extra/lib/caller.dart, the nested package configured for its server too.',
            () async {
              final places = await world.reviews.usages(
                pageId,
                'packages/extra/lib/source.dart',
                ReviewSide.head,
                1,
                4,
              );

              expect(
                [for (final place in places) (place.path, place.line)],
                [('packages/extra/lib/caller.dart', 3)],
              );
            },
            skip: noDartHere,
          );
        },
      );

      group(
        'Given the PR acme/brakes#10 of a Dart workspace, whose root pubspec.yaml lists the package "brakes" at packages/brakes as its member, which names it as `"resolution": workspace`, its key quoted, and whose pubspec.lock git tracks there, its branch "pads" adding the package "support" to the member\'s dependencies, read in Ruddr\'s own clone of the repository, where no `dart pub get` ever ran, by Dart\'s server,',
        () {
          late String repository;

          setUpAll(() async {
            repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              package: 'packages/brakes',
              alsoOnMain: {
                'pubspec.yaml':
                    'name: shop\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    'workspace: [packages/brakes]\n',
                'pubspec.lock':
                    '# Generated by pub\n'
                    '# See https://dart.dev/tools/pub/glossary#lockfile\n'
                    'packages: {}\n'
                    'sdks:\n'
                    '  dart: ">=3.6.0 <4.0.0"\n',
                'packages/brakes/pubspec.yaml':
                    'name: brakes\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    '"resolution": workspace\n',
                'support/pubspec.yaml':
                    'name: support\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n',
              },
              alsoOnPads: {
                'packages/brakes/pubspec.yaml':
                    'name: brakes\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    '"resolution": workspace\n'
                    'dependencies:\n'
                    '  support:\n'
                    '    path: ../../support\n',
              },
              configured: false,
            );
          });

          group('when you open its review,', () {
            late String changes;

            setUpAll(() async {
              final (_, pageId) = await openPull(
                repository,
                number: 10,
                languages: const Languages([Languages.dart]),
              );
              changes = await changesOf(pageId);
            });

            test(
              'then no file git doesn\'t ignore changed there for it, the workspace\'s pubspec.lock as git holds it.',
              () {
                expect(changes, isEmpty);
              },
              skip: noDartHere,
            );
          });
        },
      );

      group(
        'Given the PR acme/brakes#11 of a Dart workspace, whose root pubspec.yaml lists the package "brakes" at packages/brakes as its member, which still tracks the pubspec.lock it had standing alone, as the workspace\'s root tracks its own, its branch "pads" having gripAt in packages/brakes/lib/brake.dart divide by 3 rather than 2, read in Ruddr\'s own clone of the repository, where no `dart pub get` ever ran, by Dart\'s server,',
        () {
          late String repository;

          setUpAll(() async {
            const lock =
                '# Generated by pub\n'
                '# See https://dart.dev/tools/pub/glossary#lockfile\n'
                'packages: {}\n'
                'sdks:\n'
                '  dart: ">=3.6.0 <4.0.0"\n';
            repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              package: 'packages/brakes',
              alsoOnMain: {
                'pubspec.yaml':
                    'name: shop\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    'workspace: [packages/brakes]\n',
                'pubspec.lock': lock,
                'packages/brakes/pubspec.yaml':
                    'name: brakes\n'
                    'environment:\n'
                    '  sdk: ^3.6.0\n'
                    'resolution: workspace\n',
                'packages/brakes/pubspec.lock': lock,
              },
              configured: false,
            );
          });

          group('when you open its review,', () {
            late String changes;

            setUpAll(() async {
              final (_, pageId) = await openPull(
                repository,
                number: 11,
                languages: const Languages([Languages.dart]),
              );
              changes = await changesOf(pageId);
            });

            test(
              'then no file git doesn\'t ignore changed there for it, both pubspec.lock files as git holds them.',
              () {
                expect(changes, isEmpty);
              },
              skip: noDartHere,
            );
          });
        },
      );

      group(
        'Given the PR acme/brakes#12 of the package "brakes", its branch "pads" having gripAt in lib/brake.dart divide by 3 rather than 2, read in Ruddr\'s own clone of the repository by a language whose configuring command writes .dart_tool/package_config.json, which git ignores, rewrites lib/brake.dart and leaves the file "unread", which git can\'t read, so its head can\'t be put back,',
        () {
          late String repository;

          setUpAll(() async {
            repository = await brakesOnPads(
              mainDivisor: 2,
              drumOnMain: 'gripAt(speed)',
              padsDivisor: 3,
              drumOnPads: 'gripAt(speed)',
              configured: false,
            );
          });

          group('when you open its review,', () {
            late String changes;
            late bool configured;

            setUpAll(() async {
              final (_, pageId) = await openPull(
                repository,
                number: 12,
                languages: const Languages([
                  Language(
                    id: 'dart',
                    extensions: ['.dart'],
                    command: ['sh', '-c', 'exit 1'],
                    configuring: Configuring(
                      root: 'pubspec.yaml',
                      writes: '.dart_tool/package_config.json',
                      arguments: [
                        '-c',
                        'mkdir -p .dart_tool && '
                            'echo {} > .dart_tool/package_config.json && '
                            'echo rewritten > lib/brake.dart && '
                            'echo unread > unread && chmod 000 unread',
                      ],
                    ),
                  ),
                ]),
              );
              final worktree = await worktreeOf(pageId);
              changes = await changesOf(pageId);
              configured = await File(
                '$worktree/.dart_tool/package_config.json',
              ).exists();
            });

            test(
              'then its head is as the PR\'s commit has it, nothing the command wrote there.',
              () {
                expect(changes, isEmpty);
              },
            );

            test(
              'then its head holds no configuration, its server answering from the files it opens.',
              () {
                expect(configured, isFalse);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
