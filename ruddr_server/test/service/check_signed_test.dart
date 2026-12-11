import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The check of a Mac app's signatures before Apple notarizes it (S413;
/// ruddr_flutter/macos/check_signed.sh), on a Mac, on apps whose Mach-Os
/// are copies of the system's `true`, signed ad hoc as each scenario says,
/// as a Mac signs with no Developer ID: whatever else they lack, each one
/// is named with all it lacks, and the first stops the check.
void main() {
  group(
    'Given an app whose program, Contents/MacOS/Ruddr, is signed ad hoc with the hardened runtime,',
    () {
      late String app;

      setUp(() async {
        app = '${await newScratch('check-ad-hoc')}/Ruddr.app';
        await _signed('$app/Contents/MacOS/Ruddr', runtime: true);
      });

      test(
        'when it is checked for team ABCDE12345, '
        'then it fails, naming the program, signed by no Developer ID of the team and with no secure timestamp.',
        () async {
          final checked = await _check(app, team: 'ABCDE12345');

          expect(
            (checked.exitCode, checked.stderr),
            (
              1,
              'check_signed.sh: Contents/MacOS/Ruddr: not signed by the Developer ID of team ABCDE12345; no secure timestamp\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given an app whose program, Contents/MacOS/Ruddr, is signed ad hoc without the hardened runtime,',
    () {
      late String app;

      setUp(() async {
        app = '${await newScratch('check-no-runtime')}/Ruddr.app';
        await _signed('$app/Contents/MacOS/Ruddr', runtime: false);
      });

      test(
        'when it is checked for team ABCDE12345, '
        'then it fails, naming the program, with no hardened runtime among what it lacks.',
        () async {
          final checked = await _check(app, team: 'ABCDE12345');

          expect(
            (checked.exitCode, checked.stderr),
            (
              1,
              'check_signed.sh: Contents/MacOS/Ruddr: not signed by the Developer ID of team ABCDE12345; no secure timestamp; no hardened runtime\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given an app whose program, Contents/MacOS/Ruddr, is signed ad hoc with the hardened runtime and get-task-allow,',
    () {
      late String app;

      setUp(() async {
        final scratch = await newScratch('check-get-task-allow');
        app = '$scratch/Ruddr.app';
        await writeFiles(scratch, {
          'debug.entitlements': _entitlements(
            'com.apple.security.get-task-allow',
          ),
        });
        await _signed(
          '$app/Contents/MacOS/Ruddr',
          runtime: true,
          entitlements: '$scratch/debug.entitlements',
        );
      });

      test(
        'when it is checked for team ABCDE12345, '
        'then it fails, naming the program, with get-task-allow among what it lacks.',
        () async {
          final checked = await _check(app, team: 'ABCDE12345');

          expect(
            (checked.exitCode, checked.stderr),
            (
              1,
              'check_signed.sh: Contents/MacOS/Ruddr: not signed by the Developer ID of team ABCDE12345; no secure timestamp; get-task-allow\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given an app whose server\'s program, Contents/Resources/server/ruddr, is not signed at all,',
    () {
      late String app;

      setUp(() async {
        app = '${await newScratch('check-unsigned')}/Ruddr.app';
        await _signed('$app/Contents/Resources/server/ruddr', runtime: true);
        await _run('codesign', [
          '--remove-signature',
          '$app/Contents/Resources/server/ruddr',
        ]);
      });

      test(
        'when it is checked for team ABCDE12345, '
        'then it fails, naming the program as not signed.',
        () async {
          final checked = await _check(app, team: 'ABCDE12345');

          expect(
            (checked.exitCode, checked.stderr),
            (
              1,
              'check_signed.sh: Contents/Resources/server/ruddr: not signed\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given an app whose server\'s library, Contents/Resources/server/bundle/lib/libsqlite3.dylib, is signed ad hoc without the hardened runtime,',
    () {
      late String app;

      setUp(() async {
        app = '${await newScratch('check-library')}/Ruddr.app';
        final library =
            '$app/Contents/Resources/server/bundle/lib/libsqlite3.dylib';
        await Directory(library).parent.create(recursive: true);
        await _run('xcrun', [
          'clang',
          '-dynamiclib',
          '-x',
          'c',
          '/dev/null',
          '-o',
          library,
        ]);
        await _run('codesign', ['--force', '--sign', '-', library]);
      });

      test(
        'when it is checked for team ABCDE12345, '
        'then it fails, naming the library, with no hardened runtime asked of it, as only a program runs with one.',
        () async {
          final checked = await _check(app, team: 'ABCDE12345');

          expect(
            (checked.exitCode, checked.stderr),
            (
              1,
              'check_signed.sh: Contents/Resources/server/bundle/lib/libsqlite3.dylib: not signed by the Developer ID of team ABCDE12345; no secure timestamp\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );

  group(
    'Given an app holding a script, Contents/MacOS/Launcher, before two programs signed ad hoc, Contents/MacOS/Ruddr and Contents/Resources/server/ruddr, in the order of their paths,',
    () {
      late String app;

      setUp(() async {
        app = '${await newScratch('check-first')}/Ruddr.app';
        await _signed('$app/Contents/MacOS/Ruddr', runtime: true);
        await _signed('$app/Contents/Resources/server/ruddr', runtime: true);
        // The script comes after: codesign takes a program in
        // Contents/MacOS for its app's own, and signs none beside a script
        // there that isn't signed.
        await writeFiles(
          app,
          {'Contents/MacOS/Launcher': '#!/bin/sh\nexec true\n'},
          runnable: {'Contents/MacOS/Launcher'},
        );
      });

      test(
        'when it is checked for team ABCDE12345, '
        'then it fails, naming Contents/MacOS/Ruddr alone, the first Mach-O.',
        () async {
          final checked = await _check(app, team: 'ABCDE12345');

          expect(
            (checked.exitCode, checked.stderr),
            (
              1,
              'check_signed.sh: Contents/MacOS/Ruddr: not signed by the Developer ID of team ABCDE12345; no secure timestamp\n',
            ),
          );
        },
      );
    },
    testOn: 'mac-os',
  );
}

/// A copy of the system's `true` at [path], a program, signed ad hoc: with
/// the hardened runtime where [runtime], and [entitlements], a plist's
/// path, where given.
Future<void> _signed(
  String path, {
  required bool runtime,
  String? entitlements,
}) async {
  await Directory(path).parent.create(recursive: true);
  await File('/usr/bin/true').copy(path);
  await _run('codesign', [
    '--force',
    '--sign',
    '-',
    if (runtime) ...['--options', 'runtime'],
    if (entitlements != null) ...['--entitlements', entitlements],
    path,
  ]);
}

/// An entitlements plist granting [entitlement].
String _entitlements(String entitlement) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
    '<plist version="1.0"><dict><key>$entitlement</key><true/></dict></plist>\n';

/// Runs [executable] with [arguments], failing the setup when it fails.
Future<void> _run(String executable, List<String> arguments) async {
  final ran = await Process.run(executable, arguments);
  if (ran.exitCode != 0) {
    throw StateError('$executable ${arguments.join(' ')}: ${ran.stderr}');
  }
}

/// check_signed.sh's check of [app] for [team].
Future<ProcessResult> _check(String app, {required String team}) =>
    Process.run('../ruddr_flutter/macos/check_signed.sh', [app, team]);
