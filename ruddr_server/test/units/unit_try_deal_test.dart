@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/ci_deal.dart';
import 'package:ruddr_server/src/units/try_deal.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/ci_repository.dart';
import 'support/job_checkout.dart' show testPasses;
import 'support/try_team.dart';

/// The machines a member's try waits for and holds are those its files take
/// (S733): the server deals them as it's asked, and its commit says what each
/// machine runs, so GitHub's workflow has no deal to make first. A large one
/// goes on part of them, its files dealt again over those free (S742).
void main() {
  withServerpod(
    'A member\'s try, dealt as it\'s asked',
    (sessionBuilder, _) {
      group(
        'Given a project whose checks run ruddr_server/test/chats\' 16 test files on 4 machines and ruddr_flutter/test/shell\'s 192 on 2, '
        'and whose tries run by Ruddr\'s own try.yml, 60 machines at most,',
        () {
          late TryTeam team;

          setUp(() async {
            team = await _team(sessionBuilder, machines: 60, appFiles: 192);
          });

          test(
            'when a try of one server file is asked for, '
            'then its commit has one machine run it, with the server part\'s setup.',
            () async {
              final branch = await _asked(team, 'lands', [
                'ruddr_server/test/chats/s10_test.dart',
              ]);

              final (:jobs, :left) = await _dealOf(team, branch);
              expect(_filesOf(jobs), {
                'server-1': ['test/chats/s10_test.dart'],
              });
              expect(jobs.single.needs, 'hc');
              expect(left, isEmpty);
            },
          );

          test(
            'when a try of the app\'s 192 files is asked for, '
            'then its commit has 2 machines run 96 each, as a check has them, each file once.',
            () async {
              final files = [
                for (var n = 10; n < 202; n++) 'test/shell/a${n}_test.dart',
              ];

              final branch = await _asked(team, 'lands', [
                for (final file in files) 'ruddr_flutter/$file',
              ]);

              final dealt = _filesOf((await _dealOf(team, branch)).jobs);
              expect(
                [for (final each in dealt.values) each.length],
                List.filled(2, 96),
              );
              expect([
                for (final each in dealt.values) ...each,
              ], unorderedEquals(files));
            },
          );

          test(
            'when a try of the server part\'s whole folder is asked for, '
            'then its commit has as many machines run it as a check has.',
            () async {
              final branch = await _asked(team, 'lands', [
                'ruddr_server/test/chats',
              ]);

              expect(
                [
                  for (final MapEntry(:key, :value) in _filesOf(
                    (await _dealOf(team, branch)).jobs,
                  ).entries)
                    '$key ${value.length}',
                ],
                [for (var place = 1; place <= 4; place++) 'server-$place 4'],
              );
            },
          );

          test(
            'when a try of a folder that holds a new test file git isn\'t told of is asked for, '
            'then its commit has the files git tracks there run, and not that one.',
            () async {
              final printed = await team.world.tries.ask(
                team.implementer.token,
                await team.folder(
                  'lands',
                  files: {
                    'ruddr_server/test/pairing/told_test.dart': testPasses,
                    'ruddr_server/test/pairing/draft_test.dart': testPasses,
                  },
                  told: ['ruddr_server/test/pairing/told_test.dart'],
                ),
                ['ruddr_server/test/pairing'],
              );

              expect(
                _filesOf((await _dealOf(team, _branchOf(printed))).jobs),
                {
                  'server-1': ['test/pairing/told_test.dart'],
                },
              );
            },
          );

          group(
            'when a try of a script, a folder that holds no test and a server file is asked for,',
            () {
              late String? refused;

              setUp(() async {
                refused = await _refusalOf(
                  _asked(team, 'lands', [
                    'tool/ci/server.sh',
                    'tool/ci',
                    'ruddr_server/test/chats/s10_test.dart',
                  ]),
                );
              });

              test('then it\'s refused at once, naming the two with why.', () {
                expect(
                  refused,
                  'nothing was pushed: tool/ci/server.sh isn\'t a test file, '
                  'as its name doesn\'t end in _test.dart\n'
                  'tool/ci holds no test file',
                );
              });

              test('then GitHub took no push.', () {
                expect(
                  File('${team.lands.remote}/received').existsSync(),
                  false,
                );
              });
            },
          );
        },
      );

      group(
        'Given a project whose checks run ruddr_server/test/chats\' 16 test files on 4 machines, '
        'and whose tries run by Ruddr\'s own try.yml, GitHub running 5 machines at once for it, '
        'and a try of that folder on GitHub,',
        () {
          late TryTeam team;
          late String first;

          setUp(() async {
            team = await _team(sessionBuilder, machines: 5);
            first = await _asked(team, 'lands', ['ruddr_server/test/chats']);
          });

          test(
            'when one of a single file is asked for before GitHub says anything of the first, '
            'then it goes at once, on the machine the first left.',
            () async {
              final second = await _asked(team, 'lands-2', [
                'ruddr_server/test/chats/s10_test.dart',
              ]);

              expect(team.pushesOf(second), ['made']);
            },
          );

          test(
            'when one of eight files, which take two machines, is asked for, two of the folder\'s files go from main as it waits, and the first\'s run ends, '
            'then it goes with its deal as it was asked.',
            () async {
              final second = await _asked(team, 'lands-2', [
                for (var n = 10; n < 18; n++)
                  'ruddr_server/test/chats/s${n}_test.dart',
              ]);
              final before = team.pushesOf(second);
              await team.world.git(team.world.repositoryOf(team.coordinator), [
                'rm',
                '-q',
                'ruddr_server/test/chats/s12_test.dart',
                'ruddr_server/test/chats/s13_test.dart',
              ]);
              await team.world.commitWriting(team.coordinator, {
                'ruddr_server/test/chats/s90_test.dart': testPasses,
              });
              await team.runs(first, run: '81', jobs: {'server 1': 'pass'});
              await team.ends(
                '81',
                report: {'result.json': passedWith(tests: 16)},
              );
              await team.aMinutePasses();

              expect(before, isEmpty);
              expect(_filesOf((await _dealOf(team, second)).jobs), {
                'server-1': [
                  'test/chats/s10_test.dart',
                  'test/chats/s12_test.dart',
                  'test/chats/s14_test.dart',
                  'test/chats/s16_test.dart',
                ],
                'server-2': [
                  'test/chats/s11_test.dart',
                  'test/chats/s13_test.dart',
                  'test/chats/s15_test.dart',
                  'test/chats/s17_test.dart',
                ],
              });
            },
          );
        },
      );

      group(
        'Given a project whose checks run ruddr_server/test/chats\' 16 test files on 4 machines and ruddr_flutter/test/shell\'s 1,152 on 12, '
        'and whose tries run by Ruddr\'s own try.yml, GitHub running 12 machines at once for it, '
        'and a try of the server\'s folder on 4 of them,',
        () {
          late TryTeam team;

          setUpAll(() async {
            team = await _team(sessionBuilder, machines: 12, appFiles: 1152);
            await _asked(team, 'lands', ['ruddr_server/test/chats']);
          });

          group('when a try of the app\'s folder is asked for,', () {
            late String printed;
            late Map<String, List<String>> dealt;

            setUpAll(() async {
              printed = await _ask(team, 'lands-2', [
                'ruddr_flutter/test/shell',
              ]);
              dealt = _filesOf(
                (await _dealOf(team, _branchOf(printed))).jobs,
              );
            });

            test('then its commit has the 8 free run it (S742).', () {
              expect(dealt, hasLength(8));
            });

            test('then each of its files is run once.', () {
              expect(
                [for (final each in dealt.values) ...each],
                unorderedEquals([
                  for (var n = 10; n < 1162; n++) 'test/shell/a${n}_test.dart',
                ]),
              );
            });

            test('then its member is told how many it runs on.', () {
              expect(
                printed,
                contains(
                  ' · on GitHub · takes 8 machines in place of 12 · ',
                ),
              );
            });
          });
        },
      );

      group(
        'Given a project whose checks run ruddr_server/test/chats\' 16 test files on 4 machines and ruddr_flutter/test/shell\'s 1,824 on 19, '
        'and whose tries run by Ruddr\'s own try.yml, GitHub running 20 machines at once for it, '
        'and a try of 1,344 of the app\'s files on 14 of them, and one of all 1,824 after it,',
        () {
          late TryTeam team;
          late String running;
          late String folder;
          late String large;

          setUp(() async {
            team = await _team(sessionBuilder, machines: 20, appFiles: 1824);
            running = await _asked(team, 'lands', [
              for (var n = 10; n < 1354; n++)
                'ruddr_flutter/test/shell/a${n}_test.dart',
            ]);
            folder = await team.folder('lands-2');
            large = _branchOf(
              await team.world.tries.ask(team.implementer.token, folder, [
                'ruddr_flutter/test/shell',
              ]),
            );
          });

          test(
            'when its member asks for the one of 1,824 again, '
            'then it\'s told how many machines it goes once are free, a third of its own, and how many are (S742).',
            () async {
              final printed = await team.world.tries.ask(
                team.implementer.token,
                folder,
                ['ruddr_flutter/test/shell'],
              );

              expect(
                printed,
                contains(
                  ' · asked for already · waits for room, next in line · goes once 7 machines are free, 6 now · takes up to 19 machines · ',
                ),
              );
            },
          );

          test(
            'when a try of one server file is asked for, '
            'then it goes past the one of 1,824, which still waits.',
            () async {
              final small = await _asked(team, 'lands-3', [
                'ruddr_server/test/chats/s10_test.dart',
              ]);

              expect(
                [team.pushesOf(small), team.pushesOf(large)],
                [
                  ['made'],
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when a minute passes with one of the 14 machines done, '
            'then the one of 1,824 goes on the 7 free (S742).',
            () async {
              await team.runs(
                running,
                run: '81',
                jobs: {
                  'app 1': 'pass',
                  for (var at = 2; at <= 14; at++) 'app $at': 'running',
                },
              );
              await team.aMinutePasses();

              expect((await _dealOf(team, large)).jobs, hasLength(7));
            },
          );
        },
      );

      test(
        'Given a project for which GitHub runs 20 machines at once, whose lands hold 16 of them, '
        'and whose checks run ruddr_flutter/test/shell\'s 1,152 test files on 12 machines, '
        'when a try of that folder and a server file is asked for, '
        'then it goes on the 12 kept for tries, one of them the server\'s, each file once.',
        () async {
          final team = await _team(
            sessionBuilder,
            machines: 20,
            appFiles: 1152,
            passed: {
              'S80': {'s80.txt': 'S80\n'},
            },
          );
          await team.lands.land('S80');
          await team.gh.checksOn(await team.lands.headOf('unit/S80'), {
            'project': 'pass',
            for (var at = 1; at <= 16; at++) 'server $at': 'running',
          }, run: '7');
          await team.lands.aMinutePasses();

          final branch = await _asked(team, 'lands', [
            'ruddr_flutter/test/shell',
            'ruddr_server/test/chats/s10_test.dart',
          ]);

          final dealt = _filesOf((await _dealOf(team, branch)).jobs);
          expect(dealt.keys.where((folder) => folder.startsWith('app')), [
            for (var place = 1; place <= 11; place++) 'app-$place',
          ]);
          expect(dealt['server-1'], ['test/chats/s10_test.dart']);
          expect({for (final each in dealt.values) ...each}, hasLength(1153));
        },
      );

      test(
        'Given a member\'s folder with 700 new test files of the app\'s, whose names come to over the 65,536 characters GitHub keeps of a message, '
        'when a try of their folder is asked for, '
        'then its commit names the folder and the 8 machines they take, for the workflow\'s first job to deal.',
        () async {
          final team = await _team(sessionBuilder, machines: 60);
          final files = [
            for (var n = 100; n < 800; n++)
              'ruddr_flutter/test/shell/long/${'a_long_name_' * 7}${n}_test.dart',
          ];

          final printed = await team.world.tries.ask(
            team.implementer.token,
            await team.folder(
              'lands',
              files: {for (final file in files) file: testPasses},
              told: ['ruddr_flutter/test/shell/long'],
            ),
            ['ruddr_flutter/test/shell/long'],
          );

          expect(files.join(',').length, greaterThan(65536));
          expect(
            await _messageOf(team, _branchOf(printed)),
            'try: server-implementer-${numberIn(printed)}\n\n'
            'machines 8\n'
            'ruddr_flutter/test/shell/long',
          );
        },
      );

      test(
        'Given a member\'s folder whose try.yml is from before Ruddr dealt the tries, '
        'when a try of five of the server\'s files is asked for, '
        'then its commit names them and the two machines they take, for its first job to deal.',
        () async {
          final team = await _team(sessionBuilder, machines: 60);

          final printed = await team.world.tries.ask(
            team.implementer.token,
            await team.folder(
              'lands',
              files: {
                _workflow: 'jobs:\n  deal:\n    run: dart tool/ci_try.dart\n',
              },
            ),
            [
              'ruddr_server/test/chats/s10_test.dart',
              'ruddr_server/test/chats/s11_test.dart',
              'ruddr_server/test/chats/s12_test.dart',
              'ruddr_server/test/chats/s13_test.dart',
              'ruddr_server/test/chats/s14_test.dart',
            ],
          );

          expect(
            await _messageOf(team, _branchOf(printed)),
            'try: server-implementer-${numberIn(printed)}\n\n'
            'machines 2\n'
            'ruddr_server/test/chats/s10_test.dart\n'
            'ruddr_server/test/chats/s11_test.dart\n'
            'ruddr_server/test/chats/s12_test.dart\n'
            'ruddr_server/test/chats/s13_test.dart\n'
            'ruddr_server/test/chats/s14_test.dart',
          );
        },
      );

      test(
        'Given a member\'s folder that moves the checks\' workflow, which says how each part is set up, to a file of another name, '
        'when a try of one server file is asked for, '
        'then its commit names it, for the folder\'s own first job to deal.',
        () async {
          final team = await _team(sessionBuilder, machines: 60);
          final folder = await team.folder('lands');
          await team.world.git(folder, [
            'mv',
            '.github/workflows/ci.yml',
            '.github/workflows/checks.yml',
          ]);

          final printed = await team.world.tries.ask(
            team.implementer.token,
            folder,
            ['ruddr_server/test/chats/s10_test.dart'],
          );

          expect(
            tryAskedIn(await _messageOf(team, _branchOf(printed))).paths,
            ['ruddr_server/test/chats/s10_test.dart'],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

const _workflow = '.github/workflows/try.yml';

/// A team whose tries run by this repository's own `try.yml`, GitHub running
/// [machines] at once for it, main holding how a check deals its server
/// part's 16 test files, `s10` to `s25`, and its app part's [appFiles], from
/// `a10`, and them, and [passed] passed.
Future<TryTeam> _team(
  TestSessionBuilder sessionBuilder, {
  required int machines,
  int appFiles = 1,
  Map<String, Map<String, String>> passed = const {},
}) => TryTeam.start(
  sessionBuilder,
  tries: 'tries: { workflow: try.yml, machines: $machines }',
  committed: {
    _workflow: File('../$_workflow').readAsStringSync(),
    ...twoPartsChecks(serverNeeds: 'hc', appNeeds: 'chromium'),
    for (var n = 10; n < 26; n++)
      'ruddr_server/test/chats/s${n}_test.dart': testPasses,
    for (var n = 10; n < 10 + appFiles; n++)
      'ruddr_flutter/test/shell/a${n}_test.dart': testPasses,
  },
  passed: passed,
);

/// server-implementer's try of [paths] from a folder of its own at main,
/// [folder]; returns its branch.
Future<String> _asked(TryTeam team, String folder, List<String> paths) async =>
    _branchOf(await _ask(team, folder, paths));

/// The same try; returns its line.
Future<String> _ask(TryTeam team, String folder, List<String> paths) async =>
    team.world.tries.ask(
      team.implementer.token,
      await team.folder(folder),
      paths,
    );

/// The branch of server-implementer's try whose call printed [line].
String _branchOf(String line) => 'try/server-implementer-${numberIn(line)}';

/// The message of the commit [branch] is at on GitHub.
Future<String> _messageOf(TryTeam team, String branch) =>
    team.world.git(team.lands.remote, ['log', '-1', '--format=%B', branch]);

/// What the commit [branch] is at on GitHub has each machine run.
Future<TryDeal> _dealOf(TryTeam team, String branch) async =>
    tryDealOf(await _messageOf(team, branch));

/// The files each of [jobs]' machines runs, by its folder's name.
Map<String, List<String>> _filesOf(List<FlakeJob> jobs) => {
  for (final job in jobs) flakeFolder(job): tryFilesOf(job),
};

/// The words [asking] is refused with; null for one that isn't.
Future<String?> _refusalOf(Future<String> asking) async {
  try {
    await asking;
    return null;
  } on AgentException catch (error) {
    return error.message;
  }
}
