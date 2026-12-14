import 'dart:io';

/// The Dart program [script], on the packages of the package config
/// [packages], compiled to kernel in [folder] once: what `dart <script>`
/// runs, without compiling it again at each run (S447: a run from its
/// source compiled it first, 13 s at a land's load). Returns the program,
/// which `Platform.resolvedExecutable` runs as it runs the script, given
/// `--packages=<packages>` too.
Future<String> kernelProgram(
  String script, {
  required String packages,
  required String folder,
}) async {
  final name = script.split('/').last.replaceFirst(RegExp(r'\.dart$'), '');
  final program = '$folder/$name.dill';
  final compiled = await Process.run(Platform.resolvedExecutable, [
    'compile',
    'kernel',
    '--packages=$packages',
    '--output=$program',
    script,
  ]);
  if (compiled.exitCode != 0) {
    throw StateError(
      'Compiling $script failed:\n${compiled.stdout}${compiled.stderr}',
    );
  }
  return program;
}
