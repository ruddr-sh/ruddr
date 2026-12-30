import 'dart:io';

import 'package:test/test.dart' show addTearDown;

import 'held_programs.dart';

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

/// The folder of this package's [tools], each a script by its path from its
/// folder, compiled ([heldProgram]) as `<name>.dill` side by side, for a
/// test file's setUpAll, whose stand-in dart runs them at each of its
/// commands (S635, L548).
Future<String> kernelTools(List<String> tools) async {
  final folder = await Directory.systemTemp.createTemp('atlas-tools.');
  addTearDown(() => folder.delete(recursive: true));
  await Future.wait([
    for (final tool in tools)
      heldProgram(tool).then(
        (program) =>
            Link('${folder.path}/${program.split('/').last}').create(program),
      ),
  ]);
  return folder.path;
}
