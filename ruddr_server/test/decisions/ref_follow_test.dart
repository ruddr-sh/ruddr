import 'dart:io';

import 'package:ruddr_server/src/decisions/ref_follow.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/file_watchers.dart';

/// A ref or a file whose watch can't start is read at intervals, as one
/// whose watch failed later (S601).
void main() {
  group(
    'Given a repository\'s git folder holding refs/heads/main and index, and no file watcher left on the machine,',
    () {
      late String gitDir;

      setUp(() async {
        gitDir = await scratchFolder('app.git');
        await Directory('$gitDir/refs/heads').create(recursive: true);
        await File('$gitDir/refs/heads/main').writeAsString('a1b2\n');
        await File('$gitDir/index').writeAsString('one\n');
        FileWatchers.allTaken();
      });

      test(
        'when refs/heads/main is followed, to be read every 20 ms where it can\'t be watched, '
        'then it says once that it can\'t be, and is read again and again.',
        () async {
          var reads = 0;
          final failures = <String>[];
          final follow = await RefFollow.start(
            gitDir: gitDir,
            ref: 'refs/heads/main',
            every: const Duration(milliseconds: 20),
            moved: () => reads++,
            failed: (error) => failures.add('$error'),
          );
          addTearDown(follow.stop);
          await until(() => reads > 2, what: 'two reads after its first');

          expect(failures, [FileWatchers.noneLeft]);
        },
      );

      test(
        'when index is followed, to be read every 20 ms where it can\'t be watched, '
        'then it says once that it can\'t be, and is read again and again.',
        () async {
          var reads = 0;
          final failures = <String>[];
          final follow = await RefFollow.file(
            path: '$gitDir/index',
            every: const Duration(milliseconds: 20),
            moved: () => reads++,
            failed: (error) => failures.add('$error'),
          );
          addTearDown(follow.stop);
          await until(() => reads > 2, what: 'two reads after its first');

          expect(failures, [FileWatchers.noneLeft]);
        },
      );
    },
  );
}
