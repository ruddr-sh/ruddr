import 'dart:io';

import 'programs.dart';

/// git in the checkout at [folder], as its tests' committer, reading none
/// of the host's settings.
final class Checkout {
  Checkout(this.folder);

  final String folder;

  Future<String> call(List<String> arguments) async {
    final ran = await runProgram(
      'git',
      ['-C', folder, ...arguments],
      environment: {
        'PATH': '/usr/bin:/bin',
        'HOME': folder,
        'GIT_CONFIG_GLOBAL': '/dev/null',
        'GIT_CONFIG_SYSTEM': '/dev/null',
        for (final who in ['AUTHOR', 'COMMITTER']) ...{
          'GIT_${who}_NAME': 'Test',
          'GIT_${who}_EMAIL': 'test@example.com',
        },
      },
      includeParentEnvironment: false,
    );
    if (ran.exitCode != 0) {
      throw StateError('git ${arguments.join(' ')}: ${ran.stderr}');
    }
    return '${ran.stdout}'.trim();
  }

  Future<void> write(String path, String text) async {
    final file = File('$folder/$path');
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
  }

  /// Commits all of it as [message]: its hash.
  Future<String> commit(String message) async {
    await call(['add', '-A']);
    await call(['commit', '-q', '-m', message]);
    return call(['rev-parse', 'HEAD']);
  }
}
