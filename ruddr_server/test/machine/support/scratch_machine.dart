import 'dart:io';

import 'package:test/test.dart';

import '../../support/executables.dart' show writeExecutable;

/// A scratch folder, removed after the test that made it.
Future<String> machineScratch() async {
  final folder = await Directory.systemTemp.createTemp('machine.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// A program at [path] that does nothing, its folders made; its path.
Future<String> stubProgram(String path) async {
  writeExecutable(path, '#!/bin/sh\nexit 0\n');
  return path;
}

/// A login shell at [file] whose PATH is [path]: it runs the command it's
/// given after its flags, as `sh -c` does, with that PATH. Its path.
Future<String> stubLoginShell(String file, {required List<String> path}) async {
  writeExecutable(
    file,
    '#!/bin/sh\n'
    "PATH='${path.join(':')}'\n"
    'export PATH\n'
    'shift\n'
    'exec /bin/sh -c "\$1"\n',
  );
  return file;
}

/// A scratch runtime folder, as `XDG_RUNTIME_DIR` names one, short enough
/// for the Unix sockets in it, whatever folder the tests' temporary ones
/// are in; removed after the test that made it.
Future<String> runtimeScratch() async {
  final folder = await Directory('/tmp').createTemp('rt.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}
