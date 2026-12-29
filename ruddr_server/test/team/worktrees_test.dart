import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import 'support/team_support.dart';

/// `ruddr worktree add <branch>` (SPEC §20): the branch's worktree beside
/// the repository, made with git when there's none.
void main() {
  final worktrees = Worktrees(environment: scratchGit);

  /// Runs git with [args] in [cwd] and returns what it printed.
  Future<String> git(String cwd, List<String> args) async {
    final result = await Process.run('git', [
      '-C',
      cwd,
      ...args,
    ], environment: scratchGit);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
    return (result.stdout as String).trim();
  }

  group('Given a repository, app, on main,', () {
    late String repository;

    setUp(() async {
      repository = await gitRepository();
    });

    group('when a worktree is added for feature/search,', () {
      late String path;
      late String branch;
      late String head;
      late String main;

      setUp(() async {
        path = await worktrees.add(repository, 'feature/search');
        branch = await git(path, ['rev-parse', '--abbrev-ref', 'HEAD']);
        head = await git(path, ['rev-parse', 'HEAD']);
        main = await git(repository, ['rev-parse', 'main']);
      });

      test('then it is app-feature-search, beside the repository.', () {
        expect(path, '$repository-feature-search');
      });

      test('then it is on a new branch feature/search, from main.', () {
        expect((branch, head), ('feature/search', main));
      });
    });

    test(
      'when a worktree of feature/search is added a second time, '
      'then it gives the first one, and makes no other.',
      () async {
        final first = await worktrees.add(repository, 'feature/search');
        final again = await worktrees.add(repository, 'feature/search');
        final listed = await git(repository, ['worktree', 'list']);

        expect(again, first);
        expect(listed.split('\n'), hasLength(2));
      },
    );

    test(
      'when a worktree is added from inside another worktree, '
      'then it goes beside the repository too.',
      () async {
        final inside = await worktrees.add(repository, 'feature/search');

        expect(await worktrees.add(inside, 'other'), '$repository-other');
      },
    );

    group(
      'and a worktree of fix-login with a commit of its own, whose folder you deleted by hand,',
      () {
        late String committed;
        late String folder;

        setUp(() async {
          folder = await worktrees.add(repository, 'fix-login');
          await File('$folder/login.txt').writeAsString('The form.');
          await git(folder, ['add', 'login.txt']);
          await git(folder, [
            '-c',
            'user.name=Test',
            '-c',
            'user.email=test@example.com',
            'commit',
            '-q',
            '-m',
            'Adds the form',
          ]);
          committed = await git(folder, ['rev-parse', 'HEAD']);
          await Directory(folder).delete(recursive: true);
        });

        test(
          'when a worktree is added for fix-login, '
          'then it\'s made again, on its branch, with what was committed there.',
          () async {
            final again = await worktrees.add(repository, 'fix-login');

            expect(
              (
                again,
                await git(again, ['rev-parse', '--abbrev-ref', 'HEAD']),
                await git(again, ['rev-parse', 'HEAD']),
                await File('$again/login.txt').readAsString(),
              ),
              (folder, 'fix-login', committed, 'The form.'),
            );
          },
        );
      },
    );

    test(
      'when two adds of one branch come at once, '
      'then both get the one worktree.',
      () async {
        final paths = await Future.wait([
          worktrees.add(repository, 'twice'),
          worktrees.add(repository, 'twice'),
        ]);

        expect(paths, ['$repository-twice', '$repository-twice']);
      },
    );

    group('with a fix branch behind main,', () {
      setUp(() async {
        await git(repository, ['branch', 'fix']);
        await git(repository, [
          '-c',
          'user.name=Test',
          '-c',
          'user.email=test@example.com',
          'commit',
          '-q',
          '--allow-empty',
          '-m',
          'Second, on main only',
        ]);
      });

      group('when a worktree is added for fix,', () {
        late String head;
        late String branchHead;

        setUp(() async {
          final path = await worktrees.add(repository, 'fix');
          head = await git(path, ['rev-parse', 'HEAD']);
          branchHead = await git(repository, ['rev-parse', 'fix']);
        });

        test('then the worktree is on that branch as it is.', () {
          expect(head, branchHead);
        });
      });
    });

    test(
      'when a worktree is added for a name git takes for no branch, '
      'then it is refused, and nothing is made.',
      () async {
        final failure = await failureOf(
          () => worktrees.add(repository, 'bad..name'),
        );

        expect(
          failure,
          agentError(AgentErrorKind.invalid, 'not a branch name: bad..name'),
        );
        expect(Directory('$repository-bad..name').existsSync(), isFalse);
      },
    );

    group('with someone else\'s folder at the new worktree path,', () {
      setUp(() async {
        await Directory('$repository-taken').create();
        await File('$repository-taken/notes.txt').writeAsString('mine');
      });

      group('when a worktree is added there,', () {
        late Object? failure;

        setUp(() async {
          failure = await failureOf(() => worktrees.add(repository, 'taken'));
        });

        test('then it is refused, and that folder stays.', () {
          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              '$repository-taken is there already, and is no worktree of taken',
            ),
          );
          expect(
            File('$repository-taken/notes.txt').readAsStringSync(),
            'mine',
          );
        });
      });
    });
  });

  group('Given a folder in no repository,', () {
    late String folder;

    setUp(() async {
      // Outside every repository: the system's temporary folder may be
      // inside one, as a test run's is.
      final made = await Directory('/dev/shm').createTemp('plain.');
      addTearDown(() => made.delete(recursive: true));
      folder = made.path;
    });

    test(
      'when a worktree is added from it, '
      'then it is refused: there is no repository to put one beside.',
      () async {
        final failure = await failureOf(() => worktrees.add(folder, 'x'));

        expect(
          failure,
          agentError(AgentErrorKind.invalid, '$folder is in no git repository'),
        );
      },
    );
  });
}
