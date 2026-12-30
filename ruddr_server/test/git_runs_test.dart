import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/git_runs.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/units/landing.dart';
import 'package:test/test.dart';

import 'chats/support/chat_world.dart' show scratchGit;
import 'reviews/support/review_repos.dart' show commitChanges, gitIn;
import 'support/executables.dart';
import 'support/lost_spawner.dart' show isThere;
import 'support/password_remote.dart';
import 'support/scratch_files.dart' show newScratch;
import 'team/support/team_support.dart' show gitRepository;

/// The server runs git one way, whichever part of it asks (S895): it never
/// waits at a terminal for a password, nor for ever for a program that asks
/// for one, a remote or a disk; one that ran out is ended with what it
/// started, and a remote whose password nobody gave is asked no more until you
/// try again. Your hooks take what they take, and find your own settings.
void main() {
  group(
    'Given the project app, whose origin asks for a password, on a machine with no program that asks for one,',
    () {
      late String app;
      late PasswordRemote remote;

      const noProgram = {...scratchGit, 'GIT_ASKPASS': '', 'SSH_ASKPASS': ''};

      // What git says itself, at once, where it may ask at no terminal.
      late String refused;

      setUp(() async {
        app = await gitRepository(name: 'app');
        remote = await PasswordRemote.start();
        await gitIn(app, ['remote', 'add', 'origin', remote.url]);
        refused =
            'fatal: could not read Username for \'${remote.host}\': '
            'terminal prompts disabled';
      });

      test(
        'when a land asks where main is there, '
        'then it\'s told that git may not ask for one.',
        () async {
          final landing = Landing(environment: noProgram);

          final asked = landing.remoteTipOf(app, 'main');

          await expectLater(asked, _failsWith<LandException>(refused));
        },
      );

      test(
        'when a land fetches main from it, '
        'then it\'s told that git may not ask for one.',
        () async {
          final landing = Landing(environment: noProgram);

          final fetched = landing.fetch(app, 'main');

          await expectLater(fetched, _failsWith<LandException>(refused));
        },
      );

      test(
        'when a land pushes main to it, '
        'then it\'s told that git may not ask for one.',
        () async {
          final landing = Landing(environment: noProgram);

          final words = await landing.push(app, 'main', ['main'], 'HEAD');

          expect(words, refused);
        },
      );

      test(
        'when a review fetches a pull request from it, and gh has no password to give, '
        'then it\'s told that git may not ask for one.',
        () async {
          final git = ReviewGit(environment: noProgram);

          final fetched = git.fetch(app, remote.url, [
            '+refs/pull/7/head:refs/ruddr/pull/7/head',
          ], gh: 'false');

          await expectLater(
            fetched,
            _failsWith<ReviewGitException>('git fetch: $refused'),
          );
        },
      );
    },
  );

  group(
    'Given the project app, whose origin asks for a password, and an askpass program whose window nobody answers,',
    () {
      late String app;
      late PasswordRemote remote;
      late _Program window;
      late GitRuns git;

      setUp(() async {
        app = await gitRepository(name: 'app');
        remote = await PasswordRemote.start();
        await gitIn(app, ['remote', 'add', 'origin', remote.url]);
        window = await _Program.make('window', 'exec sleep 600');
        git = GitRuns(
          environment: {...scratchGit, 'GIT_ASKPASS': window.path},
          unanswered: UnansweredRemotes(),
          quietWithin: const Duration(seconds: 1),
        );
      });

      group('when origin is asked where main is,', () {
        late ProcessResult asked;
        late int opened;

        setUp(() async {
          asked = await _askTip(git, app);
          opened = window.runs.single;
        });

        test('then it fails, saying that nobody gave the password.', () {
          expect(
            (asked.exitCode, asked.stderr),
            (128, 'nobody gave the password for ${remote.host} within 1 s'),
          );
        });

        test('then the window is gone.', () {
          expect(isThere(opened), isFalse);
        });
      });

      test(
        'when origin is asked again by itself after that, for main and for its files, '
        'then neither opens another window, nor reaches it.',
        () async {
          await _askTip(git, app);
          final reached = remote.asked;

          final again = await _askTip(git, app);
          final fetched = await git.goesOut(app, [
            'fetch',
            '--progress',
            remote.url,
            'main',
          ], remote: remote.url);

          final words =
              'nobody gave the password for ${remote.host} when it was asked '
              'for, so it isn\'t asked for again until you try again';
          expect(
            [again.stderr, fetched.stderr, window.runs.length, remote.asked],
            [words, words, 1, reached],
          );
        },
      );

      test(
        'when you try again after that, '
        'then one more window opens.',
        () async {
          await _askTip(git, app);

          git.unanswered.askAgain();
          await _askTip(git, app);

          expect(window.runs, hasLength(2));
        },
      );

      test(
        'when app is pushed to origin, which may take 30 minutes, '
        'then it fails as soon, saying that nobody gave the password.',
        () async {
          final pushed = await _push(git, app, to: 'origin');

          expect(
            (pushed.exitCode, pushed.stderr),
            (128, 'nobody gave the password for ${remote.host} within 1 s'),
          );
        },
      );
    },
  );

  test(
    'Given the project app, whose origin asks for a password, and an askpass program whose window stays as it\'s asked to end, '
    'when origin is asked where main is, and nobody answers the window, '
    'then the window is gone as that fails.',
    () async {
      final app = await gitRepository(name: 'app');
      final remote = await PasswordRemote.start();
      await gitIn(app, ['remote', 'add', 'origin', remote.url]);
      final window = await _Program.make(
        'window',
        "trap '' TERM\nexec sleep 600",
      );
      final git = GitRuns(
        environment: {...scratchGit, 'GIT_ASKPASS': window.path},
        unanswered: UnansweredRemotes(),
        quietWithin: const Duration(seconds: 1),
      );

      final asked = await _askTip(git, app);
      final stays = isThere(window.runs.single);

      expect(
        (asked.stderr, stays),
        ('nobody gave the password for ${remote.host} within 1 s', false),
      );
    },
  );

  test(
    'Given the project app, whose origin asks for a password, and an askpass program that gives it from a wallet, '
    'when origin is asked where main is, '
    'then it says so.',
    () async {
      final app = await gitRepository(name: 'app');
      final remote = await PasswordRemote.start();
      await gitIn(app, ['remote', 'add', 'origin', remote.url]);
      final wallet = await _Program.make(
        'wallet',
        r'case "$1" in Username*) echo mia ;; *) echo sled ;; esac',
      );
      final git = GitRuns(
        environment: {...scratchGit, 'GIT_ASKPASS': wallet.path},
        unanswered: UnansweredRemotes(),
      );

      final asked = await _askTip(git, app);

      expect(asked.stdout, '${PasswordRemote.tip}\trefs/heads/main\n');
    },
  );

  test(
    'Given the project app, whose origin takes what it\'s asked and never answers, '
    'when origin is asked where main is, twice, '
    'then each fails, saying that nothing came from it.',
    () async {
      final app = await gitRepository(name: 'app');
      final url = await silentRemote();
      await gitIn(app, ['remote', 'add', 'origin', url]);
      final git = GitRuns(
        environment: scratchGit,
        unanswered: UnansweredRemotes(),
        quietWithin: const Duration(seconds: 1),
      );

      final first = await _askTip(git, app);
      final second = await _askTip(git, app);

      final words = 'nothing came from ${Uri.parse(url).origin} for 1 s';
      expect([first.stderr, second.stderr], [words, words]);
    },
  );

  test(
    'Given a git that tells its progress twice a second for five seconds, on a server that ends one that says nothing for three, '
    'when it fetches, '
    'then it ends by itself, its progress none of its words.',
    () async {
      final app = await gitRepository(name: 'app');
      final slow = await _Program.make('git', r'''
for at in 1 2 3 4 5 6 7 8 9 10; do
  printf 'Receiving objects:  %s0%% (%s/10)\r' "$at" "$at" >&2
  sleep 0.5
done
echo 'From the attic' >&2
''');
      final git = GitRuns(
        git: slow.path,
        unanswered: UnansweredRemotes(),
        quietWithin: const Duration(seconds: 3),
      );

      final fetched = await git.goesOut(app, ['fetch'], remote: 'origin');

      expect((fetched.exitCode, fetched.stderr), (0, 'From the attic'));
    },
  );

  test(
    'Given a git that tells its progress five times a second and never ends, on a server that gives a push two seconds, '
    'when it pushes, '
    'then it\'s ended, saying that it took more.',
    () async {
      final app = await gitRepository(name: 'app');
      final endless = await _Program.make('git', r'''
while :; do
  printf 'Writing objects:  50%% (1/2)\r' >&2
  sleep 0.2
done
''');
      final git = GitRuns(
        git: endless.path,
        unanswered: UnansweredRemotes(),
        quietWithin: const Duration(seconds: 1),
        pushesWithin: const Duration(seconds: 2),
      );

      final pushed = await _push(git, app, to: 'origin');

      expect(
        (pushed.exitCode, pushed.stderr, isThere(endless.runs.single)),
        (128, 'it took more than 2 s', false),
      );
    },
  );

  test(
    'Given a git that checks for three seconds what it fetched, with no word, on a server that ends one that says nothing for one, '
    'when it fetches, '
    'then it ends by itself.',
    () async {
      final app = await gitRepository(name: 'app');
      final checking = await _Program.make(
        'git',
        'bash -c \'exec -a "git rev-list" sleep 3\'',
      );
      final git = GitRuns(
        git: checking.path,
        unanswered: UnansweredRemotes(),
        quietWithin: const Duration(seconds: 1),
      );

      final fetched = await git.goesOut(app, ['fetch'], remote: 'origin');

      expect(fetched.exitCode, 0);
    },
  );

  group(
    'Given the project app with a pre-push hook and a pre-commit hook of yours that take a second each and note the settings they find,',
    () {
      late String app;
      late String attic;
      late File noted;
      late GitRuns git;

      setUp(() async {
        app = await gitRepository(name: 'app');
        attic = await newScratch('attic');
        await gitIn(attic, ['init', '-q', '--bare', '.']);
        noted = File('$attic/noted');
        for (final hook in ['pre-push', 'pre-commit']) {
          writeExecutable(
            '$app/.git/hooks/$hook',
            r'''
#!/bin/sh
sleep 1
echo "${GIT_CONFIG_COUNT-yours} ${GIT_OPTIONAL_LOCKS-yours}" > '''
                '${noted.path}\n',
          );
        }
        git = GitRuns(
          environment: scratchGit,
          unanswered: UnansweredRemotes(),
          staysWithin: const Duration(milliseconds: 100),
          quietWithin: const Duration(milliseconds: 100),
        );
      });

      test(
        'when app is pushed, on a server that ends what says nothing for a tenth of that, '
        'then it\'s pushed, and the hook found your own settings.',
        () async {
          final pushed = await _push(git, app, to: attic);

          expect(
            [
              pushed.exitCode,
              await gitIn(attic, ['rev-parse', 'main']),
              await noted.readAsString(),
            ],
            [
              0,
              await gitIn(app, ['rev-parse', 'main']),
              'yours yours\n',
            ],
          );
        },
      );

      test(
        'when a commit is made in it, on a server that ends what stays there after a tenth of that, '
        'then it\'s made, and the hook found your own settings.',
        () async {
          final made = await git.run(app, [
            ..._as,
            'commit',
            '-q',
            '--allow-empty',
            '-m',
            'Wax the runners',
          ], runsYourPrograms: true);

          expect(
            [
              made.exitCode,
              await gitIn(app, ['log', '-1', '--format=%s']),
              await noted.readAsString(),
            ],
            [0, 'Wax the runners', 'yours yours\n'],
          );
        },
      );
    },
  );

  group('Given a git that never ends, on a disk that never answers,', () {
    late String app;
    late _Program stuck;

    setUp(() async {
      app = await gitRepository(name: 'app');
      stuck = await _Program.make('git', 'exec sleep 600');
    });

    group('when a read of app takes more than the server gives it,', () {
      late Object? failure;

      setUp(() async {
        final git = GitRuns(
          git: stuck.path,
          staysWithin: const Duration(seconds: 1),
        );
        failure = await git
            .run(app, ['rev-parse', 'HEAD'])
            .then<Object?>((_) => null, onError: (Object error) => error);
      });

      test('then it fails as a git that can\'t run, never as git\'s no.', () {
        expect(
          failure,
          isA<ProcessException>().having(
            (error) => error.message,
            'message',
            'it took more than 1 s, and was ended',
          ),
        );
      });

      test('then that git is gone.', () {
        expect(isThere(stuck.runs.single), isFalse);
      });
    });
  });

  group('Given the project app, whose last commit adds "é.txt",', () {
    late String app;

    setUp(() async {
      app = await gitRepository(name: 'app');
      await commitChanges(
        app,
        'Add é',
        branch: 'main',
        at: '2026-12-20T09:00:00Z',
        files: {'é.txt': 'é\n'},
      );
    });

    test(
      'when the server asks git which files it adds, one a line, '
      'then its name is as written.',
      () async {
        final git = GitRuns(environment: scratchGit);

        final named = await git.run(app, [
          'diff',
          '--name-only',
          'HEAD^',
          'HEAD',
        ]);

        expect(named.stdout, 'é.txt\n');
      },
    );

    test(
      'when a land reads the id of its patch, and of the patch a member made of it, '
      'then they\'re one.',
      () async {
        final landing = Landing(environment: scratchGit);
        final members = await Process.run(
          'git',
          ['-C', app, 'show', '--format=', '--full-index', 'HEAD'],
          environment: scratchGit,
          stdoutEncoding: null,
        );

        final lands = await landing.patchIdsOf(app, 'HEAD^', 'HEAD');
        final theirs = await landing.patchIdOf(members.stdout as List<int>);

        expect(lands.values, [theirs]);
      },
    );
  });
}

