import 'dart:convert';
import 'dart:io';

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

  group('Given the usual languages, Serverpod\'s among them,', () {
    test(
      'when the languages of sled.spy.yaml, sled.spy.yml and sled.spy are asked, '
      'then each is Serverpod\'s, before YAML\'s (L395).',
      () {
        expect(
          [
            for (final path in [
              'sled_server/lib/src/models/sled.spy.yaml',
              'sled_server/lib/src/models/sled.spy.yml',
              'sled_server/lib/src/models/sled.spy',
            ])
              Languages.usual.of(path)?.id,
          ],
          List.filled(3, 'serverpod'),
        );
      },
    );

    test(
      'when the language of sled.spy.yaml is asked, '
      'then its server is `serverpod -q --no-analytics language-server`, under CI=true alone: quiet on its protocol\'s output, sending no analytics, and opening no browser (L395).',
      () {
        final serverpod = Languages.usual.of(
          'sled_server/lib/src/models/sled.spy.yaml',
        );

        expect(
          (
            command: serverpod?.command.join(' '),
            environment: serverpod?.environment.toString(),
          ),
          (
            command: 'serverpod -q --no-analytics language-server',
            environment: '{CI: true}',
          ),
        );
      },
    );

    test(
      'when the language of sled_server/pubspec.yaml is asked, '
      'then it is YAML\'s.',
      () {
        expect(Languages.usual.of('sled_server/pubspec.yaml')?.id, 'yaml');
      },
    );
  });

  test(
    'Given YAML\'s language alone, as a machine without Serverpod\'s server finds them, '
    'when the language of sled.spy.yaml is asked, '
    'then it has none, a file of a server these lack, never YAML\'s (L395).',
    () {
      const languages = Languages([Languages.yaml]);
      const path = 'sled_server/lib/src/models/sled.spy.yaml';

      expect(
        (
          language: languages.of(path)?.id,
          unserved: languages.unservedAt(path),
        ),
        (language: null, unserved: true),
      );
    },
  );

  group(
    'Given a repository whose packages/sled_server\'s pubspec.yaml depends on serverpod, '
    'and whose packages/tools\' doesn\'t,',
    () {
      late String repository;

      setUp(() async {
        final scratch = await Directory.systemTemp.createTemp('serverpod.');
        addTearDown(() => scratch.delete(recursive: true));
        repository = scratch.path;
        await _write(
          '$repository/packages/sled_server/pubspec.yaml',
          'name: sled_server\ndependencies:\n  serverpod: any\n',
        );
        await _write(
          '$repository/packages/tools/pubspec.yaml',
          'name: tools\ndependencies:\n  yaml: any\n',
        );
      });

      test(
        'when Serverpod\'s server\'s folder for packages/sled_server/lib/src/models/sled.spy.yaml is asked, '
        'then it is packages/sled_server, the package that holds it.',
        () {
          expect(
            Languages.serverpod.rootIn(
              repository,
              'packages/sled_server/lib/src/models/sled.spy.yaml',
            ),
            '$repository/packages/sled_server',
          );
        },
      );

      test(
        'when Serverpod\'s server\'s folder for packages/tools/models/sled.spy.yaml is asked, '
        'then it is the repository, no package above the file depending on serverpod.',
        () {
          expect(
            Languages.serverpod.rootIn(
              repository,
              'packages/tools/models/sled.spy.yaml',
            ),
            repository,
          );
        },
      );
    },
  );
}

/// Writes [text] to the file at [path], its folders made.
Future<void> _write(String path, String text) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  await file.writeAsString(text);
}
