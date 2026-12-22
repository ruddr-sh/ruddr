import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// The tool, compiled once for every run.
late String tool;

/// A scratch git repository on a `main` branch, with an empty
/// `changelog.d`, where the tool runs.
late Directory repo;

void main() {
  setUpAll(() async {
    final build = await Directory.systemTemp.createTemp('changelog-tool-');
    addTearDown(() => build.delete(recursive: true));
    tool = '${build.path}/changelog.dill';
    final compiled = await Process.run(Platform.resolvedExecutable, [
      'compile',
      'kernel',
      'changelog.dart',
      '-o',
      tool,
    ]);
    if (compiled.exitCode != 0) throw StateError('${compiled.stderr}');
  });

  setUp(() async {
    repo = await Directory.systemTemp.createTemp('changelog-repo-');
    addTearDown(() => repo.delete(recursive: true));
    await git(['init', '--quiet', '--initial-branch=main']);
    write('changelog.d/README.md', '# Changelog.d\n');
  });

  group('Given an entry file named for a pull request,', () {
    setUp(() {
      write('changelog.d/20261112120000-PR12-john_doe.md', '- feat: Adds X.\n');
    });

    test('when the files are checked, '
        'then check refuses the file by its name.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains(
          '20261112120000-PR12-john_doe.md: '
          'must be named <yyyyMMddHHmmss>-<unit>.md.',
        ),
      );
    });
  });

  group('Given an entry file whose time is no time,', () {
    setUp(() {
      write('changelog.d/20261312120000-L82.md', '- feat: Adds X.\n');
    });

    test('when the files are checked, '
        'then check refuses the file by its time.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains(
          '20261312120000-L82.md: '
          '"20261312120000" is not a valid yyyyMMddHHmmss time.',
        ),
      );
    });
  });

  group('Given an entry of an internal type,', () {
    setUp(() {
      write('changelog.d/20261112120000-L82.md', '- test: Covers X.\n');
    });

    test('when the files are checked, '
        'then check refuses the entry by its line.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains(
          '20261112120000-L82.md:1: "test" changes are internal and do not '
          'get a changelog entry',
        ),
      );
    });
  });

  group('Given an entry whose description starts in lowercase,', () {
    setUp(() {
      write('changelog.d/20261112120000-L82.md', '- feat: adds X.\n');
    });

    test('when the files are checked, '
        'then check refuses the entry by its line.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 1);
      expect(
        result.stderr,
        contains('20261112120000-L82.md:1: expected "<type>: <Description>"'),
      );
    });
  });

  group('Given an entry file for L82 with two entries, one wrapped,', () {
    setUp(() {
      write(
        'changelog.d/20261112120000-L82.md',
        '- feat: Adds X.\n- fix: Fixes Y\n  when Z.\n',
      );
    });

    test('when the files are checked, '
        'then check passes with both entries counted.', () async {
      final result = await changelog(['check']);

      expect(result.exitCode, 0);
      expect(
        result.stdout,
        'changelog.d: 1 files with 2 pending entries are valid.\n',
      );
    });
  });

  group('Given no entry file for L82,', () {
    group('when its entries are added twice,', () {
      setUp(() async {
        await changelog(['add', '--unit', 'L82', '--entry', 'feat: Adds X.']);
        await changelog(['add', '--unit', 'L82', '--entry', 'fix: Fixes Y.']);
      });

      test('then changelog.d holds one file for L82, named by its time.', () {
        expect(entryFiles(), [matches(r'^\d{14}-L82\.md$')]);
      });

      test('then the file holds both entries, in the order added.', () {
        expect(
          read('changelog.d/${entryFiles().single}'),
          '- feat: Adds X.\n- fix: Fixes Y.\n',
        );
      });
    });

    test('when an entry is added for a pull request number, '
        'then add refuses it as no unit.', () async {
      final result = await changelog([
        'add',
        '--unit',
        'PR12',
        '--entry',
        'feat: Adds X.',
      ]);

      expect(result.exitCode, 1);
      expect(result.stderr, 'Unit: Expected a unit, e.g. L82 or S89.\n');
    });
  });

  group('Given entry files for S89 and L80 at one time, and L81 before,', () {
    setUp(() {
      write('changelog.d/20261112100000-S89.md', '- feat: Adds S.\n');
      write('changelog.d/20261111090000-L81.md', '- fix: Fixes L.\n');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds L.\n');
    });

    test('when the entries are previewed, '
        'then they list by time, then by unit.', () async {
      final result = await changelog(['preview']);

      expect(
        result.stdout,
        '## Unreleased\n\n- fix: Fixes L.\n- feat: Adds L.\n- feat: Adds S.\n',
      );
    });
  });

  group('Given a changelog with 0.1.0, the app at 1.0.0+1 on 2 commits, '
      'and entry files for L80, a feat, and L81, a fix,', () {
    late String first;
    late String head;

    setUp(() async {
      write('CHANGELOG.md', '# Changelog\n\n## 0.1.0\n\n$adds79\n');
      write('ruddr_flutter/pubspec.yaml', 'name: app\nversion: 1.0.0+1\n');
      await commit(at: '2026-11-11T08:00:00Z');
      first = await headCommit();
      write('changelog.d/20261111090000-L80.md', '- feat: Adds B.\n');
      write('changelog.d/20261112100000-L81.md', '- fix: Fixes C.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      head = await headCommit();
    });

    group('when they are collected with no version,', () {
      late ProcessResult result;

      setUp(() async {
        result = await changelog(['collect']);
      });

      test(
        'then the changelog gains 0.2.0 above 0.1.0, naming HEAD\'s commit as the one it\'s installed from, each entry naming its file.',
        () {
          expect(
            read('CHANGELOG.md'),
            '# Changelog\n\n'
            '## 0.2.0\n'
            '<!-- at ${head.substring(0, 8)} -->\n\n'
            '- feat: Adds B. <!-- 20261111090000-L80.md -->\n'
            '- fix: Fixes C. <!-- 20261112100000-L81.md -->\n\n'
            '## 0.1.0\n\n$adds79\n',
          );
        },
      );

      test('then the entry files are gone.', () {
        expect(entryFiles(), isEmpty);
      });

      test('then collect prints the version 0.2.0 and the build number 2.', () {
        expect(result.stdout, '0.2.0+2\n');
      });

      test('then the app\'s pubspec stays at 1.0.0+1.', () {
        expect(
          read('ruddr_flutter/pubspec.yaml'),
          'name: app\nversion: 1.0.0+1\n',
        );
      });
    });

    test(
      'when they are collected at the first commit, '
      'then 0.2.0 names the first commit as the one it\'s installed from.',
      () async {
        await changelog(['collect', '--at', first]);

        expect(
          read('CHANGELOG.md'),
          startsWith(
            '# Changelog\n\n## 0.2.0\n<!-- at ${first.substring(0, 8)} -->\n\n',
          ),
        );
      },
    );

    test('when they are collected at a commit the repository doesn\'t have, '
        'then collect refuses it, leaving the entry files.', () async {
      final result = await changelog(['collect', '--at', 'beefbeef']);

      expect(
        (result.exitCode, result.stderr),
        (1, '"beefbeef" is no commit of this repository.\n'),
      );
      expect(entryFiles(), ['20261111090000-L80.md', '20261112100000-L81.md']);
    });

    group('when they are collected as 0.1.0,', () {
      late ProcessResult result;

      setUp(() async {
        result = await changelog(['collect', '--version', '0.1.0']);
      });

      test('then collect refuses the version it has.', () {
        expect(result.exitCode, 1);
        expect(
          result.stderr,
          'CHANGELOG.md already has a "## 0.1.0" section.\n',
        );
      });

      test('then the changelog is as it was.', () {
        expect(read('CHANGELOG.md'), '# Changelog\n\n## 0.1.0\n\n$adds79\n');
      });

      test('then the entry files stay.', () {
        expect(entryFiles(), [
          '20261111090000-L80.md',
          '20261112100000-L81.md',
        ]);
      });
    });
  });

  group('Given a changelog with 0.1.0, the app at 1.0.0+1, '
      'and entry files for L80 and L81, both fixes,', () {
    setUp(() async {
      write('CHANGELOG.md', '# Changelog\n\n## 0.1.0\n\n$adds79\n');
      write('ruddr_flutter/pubspec.yaml', 'name: app\nversion: 1.0.0+1\n');
      write('changelog.d/20261111090000-L80.md', '- fix: Fixes B.\n');
      write('changelog.d/20261112100000-L81.md', '- perf: Speeds up C.\n');
      await commit(at: '2026-11-12T10:00:00Z');
    });

    test(
      'when they are collected with no version, '
      'then collect prints the version 0.1.1 and the build number 1.',
      () async {
        final result = await changelog(['collect']);

        expect(result.stdout, '0.1.1+1\n');
      },
    );
  });

  group(
    'Given a changelog with 0.1.0, and an entry file for L80, a breaking feat,',
    () {
      setUp(() async {
        write('CHANGELOG.md', '# Changelog\n\n## 0.1.0\n\n$adds79\n');
        write('ruddr_flutter/pubspec.yaml', 'name: app\nversion: 1.0.0+1\n');
        write(
          'changelog.d/20261111090000-L80.md',
          '- feat: BREAKING. Removes B.\n',
        );
        await commit(at: '2026-11-12T10:00:00Z');
      });

      test('when it is collected with no version, '
          'then the changelog gains 0.2.0, under 1.0.0.', () async {
        await changelog(['collect']);

        expect(read('CHANGELOG.md'), startsWith('# Changelog\n\n## 0.2.0\n'));
      });
    },
  );

  // An install runs `release` at the commit it builds (changelog/p4 D: a
  // version per install; L334).
  group('Given a changelog with 0.1.0, on 2 commits, '
      'and entry files for L80, a feat, and L81, a fix,', () {
    late String first;

    setUp(() async {
      write('CHANGELOG.md', '# Changelog\n\n## 0.1.0\n\n$adds79\n');
      await commit(at: '2026-11-11T08:00:00Z');
      first = await headCommit();
      write('changelog.d/20261111090000-L80.md', '- feat: Adds B.\n');
      write('changelog.d/20261112100000-L81.md', '- fix: Fixes C.\n');
      await commit(at: '2026-11-12T10:00:00Z');
    });

    group('when an install releases at the first commit,', () {
      late ProcessResult result;

      setUp(() async {
        result = await changelog(['release', '--at', first]);
      });

      test(
        'then the changelog gains 0.2.0 above 0.1.0, naming the first commit as the one it\'s installed from.',
        () {
          expect(
            read('CHANGELOG.md'),
            '# Changelog\n\n'
            '## 0.2.0\n'
            '<!-- at ${first.substring(0, 8)} -->\n\n'
            '- feat: Adds B. <!-- 20261111090000-L80.md -->\n'
            '- fix: Fixes C. <!-- 20261112100000-L81.md -->\n\n'
            '## 0.1.0\n\n$adds79\n',
          );
        },
      );

      test('then the entry files are gone.', () {
        expect(entryFiles(), isEmpty);
      });

      test(
        'then it prints the version 0.2.0 and the build number 1, the first commit\'s own count, one line.',
        () {
          expect(result.stdout, '0.2.0+1\n');
        },
      );

      test('then it says it folded them, for the install to land.', () {
        expect(
          result.stderr,
          endsWith(
            'Folded the pending entries into 0.2.0, at ${first.substring(0, 8)}: '
            'land CHANGELOG.md and changelog.d as "chore: Ruddr 0.2.0".\n',
          ),
        );
      });
    });

    test('when an install releases at a commit the repository doesn\'t have, '
        'then it refuses it, leaving the entry files.', () async {
      final result = await changelog(['release', '--at', 'beefbeef']);

      expect(
        (result.exitCode, result.stderr),
        (1, '"beefbeef" is no commit of this repository.\n'),
      );
      expect(entryFiles(), ['20261111090000-L80.md', '20261112100000-L81.md']);
    });

    test('when an install releases with no commit named, '
        'then it refuses, leaving the entry files.', () async {
      final result = await changelog(['release']);

      expect(
        (result.exitCode, (result.stderr as String).split('\n').first),
        (1, 'Pass --at <commit>, the commit the install builds.'),
      );
      expect(entryFiles(), ['20261111090000-L80.md', '20261112100000-L81.md']);
    });
  });

  group('Given a changelog with 0.2.0 at its first commit, on 3 commits, '
      'and no entry file,', () {
    late String head;
    late String changelogBefore;

    setUp(() async {
      write('ruddr_flutter/lib/a.dart', '');
      await commit(at: '2026-11-11T08:00:00Z');
      final first = await headCommit();
      changelogBefore =
          '# Changelog\n\n'
          '## 0.2.0\n'
          '<!-- at ${first.substring(0, 8)} -->\n\n'
          '- feat: Adds B. <!-- 20261111090000-L80.md -->\n';
      write('CHANGELOG.md', changelogBefore);
      await commit(at: '2026-11-12T10:00:00Z');
      write('ruddr_flutter/lib/a.dart', '// B.\n');
      await commit(at: '2026-11-13T10:00:00Z');
      head = await headCommit();
    });

    group('when an install releases at the head,', () {
      late ProcessResult result;

      setUp(() async {
        result = await changelog(['release', '--at', head]);
      });

      test('then it prints the version 0.2.0 and the build number 3.', () {
        expect(result.stdout, '0.2.0+3\n');
      });

      test('then the changelog is as it was.', () {
        expect(read('CHANGELOG.md'), changelogBefore);
      });

      test('then it says it kept 0.2.0, with nothing to fold.', () {
        expect(
          result.stderr,
          'No pending entries: kept 0.2.0, nothing to fold.\n',
        );
      });
    });
  });

  // The build number is the commit's own, whatever branch it's built on, so
  // it counts the same in any repository (S570; go-to-market/p2 A).
  group('Given a main of 3 commits, '
      'and a branch the tool runs on, 2 commits past main\'s second,', () {
    late String second;

    setUp(() async {
      write('ruddr_flutter/lib/a.dart', '');
      await commit(at: '2026-11-11T08:00:00Z');
      write('ruddr_flutter/lib/a.dart', '// B.\n');
      await commit(at: '2026-11-12T08:00:00Z');
      second = await headCommit();
      write('ruddr_flutter/lib/a.dart', '// C.\n');
      await commit(at: '2026-11-13T08:00:00Z');
      await git(['checkout', '--quiet', '-b', 'light', second]);
      write('ruddr_flutter/lib/b.dart', '');
      await commit(at: '2026-11-14T08:00:00Z');
      write('ruddr_flutter/lib/b.dart', '// B.\n');
      await commit(at: '2026-11-15T08:00:00Z');
    });

    test('when the build number is asked for with no commit, '
        'then it is 4, the commits in HEAD\'s history.', () async {
      final result = await changelog(['number']);

      expect((result.exitCode, result.stdout), (0, '4\n'));
    });

    test('when the build number is asked for at main\'s second commit, '
        'then it is 2, the commits in that one\'s history.', () async {
      final result = await changelog(['number', '--at', second]);

      expect((result.exitCode, result.stdout), (0, '2\n'));
    });

    test(
      'when the build number is asked for at a commit the repository doesn\'t have, '
      'then it is refused.',
      () async {
        final result = await changelog(['number', '--at', 'beefbeef']);

        expect(
          (result.exitCode, result.stdout, result.stderr),
          (1, '', '"beefbeef" is no commit of this repository.\n'),
        );
      },
    );
  });

  group('Given a changelog with 0.2.0, on 2 commits, '
      'and a tool/build_offset that holds 700,', () {
    late String head;

    setUp(() async {
      write('CHANGELOG.md', '# Changelog\n\n## 0.2.0\n\n$adds79\n');
      await commit(at: '2026-11-11T08:00:00Z');
      write('tool/build_offset', '700\n');
      await commit(at: '2026-11-12T08:00:00Z');
      head = await headCommit();
    });

    test('when the build number is asked for, '
        'then it is 702, its 2 commits and the offset\'s 700.', () async {
      final result = await changelog(['number']);

      expect((result.exitCode, result.stdout), (0, '702\n'));
    });

    test('when an install releases at the head, '
        'then it prints the version 0.2.0 and the build number 702.', () async {
      final result = await changelog(['release', '--at', head]);

      expect((result.exitCode, result.stdout), (0, '0.2.0+702\n'));
    });
  });

  test(
    'Given a changelog with 0.2.0 and an entry file for L80, a feat, on 1 commit, whose tool/build_offset holds 700, '
    'when an install releases at that commit, '
    'then it prints the version 0.3.0 and the build number 701.',
    () async {
      write('CHANGELOG.md', '# Changelog\n\n## 0.2.0\n\n$adds79\n');
      write('changelog.d/20261111090000-L80.md', '- feat: Adds B.\n');
      write('tool/build_offset', '700\n');
      await commit(at: '2026-11-11T08:00:00Z');

      final result = await changelog(['release', '--at', await headCommit()]);

      expect((result.exitCode, result.stdout), (0, '0.3.0+701\n'));
    },
  );

  group('Given a commit with no tool/build_offset, '
      'and one after it that adds the file, holding 700,', () {
    late String before;
    late String after;

    setUp(() async {
      write('ruddr_flutter/lib/a.dart', '// A.\n');
      await commit(at: '2026-11-11T08:00:00Z');
      before = await headCommit();
      write('tool/build_offset', '700\n');
      await commit(at: '2026-11-12T08:00:00Z');
      after = await headCommit();
    });

    test(
      'when the first one\'s build number is asked for with the second checked out, '
      'then it is 1, its history\'s count alone.',
      () async {
        final result = await changelog(['number', '--at', before]);

        expect((result.exitCode, result.stdout), (0, '1\n'));
      },
    );

    test(
      'when the second one\'s build number is asked for with the first checked out, '
      'then it is 702, its 2 commits and the offset\'s 700.',
      () async {
        await git(['checkout', '--quiet', before]);

        final result = await changelog(['number', '--at', after]);

        expect((result.exitCode, result.stdout), (0, '702\n'));
      },
    );
  });

  test('Given a tool/build_offset that holds nothing, '
      'when the build number is asked for, '
      'then it is refused, saying the file holds no number.', () async {
    write('tool/build_offset', '\n');
    await commit(at: '2026-11-11T08:00:00Z');

    final result = await changelog(['number']);

    expect(
      (result.exitCode, result.stdout, result.stderr),
      (1, '', 'tool/build_offset holds "", which is no number.\n'),
    );
  });

  test('Given a tool/build_offset that holds "about 700", '
      'when the build number is asked for, '
      'then it is refused, saying what the file holds.', () async {
    write('tool/build_offset', 'about 700\n');
    await commit(at: '2026-11-11T08:00:00Z');

    final result = await changelog(['number']);

    expect(
      (result.exitCode, result.stdout, result.stderr),
      (1, '', 'tool/build_offset holds "about 700", which is no number.\n'),
    );
  });

  group(
    "Given the app at 1.0.0+1, its first install at a commit with no entry, L80's feat and L81's fix landed after it, its second install at S89's feat, its third at L82's fix, and L83's feat landed after the third,",
    () {
      late String installs;
      late String first;
      late String second;
      late String third;

      setUp(() async {
        write('ruddr_flutter/pubspec.yaml', 'name: app\nversion: 1.0.0+1\n');
        write('ruddr_flutter/lib/a.dart', '');
        await commit(at: '2026-11-12T09:00:00Z');
        first = await headCommit();
        write('ruddr_flutter/lib/b.dart', '');
        write('changelog.d/20261112100000-L80.md', '- feat: Adds B.\n');
        await commit(at: '2026-11-12T10:00:00Z');
        write('ruddr_flutter/lib/c.dart', '');
        write('changelog.d/20261112110000-L81.md', '- fix: Fixes C.\n');
        await commit(at: '2026-11-12T11:00:00Z');
        write('ruddr_server/lib/d.dart', '');
        write('changelog.d/20261112120000-S89.md', '- feat: Adds D.\n');
        await commit(at: '2026-11-12T12:00:00Z');
        second = await headCommit();
        write('ruddr_flutter/lib/e.dart', '');
        write('changelog.d/20261112130000-L82.md', '- fix: Fixes E.\n');
        await commit(at: '2026-11-12T13:00:00Z');
        third = await headCommit();
        write('ruddr_flutter/lib/f.dart', '');
        write('changelog.d/20261112140000-L83.md', '- feat: Adds F.\n');
        await commit(at: '2026-11-12T14:00:00Z');
        installs = '${repo.path}/installs.txt';
        File(installs).writeAsStringSync(
          '$first 2026-11-12T09:30:00Z v1\n'
          '$second 2026-11-12T12:30:00Z v2\n'
          '$third 2026-11-12T13:30:00Z v3\n',
        );
      });

      group('when the changelog is rebuilt from the installs,', () {
        setUp(() async {
          await changelog(['rebuild', '--installs', installs]);
        });

        test(
          "then it holds 0.2.1, 0.2.0 and 0.1.0, the newest first, each naming its install's commit, the first install's naming it.",
          () {
            expect(
              read('CHANGELOG.md'),
              '# Changelog\n\n'
              '## 0.2.1\n'
              '<!-- at ${third.substring(0, 8)} -->\n\n'
              '- fix: Fixes E. <!-- 20261112130000-L82.md -->\n\n'
              '## 0.2.0\n'
              '<!-- at ${second.substring(0, 8)} -->\n\n'
              '- feat: Adds B. <!-- 20261112100000-L80.md -->\n'
              '- fix: Fixes C. <!-- 20261112110000-L81.md -->\n'
              '- feat: Adds D. <!-- 20261112120000-S89.md -->\n\n'
              '## 0.1.0\n'
              '<!-- at ${first.substring(0, 8)} -->\n\n'
              'The first install of Ruddr.\n',
            );
          },
        );

        test('then L83\'s file alone stays pending.', () {
          expect(entryFiles(), ['20261112140000-L83.md']);
        });

        test('then the app\'s pubspec is stamped 0.2.1, build 6.', () {
          expect(
            read('ruddr_flutter/pubspec.yaml'),
            contains('version: 0.2.1+6\n'),
          );
        });
      });

      group('when the changelog is rebuilt, each version naming its commit, '
          'and the app\'s entries baked,', () {
        late ProcessResult result;

        setUp(() async {
          await changelog(['rebuild', '--installs', installs]);
          result = await changelog(['bake', '--for', 'app']);
        });

        test(
          "then they are the pending L83's, with no version, and those of 0.2.1 and 0.2.0, each with its own, the newest landing first.",
          () {
            expect(
              [
                for (final entry in baked(result))
                  '${entry['unit']} ${entry['version']}',
              ],
              ['L83 null', 'L82 0.2.1', 'L81 0.2.0', 'L80 0.2.0'],
            );
          },
        );

        test('then a folded entry keeps its landing\'s time.', () {
          expect(
            baked(result)[1],
            containsPair('at', '2026-11-12T13:00:00.000Z'),
          );
        });
      });

      group(
        'and the changelog as rebuilt before versions named their commits, its files folded,',
        () {
          /// The changelog as L282's rebuild wrote it.
          const unnamed =
              '# Changelog\n\n'
              '## 0.2.1\n\n'
              '- fix: Fixes E. <!-- 20261112130000-L82.md -->\n\n'
              '## 0.2.0\n\n'
              '- feat: Adds B. <!-- 20261112100000-L80.md -->\n'
              '- fix: Fixes C. <!-- 20261112110000-L81.md -->\n'
              '- feat: Adds D. <!-- 20261112120000-S89.md -->\n\n'
              '## 0.1.0\n\n'
              'The first install of Ruddr.\n';

          setUp(() {
            write('CHANGELOG.md', unnamed);
            for (final name in [
              '20261112100000-L80.md',
              '20261112110000-L81.md',
              '20261112120000-S89.md',
              '20261112130000-L82.md',
            ]) {
              File('${repo.path}/changelog.d/$name').deleteSync();
            }
          });

          test(
            'when the installs name each version\'s commit, '
            'then each version names the install that brought it, 0.1.0 the first.',
            () async {
              await changelog(['installed', '--installs', installs]);

              expect(
                read('CHANGELOG.md'),
                '# Changelog\n\n'
                '## 0.2.1\n'
                '<!-- at ${third.substring(0, 8)} -->\n\n'
                '- fix: Fixes E. <!-- 20261112130000-L82.md -->\n\n'
                '## 0.2.0\n'
                '<!-- at ${second.substring(0, 8)} -->\n\n'
                '- feat: Adds B. <!-- 20261112100000-L80.md -->\n'
                '- fix: Fixes C. <!-- 20261112110000-L81.md -->\n'
                '- feat: Adds D. <!-- 20261112120000-S89.md -->\n\n'
                '## 0.1.0\n'
                '<!-- at ${first.substring(0, 8)} -->\n\n'
                'The first install of Ruddr.\n',
              );
            },
          );

          test(
            'when installs that leave out the second name each version\'s commit, '
            'then it refuses 0.2.1, which came with the third as 0.2.0 did, leaving the changelog as it was.',
            () async {
              File(installs).writeAsStringSync('$first\n$third\n');

              final result = await changelog([
                'installed',
                '--installs',
                installs,
              ]);

              expect(
                (result.exitCode, result.stderr, read('CHANGELOG.md')),
                (
                  1,
                  '0.2.1: no one install of $installs after the version '
                      'before it brought its entries.\n',
                  unnamed,
                ),
              );
            },
          );
        },
      );

      group('when the changelog is rebuilt twice,', () {
        late ProcessResult result;

        setUp(() async {
          await changelog(['rebuild', '--installs', installs]);
          result = await changelog(['rebuild', '--installs', installs]);
        });

        test('then the second refuses, the changelog having versions.', () {
          expect(result.exitCode, 1);
          expect(
            result.stderr,
            'CHANGELOG.md has versions already: rebuild runs once, before '
            'any.\n',
          );
        });
      });
    },
  );

  group('Given L80 landed in the app at 10:00, S89 in the server at 11:00, '
      'S90 in the server and the client at 12:00, '
      'and L81 in the app at 13:00 with the earliest file of all,', () {
    setUp(() async {
      write('ruddr_flutter/lib/src/shell/a.dart', '');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      write('ruddr_server/lib/b.dart', '');
      write('changelog.d/20261112110000-S89.md', '- feat: Adds B.\n');
      await commit(at: '2026-11-12T11:00:00Z');
      write('ruddr_server/lib/c.dart', '');
      write('ruddr_client/lib/c.dart', '');
      write('changelog.d/20261112120000-S90.md', '- fix: Fixes C.\n');
      await commit(at: '2026-11-12T12:00:00Z');
      write('ruddr_flutter/lib/src/shell/d.dart', '');
      write('changelog.d/20261111090000-L81.md', '- perf: Speeds up D.\n');
      await commit(at: '2026-11-12T13:00:00Z');
    });

    test('when the app\'s entries are baked, '
        'then they are the app\'s alone, the newest landing first.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(units(result), ['L81', 'L80']);
    });

    test('when the server\'s entries are baked, '
        'then they are the server\'s, S90\'s with its client, the newest '
        'landing first.', () async {
      final result = await changelog(['bake', '--for', 'server']);

      expect(units(result), ['S90', 'S89']);
    });

    test(
      'when the app\'s entries are baked to a file, '
      'then the file holds each with its file, type, text and landing.',
      () async {
        await changelog(['bake', '--for', 'app', '--out', 'baked.json']);

        final head = await git(['rev-parse', 'HEAD']);
        expect(jsonDecode(read('baked.json')), [
          {
            'file': '20261111090000-L81.md',
            'unit': 'L81',
            'type': 'perf',
            'text': 'Speeds up D.',
            'commit': head.stdout.toString().trim(),
            'at': '2026-11-12T13:00:00.000Z',
            'only': null,
            'version': null,
          },
          containsPair('unit', 'L80'),
        ]);
      },
    );
  });

  group('Given L80 landed and L81\'s entry file not committed yet,', () {
    setUp(() async {
      write('ruddr_flutter/lib/src/shell/a.dart', '');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      write('changelog.d/20261112110000-L81.md', '- fix: Fixes B.\n');
    });

    test('when the app\'s entries are baked, '
        'then L81\'s comes first, with no commit and no time.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(baked(result).first, {
        'file': '20261112110000-L81.md',
        'unit': 'L81',
        'type': 'fix',
        'text': 'Fixes B.',
        'commit': null,
        'at': null,
        'only': null,
        'version': null,
      });
    });
  });

  // The public history holds no commit that changed private code alone,
  // though its entry stays in the version that brought it (S570).
  group(
    'Given a version 0.2.0 that holds L80\'s entry, which landed in the app, '
    'and C1\'s, whose landing isn\'t in this repository\'s history,',
    () {
      setUp(() async {
        write('ruddr_flutter/lib/a.dart', '');
        write('changelog.d/20261111100000-L80.md', '- feat: Adds B.\n');
        await commit(at: '2026-11-11T10:00:00Z');
        File('${repo.path}/changelog.d/20261111100000-L80.md').deleteSync();
        write(
          'CHANGELOG.md',
          '# Changelog\n\n## 0.2.0\n\n'
              '- feat: Adds B. <!-- 20261111100000-L80.md -->\n'
              '- feat: Adds C. <!-- 20261111110000-C1.md -->\n',
        );
        await commit(at: '2026-11-11T12:00:00Z');
      });

      test('when the app\'s entries are baked, '
          'then they are L80\'s alone.', () async {
        final result = await changelog(['bake', '--for', 'app']);

        expect(units(result), ['L80']);
      });

      test('when the server\'s entries are baked, '
          'then there are none.', () async {
        final result = await changelog(['bake', '--for', 'server']);

        expect(units(result), isEmpty);
      });
    },
  );

  group(
    'Given a version 0.2.0 that holds L80\'s entry, named for 10:00, whose file no commit in this repository\'s history added, '
    'and the app\'s change that landed at 10:00,',
    () {
      late String landing;

      setUp(() async {
        write('ruddr_flutter/lib/a.dart', '');
        await commit(at: '2026-11-12T10:00:00Z');
        landing = await headCommit();
        write(
          'CHANGELOG.md',
          '# Changelog\n\n## 0.2.0\n\n'
              '- feat: Adds B. <!-- 20261112100000-L80.md -->\n',
        );
        await commit(at: '2026-11-12T15:00:00Z');
      });

      test('when the app\'s entries are baked, '
          'then L80\'s carries that landing.', () async {
        final result = await changelog(['bake', '--for', 'app']);

        expect(baked(result), [
          allOf(
            containsPair('unit', 'L80'),
            containsPair('version', '0.2.0'),
            containsPair('commit', landing),
            containsPair('at', '2026-11-12T10:00:00.000Z'),
          ),
        ]);
      });

      test('when the server\'s entries are baked, '
          'then there are none.', () async {
        final result = await changelog(['bake', '--for', 'server']);

        expect(units(result), isEmpty);
      });
    },
  );

  group('Given L80 landed in the app at 10:00 without an entry, '
      'and its entry file, named for 10:00, added on its own at 14:00,', () {
    late String landing;

    setUp(() async {
      write('ruddr_flutter/lib/src/shell/a.dart', '');
      await commit(at: '2026-11-12T10:00:00Z');
      landing = (await git(['rev-parse', 'HEAD'])).stdout.toString().trim();
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T14:00:00Z');
    });

    test('when the app\'s entries are baked, '
        'then L80\'s carries its landing at 10:00.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(baked(result), [
        allOf(
          containsPair('commit', landing),
          containsPair('at', '2026-11-12T10:00:00.000Z'),
        ),
      ]);
    });
  });

  group('Given L80 landed in the phone\'s code with its test, '
      'L81 in Windows\' runner, '
      'L82 in the phone\'s code and the shell\'s, '
      'and L83 in the fork of Windows\' web view plugin,', () {
    setUp(() async {
      write('ruddr_flutter/lib/src/phone/a.dart', '');
      write('ruddr_flutter/test/phone/a_test.dart', '');
      write('changelog.d/20261112100000-L80.md', '- feat: Adds A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
      write('ruddr_flutter/windows/runner/b.cpp', '');
      write('changelog.d/20261112110000-L81.md', '- fix: Fixes B.\n');
      await commit(at: '2026-11-12T11:00:00Z');
      write('ruddr_flutter/lib/src/phone/c.dart', '');
      write('ruddr_flutter/lib/src/shell/c.dart', '');
      write('changelog.d/20261112120000-L82.md', '- feat: Adds C.\n');
      await commit(at: '2026-11-12T12:00:00Z');
      write(
        'ruddr_flutter/third_party/flutter_inappwebview_windows/windows/d.cpp',
        '',
      );
      write('changelog.d/20261112130000-L83.md', '- fix: Fixes D.\n');
      await commit(at: '2026-11-12T13:00:00Z');
    });

    test('when the app\'s entries are baked, '
        'then L80\'s is marked phone, L81\'s and L83\'s windows, '
        'and L82\'s neither.', () async {
      final result = await changelog(['bake', '--for', 'app']);

      expect(
        {for (final entry in baked(result)) entry['unit']: entry['only']},
        {'L83': 'windows', 'L82': null, 'L81': 'windows', 'L80': 'phone'},
      );
    });
  });

  group('Given L87 landed in the iPhone\'s runner,', () {
    setUp(() async {
      write('ruddr_flutter/ios/Runner/a.swift', '');
      write('changelog.d/20261112100000-L87.md', '- fix: Fixes A.\n');
      await commit(at: '2026-11-12T10:00:00Z');
    });

    test(
      'when the app\'s entries are baked, '
      'then L87\'s is marked phone, as Android\'s runner\'s are (S548).',
      () async {
        final result = await changelog(['bake', '--for', 'app']);

        expect(
          {for (final entry in baked(result)) entry['unit']: entry['only']},
          {'L87': 'phone'},
        );
      },
    );
  });

  group(
    'Given L84 landed in macOS\' runner, L85 in Linux\'s runner, and L86 in both,',
    () {
      setUp(() async {
        write('ruddr_flutter/macos/Runner/a.swift', '');
        write('changelog.d/20261112100000-L84.md', '- fix: Fixes A.\n');
        await commit(at: '2026-11-12T10:00:00Z');
        write('ruddr_flutter/linux/runner/b.cc', '');
        write('changelog.d/20261112110000-L85.md', '- fix: Fixes B.\n');
        await commit(at: '2026-11-12T11:00:00Z');
        write('ruddr_flutter/macos/Runner/c.swift', '');
        write('ruddr_flutter/linux/runner/c.cc', '');
        write('changelog.d/20261112120000-L86.md', '- fix: Fixes C.\n');
        await commit(at: '2026-11-12T12:00:00Z');
      });

      test('when the app\'s entries are baked, '
          'then L84\'s is marked macOS, L85\'s linux, '
          'and L86\'s neither.', () async {
        final result = await changelog(['bake', '--for', 'app']);

        expect(
          {for (final entry in baked(result)) entry['unit']: entry['only']},
          {'L86': null, 'L85': 'linux', 'L84': 'macOS'},
        );
      });
    },
  );
}

