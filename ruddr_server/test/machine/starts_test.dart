import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart' show Client;
import 'package:ruddr_server/src/machine/this_machine.dart' show Tool;
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:ruddr_server/src/starts/frames.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart' show absentFor, until, untilDone;
import '../reviews/support/review_repos.dart' show commitChanges, gitIn;
import '../server_start_test.dart' show StartedServer;
import '../support/executables.dart' show writeExecutable;
import '../support/lost_spawner.dart' show isThere;
import '../support/scratch_files.dart' show takeAway;
import '../support/tools_here.dart';
import '../team/support/team_support.dart' show gitRepository;

/// The server's short git runs start through a spawner of its own (S546;
/// L407 §5, docs/probes/l407-process-starts.md), not by forking the server:
/// a run gives what dart:io's Process.run and Process.start give, its exit,
/// its output as text or as bytes, what it reads and its stop; its output
/// only as its reader takes it, and none once its reader leaves; the same
/// ProcessException when it can't start; and the server's environment
/// alone, its PATH's stand-ins with it. A spawner that dies fails the runs
/// it held, never hanging, nor an error left for no one, and the next run
/// starts another; one the server lets go, or whose server went, ends once
/// what it runs finishes, what that prints read whole. A built server's
/// spawner is its own executable, whatever entry point built it, never a
/// second server.
void main() {
  group('Given a repository whose main is at its commit "Add notes",', () {
    late String repository;

    setUpAll(() async {
      repository = await gitRepository(name: 'app');
      await commitChanges(
        repository,
        'Add notes',
        branch: 'main',
        at: '2026-12-20T09:00:00Z',
        files: {'notes.txt': 'Notes.\n'},
      );
    });

    test(
      'when the server\'s starts run git to log its subject, '
      'then they give what Process.run gives: exit 0, "Add notes" on stdout, nothing on stderr.',
      () async {
        final args = ['-C', repository, 'log', '-1', '--format=%s', 'main'];

        final through = await Starts.here.run(
          'git',
          args,
          environment: scratchGit,
        );
        final forked = await Process.run('git', args, environment: scratchGit);

        expect(
          (through.exitCode, through.stdout, through.stderr),
          (forked.exitCode, forked.stdout, forked.stderr),
        );
        expect(through.stdout, 'Add notes\n');
      },
    );

    test(
      'when the server\'s starts run git to log a branch it hasn\'t, '
      'then they give what Process.run gives: exit 128, nothing on stdout, git\'s words on stderr.',
      () async {
        final args = ['-C', repository, 'log', '-1', '--format=%s', 'nope'];

        final through = await Starts.here.run(
          'git',
          args,
          environment: scratchGit,
        );
        final forked = await Process.run('git', args, environment: scratchGit);

        expect(
          (through.exitCode, through.stdout, through.stderr),
          (forked.exitCode, forked.stdout, forked.stderr),
        );
        expect(through.exitCode, 128);
        expect('${through.stderr}', contains("ambiguous argument 'nope'"));
      },
    );
  });

  group(
    'Given a repository whose commit holds blob.bin, 300,000 bytes that aren\'t UTF-8, each byte 0 to 255 in turn,',
    () {
      late String repository;
      late Uint8List blob;

      setUpAll(() async {
        repository = await gitRepository(name: 'app');
        blob = Uint8List.fromList([for (var i = 0; i < 300000; i++) i % 256]);
        await File('$repository/blob.bin').writeAsBytes(blob);
        await gitIn(repository, ['add', 'blob.bin']);
        await gitIn(repository, ['commit', '-q', '-m', 'Add the blob']);
      });

      test(
        'when the server\'s starts run git to read it as bytes, '
        'then stdout is its bytes as they are.',
        () async {
          final read = await Starts.here.run(
            'git',
            ['-C', repository, 'cat-file', 'blob', 'HEAD:blob.bin'],
            environment: scratchGit,
            stdoutEncoding: null,
          );

          expect(read.exitCode, 0);
          expect(read.stdout, blob);
        },
      );

      test(
        'when the server\'s starts run git to read it as bytes onto stderr, '
        'then stderr is its bytes as they are.',
        () async {
          final read = await Starts.here.run(
            '/bin/sh',
            [
              '-c',
              r'git -C "$1" cat-file blob HEAD:blob.bin >&2',
              'sh',
              repository,
            ],
            environment: scratchGit,
            stderrEncoding: null,
          );

          expect(read.exitCode, 0);
          expect(read.stderr, blob);
        },
      );

      test(
        'when the server\'s starts give git its bytes on stdin to hash, '
        'then git prints the id it gives the file.',
        () async {
          final hashing = await Starts.here.start('git', [
            '-C',
            repository,
            'hash-object',
            '--stdin',
          ], environment: scratchGit);
          hashing.stdin.add(blob);
          await hashing.stdin.close();
          final printed = await untilDone(
            hashing.stdout.transform(utf8.decoder).join(),
            'git\'s hash',
          );
          final exit = await untilDone(hashing.exitCode, 'git\'s exit');

          final file = await gitIn(repository, [
            'hash-object',
            'blob.bin',
          ]);
          expect((exit, printed.trim()), (0, file));
        },
      );
    },
  );

  test(
    'Given git hashing what comes on its stdin, none come yet, '
    'when it\'s started through the server\'s starts and killed, '
    'then it ends as git started by Process.start and killed ends: by SIGTERM, as a negative exit.',
    () async {
      final through = await Starts.here.start('git', [
        'hash-object',
        '--stdin',
      ], environment: scratchGit);
      through.kill();
      final forked = await Process.start('git', [
        'hash-object',
        '--stdin',
      ], environment: scratchGit);
      forked.kill();

      final stopped = await untilDone(through.exitCode, 'its exit');
      final killed = await untilDone(forked.exitCode, 'the forked one\'s');
      expect(
        (stopped, killed),
        (
          -ProcessSignal.sigterm.signalNumber,
          -ProcessSignal.sigterm.signalNumber,
        ),
      );
    },
  );

  group(
    'Given a repository whose commit holds big.bin, 64 times the bytes a run\'s output is read ahead of its reader,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository(name: 'app');
        // 16 MiB: past what it was let read, the spawner may take one of
        // dart:io's reads, up to 4 MiB, as the pipe refills under load
        // (L501), so a smaller file could come whole while the reader
        // holds; this one can't.
        final big = Uint8List(64 * outputAhead);
        for (var i = 0; i < big.length; i++) {
          big[i] = i % 251;
        }
        await File('$repository/big.bin').writeAsBytes(big);
        await gitIn(repository, ['add', 'big.bin']);
        await gitIn(repository, ['commit', '-q', '-m', 'Add the big file']);
      });

      group(
        'when the server\'s starts run git to archive it, and Process.start too, each reader holding after its first bytes, then going on,',
        () {
          late _Held through;
          late _Held forked;

          setUpAll(() async {
            final args = ['-C', repository, 'archive', '--format=tar', 'HEAD'];
            (through, forked) = await (
              _heldAfterFirst(
                await Starts.here.start('git', args, environment: scratchGit),
              ),
              _heldAfterFirst(
                await Process.start('git', args, environment: scratchGit),
              ),
            ).wait;
          });

          test(
            'then git waits at its pipe while the reader holds, as Process.start\'s does: neither ended.',
            () {
              expect(
                (through.endedWhileHeld, forked.endedWhileHeld),
                (
                  false,
                  false,
                ),
              );
            },
          );

          test(
            'then the reader takes the whole archive Process.start\'s gives, and git exits 0.',
            () {
              expect(through.exit, 0);
              expect(through.taken, forked.taken);
            },
          );
        },
      );

      group(
        'when a spawner started as the server starts its own runs git to archive it, none of it read, '
        'and its server goes, closing both its pipes,',
        () {
          late int git;
          late int exit;

          setUpAll(() async {
            final command = await Starts.spawnerHere();
            final spawner = await Process.start(
              command.first,
              command.sublist(1),
            );
            addTearDown(() => spawner.kill(ProcessSignal.sigkill));
            final said = spawner.stderr.drain<void>();
            final started = Completer<int>();
            final frames = framesOf(spawner.stdout).listen((frame) {
              if (frame.kind == FrameKind.started && !started.isCompleted) {
                started.complete(intOf(frame.payload));
              }
            });
            spawner.stdin.add(
              frameOf(
                FrameKind.start,
                1,
                utf8.encode(
                  jsonEncode({
                    'executable': 'git',
                    'arguments': [
                      '-C',
                      repository,
                      'archive',
                      '--format=tar',
                      'HEAD',
                    ],
                    'workingDirectory': repository,
                    'environment': {...Platform.environment, ...scratchGit},
                  }),
                ),
              ),
            );
            git = await untilDone(started.future, 'git\'s start');
            addTearDown(() {
              if (Directory('/proc/$git').existsSync()) {
                Process.killPid(git, ProcessSignal.sigkill);
              }
            });
            await frames.cancel();
            await spawner.stdin.close();
            exit = await untilDone(spawner.exitCode, 'the spawner\'s end');
            await untilDone(said, 'its stderr\'s end');
          });

          test('then the spawner ends, exit 0.', () {
            expect(exit, 0);
          });

          test('then git has ended.', () {
            expect(Directory('/proc/$git').existsSync(), isFalse);
          });
        },
      );
    },
  );

  test(
    'Given a command that prints "y" without end, '
    'when the server\'s starts run it, and Process.start too, each reader leaving after its first bytes, '
    'then it ends at its closed pipe, as Process.start\'s does.',
    () async {
      final (ended, killed) = await (
        _leftAfterFirst(await Starts.here.start('yes', [])),
        _leftAfterFirst(await Process.start('yes', [])),
      ).wait;

      expect(ended, killed);
    },
  );

  test(
    'Given no program named ruddr-no-such-git, '
    'when the server\'s starts run it, '
    'then they throw the ProcessException Process.run throws, word for word.',
    () async {
      Object? through;
      Object? forked;
      try {
        await Starts.here.run('ruddr-no-such-git', ['status']);
      } on ProcessException catch (error) {
        through = error;
      }
      try {
        await Process.run('ruddr-no-such-git', ['status']);
      } on ProcessException catch (error) {
        forked = error;
      }

      expect(through, isA<ProcessException>());
      expect('$through', '$forked');
    },
  );

  group(
    'Given a spawner whose own environment holds S546_SPAWNERS_OWN, the server\'s none,',
    () {
      late Starts starts;

      setUp(() async {
        final spawner = await Starts.spawnerHere();
        starts = Starts(
          () async => ['/usr/bin/env', 'S546_SPAWNERS_OWN=1', ...spawner],
        );
        addTearDown(starts.close);
      });

      test(
        'when a run prints its environment, given S546_RUN alone, '
        'then it holds S546_RUN alone, as Process.run\'s does.',
        () async {
          const run = {'S546_RUN': '1'};

          final through = await starts.run(
            '/usr/bin/env',
            [],
            environment: run,
            includeParentEnvironment: false,
          );
          final forked = await Process.run(
            '/usr/bin/env',
            [],
            environment: run,
            includeParentEnvironment: false,
          );

          expect(
            (through.stdout, forked.stdout),
            ('S546_RUN=1\n', 'S546_RUN=1\n'),
          );
        },
      );

      test(
        'when a run asks for S546_SPAWNERS_OWN, the server\'s environment given it, '
        'then it\'s unset.',
        () async {
          final asked = await starts.run('/bin/sh', [
            '-c',
            r'printf %s "${S546_SPAWNERS_OWN-unset}"',
          ]);

          expect(asked.stdout, 'unset');
        },
      );
    },
  );

  group(
    'Given a stand-in git that says "stand-in", in a folder first on the PATH a run is given,',
    () {
      late Map<String, String> standingIn;

      setUpAll(() async {
        final folder = await Directory('/dev/shm').createTemp('stand-in.');
        addTearDown(() => folder.delete(recursive: true));
        writeExecutable('${folder.path}/git', '#!/bin/sh\necho stand-in\n');
        standingIn = {'PATH': '${folder.path}:${Platform.environment['PATH']}'};
      });

      test(
        'when the server\'s starts run git there, '
        'then the stand-in answers.',
        () async {
          final answered = await Starts.here.run('git', [
            'status',
          ], environment: standingIn);

          expect((answered.exitCode, answered.stdout), (0, 'stand-in\n'));
        },
      );
    },
  );

  group(
    'Given a spawner of its own, running a command that printed its parent, the spawner, and reads its stdin, '
    'and a run under way that waits for nothing,',
    () {
      late Starts starts;
      late int spawner;
      late Process reading;
      late Future<ProcessResult> waiting;

      setUpAll(() async {
        starts = Starts(Starts.spawnerHere);
        addTearDown(starts.close);
        reading = await starts.start('/bin/sh', [
          '-c',
          r'echo $PPID; exec cat',
        ]);
        final lines = reading.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter());
        spawner = int.parse(await untilDone(lines.first, 'its parent'));
        final folder = await Directory('/dev/shm').createTemp('waiting.');
        addTearDown(() => folder.delete(recursive: true));
        final noted = File('${folder.path}/pid');
        waiting = starts.run('/bin/sh', [
          '-c',
          'echo \$\$ > ${noted.path}.part && mv ${noted.path}.part ${noted.path} '
              '&& exec tail -f /dev/null',
        ]);
        await until(noted.existsSync, what: 'the waiting run\'s start');
        final waiter = int.parse(noted.readAsStringSync().trim());
        addTearDown(() => Process.killPid(waiter, ProcessSignal.sigkill));
      });

      group('when the spawner is killed, and a run comes once both ended,', () {
        late int readingEnded;
        late bool runsOn;
        late Object? waitingEnded;
        late ProcessResult next;

        setUpAll(() async {
          final waitingEnds = waiting.then<Object?>(
            (result) => result,
            onError: (Object error) => error,
          );
          // A command of this process's own would make this kill it.
          if (spawner == pid) {
            throw StateError('the command runs from this process: no spawner');
          }
          Process.killPid(spawner, ProcessSignal.sigkill);
          readingEnded = await untilDone(
            reading.exitCode,
            'the reading run\'s end',
          );
          runsOn = isThere(reading.pid);
          waitingEnded = await untilDone(waitingEnds, 'the waiting run\'s end');
          next = await starts.run('/bin/sh', ['-c', r'echo $PPID']);
        });

        test(
          'then the command\'s exit is a killed one\'s, as dart:io tells it.',
          () {
            expect(readingEnded, -ProcessSignal.sigkill.signalNumber);
          },
        );

        test('then the command runs no more by its exit.', () {
          expect(runsOn, isFalse);
        });

        test(
          'then the run under way throws a ProcessException, as a git that couldn\'t start.',
          () {
            expect(waitingEnded, isA<ProcessException>());
          },
        );

        test(
          'then the run after starts in another spawner, and gives its output.',
          () {
            expect(next.exitCode, 0);
            expect(int.parse('${next.stdout}'.trim()), isNot(spawner));
          },
        );
      });
    },
  );

  group(
    'Given starts that let a spawner go once it has had nothing to run for 100 ms,',
    () {
      late Starts starts;

      setUp(() {
        starts = Starts(
          Starts.spawnerHere,
          idle: const Duration(milliseconds: 100),
        );
        addTearDown(starts.close);
      });

      group(
        'when a command runs there, its spawner ends with nothing more to run, and another command runs,',
        () {
          late int first;
          late ProcessResult next;

          setUp(() async {
            first = await _parentOf(starts);
            await until(() => !isThere(first), what: 'the spawner\'s end');
            next = await starts.run('/bin/sh', ['-c', r'echo $PPID']);
          });

          test('then it runs in another spawner, and gives its output.', () {
            expect(next.exitCode, 0);
            expect(int.parse('${next.stdout}'.trim()), isNot(first));
          });
        },
      );

      test(
        'when a command says nothing for a second, '
        'then its spawner stands as long as it runs.',
        () async {
          final quiet = await untilDone(
            starts.run('/bin/sh', [
              '-c',
              r'sleep 1; kill -0 $PPID && echo stands',
            ]),
            'the quiet command',
          );

          expect('${quiet.stdout}', 'stands\n');
        },
      );

      test(
        'when they are to keep theirs, and others like them let their own go, '
        'then theirs stands.',
        () async {
          final others = Starts(
            Starts.spawnerHere,
            idle: const Duration(milliseconds: 100),
          );
          addTearDown(others.close);
          starts.keep();

          final kept = await _parentOf(starts);
          final gone = await _parentOf(others);
          await until(
            () => !isThere(gone),
            what: 'the others\' spawner\'s end',
          );

          expect(isThere(kept), isTrue);
        },
      );
    },
  );

  group(
    'Given a spawner of its own, running a command that printed its parent, the spawner, then reads a line before it says "read",',
    () {
      late Starts starts;
      late int spawner;
      late Stream<String> lines;
      late Process reading;

      setUpAll(() async {
        starts = Starts(Starts.spawnerHere);
        addTearDown(starts.close);
        reading = await starts.start('/bin/sh', [
          '-c',
          r'echo $PPID; read line; echo read',
        ]);
        lines = reading.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .asBroadcastStream();
        spawner = int.parse(await untilDone(lines.first, 'its parent'));
      });

      group('when the server lets it go,', () {
        late List<String> after;
        late int exit;

        setUpAll(() async {
          final rest = lines.toList();
          await untilDone(starts.close(), 'the spawner\'s end');
          after = await untilDone(rest, 'what it said after');
          exit = await untilDone(reading.exitCode, 'its exit');
        });

        test(
          'then the command finishes, its stdin closed: it says "read", and exits 0.',
          () {
            expect(after, ['read']);
            expect(exit, 0);
          },
        );

        test('then the spawner has ended.', () {
          expect(Directory('/proc/$spawner').existsSync(), isFalse);
        });
      });
    },
  );

  group(
    'Given a repository whose branch "sledding" changes README.md from "Sled" to "Sled, on WSL", checked out,',
    () {
      late String repository;

      setUpAll(() async {
        repository = await gitRepository();
        await commitChanges(
          repository,
          'docs: Name the sled',
          branch: 'main',
          at: '2026-11-20T08:00:00Z',
          files: {'README.md': 'Sled\n'},
        );
        await commitChanges(
          repository,
          'docs: Say where the sled runs',
          branch: 'sledding',
          at: '2026-11-20T09:00:00Z',
          files: {'README.md': 'Sled, on WSL\n'},
        );
      });

      group(
        'when a server built from a test\'s fixture, with_a_project, not the server\'s main, starts with a project of it and the review of a chat started there, '
        'and the app opens that review, which reads its git,',
        () {
          late StartedServer server;
          late List<String> changed;
          late List<
            ({int pid, int parent, String program, List<String> arguments})
          >
          running;

          setUpAll(() async {
            server = await StartedServer.start(
              entrypoint: 'test/fixtures/with_a_project.dart',
              environment: {
                'PROJECT_FOLDER': repository,
                'CHAT_REVIEW': 'yes',
                'RUDDR_GIT': toolHere(Tool.git)!,
              },
            );
            addTearDown(server.stop);
            final written = File('${server.folder}/project');
            await until(written.existsSync, what: 'its project and the review');
            final review = int.parse(
              await File('${server.folder}/review').readAsString(),
            );
            final client = Client('http://127.0.0.1:${server.port}/')
              ..authKeyProvider = PairedKey(await server.appToken);
            addTearDown(client.close);
            final opened = await untilDone(
              client.reviews
                  .get(review, true)
                  .firstWhere((event) => event.view != null),
              'the review',
            );
            changed = [for (final file in opened.view!.files) file.path];
            running = _runningIn(server.folder);
          });

          test(
            'then the review shows README.md changed, as its git read it.',
            () {
              expect(changed, ['README.md']);
            },
          );

          test(
            'then its git started from one spawner, its own executable given --starts, its child.',
            () {
              final spawners = [
                for (final process in running)
                  if (process.arguments case ['--starts']) process,
              ];
              expect(spawners, hasLength(1), reason: '$running');
              final parents = [
                for (final process in running)
                  if (process.pid == spawners.single.parent) process,
              ];
              expect(
                [for (final parent in parents) parent.program],
                [spawners.single.program],
              );
              expect(parents.single.arguments, isNot(['--starts']));
            },
          );

          test(
            'then its executable runs twice there, the server and its spawner: the spawner is no second server.',
            () {
              final spawners = [
                for (final process in running)
                  if (process.arguments case ['--starts']) process,
              ];
              expect(spawners, hasLength(1), reason: '$running');
              final spawner = spawners.single;
              expect(
                {
                  for (final process in running)
                    if (process.program == spawner.program) process.pid,
                },
                {spawner.parent, spawner.pid},
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a review\'s git through a spawner of its own, a stand-in that notes its parent, the spawner, and itself, '
    'then waits, noting a SIGTERM and going on,',
    () {
      late Directory folder;
      late File ready;
      late File term;
      late ReviewGit review;

      setUpAll(() async {
        folder = await Directory('/dev/shm').createTemp('stopped.');
        addTearDown(() => takeAway(folder));
        ready = File('${folder.path}/ready');
        term = File('${folder.path}/term');
        final git = writeExecutable(
          '${folder.path}/git',
          '''#!/usr/bin/env python3
import os, signal
def noted(number, frame):
    open('${term.path}', 'w').close()
signal.signal(signal.SIGTERM, noted)
with open('${ready.path}.part', 'w') as part:
    part.write(f'{os.getppid()} {os.getpid()}')
os.rename('${ready.path}.part', '${ready.path}')
while True:
    signal.pause()
''',
        );
        final starts = Starts(Starts.spawnerHere);
        addTearDown(starts.close);
        review = ReviewGit(git: git.path, starts: starts);
      });

      group(
        'when its diff is stopped, and its spawner killed once git has the SIGTERM that ends it,',
        () {
          final escaped = <Object>[];
          late Object? stopped;

          setUpAll(() async {
            final stop = Completer<void>();
            // What the review leaves running is heard here, as no one
            // awaits it.
            final diffing = runZonedGuarded(
              () => review
                  .diff(
                    folder.path,
                    'BASE',
                    'HEAD',
                    raw: '',
                    fileMost: 1024,
                    stop: stop.future,
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error),
              (error, _) => escaped.add(error),
            )!;
            await until(ready.existsSync, what: 'git\'s start');
            final [spawner, git] = [
              for (final id in ready.readAsStringSync().split(' '))
                int.parse(id),
            ];
            addTearDown(() => Process.killPid(git, ProcessSignal.sigkill));
            // A command of this process's own would make this kill it.
            if (spawner == pid) {
              throw StateError('git runs from this process: no spawner');
            }
            stop.complete();
            stopped = await untilDone(diffing, 'the diff\'s stop');
            await until(term.existsSync, what: 'git\'s SIGTERM');
            Process.killPid(spawner, ProcessSignal.sigkill);
            try {
              await until(
                () => escaped.isNotEmpty,
                within: absentFor,
                what: 'an error the stopped diff left',
              );
            } on TimeoutException {
              // None came, as none should.
            }
          });

          test(
            'then the diff throws ReviewGitStopped, as one stopped does.',
            () {
              expect(stopped, isA<ReviewGitStopped>());
            },
          );

          test(
            'then no error escapes it, as git\'s end fails with its spawner.',
            () {
              expect(escaped, isEmpty);
            },
          );
        },
      );
    },
  );
}

/// The parent of a command that [starts] ran to its end: its spawner.
Future<int> _parentOf(Starts starts) async {
  final ran = await untilDone(
    starts.run('/bin/sh', ['-c', r'echo $PPID']),
    'a command that says its parent',
  );
  return int.parse('${ran.stdout}'.trim());
}

/// The processes running in [folder], as /proc tells: each one's pid, its
/// parent's, the program it runs and its arguments (mechanics only).
List<({int pid, int parent, String program, List<String> arguments})>
_runningIn(String folder) => [
  for (final entry in Directory('/proc').listSync())
    if (int.tryParse(entry.path.split('/').last) case final id?)
      if (_running(id) case final running? when running.folder == folder)
        running.process,
];

({
  String folder,
  ({int pid, int parent, String program, List<String> arguments}) process,
})?
_running(int id) {
  try {
    final stat = File('/proc/$id/stat').readAsStringSync();
    final arguments = File(
      '/proc/$id/cmdline',
    ).readAsStringSync().split('\x00')..removeLast();
    return (
      folder: Link('/proc/$id/cwd').targetSync(),
      process: (
        pid: id,
        parent: int.parse(
          stat.substring(stat.lastIndexOf(')') + 2).split(' ')[1],
        ),
        program: Link('/proc/$id/exe').targetSync(),
        arguments: arguments.skip(1).toList(),
      ),
    );
  } on FileSystemException {
    // Gone as it was read, or not this user's.
    return null;
  }
}

/// What a run gave a reader that held after its first bytes: whether it
/// ended meanwhile, all the reader took, and its exit.
typedef _Held = ({bool endedWhileHeld, Uint8List taken, int exit});

/// What [process] gives a reader that holds after its first bytes, for as
/// long as a test watches for what must not happen ([absentFor]), then
/// goes on to its end (mechanics only).
Future<_Held> _heldAfterFirst(Process process) async {
  final taken = BytesBuilder(copy: false);
  final first = Completer<void>();
  final read = Completer<void>();
  late final StreamSubscription<List<int>> reader;
  reader = process.stdout.listen((bytes) {
    taken.add(bytes);
    if (first.isCompleted) return;
    reader.pause();
    first.complete();
  }, onDone: read.complete);
  final said = process.stderr.drain<void>();
  var ended = false;
  unawaited(process.exitCode.then((_) => ended = true));
  await untilDone(first.future, 'the first bytes');
  bool endedWhileHeld;
  try {
    await until(() => ended, within: absentFor, what: 'its end while held');
    endedWhileHeld = true;
  } on TimeoutException {
    endedWhileHeld = false;
  }
  reader.resume();
  await untilDone(read.future, 'the rest of its output');
  await untilDone(said, 'its stderr\'s end');
  return (
    endedWhileHeld: endedWhileHeld,
    taken: taken.takeBytes(),
    exit: await untilDone(process.exitCode, 'its exit'),
  );
}

/// [process]'s exit, its reader gone after its first bytes (mechanics
/// only).
Future<int> _leftAfterFirst(Process process) async {
  final said = process.stderr.drain<void>();
  await untilDone(process.stdout.first, 'its first bytes');
  await untilDone(said, 'its stderr\'s end');
  return untilDone(process.exitCode, 'its exit');
}
