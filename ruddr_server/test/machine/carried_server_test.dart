import 'dart:io';

import 'package:ruddr_server/src/machine/carried_server.dart';
// Serverpod's reader of its arguments, as it reads them as it starts.
// ignore: implementation_imports
import 'package:serverpod/src/server/command_line_args.dart'
    show CommandLineArgs;
import 'package:test/test.dart';

import '../support/server_process.dart'
    show ShellStart, compiledServer, startToShell;
import '../support/scratch_files.dart';

/// The server the Mac app carries, as its LaunchAgent starts it (S308;
/// CarriedServer): with the arguments the app's plist names, in a scratch
/// home, it runs as the installed server, its output in its log, its data
/// folder filled from the app's build. It stops at its login shell, before
/// its port, its database or its backups; Serverpod's reading of those
/// arguments is its own reader's, with the server's.
void main() {
  test(
    'Given the arguments the app\'s plist names for its LaunchAgent, '
    'when the server gives Serverpod those it knows, '
    'then Serverpod runs it in production, applying its migrations.',
    () {
      final read = CommandLineArgs(
        CarriedServer.serverpodArguments(
          _launchArguments(
            '../ruddr_flutter/macos/Runner/sh.ruddr.server.plist',
          ),
        ),
      );

      expect((read.runMode, read.applyMigrations), ('production', true));
    },
  );

  group(
    'Given the server the app carries, its build b1 with its config, in a scratch home with no data folder,',
    () {
      late String directory;
      late String config;
      late String server;

      setUpAll(() async {
        directory = await newScratch('carried-server');
        final build = '$directory/Ruddr.app/Contents/Resources/server';
        final compiled = File(await compiledServer()).parent.parent.path;
        await Directory(build).create(recursive: true);
        final copied = await Process.run('cp', [
          '-R',
          compiled,
          '$build/bundle',
        ]);
        if (copied.exitCode != 0) throw StateError('${copied.stderr}');
        config = await File('config/production.yaml').readAsString();
        await writeFiles(build, {
          'config/production.yaml': config,
          'config/changes.json': changesOf('b1'),
        });
        server = '$build/bundle/bin/main';
      });

      group(
        'when its LaunchAgent starts it, with the arguments the app\'s plist names,',
        () {
          late ShellStart start;

          setUpAll(() async {
            start = await startToShell(
              directory,
              server: server,
              arguments: _launchArguments(
                '../ruddr_flutter/macos/Runner/sh.ruddr.server.plist',
              ),
            );
          });

          test(
            'then it runs as the installed server: its log says "memory: glibc\'s mmap threshold held at 128 KB".',
            () {
              expect(
                textAt('$directory/home/Library/Logs/Ruddr/server.log'),
                contains('memory: glibc\'s mmap threshold held at 128 KB\n'),
              );
            },
          );

          test('then its data folder holds the app\'s config.', () {
            expect(
              textAt('$directory/data/ruddr/config/production.yaml'),
              config,
            );
          });

          test('then it writes nothing to its own output.', () {
            expect(start.output, isEmpty);
          });
        },
      );
    },
  );
}

/// The arguments the LaunchAgent in [plist] starts its program with: its
/// `ProgramArguments`, after the program's own name.
List<String> _launchArguments(String plist) {
  final text = File(plist).readAsStringSync();
  final array = RegExp(
    r'<key>ProgramArguments</key>\s*<array>(.*?)</array>',
    dotAll: true,
  ).firstMatch(text)![1]!;
  return [
    for (final string in RegExp(r'<string>(.*?)</string>').allMatches(array))
      string[1]!,
  ].skip(1).toList();
}