/// Runs the tool in [repo] with [arguments].
Future<ProcessResult> changelog(List<String> arguments) => Process.run(
  Platform.resolvedExecutable,
  [tool, ...arguments],
  workingDirectory: repo.path,
);

/// Runs git in [repo], with no settings of the machine's.
Future<ProcessResult> git(
  List<String> arguments, {
  Map<String, String> environment = const {},
}) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: repo.path,
    environment: {
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
      ...environment,
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git $arguments: ${result.stderr}');
  }
  return result;
}

/// Commits everything in [repo] as landed [at].
Future<void> commit({required String at}) async {
  await git(['add', '--all']);
  await git(
    ['commit', '--quiet', '--message', 'Land'],
    environment: {'GIT_AUTHOR_DATE': at, 'GIT_COMMITTER_DATE': at},
  );
}

void write(String path, String content) {
  File('${repo.path}/$path')
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
}

String read(String path) => File('${repo.path}/$path').readAsStringSync();

/// The entry files in `changelog.d`, by name.
List<String> entryFiles() => [
  for (final entity in Directory('${repo.path}/changelog.d').listSync())
    if (entity.uri.pathSegments.last != 'README.md')
      entity.uri.pathSegments.last,
]..sort();

List<Map<String, Object?>> baked(ProcessResult result) => [
  for (final entry in jsonDecode(result.stdout as String) as List)
    entry as Map<String, Object?>,
];

List<Object?> units(ProcessResult result) => [
  for (final entry in baked(result)) entry['unit'],
];

/// 0.1.0's one entry, as a changelog names its file.
const adds79 = '- feat: Adds A. <!-- 20261111080000-L79.md -->';

/// The commit [repo] is at.
Future<String> headCommit() async =>
    (await git(['rev-parse', 'HEAD'])).stdout.toString().trim();
