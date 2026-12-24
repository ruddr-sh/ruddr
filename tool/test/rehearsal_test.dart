import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import 'support/stand_in_github.dart';

/// What a night's rehearsal of a release says it found (S586;
/// tool/ci/rehearsal.sh), against a stand-in for GitHub. It ends well
/// whatever it found, as GitHub writes to the owner about a run that fails.
void main() {
  group("Given a night that built each platform's app, "
      'when it says what it found,', () {
    late _Finding finding;

    setUpAll(() async {
      finding = await _find([
        _built('linux'),
        _built('windows'),
        _built('mac'),
        _built('iphone'),
      ]);
    });

    test('then it ends well, with an entry for each and no failure.', () {
      expect(
        [finding.exitCode, finding.entries],
        [
          0,
          [
            {'name': 'linux', 'failures': isEmpty},
            {'name': 'windows', 'failures': isEmpty},
            {'name': 'mac', 'failures': isEmpty},
            {'name': 'iphone', 'failures': isEmpty},
          ],
        ],
      );
    });

    test("then what's read says every one was built.", () {
      expect(
        finding.read,
        "**Every platform's app was built from 1a2b3c4d.**\n"
        '\n'
        "| Platform | The night's build |\n"
        '|---|---|\n'
        '| linux | built |\n'
        '| windows | built |\n'
        '| mac | built |\n'
        '| iphone | built |\n',
      );
    });
  });

  group("Given a night whose Windows' package failed, and whose log went on, "
      'when it says what it found,', () {
    late _Finding finding;

    setUpAll(() async {
      finding = await _find([
        _built('linux'),
        (
          name: 'windows',
          conclusion: 'failure',
          steps: [
            ('Set up job', 'success'),
            ("Windows' package", 'failure'),
            ('Keep the package', 'skipped'),
          ],
          log:
              '2026-12-24T05:41:07.1234567Z Building Windows application...\n'
              '2026-12-24T05:43:09.7654321Z error C2039: "a name" is gone\n'
              '2026-12-24T05:43:10.0000001Z ##[error]Process completed with '
              'exit code 1.\n'
              '2026-12-24T05:43:11.0000001Z Post job cleanup.\n',
        ),
        _built('mac'),
        _built('iphone'),
      ]);
    });

    test('then it ends well, with what Windows said up to its error.', () {
      expect(
        [finding.exitCode, finding.entries],
        [
          0,
          [
            {'name': 'linux', 'failures': isEmpty},
            {
              'name': 'windows',
              'failures': [
                {
                  'name': "Windows' package",
                  'words':
                      'Building Windows application...\n'
                      'error C2039: "a name" is gone\n'
                      '##[error]Process completed with exit code 1.',
                },
              ],
            },
            {'name': 'mac', 'failures': isEmpty},
            {'name': 'iphone', 'failures': isEmpty},
          ],
        ],
      );
    });

    test("then what's read has Windows' words too.", () {
      expect(
        finding.read,
        '**Not built from 1a2b3c4d: windows.**\n'
        '\n'
        "| Platform | The night's build |\n"
        '|---|---|\n'
        '| linux | built |\n'
        "| windows | **not built:** it failed at Windows' package |\n"
        '| mac | built |\n'
        '| iphone | built |\n'
        '\n'
        '## windows\n'
        '\n'
        '```\n'
        'Building Windows application...\n'
        'error C2039: "a name" is gone\n'
        '##[error]Process completed with exit code 1.\n'
        '```\n',
      );
    });
  });

  group('Given a night whose Linux job GitHub stopped, '
      'when it says what it found,', () {
    late _Finding finding;

    setUpAll(() async {
      finding = await _find([
        (
          name: 'linux',
          conclusion: 'cancelled',
          steps: [("Linux's app and its server", 'cancelled')],
          log: null,
        ),
        (name: 'windows', conclusion: 'skipped', steps: [], log: null),
        _built('mac'),
        _built('iphone'),
      ]);
    });

    test('then neither Linux nor Windows has an entry.', () {
      expect(
        [finding.exitCode, finding.entries],
        [
          0,
          [
            {'name': 'mac', 'failures': isEmpty},
            {'name': 'iphone', 'failures': isEmpty},
          ],
        ],
      );
    });

    test("then what's read says why each wasn't built.", () {
      expect(
        finding.read,
        '**Not built from 1a2b3c4d: linux, windows.**\n'
        '\n'
        "| Platform | The night's build |\n"
        '|---|---|\n'
        '| linux | **not built:** its job ended as cancelled |\n'
        "| windows | **not tried:** it takes the server that Linux's job "
        'builds |\n'
        '| mac | built |\n'
        '| iphone | built |\n',
      );
    });
  });

  test(
    "Given a night whose Mac's build failed, and whose log GitHub won't give, "
    'when it says what it found, '
    "then the Mac has its failure still, with that for its words.",
    () async {
      final finding = await _find([
        _built('linux'),
        _built('windows'),
        (
          name: 'mac',
          conclusion: 'failure',
          steps: [("The Mac's app and its server", 'failure')],
          log: null,
        ),
        _built('iphone'),
      ]);

      expect(finding.entries[2], {
        'name': 'mac',
        'failures': [
          {
            'name': "The Mac's app and its server",
            'words': "Its log couldn't be read.",
          },
        ],
      });
    },
  );
}

/// What the script left: how it ended, the entries of its `finding.json`,
/// and its `finding.md`.
typedef _Finding = ({int exitCode, List<Object?> entries, String read});

/// The job of a platform whose app was built.
StandInJob _built(String platform) => (
  name: platform,
  conclusion: 'success',
  steps: const [('Set up job', 'success')],
  log: null,
);

/// Runs the script as release.yml's last job does, in a rehearsal's run
/// whose platforms' jobs are [jobs].
Future<_Finding> _find(List<StandInJob> jobs) async {
  final github = await StandInGitHub.make();
  github.keepRun('52', title: 'Rehearsal', conclusion: '', jobs: jobs);
  final folder = '${github.folder}/finding';
  final result = await Process.run(
    'ci/rehearsal.sh',
    [folder],
    environment: {
      'PATH': '${github.folder}:/usr/bin:/bin',
      'GH_REPO': 'ruddr-sh/ruddr',
      'GITHUB_RUN_ID': '52',
      'GITHUB_SHA': '1a2b3c4d5e6f7a8b9c0d1e2f3a4b5c6d7e8f9a0b',
    },
    includeParentEnvironment: false,
  );
  return (
    exitCode: result.exitCode,
    entries:
        jsonDecode(File('$folder/finding.json').readAsStringSync())
            as List<Object?>,
    read: File('$folder/finding.md').readAsStringSync(),
  );
}
