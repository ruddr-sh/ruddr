import 'dart:convert';

import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

/// The languages a review's code is read in (S116; SPEC §27, D15): a file's
/// by its extension, each with its server's command and initialization
/// options, Dart's first; another language is one entry more.
void main() {
  group('Given the server\'s languages,', () {
    test(
      'when the language of lib/src/recorder_context.dart is asked, '
      'then it is Dart\'s, its server `dart language-server --protocol=lsp`, analyzing only the packages of the files open.',
      () {
        final language = Languages.standard.of(
          'lib/src/recorder_context.dart',
        );

        expect(
          [
            language?.id,
            language?.command,
            language?.initializationOptions['onlyAnalyzeProjectsWithOpenFiles'],
          ],
          [
            'dart',
            ['dart', 'language-server', '--protocol=lsp'],
            true,
          ],
        );
      },
    );

    test(
      'when the language of a generated lib/src/generated/protocol.g.dart is asked, '
      'then it is Dart\'s too.',
      () {
        expect(
          Languages.standard.of('lib/src/generated/protocol.g.dart')?.id,
          'dart',
        );
      },
    );

    test(
      'when the language of README.md is asked, '
      'then it has none.',
      () {
        expect(Languages.standard.of('README.md'), isNull);
      },
    );

    test(
      'when the language of a file named .dart alone is asked, '
      'then it has none, as the name is no Dart file\'s.',
      () {
        expect(Languages.standard.of('lib/.dart'), isNull);
      },
    );
  });

  group(
    'Given the server running as its service does, RUDDR_DART naming /home/owner/fvm/default/bin/dart in its environment,',
    () {
      late Languages languages;

      setUp(() {
        languages = Languages.standardIn(const {
          'RUDDR_DART': '/home/owner/fvm/default/bin/dart',
          'PATH': '/usr/bin:/bin',
        });
      });

      test(
        'when the language of lib/src/recorder_context.dart is asked, '
        'then it is Dart\'s, its server started by that dart, with its own options.',
        () {
          final language = languages.of('lib/src/recorder_context.dart');

          expect(
            [
              language?.id,
              language?.command,
              language
                  ?.initializationOptions['onlyAnalyzeProjectsWithOpenFiles'],
            ],
            [
              'dart',
              [
                '/home/owner/fvm/default/bin/dart',
                'language-server',
                '--protocol=lsp',
              ],
              true,
            ],
          );
        },
      );
    },
  );

  test(
    'Given the server run from a shell, with no RUDDR_DART in its environment, '
    'when the language of lib/src/recorder_context.dart is asked, '
    'then its server is started by `dart` on its PATH.',
    () {
      final language = Languages.standardIn(const {
        'PATH': '/home/owner/fvm/default/bin:/usr/bin:/bin',
      }).of('lib/src/recorder_context.dart');

      expect(language?.command, ['dart', 'language-server', '--protocol=lsp']);
    },
  );

  group(
    'Given the server\'s languages and one entry more, TypeScript\'s, for .ts and .tsx, its server `typescript-language-server --stdio`,',
    () {
      late Languages languages;

      setUp(() {
        languages = const Languages([
          Languages.dart,
          Language(
            id: 'typescript',
            extensions: ['.ts', '.tsx'],
            command: ['typescript-language-server', '--stdio'],
          ),
        ]);
      });

      test(
        'when the language of web/src/sled.tsx is asked, '
        'then it is TypeScript\'s, by its server\'s command.',
        () {
          final language = languages.of('web/src/sled.tsx');

          expect(
            [language?.id, language?.command],
            [
              'typescript',
              ['typescript-language-server', '--stdio'],
            ],
          );
        },
      );

      test(
        'when the language of lib/sled.dart is asked, '
        'then it is still Dart\'s.',
        () {
          expect(languages.of('lib/sled.dart')?.id, 'dart');
        },
      );
    },
  );

  test(
    'Given the package config pub wrote in /work/sled, whose package sled roots at ../, its package brake at ../packages/brake, grip at ../../grip beside the repository, and meta in the pub cache, '
    'when a review\'s base at /data/bases/7/abc takes it, '
    'then sled\'s and brake\'s roots are the base\'s, and grip\'s and meta\'s where they are, each whole.',
    () {
      final config = jsonEncode({
        'configVersion': 2,
        'packages': [
          {'name': 'sled', 'rootUri': '../', 'packageUri': 'lib/'},
          {
            'name': 'brake',
            'rootUri': '../packages/brake',
            'packageUri': 'lib/',
          },
          {'name': 'grip', 'rootUri': '../../grip', 'packageUri': 'lib/'},
          {
            'name': 'meta',
            'rootUri':
                'file:///home/owner/.pub-cache/hosted/pub.dev/meta-1.16.0',
            'packageUri': 'lib/',
          },
        ],
      });

      final taken = Languages.dart.untracked['.dart_tool/package_config.json']!(
        config,
        from: '/work/sled/.dart_tool/package_config.json',
        head: '/work/sled',
        base: '/data/bases/7/abc',
      );

      expect(
        [
          for (final package
              in (jsonDecode(taken) as Map<String, Object?>)['packages']
                  as List<Object?>)
            if (package case {
              'name': final String name,
              'rootUri': final String root,
              'packageUri': final String within,
            })
              (name, root, within),
        ],
        [
          ('sled', 'file:///data/bases/7/abc/', 'lib/'),
          ('brake', 'file:///data/bases/7/abc/packages/brake/', 'lib/'),
          ('grip', 'file:///work/grip/', 'lib/'),
          (
            'meta',
            'file:///home/owner/.pub-cache/hosted/pub.dev/meta-1.16.0/',
            'lib/',
          ),
        ],
      );
    },
  );
}
