import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../support/executables.dart' show writeExecutable;
import '../support/held_programs.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;

/// The live run's recorder of a program's runs (S389; tool/live/
/// record_process.dart): runs that overlap, appending to one log, as
/// Antigravity's `/skills` stays open while its ACP and its clean run,
/// each stand in it whole, from their arguments to their end, in the order
/// they ended, as a player finds each by its arguments.
void main() {
  group(
    'Given a stand-in program that prints its first line, then its last once its input closes, '
    'and the recorder appending its run "held" to a log, its input kept open after its first line,',
    () {
      late String log;
      late String program;
      late Process held;

      setUp(() async {
        final scratch = (await scratchFolder()).path;
        log = '$scratch/runs.jsonl';
        program = writeExecutable(
          '$scratch/program.sh',
          '#!/bin/sh\n'
              'echo "\$1 first"\n'
              'read -r line || :\n'
              'echo "\$1 last"\n',
        ).path;
        held = await Process.start(Platform.resolvedExecutable, [
          _recorder,
          '--append',
          log,
          program,
          'held',
        ]);
        addTearDown(held.kill);
        // Its output read to its end, so its recorder never waits on it.
        final first = Completer<void>();
        held.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen((line) {
              if (line == 'held first' && !first.isCompleted) first.complete();
            });
        unawaited(held.stderr.drain<void>());
        await untilDone(first.future, 'the program\'s first line');
      });

      test(
        'when the recorder appends its run "quick" to the log, which ends at once, and "held"\'s input then closes, '
        'then the log holds "quick" whole, then "held" whole.',
        () async {
          final quick = await Process.run(Platform.resolvedExecutable, [
            _recorder,
            '--append',
            log,
            program,
            'quick',
          ]);
          await held.stdin.close();
          await held.exitCode;

          final runs = [
            for (final line in await File(log).readAsLines()) jsonDecode(line),
          ];
          expect(
            [quick.exitCode, runs],
            [
              0,
              [
                {
                  'argv': ['quick'],
                },
                {'out': 'quick first'},
                {'out': 'quick last'},
                {'exit': 0},
                {
                  'argv': ['held'],
                },
                {'out': 'held first'},
                {'out': 'held last'},
                {'exit': 0},
              ],
            ],
          );
        },
      );
    },
  );
}

/// The live run's recorder, compiled ahead.
final _recorder = heldProgramNow('tool/live/record_process.dart');
