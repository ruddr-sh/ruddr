import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/merge_drivers.dart';
import 'support/unit_world.dart';

/// A land commits exactly what passed review, or goes back (S325): its
/// three-way apply merges with git's own merge alone, whatever merge
/// driver your git config defines, so a clean merge holds each line its
/// patch changes as written, and anything else goes back as a patch that
/// doesn't apply, naming its file, nothing of it committed, git's own
/// union, which a project's attributes can name, as well. Your merge
/// driver drv merges every file, by your attributes, with a program in
/// tools/bin under your home, which your login shell's profile puts on the
/// PATH a land's git runs with (S303), and the server's own PATH,
/// /usr/bin:/bin, doesn't reach, as mergiraf in `~/.cargo/bin`. lines.txt
/// is twelve numbered lines, `1` to `12`, one a line.
void main() {
  withServerpod(
    'A land merged by git\'s own merge',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, your merge driver drv running `takes-the-tip %O %A %B`, which answers each merge clean with the tip\'s side alone, '
        'and S80 passed, changing line 6 of lines.txt to six, '
        'and main then moved on to a commit of yours that adds the line yours between lines 3 and 4, inside S80\'s hunk,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;
          late String before;

          setUpAll(() async {
            final (:tools, :home) = await toolsFound(
              profileFolder: 'tools/bin',
              serverPath: '/usr/bin:/bin',
            );
            await takesTheTipProgram('$home/tools/bin/takes-the-tip');
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              tools: tools,
            );
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await mergeDriverIn(
              repository,
              driver: 'drv',
              command: 'takes-the-tip %O %A %B',
              files: '*',
            );
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            before = await world.git(repository, ['rev-parse', 'main']);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\nyours\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when you land S80,', () {
            late String landed;
            late String lines;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              lines = await world.git(repository, ['show', 'main:lines.txt']);
            });

            test('then main holds S80\'s commit after yours.', () {
              expect(landed, 'Yours\nfeat: Add S80');
            });

            test(
              'then lines.txt on main reads your line and S80\'s six both.',
              () {
                expect(lines, '1\n2\n3\nyours\n4\n5\nsix\n7\n8\n9\n10\n11\n12');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, your merge driver drv running `takes-the-tip %O %A %B`, which answers each merge clean with the tip\'s side alone, '
        'and S80 and S81 passed, S80 changing line 6 of lines.txt to six, S81 changing it to SIX, so S81\'s change conflicts with S80\'s once S80 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late String before;

          setUpAll(() async {
            final (:tools, :home) = await toolsFound(
              profileFolder: 'tools/bin',
              serverPath: '/usr/bin:/bin',
            );
            await takesTheTipProgram('$home/tools/bin/takes-the-tip');
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              tools: tools,
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await mergeDriverIn(
              repository,
              driver: 'drv',
              command: 'takes-the-tip %O %A %B',
              files: '*',
            );
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nSIX\n7\n8\n9\n10\n11\n12\n',
              }),
            );
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late String lines;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              lines = await world.git(repository, ['show', 'main:lines.txt']);
              back = await world.unitOf(coordinator, 'S81');
              findings = await world.lineIn(implementer, 'unit S81 findings');
            });

            test('then main holds S80 alone.', () {
              expect(landed, 'feat: Add S80');
            });

            test('then lines.txt on main reads S80\'s six alone.', () {
              expect(lines, '1\n2\n3\n4\n5\nsix\n7\n8\n9\n10\n11\n12');
            });

            test(
              'then S81 went back to server-implementer, with its findings: a blocker that its patch doesn\'t apply, and the file it conflicts in, lines.txt.',
              () {
                expect(
                  [back.status, findings[1], findings.last],
                  [
                    UnitStatus.fixing,
                    startsWith('blocker: its patch doesn\'t apply on main at '),
                    'a conflict in lines.txt',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, its .gitattributes merging notes.txt by git\'s own union, which keeps both sides of a conflict, '
        'and S80 and S81 passed, S80 changing line two of notes.txt to reviewed, S81 changing it to second, so S81\'s change conflicts with S80\'s once S80 landed,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late String repository;
          late String before;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await File(
              '$repository/.gitattributes',
            ).writeAsString('notes.txt merge=union\n');
            await File(
              '$repository/notes.txt',
            ).writeAsString('one\ntwo\nthree\n');
            await world.git(repository, ['add', '.gitattributes', 'notes.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Notes']);
            before = await world.git(repository, ['rev-parse', 'main']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'notes.txt': 'one\nreviewed\nthree\n',
              }),
            );
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S81',
              await world.patchWriting(coordinator, {
                'notes.txt': 'one\nsecond\nthree\n',
              }),
            );
          });

          group('when you land S80 and S81 in one call, a line each,', () {
            late String landed;
            late String notes;
            late TeamUnit back;
            late List<String> findings;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
                'S81',
              ], message: 'feat: Add S80\nfeat: Add S81');
              await world.units.lands;
              landed = await world.git(repository, [
                'log',
                '--reverse',
                '--format=%s',
                '$before..main',
              ]);
              notes = await world.git(repository, ['show', 'main:notes.txt']);
              back = await world.unitOf(coordinator, 'S81');
              findings = await world.lineIn(implementer, 'unit S81 findings');
            });

            test('then main holds S80 alone.', () {
              expect(landed, 'feat: Add S80');
            });

            test('then notes.txt on main reads S80\'s reviewed alone.', () {
              expect(notes, 'one\nreviewed\nthree');
            });

            test(
              'then S81 went back to server-implementer, with its findings: a blocker that its patch doesn\'t apply, and the file it conflicts in, notes.txt.',
              () {
                expect(
                  [back.status, findings[1], findings.last],
                  [
                    UnitStatus.fixing,
                    startsWith('blocker: its patch doesn\'t apply on main at '),
                    'a conflict in notes.txt',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, your git config\'s apply.whitespace fix, which strips the trailing whitespace of each line a patch adds, '
        'and S80 passed, changing line 6 of lines.txt to "six " with a trailing space,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await world.git(repository, ['config', 'apply.whitespace', 'fix']);
            await File(
              '$repository/lines.txt',
            ).writeAsString('1\n2\n3\n4\n5\n6\n7\n8\n9\n10\n11\n12\n');
            await world.git(repository, ['add', 'lines.txt']);
            await world.git(repository, ['commit', '-q', '-m', 'Lines']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'lines.txt': '1\n2\n3\n4\n5\nsix \n7\n8\n9\n10\n11\n12\n',
              }),
            );
          });

          test(
            'when you land S80, '
            'then lines.txt on main reads its line 6 as S80 wrote it, "six " with its trailing space.',
            () async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'feat: Add S80');
              await world.units.lands;
              final lines = await world.git(repository, [
                'show',
                'main:lines.txt',
              ]);

              expect(lines, '1\n2\n3\n4\n5\nsix \n7\n8\n9\n10\n11\n12');
            },
          );
        },
      );

      group(
        'Given a merge driver that reports success while keeping the original line "left out." as it did for L317, '
        'and talk.dart holding AccountTalk\'s doc and printed()\'s doc, as L317\'s base had them, '
        'and S80 passed, making the doc\'s line "left out." three lines, as L317 did, '
        'and main then moved on to a commit of yours making printed()\'s doc name Antigravity\'s `agy models`, lower in talk.dart, as L274 did,',
        () {
          const baseLine = '/// left out.';
          const reviewedLine =
              '/// left out. A program that ends before it answers fails with the last';
          late UnitWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            final (:tools, :home) = await toolsFound(
              profileFolder: 'tools/bin',
              serverPath: '/usr/bin:/bin',
            );
            await restoresBaseLineProgram('$home/tools/bin/restores-base-line');
            world = await UnitWorld.start(
              sessionBuilder,
              team: quietTeam,
              tools: tools,
            );
            coordinator = await world.coordinator();
            final implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            final reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
''');
            repository = world.repositoryOf(coordinator);
            await mergeDriverIn(
              repository,
              driver: 'drv',
              command:
                  'restores-base-line %O %A %B "$reviewedLine" "$baseLine"',
              files: '*',
            );
            await File('$repository/talk.dart').writeAsString(
              '/// One run of a vendor\'s program, spoken to in JSON lines: each line it\n'
              '/// writes that is a JSON object is a message, the login shell\'s own lines\n'
              '$baseLine\n'
              'final class AccountTalk {\n'
              '  AccountTalk._(this._process, this._vendor);\n'
              '  final Process _process;\n'
              '  final String _vendor;\n'
              '  final _printed = Completer<List<String>>();\n'
              '  /// Every line it printed, in order, once its output ended, as a program\n'
              '  /// that prints its answer as text does, such as Cursor\'s `agent models`\n'
              '  /// (L274): it\'s told nothing, so its input closes now.\n'
              '  Future<List<String>> printed() => _printed.future;\n'
              '}\n',
            );
            await world.git(repository, ['add', 'talk.dart']);
            await world.git(repository, ['commit', '-q', '-m', 'Talk']);
            await world.passedWith(
              coordinator,
              implementer,
              reviewer,
              'S80',
              await world.patchWriting(coordinator, {
                'talk.dart':
                    '/// One run of a vendor\'s program, spoken to in JSON lines: each line it\n'
                    '/// writes that is a JSON object is a message, the login shell\'s own lines\n'
                    '$reviewedLine\n'
                    '/// line it wrote on its error output, as it wrote it, as a logged-out\n'
                    '/// `agy usage` says why there (L317).\n'
                    'final class AccountTalk {\n'
                    '  AccountTalk._(this._process, this._vendor);\n'
                    '  final Process _process;\n'
                    '  final String _vendor;\n'
                    '  final _printed = Completer<List<String>>();\n'
                    '  /// Every line it printed, in order, once its output ended, as a program\n'
                    '  /// that prints its answer as text does, such as Cursor\'s `agent models`\n'
                    '  /// (L274): it\'s told nothing, so its input closes now.\n'
                    '  Future<List<String>> printed() => _printed.future;\n'
                    '}\n',
              }),
            );
            await File('$repository/talk.dart').writeAsString(
              '/// One run of a vendor\'s program, spoken to in JSON lines: each line it\n'
              '/// writes that is a JSON object is a message, the login shell\'s own lines\n'
              '$baseLine\n'
              'final class AccountTalk {\n'
              '  AccountTalk._(this._process, this._vendor);\n'
              '  final Process _process;\n'
              '  final String _vendor;\n'
              '  final _printed = Completer<List<String>>();\n'
              '  /// Every line it printed, in order, once its output ended, as a program\n'
              '  /// that prints its answer as text does, such as Antigravity\'s `agy\n'
              '  /// models` (L274): it\'s told nothing, so its input closes now.\n'
              '  Future<List<String>> printed() => _printed.future;\n'
              '}\n',
            );
            await world.git(repository, ['commit', '-q', '-am', 'Yours']);
          });

          group('when you land S80,', () {
            late String talk;

            setUpAll(() async {
              await world.units.land(coordinator.token, [
                'S80',
              ], message: 'fix: Add S80');
              await world.units.lands;
              talk = await world.git(repository, ['show', 'main:talk.dart']);
            });

            test(
              'then talk.dart on main reads AccountTalk\'s doc as S80 wrote it, and printed()\'s as yours.',
              () {
                expect(
                  talk,
                  '/// One run of a vendor\'s program, spoken to in JSON lines: each line it\n'
                  '/// writes that is a JSON object is a message, the login shell\'s own lines\n'
                  '/// left out. A program that ends before it answers fails with the last\n'
                  '/// line it wrote on its error output, as it wrote it, as a logged-out\n'
                  '/// `agy usage` says why there (L317).\n'
                  'final class AccountTalk {\n'
                  '  AccountTalk._(this._process, this._vendor);\n'
                  '  final Process _process;\n'
                  '  final String _vendor;\n'
                  '  final _printed = Completer<List<String>>();\n'
                  '  /// Every line it printed, in order, once its output ended, as a program\n'
                  '  /// that prints its answer as text does, such as Antigravity\'s `agy\n'
                  '  /// models` (L274): it\'s told nothing, so its input closes now.\n'
                  '  Future<List<String>> printed() => _printed.future;\n'
                  '}',
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
