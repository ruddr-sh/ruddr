import 'dart:io';

import 'package:test/test.dart';

import '../support/executables.dart' show writeExecutable;
import '../support/server_process.dart' show compiledServer, startToShell;

/// The files the server may have open at once (S981): it asks for 65,536 as
/// it starts, whoever started it, and what it starts takes the same, as the
/// login shell it runs, whose own limit these read.
void main() {
  late String server;

  setUpAll(() async => server = await compiledServer());

  test(
    'Given a system that lets a program have 1,024 files open, and up to 100,000 where it asks, '
    'when the server starts, '
    'then it asks for 65,536, and the most it could ask for stays (S981).',
    () async {
      final folder = await _scratch();
      final limited = _limited(server, folder, now: 1024, most: 100000);

      final start = await startToShell(
        folder,
        server: limited,
        arguments: const ['--mode', 'development'],
      );

      expect(start.shellFiles, (now: '65536', most: '100000'));
    },
  );

  test(
    'Given a system that lets a program have 1,024 files open, and no more than 4,096 where it asks, '
    'when the server starts, '
    'then it asks for the 4,096 (S981).',
    () async {
      final folder = await _scratch();
      final limited = _limited(server, folder, now: 1024, most: 4096);

      final start = await startToShell(
        folder,
        server: limited,
        arguments: const ['--mode', 'development'],
      );

      expect(start.shellFiles, (now: '4096', most: '4096'));
    },
  );

  test(
    'Given a system that lets a program have 80,000 files open, and up to 100,000 where it asks, '
    'when the server starts, '
    'then it keeps the 80,000 (S981).',
    () async {
      final folder = await _scratch();
      final limited = _limited(server, folder, now: 80000, most: 100000);

      final start = await startToShell(
        folder,
        server: limited,
        arguments: const ['--mode', 'development'],
      );

      expect(start.shellFiles, (now: '80000', most: '100000'));
    },
  );
}

/// A folder of its test's own, gone after it.
Future<String> _scratch() async {
  final folder = await Directory.systemTemp.createTemp('files.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// A program in [folder] that starts [server] as a system does that lets a
/// program have [now] files open, and [most] where it asks.
String _limited(
  String server,
  String folder, {
  required int now,
  required int most,
}) {
  final path = '$folder/limited-server';
  writeExecutable(
    path,
    '#!/bin/sh\n'
    'ulimit -S -n $now && ulimit -H -n $most && exec "$server" "\$@"\n',
  );
  return path;
}
