import 'dart:io';

import 'package:test/test.dart';

import 'support/changelog_repo.dart';

/// Where an entry says it shows alone (S593; changelog.md, *Each part knows
/// its own*): how `add` writes the mark, what `check` takes, and what a
/// build carries of it, from the entry's file and from `CHANGELOG.md`.
void main() {
  useChangelogRepo();

  group('Given no entry file for L82,', () {
    test('when an entry is added for the phone alone, '
        'then the file marks it as the phone\'s.', () async {
      await changelog([
        'add',
        '--unit',
        'L82',
        '--only',
        'phone',
        '--entry',
        'fix: Fixes A.',
      ]);

      expect(
        read('changelog.d/${entryFiles().single}'),
        '- fix: Fixes A. <!-- on phone -->\n',
      );
    });

    test('when an entry is added for a Mac alone, '
        'then the file marks it as macOS\'s.', () async {
      await changelog([
        'add',
        '--unit',
        'L82',
        '--only',
        'mac',
        '--entry',
        'fix: Fixes A.',
      ]);

      expect(
        read('changelog.d/${entryFiles().single}'),
        '- fix: Fixes A. <!-- on macOS -->\n',
      );
    });

    group('when an entry is added for a tablet alone,', () {
      late ProcessResult result;

      setUp(() async {
        result = await changelog([
          'add',
          '--unit',
          'L82',
          '--only',
          'tablet',
          '--entry',
          'fix: Fixes A.',
        ]);
      });

      test('then add refuses it, naming the ones there are.', () {
        expect(
          (result.exitCode, result.stderr),
          (1, 'Pass --only desktop|phone|windows|mac|linux.\n'),
        );
      });

      test('then no file is made.', () {
        expect(entryFiles(), isEmpty);
      });
    });
  });

  group('Given L82\'s file with an entry for every system,', () {
    setUp(() {
      write('changelog.d/20261112120000-L82.md', '- feat: Adds A.\n');
    });

    test('when one is added for Windows alone, '
        'then the file marks the new one alone.', () async {
      await changelog([
        'add',
        '--unit',
        'L82',
        '--only',
        'windows',
        '--entry',
        'fix: Fixes B.',
      ]);

      expect(
        read('changelog.d/20261112120000-L82.md'),
        '- feat: Adds A.\n- fix: Fixes B. <!-- on windows -->\n',
      );
    });
  });

  test('Given an entry marked for Linux at the end of its second line, '
      'when the files are checked, '
      'then check passes.', () async {
    write(
      'changelog.d/20261112120000-L82.md',
      '- fix: Fixes A\n  when B. <!-- on linux -->\n',
    );

    final result = await changelog(['check']);

    expect(
      (result.exitCode, result.stdout),
      (0, 'changelog.d: 1 files with 1 pending entries are valid.\n'),
    );
  });

  test('Given an entry marked for a tablet, after a good one, '
      'when the files are checked, '
      'then check refuses it by its line, naming the marks there are.', () async {
    write(
      'changelog.d/20261112120000-L82.md',
      '- feat: Adds A.\n- fix: Fixes B. <!-- on tablet -->\n',
    );

    final result = await changelog(['check']);

    expect(
      (result.exitCode, result.stderr),
      (
        1,
        'Invalid changelog entries in changelog.d '
            '(see changelog.d/README.md):\n'
            '  20261112120000-L82.md:2: "<!-- on tablet -->" doesn\'t say '
            'where the entry shows alone, as '
            '<!-- on desktop|phone|windows|macOS|linux -->, once, at its end.\n',
      ),
    );
  });

  test('Given an entry whose mark stands before its last words, '
      'when the files are checked, '
      'then check refuses it by its line.', () async {
    write(
      'changelog.d/20261112120000-L82.md',
      '- fix: Fixes A <!-- on phone --> when B.\n',
    );

    final result = await changelog(['check']);

    expect(result.exitCode, 1);
    expect(
      result.stderr,
      contains('20261112120000-L82.md:1: "<!-- on phone --> when B." '),
    );
  });

  group(
    'Given entries that landed in code every system ships, L80\'s marked for the phone, L81\'s for Windows, L82\'s for the desktop and L83\'s with no mark, '
    'and L84\'s, with none, in the phone\'s own code,',
    () {
      setUp(() async {
        write('ruddr_flutter/lib/src/shell/a.dart', '');
        write(
          'changelog.d/20261112100000-L80.md',
          '- fix: Fixes A. <!-- on phone -->\n',
        );
        await commit(at: '2026-11-12T10:00:00Z');
        write('ruddr_flutter/lib/src/shell/b.dart', '');
        write(
          'changelog.d/20261112110000-L81.md',
          '- fix: Fixes B. <!-- on windows -->\n',
        );
        await commit(at: '2026-11-12T11:00:00Z');
        write('ruddr_flutter/lib/src/shell/c.dart', '');
        write(
          'changelog.d/20261112120000-L82.md',
          '- fix: Fixes C. <!-- on desktop -->\n',
        );
        await commit(at: '2026-11-12T12:00:00Z');
        write('ruddr_flutter/lib/src/shell/d.dart', '');
        write('changelog.d/20261112130000-L83.md', '- fix: Fixes D.\n');
        await commit(at: '2026-11-12T13:00:00Z');
        write('ruddr_flutter/lib/src/phone/e.dart', '');
        write('changelog.d/20261112140000-L84.md', '- fix: Fixes E.\n');
        await commit(at: '2026-11-12T14:00:00Z');
      });

      group('when the app\'s entries are baked,', () {
        late List<Map<String, Object?>> app;

        setUp(() async {
          app = baked(await changelog(['bake', '--for', 'app']));
        });

        test('then each shows where its mark says, or where its files do.', () {
          expect(
            {for (final entry in app) entry['unit']: entry['only']},
            {
              'L84': 'phone',
              'L83': null,
              'L82': 'desktop',
              'L81': 'windows',
              'L80': 'phone',
            },
          );
        });

        test('then no entry\'s words hold its mark.', () {
          expect(
            [for (final entry in app) entry['text']],
            ['Fixes E.', 'Fixes D.', 'Fixes C.', 'Fixes B.', 'Fixes A.'],
          );
        });
      });
    },
  );

  test('Given an entry marked for a Mac that landed in the phone\'s own code, '
      'when the app\'s entries are baked, '
      'then it shows on a Mac alone.', () async {
    write('ruddr_flutter/lib/src/phone/a.dart', '');
    write(
      'changelog.d/20261112100000-L80.md',
      '- fix: Fixes A. <!-- on macOS -->\n',
    );
    await commit(at: '2026-11-12T10:00:00Z');

    final app = baked(await changelog(['bake', '--for', 'app']));

    expect([for (final entry in app) entry['only']], ['macOS']);
  });

  test('Given an entry marked for the phone that landed in the server\'s code, '
      'when the server\'s entries are baked, '
      'then it shows on the phone alone.', () async {
    write('ruddr_server/lib/src/a.dart', '');
    write(
      'changelog.d/20261112100000-S89.md',
      '- fix: Fixes A. <!-- on phone -->\n',
    );
    await commit(at: '2026-11-12T10:00:00Z');

    final server = baked(await changelog(['bake', '--for', 'server']));

    expect([for (final entry in server) entry['only']], ['phone']);
  });

  group(
    'Given an entry on two lines, marked for the phone, landed in code every system ships,',
    () {
      setUp(() async {
        write('ruddr_flutter/lib/src/shell/a.dart', '');
        write(
          'changelog.d/20261112100000-L80.md',
          '- fix: Fixes A\n  when B. <!-- on phone -->\n',
        );
        await commit(at: '2026-11-12T10:00:00Z');
      });

      group('when an install collects it, and its fold lands,', () {
        setUp(() async {
          await changelog(['collect']);
          await commit(at: '2026-11-12T11:00:00Z');
        });

        test('then the changelog keeps its mark before its file.', () {
          expect(
            read('CHANGELOG.md'),
            contains(
              '- fix: Fixes A when B. <!-- on phone --> '
              '<!-- 20261112100000-L80.md -->\n',
            ),
          );
        });
      });

      group(
        'when an install collects it, its fold lands, and the app\'s entries are baked,',
        () {
          late List<Map<String, Object?>> app;

          setUp(() async {
            await changelog(['collect']);
            await commit(at: '2026-11-12T11:00:00Z');
            app = baked(await changelog(['bake', '--for', 'app']));
          });

          test(
            'then it still shows on the phone alone, its words without the mark.',
            () {
              expect(
                [for (final entry in app) (entry['only'], entry['text'])],
                [('phone', 'Fixes A when B.')],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a release 1.0.0, '
    'and an install since that brought an entry marked for the phone, landed in the app\'s code and the server\'s,',
    () {
      setUp(() async {
        write('ruddr_flutter/lib/src/shell/a.dart', '');
        write('changelog.d/20261111080000-L79.md', '- feat: Adds A.\n');
        await commit(at: '2026-11-11T08:00:00Z');
        final first = (await headCommit()).substring(0, 8);
        await changelog(['collect']);
        write('lines.md', '- feat: Orders your chats.\n');
        await changelog([
          'cut',
          '--at',
          first,
          '--lines',
          'lines.md',
          '--version',
          '1.0.0',
        ]);
        await commit(at: '2026-11-11T09:00:00Z');
        write('ruddr_flutter/lib/src/shell/b.dart', '');
        write('ruddr_server/lib/src/b.dart', '');
        write(
          'changelog.d/20261112100000-L80.md',
          '- fix: Fixes B. <!-- on phone -->\n',
        );
        await commit(at: '2026-11-12T10:00:00Z');
        await changelog(['collect']);
        await commit(at: '2026-11-12T11:00:00Z');
      });

      test('when 1.0.1 is cut from it, and a release\'s build bakes, '
          'then its rest has the entry on the phone alone.', () async {
        final at = (await headCommit()).substring(0, 8);
        final cut = await changelog(['cut', '--at', at, '--lines', 'lines.md']);
        final release = baked(
          await changelog(['bake', '--for', 'app', '--release']),
        );

        expect(cut.stdout, startsWith('1.0.1+'));
        expect(
          [
            for (final entry in release)
              if (entry['release'] == 'rest')
                (entry['version'], entry['text'], entry['only']),
          ],
          [('1.0.1', 'Fixes B.', 'phone')],
        );
      });
    },
  );
}
