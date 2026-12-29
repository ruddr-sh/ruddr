import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/ci_deal.dart';
import 'package:ruddr_server/src/units/dealt_here.dart';
import 'package:ruddr_server/src/units/try_deal.dart';
import 'package:test/test.dart';

import '../../tool/ci_try.dart';
import '../projects/support/folders.dart';
import 'support/app_suite.dart';
import 'support/ci_repository.dart';
import 'support/job_checkout.dart';

/// A member's tests on GitHub's machines (S675; .github/workflows/try.yml):
/// what each machine runs, for what the branch's commit asks, and what they
/// came to, as Ruddr tells the member.
void main() {
  setUpAll(compileJobTools);

  /// The files each of [jobs]' machines runs, by its folder's name.
  Map<String, List<String>> filesOf(List<FlakeJob> jobs) => {
    for (final job in jobs)
      flakeFolder(job): job.runs.single.substring('files:'.length).split(','),
  };

  /// The files each part of [jobs] runs, over all its machines, sorted.
  Map<String, List<String>> filesByPart(List<FlakeJob> jobs) {
    final files = <String, List<String>>{};
    for (final job in jobs) {
      files
          .putIfAbsent(job.part, () => [])
          .addAll(job.runs.single.substring('files:'.length).split(','));
    }
    return {
      for (final MapEntry(key: part, value: run) in files.entries)
        part: run..sort(),
    };
  }

  group(
    'Given a repository whose server part runs ruddr_server/test/chats\' 16 test files, on 4 machines in a check, and whose app part runs ruddr_flutter/test/shell\'s 480, on 5,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await repositoryOfTwoParts(
          serverNeeds: 'hc',
          appNeeds: 'chromium',
          files: [
            for (var n = 10; n < 26; n++)
              'ruddr_server/test/chats/s${n}_test.dart',
            for (var n = 10; n < 490; n++)
              'ruddr_flutter/test/shell/a${n}_test.dart',
          ],
        );
      });

      test(
        'when a try of six server files and one app file is dealt, 20 machines at most, '
        'then the server\'s take 2 machines, 4 files a machine at most as in a check, and the app\'s 1, each with its part\'s setup.',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 20,
            paths: [
              for (var n = 10; n < 16; n++)
                'ruddr_server/test/chats/s${n}_test.dart',
              'ruddr_flutter/test/shell/a10_test.dart',
            ],
          ));

          expect(filesOf(jobs), {
            'server-1': [
              'test/chats/s10_test.dart',
              'test/chats/s12_test.dart',
              'test/chats/s14_test.dart',
            ],
            'server-2': [
              'test/chats/s11_test.dart',
              'test/chats/s13_test.dart',
              'test/chats/s15_test.dart',
            ],
            'app-1': ['test/shell/a10_test.dart'],
          });
          expect(
            [for (final job in jobs) job.needs],
            ['hc', 'hc', 'chromium'],
          );
        },
      );

      test(
        'when a try of the app\'s whole folder and one server file is dealt, 5 machines at most, '
        'then it takes 5, the app\'s 480 files over 4 of them, each file once.',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 5,
            paths: [
              'ruddr_flutter/test/shell/',
              'ruddr_server/test/chats/s10_test.dart',
            ],
          ));

          final files = filesOf(jobs);
          expect(
            [
              for (final MapEntry(:key, :value) in files.entries)
                '$key ${value.length}',
            ],
            ['app-1 120', 'app-2 120', 'app-3 120', 'app-4 120', 'server-1 1'],
          );
          expect(
            {for (final each in files.values) ...each},
            hasLength(481),
          );
        },
      );
    },
  );

  group(
    'Given a repository whose server part runs ruddr_server/test/chats, whose units part runs ruddr_server/test/units and whose app part runs ruddr_flutter/test/shell, each with a test file, '
    'and which holds ruddr_server/test/reviews/a_test.dart, ruddr_server/test/start_test.dart, ruddr_flutter/test/names_test.dart, tool/test/a_test.dart and ruddr_flutter/integration_test/rail_test.dart, which no part runs,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await repositoryOfTwoParts(
          serverNeeds: 'hc',
          appNeeds: 'chromium',
          files: [
            'ruddr_server/test/chats/a_test.dart',
            'ruddr_server/test/units/a_test.dart',
            'ruddr_flutter/test/shell/a_test.dart',
            'ruddr_server/test/reviews/a_test.dart',
            'ruddr_server/test/start_test.dart',
            'ruddr_flutter/test/names_test.dart',
            'tool/test/a_test.dart',
            'ruddr_flutter/integration_test/rail_test.dart',
          ],
          written: {
            'tool/ci/units.sh': 'package=ruddr_server\ntests="test/units"\n',
          },
        );
      });

      test(
        'when a try of ruddr_server/test/reviews/a_test.dart is dealt, '
        'then a machine runs it as the server part\'s, with that part\'s setup.',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_server/test/reviews/a_test.dart'],
          ));

          expect(filesOf(jobs), {
            'server-1': ['test/reviews/a_test.dart'],
          });
          expect(jobs.single.needs, 'hc');
        },
      );

      test(
        'when a try of ruddr_flutter/test/names_test.dart is dealt, '
        'then a machine runs it as the app part\'s, with that part\'s setup.',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_flutter/test/names_test.dart'],
          ));

          expect(filesOf(jobs), {
            'app-1': ['test/names_test.dart'],
          });
          expect(jobs.single.needs, 'chromium');
        },
      );

      test(
        'when a try of ruddr_server/test is dealt, '
        'then the server part\'s machines run its own file and the two no part runs, and the units part\'s its own.',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_server/test'],
          ));

          expect(filesByPart(jobs), {
            'server': [
              'test/chats/a_test.dart',
              'test/reviews/a_test.dart',
              'test/start_test.dart',
            ],
            'units': ['test/units/a_test.dart'],
          });
        },
      );

      test(
        'when a try of a file of each part\'s and of each no part runs is dealt, '
        'then each file is run once, by its package\'s part.',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/chats/a_test.dart',
              'ruddr_server/test/units/a_test.dart',
              'ruddr_flutter/test/shell/a_test.dart',
              'ruddr_server/test/reviews/a_test.dart',
              'ruddr_flutter/test/names_test.dart',
              'tool/test/a_test.dart',
            ],
          ));

          expect(filesByPart(jobs), {
            'server': ['test/chats/a_test.dart', 'test/reviews/a_test.dart'],
            'units': ['test/units/a_test.dart'],
            'app': ['test/names_test.dart', 'test/shell/a_test.dart'],
            'tool': ['test/a_test.dart'],
          });
        },
      );

      test(
        'when the tool part runs tool/test, as a step of the client\'s job, and a try of tool/test/a_test.dart is dealt, '
        'then one machine runs it (S842).',
        () async {
          await File(
            '$repository/tool/ci/tool.sh',
          ).writeAsString('package=tool\ntests="test"\n');
          addTearDown(() => File('$repository/tool/ci/tool.sh').delete());

          final (:jobs, left: _) = _dealt(repository, (
            machines: 20,
            paths: ['tool/test/a_test.dart'],
          ));

          expect(filesOf(jobs), {
            'tool-1': ['test/a_test.dart'],
          });
        },
      );

      test(
        'when a try of a file that isn\'t there, a file that\'s no test, one in no package\'s tests and a folder with none is dealt, '
        'then it\'s refused, naming each with why.',
        () {
          expect(
            _refusalOf(repository, [
              'ruddr_server/test/reviews/gone_test.dart',
              'tool/ci/server.sh',
              'ruddr_flutter/integration_test/rail_test.dart',
              'tool/ci',
            ]),
            'ruddr_server/test/reviews/gone_test.dart isn\'t there\n'
            'tool/ci/server.sh isn\'t a test file, as its name doesn\'t end '
            'in _test.dart\n'
            'ruddr_flutter/integration_test/rail_test.dart is in none of '
            'ruddr_server/test/, ruddr_flutter/test/, ruddr_client/test/, '
            'tool/test/\n'
            'tool/ci holds no test file',
          );
        },
      );

      test(
        'when a try of ruddr_flutter/integration_test is dealt, '
        'then it\'s refused, naming the file there, which is in no package\'s tests.',
        () {
          expect(
            _refusalOf(repository, ['ruddr_flutter/integration_test']),
            'ruddr_flutter/integration_test/rail_test.dart is in none of '
            'ruddr_server/test/, ruddr_flutter/test/, ruddr_client/test/, '
            'tool/test/',
          );
        },
      );

      test(
        'when a try of ruddr_flutter/integration_test/rail_test.dart and ruddr_flutter/test/names_test.dart is dealt, '
        'then a machine runs names_test.dart, and rail_test.dart is left out, as it\'s in no package\'s tests.',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_flutter/integration_test/rail_test.dart',
              'ruddr_flutter/test/names_test.dart',
            ],
          ));

          expect(
            [filesOf(jobs), left],
            [
              {
                'app-1': ['test/names_test.dart'],
              },
              {
                'ruddr_flutter/integration_test/rail_test.dart':
                    'is in none of ruddr_server/test/, ruddr_flutter/test/, '
                    'ruddr_client/test/, tool/test/',
              },
            ],
          );
        },
      );

      group('when a try of ruddr_flutter is dealt,', () {
        late TryDeal deal;

        setUpAll(() {
          deal = _dealt(repository, (machines: 20, paths: ['ruddr_flutter']));
        });

        test('then the app part\'s machines run its package\'s tests.', () {
          expect(filesByPart(deal.jobs), {
            'app': ['test/names_test.dart', 'test/shell/a_test.dart'],
          });
        });

        test(
          'then integration_test\'s file is left out, with why.',
          () {
            expect(deal.left, {
              'ruddr_flutter/integration_test/rail_test.dart':
                  'is in none of ruddr_server/test/, ruddr_flutter/test/, '
                  'ruddr_client/test/, tool/test/',
            });
          },
        );
      });
    },
  );

  group(
    'Given a repository whose dart_test.yaml skips the tests tagged service as they build it, '
    'and whose ruddr_server/test/pairing holds pairs_test.dart, here_test.dart, tagged here, built_test.dart, tagged service, and mac_test.dart, which runs on a Mac alone (@TestOn),',
    () {
      late String repository;

      setUpAll(() async {
        repository = await repositoryOfTwoParts(
          serverNeeds: 'hc',
          appNeeds: 'chromium',
          files: ['ruddr_server/test/chats/a_test.dart'],
          written: {
            'ruddr_server/dart_test.yaml':
                'tags:\n  here: {}\n  service:\n    skip: builds it\n',
            'ruddr_server/test/pairing/pairs_test.dart': testPasses,
            'ruddr_server/test/pairing/here_test.dart':
                "@Tags(['here'])\nlibrary;\n\n$testPasses",
            'ruddr_server/test/pairing/built_test.dart':
                "@Tags(['service'])\nlibrary;\n\n$testPasses",
            'ruddr_server/test/pairing/mac_test.dart':
                "@TestOn('mac-os')\nlibrary;\n\n$testPasses",
          },
        );
      });

      test(
        'when a try of built_test.dart and pairs_test.dart is dealt, '
        'then a machine runs pairs_test.dart, and built_test.dart is left out, with the tag that keeps it from there.',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/pairing/built_test.dart',
              'ruddr_server/test/pairing/pairs_test.dart',
            ],
          ));

          expect(
            [filesOf(jobs), left],
            [
              {
                'server-1': ['test/pairing/pairs_test.dart'],
              },
              {
                'ruddr_server/test/pairing/built_test.dart':
                    'is tagged service, which dart_test.yaml skips: builds it',
              },
            ],
          );
        },
      );

      test(
        'when a try of here_test.dart and pairs_test.dart is dealt, '
        'then a machine runs pairs_test.dart, and here_test.dart is left out, as it runs on a machine of yours alone.',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/pairing/here_test.dart',
              'ruddr_server/test/pairing/pairs_test.dart',
            ],
          ));

          expect(
            [filesOf(jobs), left],
            [
              {
                'server-1': ['test/pairing/pairs_test.dart'],
              },
              {
                'ruddr_server/test/pairing/here_test.dart':
                    'is tagged here, so it runs on a machine of yours alone',
              },
            ],
          );
        },
      );

      test(
        'when a try of here_test.dart, built_test.dart and the folder ruddr_server/test/chats is dealt, '
        'then a machine runs the folder\'s file, and the two are left out, each with why.',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/pairing/here_test.dart',
              'ruddr_server/test/pairing/built_test.dart',
              'ruddr_server/test/chats',
            ],
          ));

          expect(
            [filesOf(jobs), left],
            [
              {
                'server-1': ['test/chats/a_test.dart'],
              },
              {
                'ruddr_server/test/pairing/here_test.dart':
                    'is tagged here, so it runs on a machine of yours alone',
                'ruddr_server/test/pairing/built_test.dart':
                    'is tagged service, which dart_test.yaml skips: builds it',
              },
            ],
          );
        },
      );

      test(
        'when a try of here_test.dart, built_test.dart and mac_test.dart alone is dealt, '
        'then it\'s refused, naming each with why.',
        () {
          expect(
            _refusalOf(repository, [
              'ruddr_server/test/pairing/here_test.dart',
              'ruddr_server/test/pairing/built_test.dart',
              'ruddr_server/test/pairing/mac_test.dart',
            ]),
            'ruddr_server/test/pairing/here_test.dart is tagged here, so it '
            'runs on a machine of yours alone\n'
            'ruddr_server/test/pairing/built_test.dart is tagged service, '
            'which dart_test.yaml skips: builds it\n'
            'ruddr_server/test/pairing/mac_test.dart runs on mac-os alone, '
            'not on linux',
          );
        },
      );

      test(
        'when a try of ruddr_server/test/pairing is dealt by the workflow\'s first job, as for one that came with no deal, '
        'then it\'s what the server deals (S733).',
        () {
          const asked = (machines: 20, paths: ['ruddr_server/test/pairing']);

          final there = tryDeal(repository, asked, read: readByBatches);

          expect(
            tryDealLine(there),
            tryDealLine(_dealt(repository, asked)),
          );
        },
      );

      test(
        'when a try of built_test.dart, pairs_test.dart and a file that isn\'t there is dealt, '
        'then it\'s refused, naming the one that isn\'t there alone.',
        () {
          expect(
            _refusalOf(repository, [
              'ruddr_server/test/pairing/built_test.dart',
              'ruddr_server/test/pairing/pairs_test.dart',
              'ruddr_server/test/pairing/gone_test.dart',
            ]),
            'ruddr_server/test/pairing/gone_test.dart isn\'t there',
          );
        },
      );

      test(
        'when a try of its four files, each by its name, is dealt, '
        'then what it came to names the three left out, each with why.',
        () async {
          final deal = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/pairing/pairs_test.dart',
              'ruddr_server/test/pairing/here_test.dart',
              'ruddr_server/test/pairing/built_test.dart',
              'ruddr_server/test/pairing/mac_test.dart',
            ],
          ));

          final result = tryResult(
            tryDealOf(tryDealLine(deal)),
            Directory(await scratchFolder('reports')),
          );

          expect(result['left'], {
            'ruddr_server/test/pairing/here_test.dart':
                'is tagged here, so it runs on a machine of yours alone',
            'ruddr_server/test/pairing/built_test.dart':
                'is tagged service, which dart_test.yaml skips: builds it',
            'ruddr_server/test/pairing/mac_test.dart':
                'runs on mac-os alone, not on linux',
          });
        },
      );

      test(
        'when a try of mac_test.dart and pairs_test.dart is dealt, '
        'then a machine runs pairs_test.dart, and mac_test.dart is left out, with the system it runs on (L563).',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: [
              'ruddr_server/test/pairing/mac_test.dart',
              'ruddr_server/test/pairing/pairs_test.dart',
            ],
          ));

          expect(
            [filesOf(jobs), left],
            [
              {
                'server-1': ['test/pairing/pairs_test.dart'],
              },
              {
                'ruddr_server/test/pairing/mac_test.dart':
                    'runs on mac-os alone, not on linux',
              },
            ],
          );
        },
      );

      test(
        'when a try of mac_test.dart alone is dealt, '
        'then it\'s refused, naming it with the system it runs on (L563).',
        () {
          expect(
            _refusalOf(repository, ['ruddr_server/test/pairing/mac_test.dart']),
            'ruddr_server/test/pairing/mac_test.dart runs on mac-os alone, '
            'not on linux',
          );
        },
      );

      group('when a try of ruddr_server/test/pairing is dealt,', () {
        late TryDeal deal;

        setUpAll(() {
          deal = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_server/test/pairing'],
          ));
        });

        test('then a machine runs pairs_test.dart alone.', () {
          expect(filesOf(deal.jobs), {
            'server-1': ['test/pairing/pairs_test.dart'],
          });
        });

        test(
          'then what it came to names the three left out, each with why.',
          () async {
            final result = tryResult(
              tryDealOf(tryDealLine(deal)),
              Directory(await scratchFolder('reports')),
            );

            expect(result['left'], {
              'ruddr_server/test/pairing/built_test.dart':
                  'is tagged service, which dart_test.yaml skips: builds it',
              'ruddr_server/test/pairing/here_test.dart':
                  'is tagged here, so it runs on a machine of yours alone',
              'ruddr_server/test/pairing/mac_test.dart':
                  'runs on mac-os alone, not on linux',
            });
          },
        );
      });
    },
  );

  group(
    'Given a repository whose server part runs ruddr_server/test/chats\' 16 test files, on 4 machines in a check, whose job hc is set up with hc and shells, and whose dart_test.yaml skips the tests tagged hc, '
    'and whose ruddr_server/test/pairing holds pairs_test.dart, core_test.dart, tagged hc, both_test.dart, with a test tagged hc and one with no tag, and suite_test.dart, tagged hc and suite,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await repositoryOfTwoParts(
          serverNeeds: 'grok',
          appNeeds: 'chromium',
          hcNeeds: 'hc shells',
          files: [
            for (var n = 10; n < 26; n++)
              'ruddr_server/test/chats/s${n}_test.dart',
          ],
          written: {
            'ruddr_server/dart_test.yaml':
                'tags:\n  hc:\n    skip: starts a core\n  suite: {}\n',
            'ruddr_server/test/pairing/pairs_test.dart': testPasses,
            'ruddr_server/test/pairing/core_test.dart':
                "@Tags(['hc'])\nlibrary;\n\n$testPasses",
            'ruddr_server/test/pairing/both_test.dart': startsACoreToo,
            'ruddr_server/test/pairing/suite_test.dart':
                "@Tags(['hc', 'suite'])\nlibrary;\n\n$testPasses",
          },
        );
      });

      test(
        'when a try of both_test.dart is dealt, '
        'then a machine runs it as the server part\'s, and one of hc\'s own too, set up as the job hc is (S704).',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_server/test/pairing/both_test.dart'],
          ));

          expect(
            [
              filesOf(jobs),
              {for (final job in jobs) job.part: (job.needs, job.packages)},
              left,
            ],
            [
              {
                'server-1': ['test/pairing/both_test.dart'],
                'hc-1': ['test/pairing/both_test.dart'],
              },
              {
                'server': ('grok', 'ruddr_server'),
                'hc': ('hc shells', 'ruddr_client ruddr_server'),
              },
              <String, String>{},
            ],
          );
        },
      );

      group('when a try of ruddr_server/test/pairing is dealt,', () {
        late TryDeal deal;

        setUpAll(() {
          deal = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_server/test/pairing'],
          ));
        });

        test(
          'then hc\'s machine runs core_test.dart and both_test.dart, and the server part\'s both_test.dart and pairs_test.dart (S704).',
          () {
            expect(filesByPart(deal.jobs), {
              'server': [
                'test/pairing/both_test.dart',
                'test/pairing/pairs_test.dart',
              ],
              'hc': [
                'test/pairing/both_test.dart',
                'test/pairing/core_test.dart',
              ],
            });
          },
        );

        test(
          'then suite_test.dart alone is left out, as the night\'s.',
          () {
            expect(deal.left, {
              'ruddr_server/test/pairing/suite_test.dart':
                  'is tagged suite, which the night alone runs',
            });
          },
        );
      });

      test(
        'when a try of core_test.dart alone is dealt, '
        'then hc\'s machine runs it, and no other machine starts (S704).',
        () {
          final (:jobs, :left) = _dealt(repository, (
            machines: 20,
            paths: ['ruddr_server/test/pairing/core_test.dart'],
          ));

          expect(
            [filesOf(jobs), left],
            [
              {
                'hc-1': ['test/pairing/core_test.dart'],
              },
              <String, String>{},
            ],
          );
        },
      );

      test(
        'when a try of ruddr_server/test/chats and both_test.dart is dealt, 5 machines at most, '
        'then it takes 5, hc\'s one of them and the server part\'s 17 files over the other 4 (S704).',
        () {
          final (:jobs, left: _) = _dealt(repository, (
            machines: 5,
            paths: [
              'ruddr_server/test/chats',
              'ruddr_server/test/pairing/both_test.dart',
            ],
          ));

          expect(
            [
              [for (final job in jobs) flakeFolder(job)],
              filesByPart(jobs)['server']!.length,
            ],
            [
              ['server-1', 'server-2', 'server-3', 'server-4', 'hc-1'],
              17,
            ],
          );
        },
      );

      test(
        'when a try of both_test.dart is dealt, 1 machine at most, '
        'then it\'s refused, as its tests need one of each part\'s (S704).',
        () {
          expect(
            _refusalOf(repository, [
              'ruddr_server/test/pairing/both_test.dart',
            ], machines: 1),
            'its tests are of 2 parts, server, hc, a machine each at least, '
            'and it may take 1',
          );
        },
      );
    },
  );

  test(
    'Given a commit whose message is a title, a blank line, 12 machines, a test file and a folder, '
    'when what it asks is read, '
    'then it asks for that file and that folder on 12 machines at most.',
    () {
      final asked = tryAskedIn('''
try: app-implementer 3

machines 12
ruddr_server/test/chats/a_test.dart
ruddr_flutter/test/shell
''');

      expect(
        [asked.machines, asked.paths],
        [
          12,
          ['ruddr_server/test/chats/a_test.dart', 'ruddr_flutter/test/shell'],
        ],
      );
    },
  );

  test(
    'Given a commit whose message is a title alone, '
    'when what it asks is read, '
    'then it is refused, saying what its message holds.',
    () {
      Object? refused;
      try {
        tryAskedIn('try: app-implementer 3\n');
      } on FlakesException catch (error) {
        refused = error.message;
      }

      expect(
        refused,
        'its commit\'s message asks for no tests: after its title, `machines '
        '<n>`, then a test file or folder a line',
      );
    },
  );

  test(
    'Given the app\'s test files test/shell/a_test.dart, which draws a capture, and test/app_test.dart and test/licences_test.dart, which pass, '
    'when the app\'s job is given a_test.dart alone and a folder for its captures, '
    'then the capture is in that folder.',
    () async {
      final suite = await appSuite({
        'test/app_test.dart': passes,
        'test/licences_test.dart': passes,
        'test/shell/a_test.dart': drawsACapture,
      });
      final captures = '${await scratchFolder('try')}/captures';

      await Process.run(
        '${suite.repository}/tool/ci/app.sh',
        ['1', '1', 'test/shell/a_test.dart'],
        workingDirectory: suite.repository,
        environment: {...suite.environment, 'RUDDR_CAPTURES_DIR': captures},
      );

      expect(File('$captures/drawn.png').existsSync(), isTrue);
    },
  );

  group(
    'Given a try of a passing and a failing test file of tool/test\'s, run on one machine, '
    'when what it came to is told,',
    () {
      late Map<String, Object?> result;

      setUpAll(() async {
        final checkout = await JobCheckout.make(
          tests: {
            'tool/test/a_test.dart': testPasses,
            'tool/test/b_test.dart': testFails('the buoy is out'),
          },
          changes: const {},
        );
        const job = (
          part: 'tool',
          place: 1,
          from: 'tool',
          needs: '',
          packages: '',
          runs: ['files:test/a_test.dart,test/b_test.dart'],
        );
        final reports = await checkout.machineRuns(
          job.part,
          flakeFolder(job),
          job.runs,
        );
        result = tryResult((jobs: [job], left: const {}), reports);
      });

      test('then it didn\'t pass, of 2 tests.', () {
        expect([result['passed'], result['tests']], [false, 2]);
      });

      test('then it names the failing test, with its own words.', () {
        expect(result['failed'], [
          {
            'file': 'tool/test/b_test.dart',
            'name': 'counts',
            'words': 'the buoy is out',
          },
        ]);
      });
    },
  );

  test(
    'Given the server\'s test files test/chats/a_test.dart and test/chats/b_test.dart, which share a batch in a check, '
    'when a try\'s machine runs a_test.dart, '
    'then it runs that file and no other.',
    () async {
      final checkout = await JobCheckout.make(
        tests: {
          for (final folder in ['transcripts', 'chats', 'agents', 'machine'])
            'ruddr_server/test/$folder/a_test.dart': testPasses,
          'ruddr_server/test/chats/b_test.dart': testPasses,
        },
        changes: const {},
      );

      await checkout.machineRuns('server', 'server-1', [
        'files:test/chats/a_test.dart',
      ]);

      expect(checkout.testCalls, [
        ['test/chats/a_test.dart'],
      ]);
    },
  );

  test(
    'Given the server\'s test file test/reviews/a_test.dart, which no part runs, '
    'when a try\'s machine runs it, '
    'then its test passes there, by the server part\'s script.',
    () async {
      final checkout = await JobCheckout.make(
        tests: {
          for (final folder in ['transcripts', 'chats', 'agents', 'machine'])
            'ruddr_server/test/$folder/a_test.dart': testPasses,
          'ruddr_server/test/reviews/a_test.dart': testPasses,
        },
        changes: const {},
      );
      const job = (
        part: 'server',
        place: 1,
        from: 'ruddr_server',
        needs: '',
        packages: '',
        runs: ['files:test/reviews/a_test.dart'],
      );

      final result = tryResult((
        jobs: [job],
        left: const {},
      ), await checkout.machineRuns(job.part, flakeFolder(job), job.runs));

      expect([result['passed'], result['tests']], [true, 1]);
    },
  );

  group(
    'Given the server\'s test/pairing/both_test.dart, whose test tagged hc fails, saying "no core", and whose test with no tag passes, '
    'when a try\'s two machines of it run, the server part\'s and hc\'s, and what it came to is told,',
    () {
      late Map<String, Object?> result;

      setUpAll(() async {
        result = await _onBothMachines(
          'test/pairing/both_test.dart',
          _startsNoCore,
        );
      });

      test('then each of its two tests ran once (S704).', () {
        expect(result['tests'], 2);
      });

      test(
        'then it didn\'t pass, and names the test tagged hc, with its own words (S704).',
        () {
          expect(
            [result['passed'], result['failed'], result['outside']],
            [
              false,
              [
                {
                  'file': 'ruddr_server/test/pairing/both_test.dart',
                  'name': 'starts a core',
                  'words': 'no core',
                },
              ],
              <Object?>[],
            ],
          );
        },
      );
    },
  );

  group(
    'Given the server\'s test/contract/cores_test.dart, whose one group is tagged hc, with no tag on its library, and whose test in it passes, '
    'when a try\'s two machines of it run, the server part\'s and hc\'s, and what it came to is told,',
    () {
      late Map<String, Object?> result;

      setUpAll(() async {
        result = await _onBothMachines('test/contract/cores_test.dart', """
import 'package:test/test.dart';

void main() {
  group('Given a core,', () {
    test('it starts', () {});
  }, tags: ['hc']);
}
""");
      });

      test('then it passed, its test run once (S721).', () {
        expect([result['passed'], result['tests']], [true, 1]);
      });

      test('then no machine is told to have run none of its tests (S721).', () {
        expect(result['outside'], isEmpty);
      });
    },
  );

  test(
    'Given the server\'s test/chats/none_test.dart, which holds no test, '
    'when a try\'s machine runs it alone, and what it came to is told, '
    'then it didn\'t pass, as that machine ran none of its tests.',
    () async {
      final checkout = await JobCheckout.make(
        tests: {
          for (final folder in ['transcripts', 'chats', 'agents', 'machine'])
            'ruddr_server/test/$folder/a_test.dart': testPasses,
          'ruddr_server/test/chats/none_test.dart': 'void main() {}\n',
        },
        changes: const {},
      );
      final job = _machine('server', 'test/chats/none_test.dart');

      final result = tryResult((
        jobs: [job],
        left: const {},
      ), await checkout.machineRuns(job.part, flakeFolder(job), job.runs));

      expect(
        [result['passed'], result['outside']],
        [
          false,
          [
            {'machine': 'server-1', 'why': 'it ran none of its tests'},
          ],
        ],
      );
    },
  );

  test(
    'Given a try on two machines, the first passing its one test, the second lost with no word, '
    'when what it came to is told, '
    'then it didn\'t pass, and names the second, which didn\'t end.',
    () async {
      final reports = Directory(await scratchFolder('reports'));
      await File('${reports.path}/server-1/1.json').create(recursive: true);
      await File('${reports.path}/server-1/1.json').writeAsString(
        [
          {'type': 'start'},
          {
            'type': 'suite',
            'suite': {'id': 0, 'path': 'test/chats/a_test.dart'},
          },
          {
            'type': 'testStart',
            'test': {'id': 1, 'name': 'counts', 'suiteID': 0},
          },
          {
            'type': 'testDone',
            'testID': 1,
            'result': 'success',
            'hidden': false,
          },
        ].map(jsonEncode).join('\n'),
      );
      await File('${reports.path}/server-1/1.ended').writeAsString('0 20\n');
      FlakeJob machine(int place) => (
        part: 'server',
        place: place,
        from: 'ruddr_server',
        needs: '',
        packages: '',
        runs: ['files:test/chats/a_test.dart'],
      );

      final result = tryResult((
        jobs: [machine(1), machine(2)],
        left: const {},
      ), reports);

      expect(
        [result['passed'], result['failed'], result['unfinished']],
        [
          false,
          <Object?>[],
          ['server-2'],
        ],
      );
    },
  );
}

