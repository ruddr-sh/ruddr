import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import 'executables.dart';
import 'scratch_files.dart';

void main() {
  test(
    'Given a stand-in that notes each call in a file beside 2,000 others, called without end, '
    'when its folder is taken away, 5 times over, '
    'then each time it goes, with nothing left of it (L528).',
    () async {
      final parent = await Directory.systemTemp.createTemp('take-away.');
      addTearDown(() => parent.delete(recursive: true));
      final failures = <String>[];
      for (var run = 1; run <= 5; run++) {
        final folder = await parent.createTemp('stand-in.');
        // Enough beside it that a delete takes long enough for the
        // stand-in to write again behind it.
        for (var file = 1; file <= 2000; file++) {
          File('${folder.path}/$file').writeAsStringSync('$file');
        }
        final standIn = writeExecutable(
          '${folder.path}/git',
          '#!/bin/sh\n'
              'printf \'%s\\n\' "\$*" >> \'${folder.path}/calls\'\n',
        );
        final caller = await Process.start('sh', [
          '-c',
          '"\$0" first && echo called; while :; do "\$0" again; done',
          standIn.path,
        ]);
        final errors = caller.stderr.drain<void>();
        await untilDone(
          caller.stdout.transform(utf8.decoder).first,
          'the caller\'s first call',
        );
        try {
          await takeAway(folder);
        } on FileSystemException catch (failed) {
          failures.add('run $run: $failed');
        }
        caller.kill();
        await untilDone(caller.exitCode, 'the caller\'s end');
        await untilDone(errors, 'the caller\'s errors read');
      }

      expect([
        ...failures,
        for (final left in parent.listSync()) 'left: ${left.path}',
      ], isEmpty);
    },
  );
}
