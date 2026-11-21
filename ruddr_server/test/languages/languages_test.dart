import 'dart:convert';

import 'package:ruddr_server/src/languages/languages.dart';
import 'package:test/test.dart';

/// The languages a review's code is read in (S116; SPEC §27, D15): a file's
/// by its extension, each with its server's command and initialization
/// options, Dart's first; another language is one entry more, and the
/// usual ones are looked for on the machine (S149), each file named to its
/// server by its id.
void main() {
  group('Given the usual languages,', () {
    test(
      'when the language of lib/src/recorder_context.dart is asked, '
      'then it is Dart\'s, its server `dart language-server --protocol=lsp`, analyzing only the packages of the files open.',
      () {
        final language = Languages.usual.of(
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
          Languages.usual.of('lib/src/generated/protocol.g.dart')?.id,
          'dart',
        );
      },
    );

    test(
      'when the language of README.md is asked, '
      'then it has none.',
      () {
        expect(Languages.usual.of('README.md'), isNull);
      },
    );

    test(
      'when the language of a file named .dart alone is asked, '
      'then it has none, as the name is no Dart file\'s.',
      () {
        expect(Languages.usual.of('lib/.dart'), isNull);
      },
    );
  });

  group('Given the usual languages, TypeScript\'s among them,', () {
    test(
      'when the language of web/src/sled.tsx is asked, '
      'then it is TypeScript\'s, its server `typescript-language-server --stdio`, which reads it as typescriptreact.',
      () {
        final language = Languages.usual.of('web/src/sled.tsx');

        expect(
          [
            language?.id,
            language?.command,
            language?.documentIdOf('web/src/sled.tsx'),
          ],
          [
            'typescript',
            ['typescript-language-server', '--stdio'],
            'typescriptreact',
          ],
        );
      },
    );

    test(
      'when the language of web/src/brake.mjs is asked, '
      'then it is TypeScript\'s too, whose server reads it as javascript.',
      () {
        final language = Languages.usual.of('web/src/brake.mjs');

        expect(
          [language?.id, language?.documentIdOf('web/src/brake.mjs')],
          ['typescript', 'javascript'],
        );
      },
    );

    test(
      'when the language of web/src/sled.ts is asked, '
      'then its server reads it as typescript, its id.',
      () {
        expect(
          Languages.usual
              .of('web/src/sled.ts')
              ?.documentIdOf('web/src/sled.ts'),
          'typescript',
        );
      },
    );

    test(
      'when the language of lib/sled.dart is asked, '
      'then it is still Dart\'s.',
      () {
        expect(Languages.usual.of('lib/sled.dart')?.id, 'dart');
      },
    );
  });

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
