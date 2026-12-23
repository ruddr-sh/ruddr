import 'dart:io';

import 'package:test/test.dart';

import 'support/changelog_repo.dart';

/// A release, what people outside get, cut from the installs before it
/// (S590; changelog.md, *Releases*; first-release/c1): the versions the
/// installs after it take, its section in `CHANGELOG.md`, what its build
/// carries, and what each place shows of it.
void main() {
  useChangelogRepo();

  group('Given a release 1.0.0 over the install 0.1.0,', () {
    setUp(() async {
      write('CHANGELOG.md', '# Changelog\n\n$release100\n$install010');
      await commit(at: '2026-12-30T12:00:00Z');
    });

    test('when an install releases with nothing pending, '
        'then it keeps 1.0.0.', () async {
      final result = await changelog(['release', '--at', 'HEAD']);

      expect(result.stdout, '1.0.0+1\n');
    });

    group("and an entry file for L80, a fix, when an install releases,", () {
      late ProcessResult result;
      late String head;

      setUp(() async {
        write('changelog.d/20270104100000-L80.md', '- fix: Fixes B.\n');
        await commit(at: '2027-01-04T10:00:00Z');
        head = await headCommit();
        result = await changelog(['release', '--at', head]);
      });

      test('then it prints 1.0.1-1, the first towards 1.0.1.', () {
        expect(result.stdout, '1.0.1-1+2\n');
      });

      test('then the changelog holds 1.0.1-1 over the release.', () {
        expect(
          read('CHANGELOG.md'),
          '# Changelog\n\n'
          '## 1.0.1-1\n'
          '<!-- at ${head.substring(0, 8)} -->\n\n'
          '- fix: Fixes B. <!-- 20270104100000-L80.md -->\n\n'
          '$release100\n$install010',
        );
      });
    });

    test('and an entry file for L80, a breaking feature, '
        'when an install releases, '
        'then it prints 2.0.0-1.', () async {
      write(
        'changelog.d/20270104100000-L80.md',
        '- feat: BREAKING. Removes B.\n',
      );
      await commit(at: '2027-01-04T10:00:00Z');

      final result = await changelog(['release', '--at', 'HEAD']);

      expect(result.stdout, '2.0.0-1+2\n');
    });
  });

  group(
    'Given a release 1.0.0, and the installs 1.0.1-1 to 1.0.1-3 since, each a fix,',
    () {
      setUp(() async {
        write(
          'CHANGELOG.md',
          '# Changelog\n\n'
              '## 1.0.1-3\n<!-- at 3c4d5e6f -->\n\n'
              '- fix: Fixes D. <!-- 20270106100000-L82.md -->\n\n'
              '## 1.0.1-2\n<!-- at 2b3c4d5e -->\n\n'
              '- fix: Fixes C. <!-- 20270105100000-L81.md -->\n\n'
              '## 1.0.1-1\n<!-- at 1a2b3c4d -->\n\n'
              '- fix: Fixes B. <!-- 20270104100000-L80.md -->\n\n'
              '$release100\n$install010',
        );
        await commit(at: '2027-01-06T12:00:00Z');
      });

      test('and an entry file for L83, a feature, '
          'when an install releases, '
          'then it prints 1.1.0-4, the count going on.', () async {
        write('changelog.d/20270107100000-L83.md', '- feat: Adds E.\n');
        await commit(at: '2027-01-07T10:00:00Z');

        final result = await changelog(['release', '--at', 'HEAD']);

        expect(result.stdout, '1.1.0-4+2\n');
      });

      test('and an entry file for L83, another fix, '
          'when an install releases, '
          'then it prints 1.0.1-4.', () async {
        write('changelog.d/20270107100000-L83.md', '- fix: Fixes E.\n');
        await commit(at: '2027-01-07T10:00:00Z');

        final result = await changelog(['release', '--at', 'HEAD']);

        expect(result.stdout, '1.0.1-4+2\n');
      });

      test('when an install releases with nothing pending, '
          'then it keeps 1.0.1-3.', () async {
        final result = await changelog(['release', '--at', 'HEAD']);

        expect(result.stdout, '1.0.1-3+1\n');
      });
    },
  );

  test(
    'Given a release 1.0.0, the install 1.1.0-1 since, a feature, and an entry file for L81, a fix, '
    'when an install releases, '
    'then it prints 1.1.0-2, still towards 1.1.0.',
    () async {
      write(
        'CHANGELOG.md',
        '# Changelog\n\n'
            '## 1.1.0-1\n<!-- at 1a2b3c4d -->\n\n'
            '- feat: Adds B. <!-- 20270104100000-L80.md -->\n\n'
            '$release100\n$install010',
      );
      write('changelog.d/20270105100000-L81.md', '- fix: Fixes C.\n');
      await commit(at: '2027-01-05T10:00:00Z');

      final result = await changelog(['release', '--at', 'HEAD']);

      expect(result.stdout, '1.1.0-2+1\n');
    },
  );

  test('Given a release 0.330.0 and an entry file for L80, a breaking feature, '
      'when an install releases, '
      'then it prints 0.331.0-1, under 1.0.0.', () async {
    write(
      'CHANGELOG.md',
      '# Changelog\n\n'
          '## 0.330.0\n<!-- at 5e6f7081 -->\n'
          '<!-- released 2026-12-30T12:00:00Z -->\n\n'
          "- feat: Opens your agents' chats.\n",
    );
    write(
      'changelog.d/20270104100000-L80.md',
      '- feat: BREAKING. Removes B.\n',
    );
    await commit(at: '2027-01-04T10:00:00Z');

    final result = await changelog(['release', '--at', 'HEAD']);

    expect(result.stdout, '0.331.0-1+1\n');
  });

  test('Given a changelog that lists 1.1.0-4, 1.1.0, 1.1.0-14 and 1.0.1-3, '
      'when an install releases with nothing pending, '
      'then it keeps 1.1.0, the newest.', () async {
    write(
      'CHANGELOG.md',
      '# Changelog\n\n## 1.1.0-4\n\n## 1.1.0\n\n## 1.1.0-14\n\n## 1.0.1-3\n',
    );
    await commit(at: '2027-01-19T10:00:00Z');

    final result = await changelog(['release', '--at', 'HEAD']);

    expect(result.stdout, '1.1.0+1\n');
  });

  test('Given a changelog that lists 1.1.0-4, 1.1.0-14 and 1.0.1-3, '
      'when an install releases with nothing pending, '
      'then it keeps 1.1.0-14, the newest.', () async {
    write(
      'CHANGELOG.md',
      '# Changelog\n\n## 1.1.0-4\n\n## 1.1.0-14\n\n## 1.0.1-3\n',
    );
    await commit(at: '2027-01-19T10:00:00Z');

    final result = await changelog(['release', '--at', 'HEAD']);

    expect(result.stdout, '1.1.0-14+1\n');
  });

  group(
    'Given the installs 0.1.0, of the first commit, and 0.2.0, of the second, and no release,',
    () {
      late String second;
      late String before;

      setUp(() async {
        write('ruddr_flutter/lib/a.dart', '');
        await commit(at: '2026-12-28T12:00:00Z');
        final first = await headCommit();
        write('ruddr_flutter/lib/b.dart', '');
        await commit(at: '2026-12-29T12:00:00Z');
        second = await headCommit();
        before =
            '# Changelog\n\n'
            '## 0.2.0\n${installedFrom(second)}\n\n'
            '- feat: Adds B. <!-- 20261112100000-L80.md -->\n\n'
            '## 0.1.0\n${installedFrom(first)}\n\n'
            '$adds79\n';
        write('CHANGELOG.md', before);
        await commit(at: '2026-12-30T12:00:00Z');
      });

      group('when 1.0.0 is cut at the second commit with ten lines,', () {
        late ProcessResult result;
        late DateTime from;
        late DateTime until;

        setUp(() async {
          from = DateTime.now().toUtc();
          result = await cut(
            at: second,
            version: '1.0.0',
            lines:
                '- feat: Tells one.\n'
                '- feat: Tells two, <!-- on desktop -->\n'
                '- fix: Tells three\n  on two lines.\n'
                '- perf: Tells four. <!-- tells 20261112100000-L80.md -->\n'
                '- feat: Tells five. <!-- tells 20261111080000-L79.md --> '
                '<!-- on phone -->\n'
                '- feat: Tells six.\n'
                '- feat: Tells seven.\n'
                '- feat: Tells eight.\n'
                '- feat: Tells nine.\n'
                '- docs: Tells ten.\n',
          );
          until = DateTime.now().toUtc();
        });

        test(
          'then the changelog holds 1.0.0 on top, naming the second commit, its ten lines in their order, over the installs as they were.',
          () {
            expect(
              read(
                'CHANGELOG.md',
              ).replaceFirst(releasedLine, '<!-- released -->'),
              '# Changelog\n\n'
              '## 1.0.0\n'
              '${installedFrom(second)}\n'
              '<!-- released -->\n\n'
              '- feat: Tells one.\n'
              '- feat: Tells two, <!-- on desktop -->\n'
              '- fix: Tells three on two lines.\n'
              '- perf: Tells four. <!-- tells 20261112100000-L80.md -->\n'
              '- feat: Tells five. <!-- on phone --> '
              '<!-- tells 20261111080000-L79.md -->\n'
              '- feat: Tells six.\n'
              '- feat: Tells seven.\n'
              '- feat: Tells eight.\n'
              '- feat: Tells nine.\n'
              '- docs: Tells ten.\n\n'
              '${before.substring('# Changelog\n\n'.length)}',
            );
          },
        );

        test('then the release is dated as it was cut.', () {
          final released = DateTime.parse(
            releasedLine.firstMatch(read('CHANGELOG.md'))!.group(1)!,
          );

          expect(
            (
              released.isBefore(from.subtract(const Duration(seconds: 1))),
              released.isAfter(until),
            ),
            (false, false),
          );
        });

        test(
          'then it prints 1.0.0 and the second commit\'s build number, 2.',
          () {
            expect(result.stdout, '1.0.0+2\n');
          },
        );

        test('then it says what to land, and as what.', () {
          expect(
            result.stderr,
            'Cut 1.0.0 at ${second.substring(0, 8)} with 10 lines: land '
            'CHANGELOG.md as "chore: Ruddr 1.0.0", the commit to build it '
            'from.\n',
          );
        });
      });

      test('when a release is cut with no version, '
          'then it is refused, with none to count from.', () async {
        final result = await cut(at: second, lines: '- feat: Tells one.\n');

        expect(refusalOf(result), (
          1,
          "CHANGELOG.md has no release to count from: name the first one's "
              'version with --version.\n',
          before,
        ));
      });
    },
  );

  group(
    "Given a release 1.0.0 and two installs since, 1.1.0-1 of the first commit with L80's feature and 1.1.0-2 of the second with L81's two fixes,",
    () {
      late String first;
      late String second;
      late String before;

      setUp(() async {
        write('ruddr_flutter/lib/b.dart', '');
        await commit(at: '2027-01-04T10:00:00Z');
        first = await headCommit();
        write('ruddr_flutter/lib/c.dart', '');
        await commit(at: '2027-01-05T10:00:00Z');
        second = await headCommit();
        before =
            '# Changelog\n\n'
            '## 1.1.0-2\n${installedFrom(second)}\n\n'
            '- fix: Fixes C. <!-- 20270105100000-L81.md -->\n'
            '- fix: Fixes D. <!-- 20270105100000-L81.md -->\n\n'
            '## 1.1.0-1\n${installedFrom(first)}\n\n'
            '- feat: Adds B. <!-- 20270104100000-L80.md -->\n\n'
            '$release100\n$install010';
        write('CHANGELOG.md', before);
        await commit(at: '2027-01-05T12:00:00Z');
      });

      test(
        'when a release is cut with no version, '
        'then it prints 1.1.0, as the feature since the last makes it.',
        () async {
          final result = await cut(lines: '- feat: Tells B.\n');

          expect(result.stdout, '1.1.0+3\n');
        },
      );

      test('when 2.0.0 is cut by name, '
          'then it prints 2.0.0.', () async {
        final result = await cut(version: '2.0.0', lines: '- feat: Tells B.\n');

        expect(result.stdout, '2.0.0+3\n');
      });

      test(
        "when a release is cut at the first commit with a line that tells L81's first fix, "
        "then it is refused, as that commit doesn't hold 1.1.0-2.",
        () async {
          final result = await cut(
            at: first,
            lines: '- fix: Tells C. <!-- tells 20270105100000-L81.md#1 -->\n',
          );

          expect(refusalOf(result), (
            1,
            "${first.substring(0, 8)} doesn't hold 1.1.0-2, installed from "
                '${second.substring(0, 8)}: cut the release from that commit '
                'or a later one.\n',
            before,
          ));
        },
      );

      test('when a release is cut while an entry file for L82 is pending, '
          'then it is refused.', () async {
        write('changelog.d/20270106100000-L82.md', '- fix: Fixes E.\n');

        final result = await cut(lines: '- feat: Tells B.\n');

        expect(refusalOf(result), (
          1,
          '1 entry files are pending in changelog.d: a release holds what an '
              'install brought, so install them first.\n',
          before,
        ));
      });

      test('when a release is cut with no line, '
          'then it is refused.', () async {
        final result = await cut(lines: '\n');

        expect(refusalOf(result), (
          1,
          'lines.md has no line: a release says what matters in it.\n',
          before,
        ));
      });

      test('when a release is cut with lines that are no entries, '
          'then it is refused, each named.', () async {
        final result = await cut(
          lines:
              '# 1.1.0\n'
              '- Tells B.\n'
              '- feat: Tells B.\n'
              '- test: Tells C.\n',
        );

        expect(refusalOf(result), (
          1,
          'Invalid lines for a release (see changelog.d/README.md):\n'
              '  lines.md:1: expected a list item starting with "- ".\n'
              '  lines.md:2: expected "<type>: <Description>", where <type> '
              'is one of feat, fix, perf, refactor, docs, chore and the '
              'description starts with an uppercase letter.\n'
              '  lines.md:4: "test" changes are internal and do not get a '
              'changelog entry (see changelog.d/README.md).\n',
          before,
        ));
      });

      test(
        "when a release is cut with lines that end in what no line says, as an install's entry does, "
        'then it is refused, each named.',
        () async {
          final result = await cut(
            lines:
                '- feat: Adds B. <!-- 20270104100000-L80.md -->\n'
                '- feat: Tells B. <!-- on tablet -->\n'
                '- feat: Tells B <!-- on phone -->.\n',
          );

          expect(refusalOf(result), (
            1,
            'Invalid lines for a release (see changelog.d/README.md):\n'
                '  lines.md:1: "<!-- 20270104100000-L80.md -->" $saysNeither\n'
                '  lines.md:2: "<!-- on tablet -->" $saysNeither\n'
                '  lines.md:3: "<!-- on phone -->." $saysNeither\n',
            before,
          ));
        },
      );

      test(
        "when a release is cut with a line that tells a change the last release's installs brought, and one that tells a third of L81's two, "
        'then it is refused, each named.',
        () async {
          final result = await cut(
            lines:
                '- feat: Tells A. <!-- tells 20261111080000-L79.md -->\n'
                '- fix: Tells C. <!-- tells 20270105100000-L81.md#3 -->\n',
          );

          expect(refusalOf(result), (
            1,
            'Invalid lines for a release (see changelog.d/README.md):\n'
                '  lines.md:1: 20261111080000-L79.md is no change an install '
                'since 1.0.0 brought.\n'
                '  lines.md:2: 20270105100000-L81.md#3 is no change an install '
                'since 1.0.0 brought.\n',
            before,
          ));
        },
      );

      test(
        "when a release is cut with a line that tells L81's file, with no place, "
        'then it is refused, saying how to name one of its two.',
        () async {
          final result = await cut(
            lines: '- fix: Tells C. <!-- tells 20270105100000-L81.md -->\n',
          );

          expect(refusalOf(result), (
            1,
            'Invalid lines for a release (see changelog.d/README.md):\n'
                '  lines.md:1: 20270105100000-L81.md holds 2 changes: name the '
                'one it tells by its place, 20270105100000-L81.md#1 to '
                '20270105100000-L81.md#2.\n',
            before,
          ));
        },
      );

      test("when a release is cut with two lines that tell L80's change, "
          'then it is refused, naming the second.', () async {
        final result = await cut(
          lines:
              '- feat: Tells B. <!-- tells 20270104100000-L80.md -->\n'
              '- feat: Tells C. <!-- tells 20270105100000-L81.md#1, '
              '20270104100000-L80.md -->\n',
        );

        expect(refusalOf(result), (
          1,
          'Invalid lines for a release (see changelog.d/README.md):\n'
              '  lines.md:2: 20270104100000-L80.md is told already.\n',
          before,
        ));
      });

      test('when 1.0.9 is cut by name, '
          'then it is refused, before the newest install.', () async {
        final result = await cut(version: '1.0.9', lines: '- feat: Tells B.\n');

        expect(refusalOf(result), (
          1,
          "1.0.9 isn't after 1.1.0-2, the newest version.\n",
          before,
        ));
      });

      test("when 1.1.0-3, an install's, is cut by name, "
          'then it is refused.', () async {
        final result = await cut(
          version: '1.1.0-3',
          lines: '- feat: Tells B.\n',
        );

        expect(refusalOf(result), (
          1,
          '"1.1.0-3" is no release\'s version: pass one as 1.1.0.\n',
          before,
        ));
      });
    },
  );

  test('Given a release 1.0.0 and no install since, '
      'when 1.0.0 is cut again by name, '
      'then it is refused.', () async {
    const before = '# Changelog\n\n$release100\n$install010';
    write('CHANGELOG.md', before);
    await commit(at: '2026-12-30T12:00:00Z');

    final result = await cut(version: '1.0.0', lines: '- feat: Tells B.\n');

    expect(refusalOf(result), (
      1,
      "1.0.0 isn't after 1.0.0, the newest version.\n",
      before,
    ));
  });

  // The app's half and the server's of one release, as their installs
  // brought them.
  group(
    "Given a release 1.0.0 after L79, a release 1.1.0 after L80 in the app, S89's two fixes in the server, S90 in the server and the Mac's runner and L81 in the phone's code, whose lines tell L80, S89's second and what is the desktop's, Windows' and the phone's own, and L82 in an install since,",
    () {
      late String cutAt;

      setUp(() async {
        await land('20261111080000-L79.md', '- feat: Adds A.\n', [
          'ruddr_flutter/lib/a.dart',
        ], at: '2026-11-11T08:00:00Z');
        await land('20270104100000-L80.md', '- feat: Adds B.\n', [
          'ruddr_flutter/lib/b.dart',
        ], at: '2027-01-04T10:00:00Z');
        await land(
          '20270105100000-S89.md',
          '- fix: Fixes C.\n- fix: Fixes D.\n',
          ['ruddr_server/lib/c.dart'],
          at: '2027-01-05T10:00:00Z',
        );
        await land('20270106100000-S90.md', '- feat: Adds E.\n', [
          'ruddr_server/lib/e.dart',
          'ruddr_flutter/macos/e.swift',
        ], at: '2027-01-06T10:00:00Z');
        await land(
          '20270107100000-L81.md',
          '- perf: Speeds up F.\n',
          ['ruddr_flutter/lib/src/phone/f.dart'],
          at: '2027-01-07T10:00:00Z',
        );
        cutAt = await headCommit();
        await land('20270120100000-L82.md', '- fix: Fixes G.\n', [
          'ruddr_flutter/lib/g.dart',
        ], at: '2027-01-20T10:00:00Z');
        write(
          'CHANGELOG.md',
          '# Changelog\n\n'
              '## 1.1.1-1\n<!-- at 3c4d5e6f -->\n\n'
              '- fix: Fixes G. <!-- 20270120100000-L82.md -->\n\n'
              '## 1.1.0\n<!-- at ${cutAt.substring(0, 8)} -->\n'
              '<!-- released 2027-01-19T14:20:00Z -->\n\n'
              '- feat: Tells B. <!-- tells 20270104100000-L80.md -->\n'
              '- fix: Tells D with `ruddr`. '
              '<!-- tells 20270105100000-S89.md#2 -->\n'
              '- feat: Tells a key. <!-- on desktop -->\n'
              "- fix: Tells Windows' own. <!-- on windows -->\n"
              "- feat: Tells the phone's own. <!-- on phone -->\n\n"
              '## 1.1.0-2\n<!-- at 2b3c4d5e -->\n\n'
              '- feat: Adds E. <!-- 20270106100000-S90.md -->\n'
              '- perf: Speeds up F. <!-- 20270107100000-L81.md -->\n\n'
              '## 1.1.0-1\n<!-- at 1a2b3c4d -->\n\n'
              '- feat: Adds B. <!-- 20270104100000-L80.md -->\n'
              '- fix: Fixes C. <!-- 20270105100000-S89.md -->\n'
              '- fix: Fixes D. <!-- 20270105100000-S89.md -->\n\n'
              '## 1.0.0\n<!-- at 4d5e6f70 -->\n'
              '<!-- released 2026-12-30T12:00:00Z -->\n\n'
              "- feat: Opens your agents' chats.\n"
              '- feat: Pairs your phone.\n\n'
              '$install010',
        );
        await commit(at: '2027-01-20T12:00:00Z');
      });

      group('when a release\'s app is baked,', () {
        late List<Map<String, Object?>> entries;

        setUp(() async {
          entries = baked(
            await changelog(['bake', '--for', 'app', '--release']),
          );
        });

        test(
          "then it holds the releases alone, the newest first, each one's lines in their order and then what its installs brought and no line tells, the first with none.",
          () {
            expect(
              [
                for (final entry in entries)
                  '${entry['version']} ${entry['release']}: ${entry['text']}',
              ],
              [
                '1.1.0 line: Tells B.',
                '1.1.0 line: Tells D with `ruddr`.',
                '1.1.0 line: Tells a key.',
                "1.1.0 line: Tells Windows' own.",
                "1.1.0 line: Tells the phone's own.",
                '1.1.0 rest: Speeds up F.',
                '1.1.0 rest: Adds E.',
                '1.1.0 rest: Fixes C.',
                "1.0.0 line: Opens your agents' chats.",
                '1.0.0 line: Pairs your phone.',
              ],
            );
          },
        );

        test(
          "then a line carries its release's version as its file, its commit and its date.",
          () {
            expect(entries.first, {
              'file': '1.1.0',
              'unit': '',
              'type': 'feat',
              'text': 'Tells B.',
              'commit': cutAt,
              'at': '2027-01-19T14:20:00.000Z',
              'only': null,
              'version': '1.1.0',
              'release': 'line',
            });
          },
        );

        test(
          "then a change of the rest carries its own file and landing, and the release's version.",
          () {
            expect(entries[5], {
              'file': '20270107100000-L81.md',
              'unit': 'L81',
              'type': 'perf',
              'text': 'Speeds up F.',
              'commit': cutAt,
              'at': '2027-01-07T10:00:00.000Z',
              'only': 'phone',
              'version': '1.1.0',
              'release': 'rest',
            });
          },
        );

        test(
          'then each says where it shows alone, and the one the server brought too shows everywhere.',
          () {
            expect(
              {
                for (final entry in entries)
                  if (entry['version'] == '1.1.0')
                    entry['text']: (entry['only'], entry['shows']),
              },
              {
                'Tells B.': (null, null),
                'Tells D with `ruddr`.': (null, null),
                'Tells a key.': (null, 'desktop'),
                "Tells Windows' own.": ('windows', null),
                "Tells the phone's own.": ('phone', null),
                'Speeds up F.': ('phone', null),
                'Adds E.': (null, null),
                'Fixes C.': (null, null),
              },
            );
          },
        );
      });

      test("when a release's server is baked, "
          'then it holds the same as its app.', () async {
        final server = await changelog([
          'bake',
          '--for',
          'server',
          '--release',
        ]);

        final app = await changelog(['bake', '--for', 'app', '--release']);
        expect(baked(server), baked(app));
      });

      test(
        "when an install's app is baked, "
        "then it holds the app's changes, each with its install's version, and nothing of a release.",
        () async {
          final result = await changelog(['bake', '--for', 'app']);

          expect(
            [
              for (final entry in baked(result))
                (entry['version'], entry['text'], entry.containsKey('release')),
            ],
            [
              ('1.1.1-1', 'Fixes G.', false),
              ('1.1.0-2', 'Speeds up F.', false),
              ('1.1.0-2', 'Adds E.', false),
              ('1.1.0-1', 'Adds B.', false),
              ('0.1.0', 'Adds A.', false),
            ],
          );
        },
      );

      test("when GitHub's notes of 1.1.0 are printed, "
          'then they hold its lines, and the rest folded, by kind.', () async {
        final result = await notes('1.1.0', 'github');

        expect(
          result.stdout,
          '- Tells B.\n'
          '- Tells D with `ruddr`.\n'
          '- Tells a key.\n'
          "- Tells Windows' own.\n"
          "- Tells the phone's own.\n"
          '\n'
          '<details>\n'
          '<summary>3 smaller changes</summary>\n'
          '\n'
          '**New**\n'
          '\n'
          '- Adds E.\n'
          '\n'
          '**Fixed**\n'
          '\n'
          '- Fixes C.\n'
          '\n'
          '**Faster**\n'
          '\n'
          '- Speeds up F.\n'
          '\n'
          '</details>\n',
        );
      });

      test("when GitHub's notes of 1.0.0, the first, are printed, "
          'then they hold its lines alone.', () async {
        final result = await notes('1.0.0', 'github');

        expect(
          result.stdout,
          "- Opens your agents' chats.\n- Pairs your phone.\n",
        );
      });

      group("when Google Play's notes of 1.1.0 are printed,", () {
        late ProcessResult result;

        setUp(() async {
          result = await notes('1.1.0', 'google-play');
        });

        test('then they hold the lines the phone shows, in plain text.', () {
          expect(
            result.stdout,
            "• Tells B.\n• Tells D with ruddr.\n• Tells the phone's own.",
          );
        });

        test('then nothing is said to be left out.', () {
          expect(result.stderr, isEmpty);
        });
      });

      test('when the notes of 1.1.0-2, an install, are asked for, '
          'then they are refused.', () async {
        final result = await notes('1.1.0-2', 'github');

        expect(
          (result.exitCode, result.stderr),
          (1, 'CHANGELOG.md has no release 1.1.0-2.\n'),
        );
      });
    },
  );

  test(
    "Given a release 1.0.0, and L80's change held by both installs since, as a merge brought its file back, in a release 1.1.0 no line of which tells it, "
    "when the release's app is baked, "
    'then the rest holds it once.',
    () async {
      await land('20270104100000-L80.md', '- feat: Adds B.\n', [
        'ruddr_flutter/lib/b.dart',
      ], at: '2027-01-04T10:00:00Z');
      write(
        'CHANGELOG.md',
        '# Changelog\n\n'
            '## 1.1.0\n<!-- at 3c4d5e6f -->\n'
            '<!-- released 2027-01-19T14:20:00Z -->\n\n'
            '- feat: Tells what matters.\n\n'
            '## 1.1.0-2\n<!-- at 2b3c4d5e -->\n\n'
            '- feat: Adds B. <!-- 20270104100000-L80.md -->\n\n'
            '## 1.1.0-1\n<!-- at 1a2b3c4d -->\n\n'
            '- feat: Adds B. <!-- 20270104100000-L80.md -->\n\n'
            '$release100\n$install010',
      );

      final result = await changelog(['bake', '--for', 'app', '--release']);

      expect(
        [
          for (final entry in baked(result))
            if (entry['release'] == 'rest') entry['text'],
        ],
        ['Adds B.'],
      );
    },
  );

  test(
    "Given a release 1.0.0, and a release 1.1.0 no line of which tells L81, a fix in the phone's code that landed with a test of the server's, "
    "when the release's app is baked, "
    'then the rest says the fix shows on the phone alone.',
    () async {
      await land('20270107100000-L81.md', '- fix: Fixes F.\n', [
        'ruddr_flutter/lib/src/phone/f.dart',
        'ruddr_server/test/f_test.dart',
      ], at: '2027-01-07T10:00:00Z');
      write(
        'CHANGELOG.md',
        '# Changelog\n\n'
            '## 1.1.0\n<!-- at 3c4d5e6f -->\n'
            '<!-- released 2027-01-19T14:20:00Z -->\n\n'
            '- feat: Tells what matters.\n\n'
            '## 1.0.1-1\n<!-- at 1a2b3c4d -->\n\n'
            '- fix: Fixes F. <!-- 20270107100000-L81.md -->\n\n'
            '$release100\n$install010',
      );

      final result = await changelog(['bake', '--for', 'app', '--release']);

      expect(
        [
          for (final entry in baked(result))
            if (entry['release'] == 'rest') (entry['text'], entry['only']),
        ],
        [('Fixes F.', 'phone')],
      );
    },
  );

  group(
    'Given a release 1.1.0 whose lines have 240, 240, 30 and 8 characters,',
    () {
      final [first, second, third] = ['A' * 240, 'B' * 240, 'C' * 30];

      setUp(() {
        write(
          'CHANGELOG.md',
          '# Changelog\n\n'
              '## 1.1.0\n<!-- at 1a2b3c4d -->\n'
              '<!-- released 2027-01-19T14:20:00Z -->\n\n'
              '- feat: $first\n- feat: $second\n- feat: $third\n'
              '- fix: Fixes D.\n',
        );
      });

      group("when Google Play's notes are printed,", () {
        late ProcessResult result;

        setUp(() async {
          result = await notes('1.1.0', 'google-play');
        });

        test(
          'then they stop at the second line, the last whole one that fits its 500.',
          () {
            expect(result.stdout, '• $first\n• $second');
          },
        );

        test('then the third and the fourth are said to be left out.', () {
          expect(
            result.stderr,
            'Google Play takes 500 characters, so it leaves out:\n'
            '• $third\n• Fixes D.\n',
          );
        });
      });

      test("when the App Store's notes are printed, "
          'then they hold all four, in its 4,000.', () async {
        final result = await notes('1.1.0', 'app-store');

        expect(
          (result.stdout, result.stderr),
          ('• $first\n• $second\n• $third\n• Fixes D.', ''),
        );
      });
    },
  );

  test(
    'Given a release 1.1.0 whose first two lines take 4,000 characters with their marks and the line feed between them, and its third 10, '
    "when the App Store's notes are printed, "
    'then they hold the two, and the third is said to be left out.',
    () async {
      final [first, second] = ['A' * 2000, 'B' * 1995];
      write(
        'CHANGELOG.md',
        '# Changelog\n\n'
            '## 1.1.0\n<!-- at 1a2b3c4d -->\n'
            '<!-- released 2027-01-19T14:20:00Z -->\n\n'
            '- feat: $first\n- feat: $second\n- fix: Fixes C.\n',
      );

      final result = await notes('1.1.0', 'app-store');

      expect(
        (result.stdout, result.stderr),
        (
          '• $first\n• $second',
          'The App Store takes 4000 characters, so it leaves out:\n'
              '• Fixes C.\n',
        ),
      );
    },
  );

  test(
    'Given a release 1.1.0 whose one line takes 500 characters with its mark, '
    "when Google Play's notes are printed, "
    'then they hold it.',
    () async {
      final line = 'A' * 498;
      write(
        'CHANGELOG.md',
        '# Changelog\n\n'
            '## 1.1.0\n<!-- at 1a2b3c4d -->\n'
            '<!-- released 2027-01-19T14:20:00Z -->\n\n'
            '- feat: $line\n',
      );

      final result = await notes('1.1.0', 'google-play');

      expect(result.stdout, '• $line');
    },
  );

  test(
    'Given a release 1.1.0 whose first line takes 501 characters with its mark, and its second 10, '
    "when Google Play's notes are printed, "
    'then they are refused.',
    () async {
      write(
        'CHANGELOG.md',
        '# Changelog\n\n'
            '## 1.1.0\n<!-- at 1a2b3c4d -->\n'
            '<!-- released 2027-01-19T14:20:00Z -->\n\n'
            '- feat: ${'A' * 499}\n- fix: Fixes B.\n',
      );

      final result = await notes('1.1.0', 'google-play');

      expect(
        (result.exitCode, result.stdout, result.stderr),
        (
          1,
          '',
          'Google Play takes 500 characters, and the first line of 1.1.0 that '
              'the phone shows has 501.\n',
        ),
      );
    },
  );
}

