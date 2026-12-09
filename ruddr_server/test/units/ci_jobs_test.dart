import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../projects/support/folders.dart';
import '../support/executables.dart';

/// The CI's jobs (S399; .github/workflows/ci.yml, tool/ci/): each runs its
/// part's check as team.yaml has it, and fails rather than leave a part or
/// a test out.
void main() {
  /// The repository's file at [path], from its root.
  String inRepository(String path) => '${Directory.current.parent.path}/$path';

  test(
    'Given an app checkout whose test folders are there but test/theme, and Flutter and Dart that note each call, '
    'when the app\'s CI job 3 of 8 runs, '
    'then it fails, and Flutter runs no test (S399).',
    () async {
      final checkout = await scratchFolder('checkout');
      for (final script in ['tool/ci/app.sh', 'tool/ci/fetch.sh']) {
        copyExecutable(inRepository(script), '$checkout/$script');
      }
      await Directory('$checkout/ruddr_client').create();
      for (final folder in [
        'shell',
        'phone',
        'widgets',
        'model',
        'backend',
        'fidelity',
      ]) {
        await File(
          '$checkout/ruddr_flutter/test/$folder/a_test.dart',
        ).create(recursive: true);
      }
      await File('$checkout/ruddr_flutter/test/app_test.dart').create();
      final calls = '$checkout/calls';
      for (final tool in ['flutter', 'dart']) {
        writeExecutable(
          '$checkout/bin/$tool',
          '#!/bin/sh\necho "$tool \$*" >> "$calls"\n',
        );
      }

      final ran = await Process.run(
        '$checkout/tool/ci/app.sh',
        ['3', '8'],
        workingDirectory: checkout,
        environment: {'PATH': '$checkout/bin:${Platform.environment['PATH']}'},
      );

      expect(ran.exitCode, isNot(0));
      expect(
        File(calls).readAsLinesSync().where(
          (call) => call.startsWith('flutter test'),
        ),
        isEmpty,
      );
    },
  );

  test(
    'Given the project job\'s parts step, and a tool/ci/parts.sh that prints a part, then fails, '
    'when the step runs as GitHub runs a bash step, '
    'then it fails, and gives no output (S399).',
    () async {
      final folder = await scratchFolder('checkout');
      writeExecutable(
        '$folder/tool/ci/parts.sh',
        '#!/bin/sh\necho server=true\nexit 1\n',
      );
      final workflow =
          loadYaml(
                File(
                  inRepository('.github/workflows/ci.yml'),
                ).readAsStringSync(),
              )
              as YamlMap;
      final step = (workflow['jobs']['project']['steps'] as YamlList)
          .singleWhere((step) => (step as YamlMap)['id'] == 'parts');
      final script = File('$folder/step.sh')
        ..writeAsStringSync(step['run'] as String);
      final output = '$folder/github-output';

      final ran = await Process.run(
        'bash',
        ['--noprofile', '--norc', '-eo', 'pipefail', script.path],
        workingDirectory: folder,
        environment: {
          'GITHUB_EVENT_NAME': 'pull_request',
          'GITHUB_OUTPUT': output,
        },
      );

      expect((ran.exitCode != 0, File(output).existsSync()), (true, false));
    },
  );
}
