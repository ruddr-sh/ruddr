import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/reviews/git_batch.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;

/// A repository's batch (S205), one `git cat-file --batch`, closed as its
/// git starts, as a review that starts following a repository stops at
/// once, or the server stops: its git ends as it starts, before the close
/// returns, so none is left running.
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
        await asked.future;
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
}
