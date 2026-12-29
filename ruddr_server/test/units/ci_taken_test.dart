import 'dart:io';

import 'package:test/test.dart';

import '../../tool/ci_parts.dart' show ciUnrunIn;
import '../../tool/ci_taken.dart' show ciNotRun, ciTestsOnlyOn;
import 'support/ci_repository.dart';

/// Every test file runs somewhere (S842): in a land's check, in the night on
/// GitHub's machines or here, or in a release's rehearsal, on its Mac and its
/// Windows, as their own scripts say; or a person starts it, as it says
/// itself. One that would run nowhere fails its part's check, told what to
/// do.
void main() {
  test(
    'Given this repository, '
    'when the test files that nothing runs are asked, '
    'then there are none (S842).',
    () {
      final unrun = ciUnrunIn(Directory.current.parent.path);

      expect(unrun, isEmpty);
    },
  );

  group(
    'Given a repository whose app.sh lists test/shell and whose server.sh lists test/chats, '
    'and whose night runs the server\'s other files, the app\'s tests tagged server on GitHub and those tagged here on this machine, '
    'and whose app\'s dart_test.yaml skips the tags server and slow, '
    'and whose rehearsal runs a Mac\'s own tests,',
    () {
      late String repository;

      setUp(() async {
        repository = await repositoryOfTwoParts(
          serverNeeds: 'hc',
          appNeeds: 'chromium',
          files: [
            'ruddr_server/test/chats/a_test.dart',
            'ruddr_server/test/pairing/pairs_test.dart',
            'ruddr_flutter/test/shell/a_test.dart',
          ],
          written: {
            'tool/ci/nightly.sh':
                'ruddr_flutter_away="server"\n'
                'ruddr_flutter_here="here"\n',
            'ruddr_flutter/dart_test.yaml':
                'tags:\n'
                "  server: { skip: 'starts a server' }\n"
                "  slow: { skip: 'takes an hour' }\n",
            '.github/workflows/release.yml':
                'jobs:\n'
                '  mac:\n'
                '    steps:\n'
                '      - name: Its own tests\n'
                '        run: tool/ci/system_tests.sh macos\n',
          },
        );
      });

      /// What nothing runs of the repository's [tests], each by its path with
      /// its text, once they're in it.
      Future<List<String>> unrunWith(Map<String, String> tests) async {
        for (final MapEntry(key: path, value: text) in tests.entries) {
          await File('$repository/$path').create(recursive: true);
          await File('$repository/$path').writeAsString(text);
        }
        return ciNotRun(repository, tests.keys);
      }

      test(
        'when files are added in the parts\' folders and in two others of the server\'s, one with a test tagged here beside one with no tag, and in others of the app\'s, one tagged server, one here, one hand and one on a Mac alone, '
        'then something runs each.',
        () async {
          final unrun = await unrunWith({
            'ruddr_server/test/chats/b_test.dart': _untagged,
            'ruddr_server/test/pairing/b_test.dart': _untagged,
            'ruddr_server/test/machine/b_test.dart':
                "void main() {\n  test('a', () {});\n\n"
                "  test('b', () {}, tags: 'here');\n}\n",
            'ruddr_flutter/test/shell/b_test.dart': _untagged,
            'ruddr_flutter/test/server/b_test.dart': _tagged('server'),
            'ruddr_flutter/test/theme/b_test.dart': _tagged('here'),
            'ruddr_flutter/integration_test/b_test.dart': _tagged('hand'),
            'ruddr_flutter/test/desk/mac_test.dart': _onlyOn('mac-os'),
          });

          expect(unrun, isEmpty);
        },
      );

      test(
        'when a file is added at ruddr_flutter/test/names_test.dart, which app.sh doesn\'t list, '
        'then it\'s named, with app.sh\'s list as the place for it.',
        () async {
          final unrun = await unrunWith({
            'ruddr_flutter/test/names_test.dart': _untagged,
          });

          expect(unrun, [
            'ruddr_flutter/test/names_test.dart nothing runs it: '
                'add it, or its folder, to `tests=` of tool/ci/app.sh; or '
                'give it a tag the night runs (tool/ci/nightly.sh), or '
                '`hand`, saying in its first lines who runs it and when',
          ]);
        },
      );

      test(
        'when one test of a file in test/shell is tagged slow, which no run asks for, '
        'then its file is named, with the night\'s list of tags as the place for it.',
        () async {
          final unrun = await unrunWith({
            'ruddr_flutter/test/shell/b_test.dart':
                "void main() {\n  test('a', () {});\n\n"
                "  test('b', () {}, tags: 'slow');\n}\n",
          });

          expect(unrun, [
            'ruddr_flutter/test/shell/b_test.dart nothing runs its tests '
                'tagged slow: add the tag to `ruddr_flutter_away=` of '
                'tool/ci/nightly.sh, for the night on GitHub, or to '
                '`ruddr_flutter_here=`, for the night on this machine',
          ]);
        },
      );

      test(
        'when a file in test/shell runs on Windows alone, whose own tests the rehearsal doesn\'t run, '
        'then it\'s named, with the rehearsal as the place for it.',
        () async {
          final unrun = await unrunWith({
            'ruddr_flutter/test/shell/b_test.dart': _onlyOn('windows'),
          });

          expect(unrun, [
            'ruddr_flutter/test/shell/b_test.dart nothing runs it: its '
                '@TestOn names a system that no run of ours is on: have '
                '.github/workflows/release.yml run `tool/ci/system_tests.sh '
                '<system>` on one',
          ]);
        },
      );
    },
  );

  test(
    'Given files that run on a Mac alone, on Windows alone, on Linux alone, on a Mac or Linux, and anywhere, '
    'when a Mac\'s own are asked, '
    'then they\'re the first alone.',
    () async {
      final repository = await repositoryOfTwoParts(
        serverNeeds: 'hc',
        appNeeds: 'chromium',
        files: const [],
        written: {
          'ruddr_flutter/test/shell/mac_test.dart': _onlyOn('mac-os'),
          'ruddr_flutter/test/shell/windows_test.dart': _onlyOn('windows'),
          'ruddr_flutter/test/shell/linux_test.dart': _onlyOn('linux'),
          'ruddr_flutter/test/shell/posix_test.dart': _onlyOn('posix'),
          'ruddr_flutter/test/shell/any_test.dart': _untagged,
        },
      );

      final own = ciTestsOnlyOn(repository, [
        for (final name in ['mac', 'windows', 'linux', 'posix', 'any'])
          'ruddr_flutter/test/shell/${name}_test.dart',
      ], 'macos');

      expect(own, ['ruddr_flutter/test/shell/mac_test.dart']);
    },
  );
}

/// A test file with no tag, that runs anywhere.
const _untagged = "void main() => test('a', () {});\n";

/// A test file whose library is tagged [tag].
String _tagged(String tag) => "@Tags(['$tag'])\nlibrary;\n\n$_untagged";

/// A test file that runs on [system] alone, as dart test names it.
String _onlyOn(String system) => "@TestOn('$system')\nlibrary;\n\n$_untagged";
