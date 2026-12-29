import 'dart:io';

import 'package:ruddr_server/src/starts/starts.dart';

import 'executables.dart' show copyExecutable, writeExecutable;

// An executable put in place through the server's own spawner ([Starts];
// S821), as each program of a world that many tests make again: a child the
// tests' VM starts itself is a fork of all its tests hold, 70 ms of CPU from
// 300 MB and 270 from 1.2 GB, whatever it runs. Apart from executables.dart,
// which the app's tests read too, and which takes Dart's own libraries alone
// (mechanics only).

/// [writeExecutable], its child started through the spawner.
Future<File> putExecutable(String path, String content) async {
  final draft = await Directory.systemTemp.createTemp('executable.');
  try {
    final source = File('${draft.path}/source');
    await source.writeAsString(content);
    return await putCopy(source.path, path);
  } finally {
    await draft.delete(recursive: true);
  }
}

/// [copyExecutable], its child started through the spawner.
Future<File> putCopy(String from, String to) async {
  await File(to).parent.create(recursive: true);
  final installed = await Starts.here.run('install', ['-m', '755', from, to]);
  if (installed.exitCode != 0) {
    throw StateError('install $to: ${installed.stderr}');
  }
  return File(to);
}
