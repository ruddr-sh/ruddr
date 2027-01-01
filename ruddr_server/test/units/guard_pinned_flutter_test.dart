import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';
import 'support/guard_runs.dart';

/// A guarded run takes the Flutter its repository pins (A379): the nearest
/// .fvmrc from the run's folder up names a version, and the run has that
/// Flutter's bin first on its PATH, from fvm's versions folder, which
/// FVM_CACHE_PATH names here; a version that isn't installed there refuses
/// the run; with no .fvmrc, the run's PATH stays as it was. Each runs this
/// checkout's guard in a scratch folder, its PATH led by the machine's own
/// flutter and dart, which say they're the machine's.
void main() {
  group(
    "Given a repository whose .fvmrc pins Flutter 9.9.9, installed in fvm's versions folder,",
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-pin');
        await writeFiles(
          folder,
          {
            'repo/.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
            'repo/app/pubspec.yaml': 'name: app\n',
            'fvm/versions/9.9.9/bin/flutter': _says('flutter of 9.9.9'),
            'fvm/versions/9.9.9/bin/dart': _says('dart of 9.9.9'),
            ..._machine,
          },
          runnable: {
            'fvm/versions/9.9.9/bin/flutter',
            'fvm/versions/9.9.9/bin/dart',
            ..._machine.keys,
          },
        );
      });

      test(
        'when a run in its app folder that calls flutter and dart is guarded, '
        "then it calls 9.9.9's, not the machine's own.",
        () async {
          final run = await _guarded(folder, 'repo/app', [
            'sh',
            '-c',
            'flutter; dart',
          ]);
          await run.ended;

          expect(_said(run), ['flutter of 9.9.9', 'dart of 9.9.9']);
        },
      );
    },
  );

  group(
    "Given a repository whose .fvmrc pins Flutter 9.9.9, which fvm's versions folder lacks,",
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-pin');
        await writeFiles(
          folder,
          {
            'repo/.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
            'fvm/versions/3.0.0/bin/flutter': _says('flutter of 3.0.0'),
            ..._machine,
          },
          runnable: {'fvm/versions/3.0.0/bin/flutter', ..._machine.keys},
        );
      });

      test(
        'when a run in it is guarded, '
        'then the guard refuses it with exit 2, saying how to install 9.9.9, its command unrun.',
        () async {
          final run = await _guarded(folder, 'repo', [
            'touch',
            '$folder/ran',
          ]);
          final exit = await run.ended;

          expect(
            [exit, run.lines, File('$folder/ran').existsSync()],
            [
              2,
              [
                "GUARD: $folder/repo/.fvmrc pins Flutter 9.9.9, which isn't "
                    'in $folder/fvm/versions; install it beside the others '
                    'with `fvm install 9.9.9`',
              ],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a repository whose .fvmrc pins Flutter 9.9.9, and HOME a scratch folder, as a reviewer\'s run has,',
    () {
      late String folder;

      setUp(() async {
        folder = await newScratch('guard-pin');
        await writeFiles(
          folder,
          {
            'repo/.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
            'home/fvm/versions/9.9.9/bin/flutter': _says('flutter of 9.9.9'),
            ..._machine,
          },
          runnable: {
            'home/fvm/versions/9.9.9/bin/flutter',
            ..._machine.keys,
          },
        );
      });

      test(
        'when a run in it is guarded, '
        "then the guard looks for 9.9.9 in the person's own home, not in that one.",
        () async {
          final run = await _guarded(folder, 'repo', [
            'flutter',
          ], home: '$folder/home');
          await run.ended;

          expect(run.lines, [
            "GUARD: $folder/repo/.fvmrc pins Flutter 9.9.9, which isn't in "
                '${await _ownHome()}/fvm/versions; install it beside the '
                'others with `fvm install 9.9.9`',
          ]);
        },
      );
    },
  );

  group('Given a folder with no .fvmrc in it or above it,', () {
    late String folder;

    setUp(() async {
      // Under /tmp itself: the system's temp folder can be inside this
      // repository, whose own .fvmrc would then be above it.
      folder = await newScratch('guard-pin', parent: Directory('/tmp'));
      await writeFiles(folder, _machine, runnable: {..._machine.keys});
    });

    test(
      'when a run in it that calls flutter is guarded, '
      "then it calls the machine's own.",
      () async {
        final run = await _guarded(folder, '.', ['flutter']);
        await run.ended;

        expect(_said(run), ["the machine's flutter"]);
      },
    );
  });
}

/// The machine's own flutter and dart, on the runs' PATH first, by their
/// paths in the scratch folder.
final _machine = {
  'machine/flutter': _says("the machine's flutter"),
  'machine/dart': _says("the machine's dart"),
};

/// A program that prints [words] (mechanics only).
String _says(String words) => '#!/bin/sh\necho "$words"\n';

/// The home of whoever runs these tests, by the system's word on them,
/// whatever HOME says (mechanics only).
Future<String> _ownHome() async {
  final name = await Process.run('id', ['-un']);
  final entry = await Process.run('getent', [
    'passwd',
    '${name.stdout}'.trim(),
  ]);
  return '${entry.stdout}'.split(':')[5];
}

/// Starts [command] under the guard in [folder]'s [at], at once whatever
/// runs beside it, with [folder]'s fvm, or with [home] for its HOME, the
/// person's own; and the machine's programs first on
/// its PATH (mechanics only).
Future<GuardRun> _guarded(
  String folder,
  String at,
  List<String> command, {
  String? home,
}) => GuardRun.start(
  folder,
  {
    'GUARD_PROFILE': 'small',
    'MAX_MEMORY': '512M',
    'MAX_CPUS': '1',
    'GUARD_WAIT': '0',
    'MIN_AVAILABLE_MB': '0',
    'MIN_DISK_MB': '0',
    'FVM_CACHE_PATH': home == null ? '$folder/fvm' : '',
    'HOME': ?home,
  },
  command,
  at: '$folder/$at',
  path: '$folder/machine:${Platform.environment['PATH']}',
);

/// What the run's command wrote to its log, the guard's own lines left out.
List<String> _said(GuardRun run) => [
  for (final line in run.logLines)
    if (!line.startsWith('GUARD')) line,
];
