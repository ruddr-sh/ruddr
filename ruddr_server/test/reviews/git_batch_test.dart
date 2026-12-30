import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/reviews/git_batch.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart' show untilDone;
import '../team/support/team_support.dart' show gitRepository;
import 'support/review_repos.dart' show commitChanges;

/// A repository's batch (S205), one `git cat-file --batch`, closed as its
/// git starts, as a review that starts following a repository stops at
/// once, or the server stops: its git ends as it starts, before the close
/// returns, so none is left running. One whose spawner ended (S825) is
/// started again by its next read.
void main() {
  group(
    'Given a repository on main, and a batch of it whose git is starting,',
    () {
      late GitBatch batch;
      late Completer<void> go;
      late Completer<Process> started;

      setUp(() async {
        final repository = await gitRepository(name: 'sled');
        go = Completer<void>();
        started = Completer<Process>();
        final asked = Completer<void>();
        batch = GitBatch(() async {
          asked.complete();
          // Its start returns once the test lets it.
          await go.future;
          final process = await Process.start('git', [
            '--git-dir=$repository/.git',
            'cat-file',
            '--batch',
          ], environment: scratchGit);
          started.complete(process);
          return process;
        });
        batch.open();
        await untilDone(asked.future, 'git asked to start');
        addTearDown(() async {
          if (started.isCompleted) {
            (await started.future).kill(ProcessSignal.sigkill);
          }
        });
      });

      test(
        'when it\'s closed before its git\'s start returns, '
        'then that git has ended once the close returns.',
        () async {
          final closing = batch.close();
          go.complete();
          await closing;
          final git = await started.future;

          expect(Directory('/proc/${git.pid}').existsSync(), isFalse);
        },
      );
    },
  );

  group(
    'Given a repository whose main holds notes.txt, "Notes.", and a batch of it that read it, its git started by a spawner,',
    () {
      late GitBatch batch;
      late int spawner;

      setUp(() async {
        final repository = await gitRepository(name: 'sled');
        await commitChanges(
          repository,
          'Add notes',
          branch: 'main',
          at: '2026-12-27T09:00:00Z',
          files: {'notes.txt': 'Notes.'},
        );
        final starts = Starts(Starts.spawnerHere);
        addTearDown(starts.close);
        final parent = await starts.run('/bin/sh', ['-c', r'echo $PPID']);
        spawner = int.parse('${parent.stdout}'.trim());
        batch = GitBatch(
          () => starts.start('git', [
            '--git-dir=$repository/.git',
            'cat-file',
            '--batch',
          ], environment: scratchGit),
        );
        addTearDown(batch.close);
        await batch.read('main:notes.txt');
      });

      test(
        'when that spawner is killed, and it\'s read again, '
        'then it reads "Notes.", by a git of the next spawner (S825).',
        () async {
          // A git of this process's own would make this kill it.
          if (spawner == pid) throw StateError('its git has no spawner');
          Process.killPid(spawner, ProcessSignal.sigkill);
          final again = await untilDone(
            batch.read('main:notes.txt'),
            'the batch\'s read',
          );

          expect(utf8.decode(again!.bytes), 'Notes.');
        },
      );
    },
  );

  group(
    'Given a repository with a file of 1 MB and one of a line, and a batch of it,',
    () {
      late GitBatch batch;

      setUp(() async {
        final repository = await gitRepository(name: 'sled');
        await commitChanges(
          repository,
          'Add sleds',
          branch: 'main',
          at: '2026-12-28T09:00:00Z',
          files: {'sleds.txt': 'A sled\n' * 150000, 'hill.txt': 'A hill\n'},
        );
        batch = GitBatch(
          () => Process.start('git', [
            '--git-dir=$repository/.git',
            'cat-file',
            '--batch',
          ], environment: scratchGit),
        );
        addTearDown(batch.close);
      });

      group('when each is read, at most 256 KB of it, the long one first,', () {
        late Object? long;
        late GitObject? short;

        setUp(() async {
          const most = 256 << 10;
          long = await untilDone(
            batch
                .read('main:sleds.txt', most: most)
                .then<Object?>((read) => read, onError: (Object why) => why),
            'the long file',
          );
          short = await untilDone(
            batch.read('main:hill.txt', most: most),
            'the short file',
          );
        });

        test('then the long one is left, for a git of its own to read.', () {
          expect(long, isA<GitBlobLong>());
        });

        test(
          'then the short one comes, none of the long one\'s bytes in it.',
          () {
            expect(utf8.decode(short!.bytes), 'A hill\n');
          },
        );
      });
    },
  );
}