/// What a try of the server's test file [path], which holds [text], came to,
/// run by the server part's machine and by hc's (mechanics only).
Future<Map<String, Object?>> _onBothMachines(String path, String text) async {
  final checkout = await JobCheckout.make(
    tests: {
      for (final folder in ['transcripts', 'chats', 'agents', 'machine'])
        'ruddr_server/test/$folder/a_test.dart': testPasses,
      'ruddr_server/$path': text,
    },
    changes: const {},
  );
  final jobs = [_machine('server', path), _machine('hc', path)];
  late Directory reports;
  for (final job in jobs) {
    reports = await checkout.machineRuns(job.part, flakeFolder(job), job.runs);
  }
  return tryResult((jobs: jobs, left: const {}), reports);
}

/// A try's first machine of [part], which runs the server's test file [path]
/// alone.
FlakeJob _machine(String part, String path) => (
  part: part,
  place: 1,
  from: 'ruddr_server',
  needs: '',
  packages: '',
  runs: ['files:$path'],
);

/// [startsACoreToo] whose test tagged hc fails, saying "no core".
const _startsNoCore = """
import 'package:test/test.dart';

void main() {
  test('counts', () {});

  test('starts a core', () => fail('no core'), tags: ['hc']);
}
""";

/// Why a try of [paths] in [repository], [machines] at most, is refused;
/// null for one that isn't.
String? _refusalOf(
  String repository,
  List<String> paths, {
  int machines = 20,
}) {
  try {
    _dealt(repository, (machines: machines, paths: paths));
  } on FlakesException catch (error) {
    return error.message;
  }
  return null;
}

/// How [asked] is dealt in [repository], as the server deals it.
TryDeal _dealt(String repository, TryAsked asked) =>
    tryDeal(repository, asked, read: readHere);
