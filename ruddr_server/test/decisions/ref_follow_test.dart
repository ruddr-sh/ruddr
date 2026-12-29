import 'dart:io';

import 'package:ruddr_server/src/decisions/ref_follow.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../projects/support/folders.dart';
import '../support/file_watchers.dart';

/// A ref or a file whose watch can't start is read at intervals, as one
/// whose watch failed later (S601); a folder's files are followed as the
/// folder comes and goes, with no read at intervals (S808).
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

  group(
    'Given atlas with no .agents folder yet, its .agents/roles followed, to be read every hour where it can\'t be watched,',
    () {
      late String atlas;
      late List<bool> planner;

      setUp(() async {
        atlas = await scratchFolder('atlas');
        planner = [];
        final roles = '$atlas/.agents/roles';
        final follow = await RefFollow.folder(
          path: roles,
          every: const Duration(hours: 1),
          moved: () => planner.add(File('$roles/planner.md').existsSync()),
          failed: (error) => fail('not watched: $error'),
        );
        addTearDown(follow.stop);
      });

      test(
        'when an agent makes .agents, then roles in it, then planner.md there, '
        'then it\'s told once planner.md is there.',
        () async {
          await Directory('$atlas/.agents').create();
          await pumpEventQueue();
          await Directory('$atlas/.agents/roles').create();
          await pumpEventQueue();
          await File('$atlas/.agents/roles/planner.md').writeAsString('Plan.');
          await until(() => planner.last, what: 'planner.md told');

          expect((planner.first, planner.last), (false, true));
        },
      );

      test(
        'when a checkout brings planner.md with its folders, takes them away, and brings them back, '
        'then it\'s told of each.',
        () async {
          final agents = Directory('$atlas/.agents');
          final brought = Directory('$atlas/brought/roles');
          await brought.create(recursive: true);
          await File('${brought.path}/planner.md').writeAsString('Plan.');
          await brought.parent.rename(agents.path);
          await until(() => planner.last, what: 'planner.md coming');
          await agents.delete(recursive: true);
          await until(() => !planner.last, what: 'planner.md going');
          await brought.create(recursive: true);
          await File('${brought.path}/planner.md').writeAsString('Plan.');
          await brought.parent.rename(agents.path);
          await until(() => planner.last, what: 'planner.md back');

          expect(
            [
              for (final (at, there) in planner.indexed)
                if (at == 0 || planner[at - 1] != there) there,
            ],
            [false, true, false, true],
          );
        },
      );
    },
  );
}
