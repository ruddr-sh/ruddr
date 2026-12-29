import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/land_steps.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart' show until;
import '../projects/support/folders.dart' show scratchFolder;
import '../team/support/team_support.dart' show gitRepository;
import 'support/app_suite.dart';
import 'support/flutter_reports.dart';
import 'support/guard_runs.dart' show lookedOnceReady, onceReadyPath;
import 'support/land_gates.dart' show runs;

/// A land's check a step at a time, its script run as a land runs it
/// (S469; SPEC §19, *A check that fails on tests alone*): a part's tests
/// that fail run again from the worktree as they found it, what their
/// first run wrote there gone first, the index and the files git holds no
/// copy of among it; and a failing widget test's record reads the
/// expectation Flutter's framework wrote before its failing line, as the
/// guard's digest does. A part that lists its test files stops its tests
/// at their first failure, which runs again then, and runs the files that
/// didn't pass whole after it, through its rerun line (S487). A
/// nightly's tests run to their end, each failing file again by itself,
/// and pass only when each file their files line listed passed whole in a
/// report (S473; the ruling on its round 3).
void main() {
  group(
    'Given a worktree whose part notes\' check makes an untracked cache holding "original", '
    'and whose tests write "changed" over it, name a failing test and fail with exit 1,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        steps = [
          _check('notes', 'echo original > cache'),
          _tests(
            'notes',
            'echo changed > cache; echo "$_failing"; exit 1',
            rerun: 'cat cache',
          ),
        ];
      });

      group('when the land\'s steps run, its rerun reading the cache,', () {
        late LandStepsRan ran;

        setUpAll(() async {
          ran = await _run(worktree, steps);
        });

        test(
          'then the rerun reads "original", as the check made it, not as the first run left it (S469; SPEC §19).',
          () {
            expect(ran.reruns.single.output.toString(), 'original\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree that ignores .dart_tool/, whose part notes\' check makes .dart_tool/kernel holding "check", '
    'and whose tests write "tests" over it, name a failing test and fail with exit 1,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await File('$worktree/.gitignore').writeAsString('.dart_tool/\n');
        await _git(worktree, ['add', '.gitignore']);
        steps = [
          _check('notes', 'mkdir .dart_tool && echo check > .dart_tool/kernel'),
          _tests(
            'notes',
            'echo tests > .dart_tool/kernel; echo "$_failing"; exit 1',
            rerun: 'cat .dart_tool/kernel',
          ),
        ];
      });

      group('when the land\'s steps run, its rerun reading the kernel,', () {
        late LandStepsRan ran;

        setUpAll(() async {
          ran = await _run(worktree, steps);
        });

        test(
          'then the rerun reads "check", as the check made it, not as the first run left it (S469; SPEC §19).',
          () {
            expect(ran.reruns.single.output.toString(), 'check\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose staged land holds notes.txt, "land", '
    'and whose part notes\' tests write and stage "tests" over it, name a failing test and fail with exit 1,',
    () {
      late String worktree;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await File('$worktree/notes.txt').writeAsString('land\n');
        await _git(worktree, ['add', 'notes.txt']);
        steps = [
          _tests(
            'notes',
            'echo tests > notes.txt; git add notes.txt; echo "$_failing"; '
                'exit 1',
            rerun: 'git show :notes.txt; cat notes.txt',
          ),
        ];
      });

      group(
        'when the land\'s steps run, its rerun reading notes.txt as staged and as it is,',
        () {
          late LandStepsRan ran;

          setUpAll(() async {
            ran = await _run(worktree, steps);
          });

          test(
            'then the rerun reads "land" twice, the land\'s index and its file, not the first run\'s (S469; SPEC §19).',
            () {
              expect(ran.reruns.single.output.toString(), 'land\nland\n');
            },
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose part notes\' tests run test/a_test.dart, test/b_test.dart and test/c_test.dart in turn, each passing, and whose files line prints the three,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'FAKES=$fakes bash $fakes/tests.sh '
                'test/a_test.dart test/b_test.dart test/c_test.dart',
            rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"',
            files: _threeFiles,
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then each file runs once, nothing runs again, and the check passes, as before (S487).',
          () {
            expect(
              [order, ran.steps.reruns.length, ran.exit],
              [
                _lines(['a', 'b', 'c']),
                0,
                0,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests run test/a_test.dart, test/b_test.dart and test/c_test.dart in turn, whose files line prints the three, and whose test/a_test.dart always fails, its run going on after it till it\'s ended, as flutter test\'s does,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'FAKES=$fakes BROKEN=test/a_test.dart bash $fakes/tests.sh '
                'test/a_test.dart test/b_test.dart test/c_test.dart',
            rerun:
                'FAKES=$fakes BROKEN=test/a_test.dart bash $fakes/tests.sh "\$@"',
            files: _threeFiles,
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then test/a_test.dart runs twice, ended each time, and test/b_test.dart and test/c_test.dart never (S487).',
          () {
            expect(order, _lines(['a', 'a']));
          },
        );

        test(
          'then the check fails with exit 1 on test/a_test.dart\'s test, as it failed again (S487).',
          () {
            expect(
              [
                ran.exit,
                ran.steps.failed?.part,
                ran.steps.rerunOfFailed?.failing,
              ],
              [
                1,
                'notes',
                [(file: 'test/a_test.dart', name: 'a test')],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests run test/a_test.dart, test/b_test.dart and test/c_test.dart in turn, whose files line prints the three, and whose test/b_test.dart fails its first run alone, its run going on after it till it\'s ended,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'FAKES=$fakes FLAKY=test/b_test.dart bash $fakes/tests.sh '
                'test/a_test.dart test/b_test.dart test/c_test.dart',
            rerun:
                'FAKES=$fakes FLAKY=test/b_test.dart bash $fakes/tests.sh "\$@"',
            files: _threeFiles,
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then test/b_test.dart runs again, then test/c_test.dart, which no run passed whole, and test/a_test.dart, which passed whole, never again (S487).',
          () {
            expect(order, _lines(['a', 'b', 'b', 'c']));
          },
        );

        test(
          'then the check passes, test/b_test.dart\'s first failure a flake (S487).',
          () {
            expect(
              [
                ran.exit,
                ran.steps.failed,
                [for (final rerun in ran.steps.reruns) rerun.passed],
              ],
              [
                0,
                isNull,
                [true],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests run test/a_test.dart, test/b_test.dart, test/c_test.dart and test/d_test.dart in turn, whose files line prints the four, and each of whose files fails its first run alone, its run going on after it till it\'s ended,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        const four =
            'test/a_test.dart test/b_test.dart test/c_test.dart '
            'test/d_test.dart';
        steps = [
          _tests(
            'notes',
            'FAKES=$fakes FLAKY="$four" bash $fakes/tests.sh $four',
            rerun: 'FAKES=$fakes FLAKY="$four" bash $fakes/tests.sh "\$@"',
            files: 'printf "%s\\n" $four',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then test/d_test.dart\'s failure, the step\'s fourth, doesn\'t run again, and the check fails saying so (S487).',
          () {
            expect(
              [ran.exit, ran.steps.noRerun, order],
              [
                1,
                '4 files failed, more than 3',
                _lines(['a', 'a', 'b', 'b', 'c', 'c', 'd']),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests print a failing test of test/a_test.dart, then one of test/b_test.dart that did not complete, as dart test\'s --fail-fast stops them, and fail with exit 1, their report counting two files, whose files line prints the two, and whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'echo \'{"type":"start"}\' > "\$RUDDR_TESTS_REPORT"; '
                'echo \'{"count":2,"type":"allSuites"}\' >> "\$RUDDR_TESTS_REPORT"; '
                'echo "00:01 +0 -1: test/a_test.dart: a test [E]"; '
                'echo "00:01 +0 -2: test/b_test.dart: a test - did not complete [E]"; '
                'exit 1',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: 'printf "%s\\n" test/a_test.dart test/b_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late String given;

        setUpAll(() async {
          await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/a_test.dart runs again alone, then test/b_test.dart, as the rest of them (S487).',
          () {
            expect(given, 'test/a_test.dart\ntest/b_test.dart\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests run test/a_test.dart and test/b_test.dart in turn, whose test/a_test.dart fails its first run alone, its run going on after it till it\'s ended, and whose files line prints test/a_test.dart alone,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'FAKES=$fakes FLAKY=test/a_test.dart bash $fakes/tests.sh '
                'test/a_test.dart test/b_test.dart',
            rerun:
                'FAKES=$fakes FLAKY=test/a_test.dart bash $fakes/tests.sh "\$@"',
            files: 'printf "%s\\n" test/a_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then test/a_test.dart\'s failure doesn\'t run again, their report counting two files where their files line lists one, and the check fails saying so (S487).',
          () {
            expect(
              [ran.exit, ran.steps.noRerun, order],
              [
                1,
                'their files line doesn\'t list all their files: a run counts 2 files, the list holds 1',
                _lines(['a']),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests print a failing test of test/a_test.dart and fail with exit 1, as dart test\'s --fail-fast stops them before their other files, whose files line fails with exit 3, and whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'echo "00:01 +0 -1: test/a_test.dart: a test [E]"; exit 1',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: 'exit 3',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late bool rerun;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          rerun = File('$fakes/given').existsSync();
        });

        test(
          'then test/a_test.dart\'s failure doesn\'t run again, nothing telling which of their files ran, and the check fails saying so (S487).',
          () {
            expect(
              [ran.exit, ran.steps.noRerun, rerun],
              [1, 'their files line failed with exit 3', false],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests are ended with test/a_test.dart\'s test passed and its tearDownAll started but not ended, as their report says, and test/b_test.dart\'s test failing, whose files line prints the two, and whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            r'''
cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"a test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"type":"testDone"}
{"test":{"id":3,"name":"(tearDownAll)","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"suite":{"id":4,"path":"test/b_test.dart"},"type":"suite"}
JSON
echo "00:01 +1 -1: test/b_test.dart: b test [E]"
exit 1
''',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: 'printf "%s\\n" test/a_test.dart test/b_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late String given;

        setUpAll(() async {
          await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/b_test.dart runs again, then test/a_test.dart, whose tearDownAll never ended, as the rest of them (S487).',
          () {
            expect(given, 'test/b_test.dart\ntest/a_test.dart\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests pass test/a_test.dart whole, fail test/flaky_test.dart\'s test and are ended before test/widgets/test/a_test.dart\'s, as their report says, whose files line prints the three, and whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            r'''
cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"count":3,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"a test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"type":"testDone"}
{"suite":{"id":3,"path":"test/flaky_test.dart"},"type":"suite"}
{"suite":{"id":4,"path":"test/widgets/test/a_test.dart"},"type":"suite"}
JSON
echo "00:01 +1 -1: test/flaky_test.dart: flakes once [E]"
exit 1
''',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files:
                'printf "%s\\n" test/a_test.dart test/flaky_test.dart '
                'test/widgets/test/a_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late String given;

        setUpAll(() async {
          await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/flaky_test.dart runs again, then test/widgets/test/a_test.dart, which test/a_test.dart passing whole doesn\'t pass, as the rest of them (S487).',
          () {
            expect(
              given,
              'test/flaky_test.dart\ntest/widgets/test/a_test.dart\n',
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests pass test/a_test.dart whole, fail test/b_test.dart\'s test with test/c_test.dart\'s under way, as their report says, and end at exit 255 on dart test\'s own error, whose files line prints the three, and whose rerun notes the files it\'s given and passes, '
    'and a part docs\' check after them, and a check whose cgroup counted no kill of the out-of-memory killer,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        await File('$fakes/memory.events').writeAsString(_noKill);
        steps = [
          _tests(
            'notes',
            _crashing,
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: _threeFiles,
          ),
          _check('docs', 'echo docs'),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps, List<String> said}) ran;
        late String given;

        setUpAll(() async {
          ran = await _said(
            worktree,
            steps,
            memoryEvents: '$fakes/memory.events',
          );
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/b_test.dart runs again, then test/c_test.dart, which was under way, as the rest of them (L460).',
          () {
            expect(given, 'test/b_test.dart\ntest/c_test.dart\n');
          },
        );

        test(
          'then the check goes on to docs\' check and passes (L460).',
          () {
            expect(
              [ran.exit, ran.steps.steps],
              [
                0,
                [
                  (part: 'notes', tests: true, exit: 0),
                  (part: 'docs', tests: false, exit: 0),
                ],
              ],
            );
          },
        );

        test(
          'then its log says the tests crashed on their own, with no kill counted, in test/b_test.dart (L460).',
          () {
            expect(
              ran.said,
              contains(
                'crashed 0: exit 255, with no kill counted, the test '
                'runner\'s own crash, in test/b_test.dart',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests pass test/a_test.dart whole, fail test/b_test.dart\'s test with test/c_test.dart\'s under way, as their report says, and end at exit 255 on dart test\'s own error, whose files line prints the three, and whose rerun notes the files it\'s given and passes, '
    'and a part docs\' check after them, and a check whose cgroup counted one kill of the out-of-memory killer,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        await File('$fakes/memory.events').writeAsString(_oneKill);
        steps = [
          _tests(
            'notes',
            _crashing,
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: _threeFiles,
          ),
          _check('docs', 'echo docs'),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps, List<String> said}) ran;
        late bool rerun;

        setUpAll(() async {
          ran = await _said(
            worktree,
            steps,
            memoryEvents: '$fakes/memory.events',
          );
          rerun = await File('$fakes/given').exists();
        });

        test(
          'then nothing runs again, and the check ends at the notes tests with their exit 255, as a kill ends them (S469).',
          () {
            expect(
              [rerun, ran.exit, ran.steps.steps],
              [
                false,
                255,
                [(part: 'notes', tests: true, exit: 255)],
              ],
            );
          },
        );

        test(
          'then its log says the tests ended on a kill, with the one counted, and why they didn\'t run again (L460).',
          () {
            expect(
              ran.said,
              containsAll([
                'killed 0: exit 255, after kills of the out-of-memory '
                    'killer: 1 counted',
                'no rerun: they ended with exit 255 after kills of the '
                    'out-of-memory killer, 1 counted, as a kill ends them',
              ]),
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests, under a guard that runs them as given, pass test/a_test.dart whole, fail test/b_test.dart\'s test with test/c_test.dart\'s under way, as their report says, and end at exit 255 on dart test\'s own error, whose files line prints the three, and whose rerun notes the files it\'s given and passes, '
    'and a check whose own cgroup counted one kill of the out-of-memory killer,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        await File('$fakes/memory.events').writeAsString(_oneKill);
        await File('$fakes/guard').writeAsString(
          '#!/bin/bash\n'
          'shift\n'
          '"\$@"\n',
        );
        await Process.run('chmod', ['+x', '$fakes/guard']);
        steps = [
          _tests(
            'notes',
            _crashing,
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: _threeFiles,
            guard: '$fakes/guard',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps, List<String> said}) ran;
        late String given;

        setUpAll(() async {
          ran = await _said(
            worktree,
            steps,
            memoryEvents: '$fakes/memory.events',
          );
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/b_test.dart runs again, then test/c_test.dart, as after the test runner\'s own crash, the kill the check\'s cgroup counted being none of their guard\'s (S537; L460).',
          () {
            expect(given, 'test/b_test.dart\ntest/c_test.dart\n');
          },
        );

        test(
          'then its log says the tests crashed on their own, in test/b_test.dart (S537; L460).',
          () {
            expect(
              ran.said,
              contains(
                'crashed 0: exit 255, with no kill counted, the test '
                'runner\'s own crash, in test/b_test.dart',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose nightly lists test/a_test.dart, test/b_test.dart and test/c_test.dart, and whose tests pass test/a_test.dart whole, fail test/b_test.dart\'s test with test/c_test.dart\'s under way, as their report says, and end at exit 255 on dart test\'s own error, whose rerun notes the files it\'s given and passes, '
    'and a check whose cgroup counted no kill of the out-of-memory killer,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        await File('$fakes/memory.events').writeAsString(_noKill);
        steps = [
          _tests(
            'nightly',
            _crashing,
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: _threeFiles,
          ),
        ];
      });

      group('when its steps run with each failing file alone,', () {
        late ({int exit, LandStepsRan steps, List<String> said}) ran;
        late String given;

        setUpAll(() async {
          ran = await _said(
            worktree,
            steps,
            alone: true,
            memoryEvents: '$fakes/memory.events',
          );
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/b_test.dart runs again by itself, and nothing else does (L460).',
          () {
            expect(given, 'test/b_test.dart\n');
          },
        );

        test(
          'then test/c_test.dart, which was under way, is said not run, and the check fails (L460; S473).',
          () {
            expect(
              [
                ran.steps.notWhole.where((each) => !each.failing).toList(),
                ran.exit,
              ],
              [
                [(file: 'test/c_test.dart', failing: false)],
                isNot(0),
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests run in its folder app, pass test/a_test.dart whole and fail test/b_test.dart\'s test, their report naming each by its absolute path, as flutter test\'s does, whose files line prints the two from app, and whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await Directory('$worktree/app').create();
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            r'''
cd app
cat > "$RUDDR_TESTS_REPORT" << JSON
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"$PWD/test/a_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"a test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"type":"testDone"}
{"suite":{"id":3,"path":"$PWD/test/b_test.dart"},"type":"suite"}
JSON
echo "00:01 +1 -1: test/b_test.dart: b test [E]"
exit 1
''',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: 'cd app && printf "%s\\n" test/a_test.dart test/b_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late String given;

        setUpAll(() async {
          await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/b_test.dart runs again, and test/a_test.dart, which passed whole, never again (S487).',
          () {
            expect(given, 'test/b_test.dart\n');
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose folder app holds test/windows_test.dart, whose library runs on Windows alone (@TestOn), whose part notes\' tests write flutter test\'s report of its run of test/a_test.dart, test/b_test.dart and test/windows_test.dart on Linux, ended at test/a_test.dart\'s failure, which counts the two files it loads, '
    'and whose files line prints the three from app, whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await _write('$worktree/app/test/windows_test.dart', windowsOnly);
        fakes = await _fakes();
        await _write('$fakes/report.json', flutterReportStopped('APP'));
        steps = [
          _tests(
            'notes',
            'cd app && sed "s#APP#\$PWD#g" $fakes/report.json > "\$RUDDR_TESTS_REPORT"; '
                'echo "00:11 +0 -1: test/a_test.dart: a test [E]"; exit 1',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files:
                'cd app && printf "%s\\n" test/a_test.dart test/b_test.dart '
                'test/windows_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String given;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/a_test.dart runs again, then test/b_test.dart and test/windows_test.dart, which no run passed whole, as the rest of them, and the check passes (L439).',
          () {
            expect(
              (exit: ran.exit, given: given),
              (
                exit: 0,
                given:
                    'test/a_test.dart\ntest/b_test.dart\ntest/windows_test.dart\n',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose folder app holds test/windows_test.dart, whose library runs on Windows alone (@TestOn), whose part notes\' tests write flutter test\'s report of its whole run of test/a_test.dart, test/b_test.dart and test/windows_test.dart on Linux, test/a_test.dart\'s test failing and test/b_test.dart passing whole, '
    'and whose files line prints the three from app, whose rerun notes the files it\'s given and passes, but for a run of test/windows_test.dart alone, which runs no test and exits 79, as flutter test\'s does on Linux,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        await _write('$worktree/app/test/windows_test.dart', windowsOnly);
        fakes = await _fakes();
        await _write('$fakes/report.json', flutterReportWhole('APP'));
        steps = [
          _tests(
            'notes',
            'cd app && sed "s#APP#\$PWD#g" $fakes/report.json > "\$RUDDR_TESTS_REPORT"; '
                'echo "00:11 +0 -1: test/a_test.dart: a test [E]"; exit 1',
            rerun:
                'printf "%s\\n" "\$@" >> $fakes/given; '
                '[ "\$*" != test/windows_test.dart ] || exit 79',
            files:
                'cd app && printf "%s\\n" test/a_test.dart test/b_test.dart '
                'test/windows_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String given;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/a_test.dart runs again, then test/windows_test.dart alone as the rest of them, and the check passes, the rest\'s exit 79 its file\'s platform\'s (L439).',
          () {
            expect(
              (exit: ran.exit, failed: ran.steps.failed, given: given),
              (
                exit: 0,
                failed: null,
                given: 'test/a_test.dart\ntest/windows_test.dart\n',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests name a failing test of test/a_test.dart, their report naming test/a_test.dart and test/b_test.dart, whose files line prints the two, and whose rerun notes the files it\'s given and passes, but for the first run of test/b_test.dart alone, which names its failing test with no file, as dart test\'s run of one file does, its report naming test/b_test.dart,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            r'''
cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"count":2,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"suite":{"id":1,"path":"test/b_test.dart"},"type":"suite"}
JSON
echo "00:01 +0 -1: test/a_test.dart: a test [E]"
exit 1
''',
            rerun:
                'FAKES=$fakes\n'
                r'''
echo "$*" >> "$FAKES/given"
if [ "$*" = test/b_test.dart ] && [ ! -e "$FAKES/b.mark" ]; then
  : > "$FAKES/b.mark"
  cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"count":1,"type":"allSuites"}
{"suite":{"id":0,"path":"test/b_test.dart"},"type":"suite"}
JSON
  echo "00:01 +0 -1: b test [E]"
  exit 1
fi
''',
            files: 'printf "%s\\n" test/a_test.dart test/b_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String given;

        setUpAll(() async {
          ran = await _ran(worktree, steps);
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then test/a_test.dart runs again, then test/b_test.dart as the rest of them, then test/b_test.dart again, its file the one its report names, and the check passes (S487).',
          () {
            expect(
              [ran.exit, given],
              [0, 'test/a_test.dart\ntest/b_test.dart\ntest/b_test.dart\n'],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests leave a process of theirs that holds their output open till a release file is there, then name a failing test of test/a_test.dart and exit 1, their report naming that file, whose files line prints it, and whose rerun notes the files it\'s given and fails with exit 37,',
    () {
      late String worktree;
      late String signals;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        signals = await _fakes();
        steps = [
          _tests(
            'notes',
            'SIGNALS=$signals\n'
                r'''
(
  : > "$SIGNALS/started"
  while [ ! -e "$SIGNALS/release" ]; do sleep 0.1; done
) &
while [ ! -e "$SIGNALS/started" ]; do sleep 0.1; done
{
  echo '{"type":"start"}'
  echo '{"count":1,"type":"allSuites"}'
  echo '{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}'
} > "$RUDDR_TESTS_REPORT"
echo "00:01 +0 -1: test/a_test.dart: a test [E]"
exit 1
''',
            rerun: 'printf "%s\\n" "\$@" >> $signals/given; exit 37',
            files: 'printf "%s\\n" test/a_test.dart',
          ),
        ];
      });

      group(
        'when the land\'s steps run, the release file never made while they do,',
        () {
          late bool endedFirst;
          late int exit;
          late String given;

          setUpAll(() async {
            final check = await Process.start(
              '/bin/bash',
              ['-c', landStepsScript('qa', steps, grace: 0)],
              workingDirectory: worktree,
              environment: scratchGit,
            );
            final output = check.stdout.drain<void>();
            final errors = check.stderr.drain<void>();
            try {
              exit = await check.exitCode.timeout(
                const Duration(seconds: 20),
                onTimeout: () => -1,
              );
              endedFirst = exit != -1;
            } finally {
              await File('$signals/release').create();
              await Future.wait([output, errors, check.exitCode]);
            }
            given = await File('$signals/given').readAsString();
          });

          test(
            'then test/a_test.dart runs again, and the check ends with its rerun\'s exit 37, without waiting for that process (S487).',
            () {
              expect(
                [endedFirst, exit, given],
                [true, 37, 'test/a_test.dart\n'],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose part notes\' tests name a failing test of test/a_test.dart, their report counting two files, then run on till they\'re ended, and name test/b_test.dart failing to load as they are, as flutter test\'s files still loading do, whose files line prints the two, and whose rerun notes the files each run of it is given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            r'''
echo '{"type":"start"}' > "$RUDDR_TESTS_REPORT"
echo '{"count":2,"type":"allSuites"}' >> "$RUDDR_TESTS_REPORT"
trap 'echo "00:02 +0 -2: loading test/b_test.dart [E]"; exit 1' INT
echo "00:01 +0 -1: test/a_test.dart: a test [E]"
tail -f /dev/null &
wait
''',
            rerun: 'echo "\$*" >> $fakes/given',
            files: 'printf "%s\\n" test/a_test.dart test/b_test.dart',
          ),
        ];
      });

      group(
        'when the land\'s steps run, given a second to end on their own,',
        () {
          late String given;

          setUpAll(() async {
            await Process.run(
              '/bin/bash',
              ['-c', landStepsScript('qa', steps, grace: 1)],
              workingDirectory: worktree,
              environment: scratchGit,
            );
            given = await File('$fakes/given').readAsString();
          });

          test(
            'then test/a_test.dart runs again alone, and test/b_test.dart after it, as the rest of them (S487).',
            () {
              expect(given, 'test/a_test.dart\ntest/b_test.dart\n');
            },
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose part notes\' check, under no guard words of its own, notes what RUDDR_LAND_GUARD holds, and a guard that notes the name of each run it takes and of the log it\'s given,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await scratchFolder('fakes');
        await File('$fakes/guard').writeAsString(
          '#!/bin/bash\n'
          'printf "%s\\n" "\$GUARD_KEY" >> $fakes/guarded\n'
          'printf "%s\\n" "\${1##*/}" >> $fakes/logs\n'
          'shift\n'
          '"\$@"\n',
        );
        await Process.run('chmod', ['+x', '$fakes/guard']);
        steps = [
          _check(
            'notes',
            'echo "[\${RUDDR_LAND_GUARD-none}]" > $fakes/saw',
          ),
        ];
      });

      group(
        'when the land\'s steps run, started with that guard\'s words as RUDDR_LAND_GUARD, as its checker\'s,',
        () {
          late String log;

          setUpAll(() async {
            final ran = await Process.run(
              '/bin/bash',
              ['-c', landStepsScript('qa', steps)],
              workingDirectory: worktree,
              environment: {...scratchGit, landGuardVariable: '$fakes/guard'},
            );
            log = ran.stdout as String;
          });

          test(
            'then its log names the guard words its steps ran under, the guard\'s path among them (L481).',
            () {
              expect(
                [
                  for (final line in const LineSplitter().convert(log))
                    if (line.startsWith('ruddr-land guard: ')) line,
                ],
                ['ruddr-land guard: $fakes/guard'],
              );
            },
          );

          test(
            'then its check ran under that guard, named as the notes part\'s check (S537).',
            () {
              expect(
                File('$fakes/guarded').readAsStringSync(),
                'land notes check\n',
              );
            },
          );

          test(
            'then its check saw no RUDDR_LAND_GUARD, so a land its tests start never takes it (S537).',
            () {
              expect(File('$fakes/saw').readAsStringSync(), '[none]\n');
            },
          );

          test(
            'then its guard\'s log was named by the run and its land, qa, as the guard\'s ledger names the run by it (S537).',
            () {
              expect(
                File('$fakes/logs').readAsStringSync(),
                'land-notes-check.qa.log\n',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose part notes\' tests, under the guard, its quiet log of a second ending their run, write nothing, go on till a TERM and end at exit 0 on it, as the flutter tool does, and whose rerun notes it ran and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await scratchFolder('fakes');
        final guard = File(
          '../.agents/skills/design-qa-coordinator/scripts/guarded-test.sh',
        ).absolute.path;
        steps = [
          _tests(
            'notes',
            'trap "exit 0" TERM; : > $fakes/ready; '
                'while :; do sleep 0.2; done',
            rerun: 'echo rerun >> $fakes/reran',
            guard:
                'GUARD_OWN_COPY=1 GUARD_STATE=$fakes/state GUARD_TMP_ROOT=$fakes '
                'GUARD_PROFILE=small MAX_MEMORY=256M MAX_CPUS=1 GUARD_WAIT=0 '
                'GUARD_CPU_WAIT=0 SAMPLE_SECONDS=1 MIN_AVAILABLE_MB=0 '
                'MIN_DISK_MB=0 GUARD_DRIVE=$fakes/no-drive '
                'MAX_QUIET_SECONDS=1 PATH=\'${onceReadyPath(fakes)}\' $guard',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late ProcessResult ran;

        setUpAll(() async {
          ran = await Process.run(
            '/bin/bash',
            ['-c', landStepsScript('qa', steps)],
            workingDirectory: worktree,
            environment: scratchGit,
          ).timeout(const Duration(minutes: 2));
          lookedOnceReady(fakes);
        });

        test(
          'then the check fails with 137, as its guard killed their run (L502).',
          () {
            expect(ran.exitCode, 137);
          },
        );

        test(
          'then its log says their guard killed their run, for its quiet log, so it fails with 137 whatever its command returned (L502).',
          () {
            expect(
              '${ran.stdout}',
              contains(
                'GUARD: the guard killed the run, so it fails with 137 '
                'whatever its command returned (0): the log got nothing for ',
              ),
            );
          },
        );

        test(
          'then its log says they don\'t run again, as a kill ends them, and their rerun never ran (L502).',
          () {
            expect(
              '${ran.stdout}',
              contains(
                '${landStepsMark('qa')}no rerun: they ended with exit 137, '
                'as a kill ends them',
              ),
            );
            expect(File('$fakes/reran').existsSync(), isFalse);
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose nightly lists test/a_test.dart to test/d_test.dart, whose tests fail a test in each, '
    'and whose rerun runs each file given, test/a_test.dart failing again and the others passing whole in their reports,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _nightlyFakes();
        steps = [
          _tests(
            'nightly',
            'FAKES=$fakes BROKEN="${_fourFiles.join(' ')}" '
                'bash $fakes/tests.sh ${_fourFiles.join(' ')}',
            rerun:
                'FAKES=$fakes BROKEN=test/a_test.dart '
                'bash $fakes/tests.sh "\$@"',
            files: 'printf "%s\\n" ${_fourFiles.join(' ')}',
          ),
        ];
      });

      group('when its steps run with each failing file alone (S473),', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps, alone: true);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then each of the four ran again by itself, though more than the three a land\'s rerun takes (S473; lands-speed/p5 C).',
          () {
            expect(
              [
                order,
                [for (final rerun in ran.steps.reruns) rerun.files],
              ],
              [
                _lines(['a', 'b', 'c', 'd', 'a', 'b', 'c', 'd']),
                [
                  ['test/a_test.dart'],
                  ['test/b_test.dart'],
                  ['test/c_test.dart'],
                  ['test/d_test.dart'],
                ],
              ],
            );
          },
        );

        test(
          'then test/a_test.dart failed again, its test said again, and the others passed alone (S473).',
          () {
            expect(
              [
                for (final rerun in ran.steps.reruns)
                  [rerun.passed, for (final test in rerun.again) test.name],
              ],
              [
                [false, 'a test'],
                [true],
                [true],
                [true],
              ],
            );
          },
        );

        test(
          'then 3 of its 4 listed files passed whole, test/a_test.dart failing, so its tests didn\'t pass and the check failed with their exit 1 (S473; the ruling on its round 3).',
          () {
            expect(
              [
                ran.steps.whole,
                ran.steps.notWhole,
                ran.steps.passedWhole,
                ran.exit,
              ],
              [
                (passed: 3, listed: 4),
                [(file: 'test/a_test.dart', failing: true)],
                false,
                1,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose nightly lists test/a_test.dart to test/d_test.dart, and whose tests pass test/a_test.dart to test/c_test.dart whole in their report, run nothing of test/d_test.dart, and end with exit 0,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _nightlyFakes();
        steps = [
          _tests(
            'nightly',
            'FAKES=$fakes UNRUN=test/d_test.dart '
                'bash $fakes/tests.sh ${_fourFiles.join(' ')}',
            rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"',
            files: 'printf "%s\\n" ${_fourFiles.join(' ')}',
          ),
        ];
      });

      group('when its steps run with each failing file alone,', () {
        late ({int exit, LandStepsRan steps}) ran;

        setUpAll(() async {
          ran = await _ran(worktree, steps, alone: true);
        });

        test(
          'then nothing ran again, and test/d_test.dart is said not run, 3 of 4 passing whole (S473; the ruling on its round 3).',
          () {
            expect(
              [ran.steps.reruns, ran.steps.whole, ran.steps.notWhole],
              [
                isEmpty,
                (passed: 3, listed: 4),
                [(file: 'test/d_test.dart', failing: false)],
              ],
            );
          },
        );

        test(
          'then its tests didn\'t pass, whatever their exit 0 said, and the check failed with 1 (S473; the ruling on its round 3).',
          () {
            expect([ran.steps.passedWhole, ran.exit], [false, 1]);
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose nightly lists test/a_test.dart to test/d_test.dart, and whose tests pass each whole in their report,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _nightlyFakes();
        steps = [
          _tests(
            'nightly',
            'FAKES=$fakes bash $fakes/tests.sh ${_fourFiles.join(' ')}',
            rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"',
            files: 'printf "%s\\n" ${_fourFiles.join(' ')}',
          ),
        ];
      });

      test(
        'when its steps run with each failing file alone, '
        'then all 4 passed whole, so its tests passed and the check passed (S473).',
        () async {
          final ran = await _ran(worktree, steps, alone: true);

          expect(
            [ran.steps.whole, ran.steps.passedWhole, ran.exit],
            [(passed: 4, listed: 4), true, 0],
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose nightly\'s files line fails with exit 3, and whose tests pass test/a_test.dart whole,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _nightlyFakes();
        steps = [
          _tests(
            'nightly',
            'FAKES=$fakes bash $fakes/tests.sh test/a_test.dart',
            rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"',
            files: 'exit 3',
          ),
        ];
      });

      test(
        'when its steps run with each failing file alone, '
        'then none is said whole, as nothing lists them, and the check failed with 1 (S473; the ruling on its round 3).',
        () async {
          final ran = await _ran(worktree, steps, alone: true);

          expect(
            [
              ran.steps.whole,
              ran.steps.noList,
              ran.steps.passedWhole,
              ran.exit,
            ],
            [null, 'their files line failed with exit 3', false, 1],
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose nightly lists test/notes/broken_test.dart, whose tests fail to load a batch of test_batches, as the compiler fails on it, '
    'and whose rerun notes each file it is given and passes it whole,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _nightlyFakes();
        steps = [
          _tests(
            'nightly',
            _batchFailing('test/notes/broken_test.dart'),
            rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"',
            files: 'echo test/notes/broken_test.dart',
          ),
        ];
      });

      group('when its steps run with each failing file alone,', () {
        late ({int exit, LandStepsRan steps}) ran;
        late String order;

        setUpAll(() async {
          ran = await _ran(worktree, steps, alone: true);
          order = await File('$fakes/ran').readAsString();
        });

        test(
          'then test/notes/broken_test.dart ran again by itself, not the batch (S473).',
          () {
            expect(order, 'test/notes/broken_test.dart\n');
          },
        );

        test(
          'then it passed whole alone, so its tests passed (S473).',
          () {
            expect(
              [ran.steps.whole, ran.steps.passedWhole, ran.exit],
              [(passed: 1, listed: 1), true, 0],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose nightly lists test/notes/notes_test.dart, whose tests fail to load a batch of test_batches, as the compiler fails on lib/src/notes.dart, no test file, '
    'and whose rerun notes each file it is given,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _nightlyFakes();
        steps = [
          _tests(
            'nightly',
            _batchFailing('lib/src/notes.dart'),
            rerun: 'FAKES=$fakes bash $fakes/tests.sh "\$@"',
            files: 'echo test/notes/notes_test.dart',
          ),
        ];
      });

      test(
        'when its steps run with each failing file alone, '
        'then nothing ran again, as no failing test\'s file is named, and test/notes/notes_test.dart is said not run (S473).',
        () async {
          final ran = await _ran(worktree, steps, alone: true);

          expect(
            [
              File('$fakes/ran').existsSync(),
              ran.steps.noRerun,
              ran.steps.notWhole,
              ran.exit,
            ],
            [
              false,
              'a failing test\'s file isn\'t named',
              [(file: 'test/notes/notes_test.dart', failing: false)],
              1,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a worktree whose part notes\' tests leave a process in their group that sleeps a minute, then pass, whose files line prints test/a_test.dart, and whose rerun passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            'sleep 60 & echo \$! > $fakes/left; echo "00:01 +1: All tests passed!"',
            rerun: 'exit 0',
            files: 'printf "%s\\n" test/a_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run,', () {
        late int exit;
        late Duration took;
        late bool left;

        setUpAll(() async {
          final clock = Stopwatch()..start();
          exit = (await _ran(worktree, steps)).exit;
          took = clock.elapsed;
          final pid = (await File('$fakes/left').readAsString()).trim();
          // The steps send its group their kill, with no grace here to wait
          // for its end, and it ends as the system takes it down after
          // (L524): a read at once may find it still there.
          await until(() => !runs(pid), what: 'the process left to end');
          left = runs(pid);
        });

        test(
          'then the check passes before that process would have ended, and nothing of the run is left (L438).',
          () {
            expect(
              [exit, took < const Duration(seconds: 60), left],
              [0, true, false],
            );
          },
        );
      });
    },
  );

  group(
    'Given a worktree whose part notes\' tests name a failing test of test/a_test.dart and end at once, their report naming it, whose files line prints it, and whose rerun notes the files it\'s given and passes,',
    () {
      late String worktree;
      late String fakes;
      late List<LandStep> steps;

      setUpAll(() async {
        worktree = await gitRepository(name: 'atlas');
        fakes = await _fakes();
        steps = [
          _tests(
            'notes',
            r'''
cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"count":1,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
JSON
echo "00:01 +0 -1: test/a_test.dart: a test [E]"
exit 1
''',
            rerun: 'printf "%s\\n" "\$@" >> $fakes/given',
            files: 'printf "%s\\n" test/a_test.dart',
          ),
        ];
      });

      group('when the land\'s steps run 30 times, one after another,', () {
        late List<int> exits;
        late String given;

        setUpAll(() async {
          exits = [
            for (var run = 0; run < 30; run++)
              (await _ran(worktree, steps)).exit,
          ];
          given = await File('$fakes/given').readAsString();
        });

        test(
          'then each passes, test/a_test.dart run again each time, as no run\'s end takes the check\'s own notes with it (L438).',
          () {
            expect(
              [exits.toSet(), given],
              [
                {0},
                'test/a_test.dart\n' * 30,
              ],
            );
          },
        );
      });
    },
  );

  test(
    'Given the output of a widget test that failed, Flutter\'s exception block, its expectation in it, written before its failing line, '
    'when its failure is read, then it holds its failing line, the block\'s words up to its stack, and the lines after it, as the guard\'s digest reads them (S469).',
    () {
      const output = '''
00:01 +0: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens
══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══════════════════════════
The following TestFailure was thrown running a test:
Expected: exactly one matching candidate
  Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">
When the exception was thrown, this was the stack:
#0      fail (package:matcher/src/expect/expect.dart:149:31)
00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]
  Test failed. See exception logs above.
  The test description was: the sidebar opens
00:02 +0 -1: Some tests failed.
''';

      final failure = failureIn(output, (
        file: '/tmp/atlas/test/widgets/notes_test.dart',
        name: 'the sidebar opens',
      ));

      expect(failure.split('\n'), [
        '00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]',
        'The following TestFailure was thrown running a test:',
        'Expected: exactly one matching candidate',
        '  Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">',
        '  Test failed. See exception logs above.',
        '  The test description was: the sidebar opens',
      ]);
    },
  );

  test(
    'Given the output of tool/ci/app.sh\'s batches, each line after its batch\'s name: batch_001\'s widget test failing, Flutter\'s exception block written before its failing line, batch_002\'s test failing, its lines between batch_001\'s, and app.sh\'s word on batch_002 after batch_001\'s failing line, '
    'when batch_001\'s test\'s failure is read, then it holds its failing line, the block\'s words up to its stack, and the lines after it, batch_001\'s alone, each without its batch\'s name (S538).',
    () {
      const output = '''
[batch_001] 00:01 +0: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens
[batch_002] 00:01 +0: /tmp/atlas/test/theme/colors_test.dart: the accent reads
[batch_001] ══╡ EXCEPTION CAUGHT BY FLUTTER TEST FRAMEWORK ╞══════════════════════════
[batch_002] 00:01 +0 -1: /tmp/atlas/test/theme/colors_test.dart: the accent reads [E]
[batch_001] The following TestFailure was thrown running a test:
[batch_002]   Expected: 'teal'
[batch_001] Expected: exactly one matching candidate
[batch_002]     Actual: 'grey'
[batch_001]   Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">
[batch_002] 00:02 +0 -1: Some tests failed.
[batch_001] When the exception was thrown, this was the stack:
[batch_001] #0      fail (package:matcher/src/expect/expect.dart:149:31)
[batch_001] 00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]
app.sh: batch_002, 1 files, failed in 2 s
[batch_001]   Test failed. See exception logs above.
[batch_001]   The test description was: the sidebar opens
[batch_001] 00:02 +0 -1: Some tests failed.
''';

      final failure = failureIn(output, (
        file: '/tmp/atlas/test/widgets/notes_test.dart',
        name: 'the sidebar opens',
      ));

      expect(failure.split('\n'), [
        '00:01 +0 -1: /tmp/atlas/test/widgets/notes_test.dart: the sidebar opens [E]',
        'The following TestFailure was thrown running a test:',
        'Expected: exactly one matching candidate',
        '  Actual: _TextWidgetFinder:<Found 0 widgets with text "Notes">',
        '  Test failed. See exception logs above.',
        '  The test description was: the sidebar opens',
      ]);
    },
  );

  group(
    'Given a worktree whose app part\'s tests run through tool/ci/app.sh in 2 processes, on test/app_test.dart, test/licences_test.dart and test/shell/a_test.dart, which pass, test/shell/b_test.dart, which fails its first run once test/shell/c_test.dart runs, and test/shell/c_test.dart and test/theme/d_test.dart, which each run till they\'re ended their first run, noting the INT they take, '
    'and whose rerun is app.sh given their files, whose files line prints the app\'s test files, and a part docs\' check after them,',
    () {
      late AppSuite suite;
      late List<LandStep> steps;

      setUpAll(() async {
        suite = await appSuite({
          'test/app_test.dart': passes,
          'test/licences_test.dart': passes,
          'test/shell/a_test.dart': passes,
          'test/shell/b_test.dart': failsItsFirstRunOnce(
            'test/shell/c_test.dart',
          ),
          'test/shell/c_test.dart': runsTillEndedItsFirstRun,
          'test/theme/d_test.dart': runsTillEndedItsFirstRun,
        });
        steps = [
          _tests(
            'app',
            'tool/ci/app.sh 1 1',
            rerun: 'tool/ci/app.sh 1 1 "\$@"',
            files: suite.filesLine,
          ),
          _check('docs', 'echo docs'),
        ];
      });

      group('when the land\'s steps run, given a second to end on their own,', () {
        late ({int exit, LandStepsRan steps, List<String> said}) ran;
        late List<String> runs;
        late List<String> took;

        setUpAll(() async {
          ran = await _said(
            suite.repository,
            steps,
            grace: 1,
            environment: {...suite.environment, 'RUDDR_TEST_JOBS': '2'},
          );
          runs = suite.runs();
          took = suite.took();
        });

        test(
          'then the land names b\'s failing test, by its file in the app, through its batch\'s line (S538).',
          () {
            expect(
              ran.said,
              contains(
                'failing ${suite.repository}/ruddr_flutter/'
                'test/shell/b_test.dart a test',
              ),
            );
          },
        );

        test(
          'then c took the INT the land\'s stop sent, as app.sh passed it on to its batch (S538).',
          () {
            expect(took, contains('INT test/shell/c_test.dart'));
          },
        );

        test(
          'then b ran again alone, then c and d, the files no run passed whole, as app.sh\'s report says (S538; S487).',
          () {
            expect(
              [runs.length, runs[2], runs.skip(3).toSet()],
              [
                5,
                'test/shell/b_test.dart',
                {'test/shell/c_test.dart', 'test/theme/d_test.dart'},
              ],
            );
          },
        );

        test(
          'then the check goes on to docs\' check and passes (S538; S469).',
          () {
            expect(
              [ran.exit, ran.steps.steps],
              [
                0,
                [
                  (part: 'app', tests: true, exit: 0),
                  (part: 'docs', tests: false, exit: 0),
                ],
              ],
            );
          },
        );
      });
    },
  );
}

/// What a part's tests print of a test that failed, as dart test does.
const _failing = '00:01 +0 -1: test/notes_test.dart: a note [E]';

/// Part [part]'s check, [command].
LandStep _check(String part, String command) => (
  part: part,
  tests: false,
  command: command,
  rerun: null,
  files: null,
  changed: [],
  guard: null,
);

/// Part [part]'s tests, [command], run again by [rerun], its test files
/// printed by [files], when given, each run under [guard] when given.
LandStep _tests(
  String part,
  String command, {
  required String rerun,
  String? files,
  String? guard,
}) => (
  part: part,
  tests: true,
  command: command,
  rerun: rerun,
  files: files,
  changed: [],
  guard: guard,
);

/// How [steps] ran as a land's check in [worktree], as its log says.
Future<LandStepsRan> _run(String worktree, List<LandStep> steps) async =>
    (await _ran(worktree, steps)).steps;

/// How [steps] ran as a land's check in [worktree], [alone] as a
/// nightly's (S473): its exit, and its steps as its log says them; tests
/// stopping at their first failure are ended as soon as their output
/// names it (mechanics only).
Future<({int exit, LandStepsRan steps})> _ran(
  String worktree,
  List<LandStep> steps, {
  bool alone = false,
}) async {
  final ran = await _said(worktree, steps, alone: alone, grace: 0);
  return (exit: ran.exit, steps: ran.steps);
}

/// How [steps] ran as a land's check in [worktree], [alone] as a
/// nightly's: its exit, its steps as its log says them, and each line it
/// said of them, its land's mark left out (L460). Tests stopping at their
/// first failure have [grace] seconds to end on their own, as a land
/// gives them; the kills of the out-of-memory killer are read from
/// [memoryEvents] when given; and the check runs with [environment] over
/// a git of no one's settings (mechanics only).
Future<({int exit, LandStepsRan steps, List<String> said})> _said(
  String worktree,
  List<LandStep> steps, {
  bool alone = false,
  int grace = stopGrace,
  String? memoryEvents,
  Map<String, String> environment = const {},
}) async {
  final ran = await Process.run(
    '/bin/bash',
    [
      '-c',
      landStepsScript(
        'qa',
        steps,
        grace: grace,
        alone: alone,
        memoryEvents: memoryEvents,
      ),
    ],
    workingDirectory: worktree,
    environment: {...scratchGit, ...environment},
  );
  final log = ran.stdout as String;
  final mark = landStepsMark('qa');
  return (
    exit: ran.exitCode,
    steps: LandStepsRan.read(log, 'qa'),
    said: [
      for (final line in const LineSplitter().convert(log))
        if (line.startsWith(mark)) line.substring(mark.length),
    ],
  );
}

/// What a part's tests do as dart test's run ends on an error of its own
/// (L460; S522's land, 12-19): their json report shows test/a_test.dart
/// passing whole, test/b_test.dart's test failing and test/c_test.dart's
/// started, of the three it counts; their output names b's test failing,
/// then dart test's own error; and they end with exit 255.
const _crashing = r'''
cat > "$RUDDR_TESTS_REPORT" << 'JSON'
{"type":"start"}
{"count":3,"type":"allSuites"}
{"suite":{"id":0,"path":"test/a_test.dart"},"type":"suite"}
{"group":{"id":1,"suiteID":0,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":2,"name":"a test","suiteID":0,"groupIDs":[1]},"type":"testStart"}
{"testID":2,"result":"success","hidden":false,"type":"testDone"}
{"suite":{"id":3,"path":"test/b_test.dart"},"type":"suite"}
{"group":{"id":4,"suiteID":3,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":5,"name":"b test","suiteID":3,"groupIDs":[4]},"type":"testStart"}
{"testID":5,"error":"TimeoutException after 0:02:00.000000","type":"error"}
{"testID":5,"result":"error","hidden":false,"type":"testDone"}
{"suite":{"id":6,"path":"test/c_test.dart"},"type":"suite"}
{"group":{"id":7,"suiteID":6,"parentID":null,"name":"","testCount":1},"type":"group"}
{"test":{"id":8,"name":"c test","suiteID":6,"groupIDs":[7]},"type":"testStart"}
JSON
echo "00:01 +1 -1: test/b_test.dart: b test [E]"
echo "  TimeoutException after 0:02:00.000000"
echo "Unhandled exception:"
echo "Bad state: LiveTest.run() may not be called for a closed test."
exit 255
''';

/// A cgroup's memory.events, as the kernel writes it, that counts no kill
/// of the out-of-memory killer (L460).
const _noKill = 'low 0\nhigh 0\nmax 0\noom 0\noom_kill 0\noom_group_kill 0\n';

/// A cgroup's memory.events that counts one kill of the out-of-memory
/// killer (L460).
const _oneKill = 'low 0\nhigh 0\nmax 3\noom 1\noom_kill 1\noom_group_kill 0\n';

/// test/a_test.dart to test/d_test.dart, as a nightly lists them.
const _fourFiles = [
  'test/a_test.dart',
  'test/b_test.dart',
  'test/c_test.dart',
  'test/d_test.dart',
];

/// What a part's tests print of a batch of test_batches that failed to
/// load, as dart test does, the compiler's error on [file] under it, and
/// their exit 1 (S473).
String _batchFailing(String file) => [
  'echo "+0 -1: loading .dart_tool/test_batches/batch_000_test.dart [E]"',
  'echo \'  Failed to load ".dart_tool/test_batches/batch_000_test.dart":\'',
  'echo "  $file:3:31: Error: Method not found: \'undefinedAtlasNote\'."',
  'echo "+0 -1: Some tests failed."',
  'exit 1',
].join('; ');

/// A scratch folder holding tests.sh, a nightly's tests as dart test runs
/// them, to their end (S473; mechanics only): each file given, in turn,
/// noted in the folder's ran as it starts. A file of `BROKEN` fails its
/// test; one of `UNRUN` runs nothing, its report naming none of it, as a
/// runner that stopped before it; any other passes, in the json report at
/// `RUDDR_TESTS_REPORT`, as dart test writes it. It ends with 1 when one
/// failed, else 0.
Future<String> _nightlyFakes() async {
  final folder = await scratchFolder('nightly-fakes');
  await File('$folder/tests.sh').writeAsString(r'''
report=${RUDDR_TESTS_REPORT:-/dev/null}
echo '{"protocolVersion":"0.1.2","type":"start","time":0}' >> "$report"
status=0
id=0
for file in "$@"; do
  [[ " $UNRUN " == *" $file "* ]] && continue
  echo "$file" >> "$FAKES/ran"
  if [[ " $BROKEN " == *" $file "* ]]; then
    echo "00:00 +0 -1: $file: a test [E]"
    status=1
    continue
  fi
  echo "00:00 +1: $file: a test"
  {
    echo "{\"suite\":{\"id\":$id,\"platform\":\"vm\",\"path\":\"$file\"},\"type\":\"suite\",\"time\":0}"
    echo "{\"group\":{\"id\":$((id + 1)),\"suiteID\":$id,\"parentID\":null,\"name\":\"\",\"testCount\":1},\"type\":\"group\",\"time\":0}"
    echo "{\"test\":{\"id\":$((id + 2)),\"name\":\"a test\",\"suiteID\":$id,\"groupIDs\":[$((id + 1))]},\"type\":\"testStart\",\"time\":0}"
    echo "{\"testID\":$((id + 2)),\"result\":\"success\",\"skipped\":false,\"hidden\":false,\"type\":\"testDone\",\"time\":0}"
  } >> "$report"
  id=$((id + 3))
done
exit "$status"
''');
  return folder;
}

/// A files line that prints test/a_test.dart, test/b_test.dart and
/// test/c_test.dart.
const _threeFiles =
    'printf "%s\\n" test/a_test.dart test/b_test.dart test/c_test.dart';

/// [letters]' files, `test/<letter>_test.dart`, a line each, as the fake
/// tests note them.
String _lines(List<String> letters) =>
    [for (final letter in letters) 'test/${letter}_test.dart\n'].join();

/// A scratch folder holding tests.sh, a part's tests as dart test runs
/// them (mechanics only): each file given, in turn, noted in the folder's
/// ran as it starts. A file of `BROKEN` fails its test, and one of
/// `FLAKY` while the folder holds no mark of it, which it leaves; its run
/// then goes on till it's ended, as flutter test's does. Any other passes,
/// and goes into the json report at `RUDDR_TESTS_REPORT`, as dart test
/// writes it, which counts the files given as it starts (allSuites).
Future<String> _fakes() async {
  final folder = (await Directory('/dev/shm').createTemp('fakes.')).path;
  addTearDown(() => Directory(folder).delete(recursive: true));
  await File('$folder/tests.sh').writeAsString(r'''
report=${RUDDR_TESTS_REPORT:-/dev/null}
echo '{"protocolVersion":"0.1.2","type":"start","time":0}' >> "$report"
echo "{\"count\":$#,\"type\":\"allSuites\",\"time\":0}" >> "$report"
id=0
for file in "$@"; do
  echo "$file" >> "$FAKES/ran"
  mark=$FAKES/$(echo "$file" | tr / _).mark
  if [[ " $BROKEN " == *" $file "* ]] ||
      { [[ " $FLAKY " == *" $file "* ]] && [ ! -e "$mark" ]; }; then
    : > "$mark"
    echo "00:00 +0 -1: $file: a test [E]"
    tail -f /dev/null
  fi
  echo "00:00 +1: $file: a test"
  {
    echo "{\"suite\":{\"id\":$id,\"platform\":\"vm\",\"path\":\"$file\"},\"type\":\"suite\",\"time\":0}"
    echo "{\"group\":{\"id\":$((id + 1)),\"suiteID\":$id,\"parentID\":null,\"name\":\"\",\"testCount\":1},\"type\":\"group\",\"time\":0}"
    echo "{\"test\":{\"id\":$((id + 2)),\"name\":\"a test\",\"suiteID\":$id,\"groupIDs\":[$((id + 1))]},\"type\":\"testStart\",\"time\":0}"
    echo "{\"testID\":$((id + 2)),\"result\":\"success\",\"skipped\":false,\"hidden\":false,\"type\":\"testDone\",\"time\":0}"
  } >> "$report"
  id=$((id + 3))
done
''');
  return folder;
}

/// Writes [text] at [path], its folders made (mechanics only).
Future<void> _write(String path, String text) async {
  final file = File(path);
  await file.create(recursive: true);
  await file.writeAsString(text);
}

/// Runs git with [args] in [folder].
Future<void> _git(String folder, List<String> args) async {
  final ran = await Process.run(
    'git',
    args,
    workingDirectory: folder,
    environment: scratchGit,
  );
  if (ran.exitCode != 0) throw StateError('git $args: ${ran.stderr}');
}