/// Who commits, in a repository with no configuration.
const _as = ['-c', 'user.name=Mia', '-c', 'user.email=mia@example.com'];

/// Asks [app]'s origin by [git] where its main is, as a land does.
Future<ProcessResult> _askTip(GitRuns git, String app) => git.goesOut(app, [
  'ls-remote',
  '--exit-code',
  'origin',
  'refs/heads/main',
], remote: 'origin');

/// Pushes [app]'s main by [git], [to] a remote of its or an address, as a land
/// does.
Future<ProcessResult> _push(GitRuns git, String app, {required String to}) =>
    git.goesOut(
      app,
      ['push', '-q', to, 'main'],
      remote: to,
      runsYourPrograms: true,
    );

/// Throws an [E] that says [words].
Matcher _failsWith<E extends Object>(String words) =>
    throwsA(isA<E>().having((error) => '$error', 'what it says', words));

/// A program of a test's own, [path], that notes the pid of each of its runs
/// (mechanics only).
final class _Program {
  _Program._(this.path, this._runs);

  /// Makes one named [name] that does what [script], a shell's, says.
  static Future<_Program> make(String name, String script) async {
    final folder = await newScratch('program');
    final runs = File('$folder/runs');
    final program = writeExecutable(
      '$folder/$name',
      '#!/bin/sh\necho \$\$ >> ${runs.path}\n$script\n',
    );
    return _Program._(program.path, runs);
  }

  final String path;

  final File _runs;

  /// Its runs so far, each its pid.
  List<int> get runs => [
    if (_runs.existsSync())
      for (final line in const LineSplitter().convert(
        _runs.readAsStringSync(),
      ))
        int.parse(line),
  ];
}
