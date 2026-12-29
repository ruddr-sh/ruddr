/// Programs whose spawner a test ends while they run (S825).
library;

import 'dart:io';

import 'package:ruddr_server/src/starts/frames.dart' show outputAhead;
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import 'put_executables.dart';

/// Puts at [path] a program that prints [says], its escapes as printf reads
/// them, and once its reader took that, waits until it's stopped, whatever
/// it's asked. Its [endSpawnerOf] ends what started it.
///
/// It fills its pipe past what its spawner reads ahead of its reader, so it
/// goes on only once the reader took the first of it.
Future<File> putWaiting(String path, {required String says}) => putExecutable(
  path,
  '#!/bin/sh\n'
  "printf '%b' '$says'\n"
  "head -c ${4 * outputAhead + (8 << 20)} /dev/zero | tr '\\0' ' '\n"
  'echo "\$PPID \$\$" > "\$0.part" && mv "\$0.part" "\$0.started"\n'
  'exec tail -f /dev/null\n',
);

/// Kills the spawner that started [program], one of [putWaiting]'s, once it
/// runs, and gives the program's own pid; one left running goes after the
/// test.
Future<int> endSpawnerOf(File program) async {
  final started = File('${program.path}.started');
  await until(started.existsSync, what: '${program.path} to start');
  final [spawner, own] = [
    for (final word in started.readAsStringSync().trim().split(' '))
      int.parse(word),
  ];
  addTearDown(() => Process.killPid(own, ProcessSignal.sigkill));
  // A program of this process's own would make this kill it.
  if (spawner == pid) throw StateError('$program has no spawner');
  Process.killPid(spawner, ProcessSignal.sigkill);
  return own;
}

/// Whether the process [id] is there still. Asked by a signal that stops
/// nothing: SIGCONT goes on with what already does.
bool isThere(int id) => Process.killPid(id, ProcessSignal.sigcont);