/// The install 0.1.0, which brought L79's feature.
const install010 =
    '## 0.1.0\n<!-- at 5e6f7081 -->\n\n'
    '- feat: Adds A. <!-- 20261111080000-L79.md -->\n';

/// The release 1.0.0, as `cut` writes one.
const release100 =
    '## 1.0.0\n<!-- at 4d5e6f70 -->\n'
    '<!-- released 2026-12-30T12:00:00Z -->\n\n'
    "- feat: Opens your agents' chats.\n";

/// The line that names the [commit] a version was installed from.
String installedFrom(String commit) => '<!-- at ${commit.substring(0, 8)} -->';

/// The line that dates a release.
final releasedLine = RegExp('<!-- released (.+?) -->');

/// What a refused comment at a line's end is told.
const saysNeither =
    'says neither where the line shows alone, as '
    '<!-- on desktop|phone|windows|macOS|linux -->, nor the changes it tells, '
    'as <!-- tells <entry file>, <entry file>#2 -->, each once, at its end.';

/// Cuts a release at the commit [at] with [lines] as its file's text, as
/// [version] or the next.
Future<ProcessResult> cut({
  String at = 'HEAD',
  required String lines,
  String? version,
}) {
  write('lines.md', lines);
  return changelog([
    'cut',
    '--at',
    at,
    '--lines',
    'lines.md',
    if (version != null) ...['--version', version],
  ]);
}

/// How a cut was refused, and the changelog after it.
(int, String, String) refusalOf(ProcessResult result) =>
    (result.exitCode, result.stderr as String, read('CHANGELOG.md'));

/// The notes of [version] for [place].
Future<ProcessResult> notes(String version, String place) =>
    changelog(['notes', '--version', version, '--for', place]);

/// Lands [entries] as [file], their change in [paths], and takes the file
/// out of `changelog.d`, as the install that brings it does.
Future<void> land(
  String file,
  String entries,
  List<String> paths, {
  required String at,
}) async {
  for (final path in paths) {
    write(path, '');
  }
  write('changelog.d/$file', entries);
  await commit(at: at);
  File('${repo.path}/changelog.d/$file').deleteSync();
}
