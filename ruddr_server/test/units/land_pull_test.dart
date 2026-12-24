import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/land_gates.dart';
import 'support/land_pulls.dart';
import 'support/stand_in_gh.dart' show StandInGh, StandInPull;

/// A land by pull request (S425; lands.md, A unit's way to projects):
/// `ruddr unit land <unit> --pr` pushes the unit's commit as
/// `unit/<unit>` and opens its pull request to the land's branch at once,
/// whose CI on GitHub stands for its check. It waits in the queue
/// meanwhile, and a red run sends its unit back to its member with the
/// failed jobs' log. At its turn, the first in the queue's order whose CI
/// passed, it's rebased and run again when its branch moved since its run,
/// then merged squashed with its message; then what follows a land
/// follows: its branch moves to the merge, the push, the after-land
/// script and the parts' after-steps, the checkout's index and the unit's
/// item.
void main() {
  withServerpod(
    'A land by pull request',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote as main and light, '
        'and an after-land script and a part server, of server/, whose after-step, each noting what it\'s handed, '
        'and notes.txt changed and staged in its checkout, '
        'and S80, writing server/s80.txt and its changelog entry "- feat: Adds S80.", passed,',
        () {
          late PullLands lands;
          late String before;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    push: [main, light]
    after: sh $scripts/note.sh after
    parts:
      server: { paths: [server/], after: 'sh $scripts/note.sh step' }
''',
              passed: {
                'S80': {
                  'server/s80.txt': 'S80\n',
                  'changelog.d/20261210120000-S80.md': '- feat: Adds S80.\n',
                },
              },
            );
            final repository = lands.pool.repository;
            await File('$repository/notes.txt').writeAsString('first\nmine\n');
            await lands.pool.world.git(repository, ['add', 'notes.txt']);
            before = lands.pool.before;
          });

          group(
            'when you land S80 by pull request with the message "feat: Add S80" and its CI later passes,',
            () {
              late String printed;
              late String head;
              late (String, String) branch;
              late List<String> pullOf;
              late (String, LandPhase) after;
              late List<List<String>> merges;
              late List<String> mainLog;
              late String merge;
              late List<String> remoteTips;
              late Map<String, List<String>> noted;
              late (String, String) index;
              late (UnitStatus, String?) landed;

              setUpAll(() async {
                printed = await lands.land('S80');
                final world = lands.pool.world;
                head = await lands.headOf('unit/S80');
                branch = (
                  await world.git(lands.remote, ['rev-parse', '$head^']),
                  await world.git(lands.remote, [
                    'show',
                    '$head:server/s80.txt',
                  ]),
                );
                final pull = lands.gh.pull(1);
                pullOf = [
                  pull.branch,
                  pull.base,
                  pull.title,
                  pull.body,
                  pull.state,
                ];
                after = (
                  await world.git(lands.pool.repository, ['rev-parse', 'main']),
                  (await lands.pool.landOf('S80')).phase,
                );

                await lands.gh.checksOn(head, {
                  'project': 'pass',
                  'server': 'pass',
                  'checks': 'pass',
                });
                await lands.aMinutePasses();
                final repository = lands.pool.repository;
                merges = lands.gh.callsOf('pr merge');
                mainLog = (await world.git(repository, [
                  'log',
                  '-1',
                  '--format=%s%n%b%n%P',
                  'main',
                ])).split('\n');
                merge = await world.git(repository, ['rev-parse', 'main']);
                remoteTips = [
                  for (final each in ['main', 'light'])
                    await world.git(lands.remote, ['rev-parse', each]),
                ];
                noted = {
                  'after': lands.notedAs('after'),
                  'step': lands.notedAs('step'),
                };
                index = (
                  await world.git(repository, [
                    'diff',
                    '--cached',
                    '--name-only',
                  ]),
                  await world.git(repository, ['show', ':server/s80.txt']),
                );
                final unit = await world.unitOf(
                  lands.pool.coordinator,
                  'S80',
                );
                landed = (unit.status, await lands.landedAs('S80'));
              });

              test(
                'then it prints that S80 lands on main by pull request.',
                () {
                  expect(printed, 'S80 · landing on main by pull request');
                },
              );

              test(
                'then the remote\'s unit/S80 is one commit on main, holding S80\'s file.',
                () {
                  expect(branch, (before, 'S80'));
                },
              );

              test(
                'then its pull request goes from unit/S80 to main, open, titled with the message, its body S80\'s changelog lines.',
                () {
                  expect(pullOf, [
                    'unit/S80',
                    'main',
                    'feat: Add S80',
                    '- feat: Adds S80.',
                    'OPEN',
                  ]);
                },
              );

              test('then main is where it was, and S80\'s land waits.', () {
                expect(after, (before, LandPhase.queued));
              });

              test(
                'then it merged squashed, with S80\'s message and no body, at the head its CI passed on.',
                () {
                  expect(merges, [
                    [
                      'pr',
                      'merge',
                      '1',
                      '--squash',
                      '--subject',
                      'feat: Add S80',
                      '--body',
                      '',
                      '--match-head-commit',
                      head,
                    ],
                  ]);
                },
              );

              test(
                'then main is the merge, with S80\'s message, on main\'s tip before it.',
                () {
                  expect(mainLog, ['feat: Add S80', '', before]);
                },
              );

              test('then main and light on the remote are the merge.', () {
                expect(remoteTips, [merge, merge]);
              });

              test(
                'then the after-land script and server\'s after-step were each handed the merge and S80.',
                () {
                  expect(noted, {
                    'after': ['$merge S80'],
                    'step': ['$merge S80'],
                  });
                },
              );

              test(
                'then the checkout\'s index holds S80\'s file, and its own staged change stays.',
                () {
                  expect(index, ('notes.txt', 'S80'));
                },
              );

              test('then S80 landed as the merge.', () {
                expect(landed, (UnitStatus.landed, merge.substring(0, 7)));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its pull request open,',
        () {
          late PullLands lands;
          late String head;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
          });

          group(
            'when its CI fails in its jobs server and checks of run 41, whose failed log is 250 lines, and a minute passes,',
            () {
              late TeamUnit unit;
              late String findings;
              late String worktree;
              late (String, String) after;

              setUpAll(() async {
                await lands.gh.checksOn(head, {
                  'project': 'pass',
                  'server': 'fail',
                  'checks': 'fail',
                }, run: '41');
                await lands.gh.failedLogOf(
                  '41',
                  [
                    for (var line = 1; line <= 250; line++)
                      'server\tIts tests\tline $line',
                  ].join('\n'),
                );
                await lands.aMinutePasses();
                final world = lands.pool.world;
                unit = await world.unitOf(lands.pool.coordinator, 'S80');
                findings = (await world.units.findingsOf(unit)).last.text!;
                worktree = (await lands.pool.landOf('S80')).worktree!;
                after = (
                  lands.gh.pull(1).state,
                  await world.git(lands.pool.repository, ['rev-parse', 'main']),
                );
              });

              test('then S80 went back to its member.', () {
                expect(unit.status, UnitStatus.fixing);
              });

              test(
                'then its findings say its CI failed on GitHub, with its run, then the server job\'s name and its last 60 lines, as it has no failed test\'s block (S431).',
                () {
                  expect(
                    findings,
                    [
                      'blocker: its CI failed on GitHub (server and checks) on main at '
                          '${lands.pool.before.substring(0, 7)} · its log '
                          'https://github.com/owner/app/actions/runs/41 · its worktree $worktree',
                      'server',
                      for (var line = 191; line <= 250; line++) 'line $line',
                    ].join('\n'),
                  );
                },
              );

              test(
                'then its pull request stays open, and main is where it was.',
                () {
                  expect(after, ('OPEN', lands.pool.before));
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S81, writing server/s81.txt, passed, landed by pull request, '
        'and S80, writing server/s80.txt, passed, landed as before after it, so main moved,',
        () {
          late PullLands lands;
          late String head81;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S81');
            head81 = await lands.headOf('unit/S81');
            await lands.pool.land('S80');
            await lands.pool.untilLanded('S80');
            await lands.pool.world.units.lands;
          });

          group(
            'when S81\'s first CI run passes and later its new one,',
            () {
              late List<String> landed;
              late String main;
              late String again;
              late (String, String, String) rebased;
              late List<List<String>> merges;
              late LandPhase phase;
              late List<String> afterRerun;
              late List<String> rerunMerge;

              setUpAll(() async {
                await lands.gh.checksOn(head81, {'project': 'pass'});
                await lands.aMinutePasses();
                final world = lands.pool.world;
                landed = await lands.pool.landed();
                main = await world.git(lands.pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                again = await lands.headOf('unit/S81');
                rebased = (
                  await world.git(lands.remote, ['rev-parse', '$again^']),
                  await world.git(lands.remote, [
                    'show',
                    '$again:server/s80.txt',
                  ]),
                  await world.git(lands.remote, [
                    'show',
                    '$again:server/s81.txt',
                  ]),
                );
                merges = lands.gh.callsOf('pr merge');
                phase = (await lands.pool.landOf('S81')).phase;

                await lands.gh.checksOn(again, {'project': 'pass'});
                await lands.aMinutePasses();
                afterRerun = await lands.pool.landed();
                rerunMerge = lands.gh.callsOf('pr merge').last;
              });

              test('then main holds S80 alone.', () {
                expect(landed, ['feat: Add S80']);
              });

              test(
                'then S81\'s branch was pushed again on S80\'s commit, holding both files.',
                () {
                  expect(again, isNot(head81));
                  expect(rebased, (main, 'S80', 'S81'));
                },
              );

              test(
                'then S81 runs its CI again, unmerged (lands-prs/p1 A).',
                () {
                  expect(merges, isEmpty);
                  expect(phase, LandPhase.checking);
                },
              );

              test('then main holds S80 and S81, in that order.', () {
                expect(afterRerun, ['feat: Add S80', 'feat: Add S81']);
              });

              test(
                'then S81 merged at the head its new run passed on (lands-prs/p1 A).',
                () {
                  expect(rerunMerge, [
                    'pr',
                    'merge',
                    '1',
                    '--squash',
                    '--subject',
                    'feat: Add S81',
                    '--body',
                    '',
                    '--match-head-commit',
                    again,
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S81, writing server/s81.txt, passed, landed by pull request, its CI passed, '
        'and S80, writing server/s80.txt, passed, landed as before after it, so S81 was pushed again on its commit,',
        () {
          late PullLands lands;
          late String again;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S81');
            await lands.gh.checksOn(await lands.headOf('unit/S81'), {
              'project': 'pass',
            });
            await lands.pool.land('S80');
            await lands.pool.untilLanded('S80');
            await lands.pool.world.units.lands;
            await lands.aMinutePasses();
            again = await lands.headOf('unit/S81');
          });

          group('when its new run fails and a minute passes,', () {
            late TeamUnit unit;
            late List<String> landed;

            setUpAll(() async {
              await lands.gh.checksOn(again, {'project': 'fail'}, run: '42');
              await lands.gh.failedLogOf('42', 'project\tIts check\tfailed');
              await lands.aMinutePasses();
              unit = await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S81',
              );
              landed = await lands.pool.landed();
            });

            test('then S81 went back to its member.', () {
              expect(unit.status, UnitStatus.fixing);
            });

            test('then main holds S80 alone.', () {
              expect(landed, ['feat: Add S80']);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81, each writing server/shared.txt, as "S80" and as "S81", passed, each landed by pull request in that order, '
        'and S80\'s CI passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/shared.txt': 'S80\n'},
                'S81': {'server/shared.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
          });

          group('when a minute passes,', () {
            late List<String> landed;
            late TeamUnit unit;
            late String findings;
            late List<List<String>> opened;

            setUpAll(() async {
              await lands.aMinutePasses();
              final world = lands.pool.world;
              landed = await lands.pool.landed();
              unit = await world.unitOf(lands.pool.coordinator, 'S81');
              findings = (await world.units.findingsOf(unit)).last.text!;
              opened = lands.gh.callsOf('pr create');
            });

            test('then main holds S80 alone.', () {
              expect(landed, ['feat: Add S80']);
            });

            test(
              'then S81 went back to its member, as its patch doesn\'t apply on S80\'s merge.',
              () {
                expect(unit.status, UnitStatus.fixing);
                expect(
                  findings,
                  startsWith('blocker: its patch doesn\'t apply on main'),
                );
              },
            );

            test(
              'then S81\'s pull request never opened, as it waited for S80\'s, which it doesn\'t apply over (S670).',
              () {
                expect(opened, hasLength(1));
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed, each landed by pull request in that order, '
        'and S81 moved first since,',
        () {
          late PullLands lands;
          late List<String> heads;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.land('S81');
            heads = [
              await lands.headOf('unit/S80'),
              await lands.headOf('unit/S81'),
            ];
            await lands.pool.world.units.move(
              lands.pool.coordinator.token,
              'S81',
              first: true,
            );
          });

          group('when both their CI runs pass and a minute passes,', () {
            late List<String> landed;
            late List<String> merges;

            setUpAll(() async {
              await lands.gh.checksOn(heads[0], {'project': 'pass'});
              await lands.gh.checksOn(heads[1], {'project': 'pass'});
              await lands.aMinutePasses();
              landed = await lands.pool.landed();
              merges = [
                for (final merge in lands.gh.callsOf('pr merge')) merge.last,
              ];
            });

            test(
              'then S80 merged first still, as S81 is made over it, and S81 right after it (S670).',
              () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              },
            );

            test('then each merged at the head its one run passed on.', () {
              expect(merges, heads);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with a part app, of app/, whose check waits at a gate of its own, '
        'and S80, writing app/s80.txt, passed, landed by pull request, its CI running, '
        'and S81, writing app/s81.txt, passed, landed after it as before, its check at its gate,',
        () {
          late PullLands lands;
          late String head80;
          late GatedCheck check;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) => _withAppGate(scripts),
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            head80 = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head80, {'project': 'running'});
            await lands.pool.land('S81');
            check = (await untilGated(lands.pool.scripts, 1)).single;
          });

          group(
            'when S81\'s check passes, followed by S80\'s first and rebased CI runs,',
            () {
              late List<String> landed;
              late String again;
              late LandPhase phase;
              late List<String> afterRerun;

              setUpAll(() async {
                await sayAt(check, 'pass');
                await lands.pool.untilLanded('S81');
                await lands.pool.world.units.lands;
                await lands.gh.checksOn(head80, {'project': 'pass'});
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                again = await lands.headOf('unit/S80');
                phase = (await lands.pool.landOf('S80')).phase;

                await lands.gh.checksOn(again, {'project': 'pass'});
                await lands.aMinutePasses();
                afterRerun = await lands.pool.landed();
              });

              test('then main holds S81 alone, as it passed first.', () {
                expect(landed, ['feat: Add S81']);
              });

              test(
                'then S80 was pushed again on S81\'s commit, which touches its part app, and runs its CI again (S620).',
                () {
                  expect(again, isNot(head80));
                  expect(phase, LandPhase.checking);
                },
              );

              test('then main holds S81 and S80, in that order.', () {
                expect(afterRerun, ['feat: Add S81', 'feat: Add S80']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with a part app, of app/, whose check waits at a gate of its own, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI running, '
        'and S81, writing app/s81.txt, passed, landed after it as before, its check at its gate,',
        () {
          late PullLands lands;
          late String head80;
          late GatedCheck check;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) => _withAppGate(scripts),
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            head80 = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head80, {'project': 'running'});
            await lands.pool.land('S81');
            check = (await untilGated(lands.pool.scripts, 1)).single;
          });

          group(
            'when S80\'s CI passes and a minute passes, and after it S81\'s check passes,',
            () {
              late List<String> merged;
              late List<String> landed;

              setUpAll(() async {
                await lands.gh.checksOn(head80, {'project': 'pass'});
                // S81's check waits at its gate meanwhile.
                lands.aMinuteTicks();
                await lands.pool.untilLanded('S80');
                merged = await lands.pool.landed();
                await sayAt(check, 'pass');
                await lands.pool.untilLanded('S81');
                await lands.pool.world.units.lands;
                landed = await lands.pool.landed();
              });

              test(
                'then S80 merged while S81\'s check ran, as its CI passed first.',
                () {
                  expect(merged, ['feat: Add S80']);
                },
              );

              test('then main holds S80 and S81, in that order.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and notes.txt changed and staged in its checkout,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: const {},
            );
            final repository = lands.pool.repository;
            await File('$repository/notes.txt').writeAsString('first\nnoted\n');
            await lands.pool.world.git(repository, ['add', 'notes.txt']);
          });

          group(
            'when you commit it by pull request with the message "docs: Note it" and its CI later passes,',
            () {
              late String printed;
              late StandInPull pull;
              late String noted;
              late List<String> landed;
              late String staged;

              setUpAll(() async {
                printed = await lands.pool.world.units.commit(
                  lands.pool.coordinator.token,
                  message: 'docs: Note it',
                  pr: true,
                );
                await lands.pool.world.units.lands;
                pull = lands.gh.pull(1);
                noted = await lands.pool.world.git(lands.remote, [
                  'show',
                  '${pull.branch}:notes.txt',
                ]);

                await lands.gh.checksOn(await lands.headOf(pull.branch), {
                  'project': 'pass',
                });
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
                staged = await lands.pool.world.git(lands.pool.repository, [
                  'diff',
                  '--cached',
                  '--name-only',
                ]);
              });

              test(
                'then it prints that your commit lands on main by pull request.',
                () {
                  expect(
                    printed,
                    'your commit · landing on main by pull request',
                  );
                },
              );

              test(
                'then its pull request goes from a commit/ branch of its own to main, titled with its message, holding your note.',
                () {
                  expect(pull.branch, startsWith('commit/'));
                  expect(
                    (pull.base, pull.title, pull.state, noted),
                    ('main', 'docs: Note it', 'OPEN', 'first\nnoted'),
                  );
                },
              );

              test('then main is its merge, with its message.', () {
                expect(landed, ['docs: Note it']);
              });

              test('then nothing stays staged.', () {
                expect(staged, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and notes.txt changed and staged in its checkout, committed by pull request with the message "docs: Note it",',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: const {},
            );
            final repository = lands.pool.repository;
            await File('$repository/notes.txt').writeAsString('first\nnoted\n');
            await lands.pool.world.git(repository, ['add', 'notes.txt']);
            await lands.pool.world.units.commit(
              lands.pool.coordinator.token,
              message: 'docs: Note it',
              pr: true,
            );
            await lands.pool.world.units.lands;
          });

          group('when its CI fails in its job project and a minute passes,', () {
            late List<String> wakes;
            late List<List<String>> closes;
            late String state;

            setUpAll(() async {
              await lands.gh.checksOn(
                await lands.headOf(lands.gh.pull(1).branch),
                {
                  'project': 'fail',
                },
                run: '43',
              );
              await lands.gh.failedLogOf('43', 'project\tIts check\tfailed');
              await lands.aMinutePasses();
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              closes = lands.gh.callsOf('pr close');
              state = lands.gh.pull(1).state;
            });

            test(
              'then you were woken: your commit didn\'t land, as its CI failed, its files staged still.',
              () {
                expect(
                  wakes.last,
                  allOf(
                    startsWith(
                      'your commit "docs: Note it" not landed: its CI failed on GitHub (project), so nothing was committed',
                    ),
                    contains('its files stay staged'),
                  ),
                );
              },
            );

            test(
              'then its pull request was closed, with nothing said on it.',
              () {
                expect(closes, [
                  ['pr', 'close', '1'],
                ]);
                expect(state, 'CLOSED');
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its pull request open,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
          });

          group('when GitHub cancels its CI run and a minute passes,', () {
            late LandPhase phase;
            late TeamUnit unit;
            late List<String> wakes;
            late String state;

            setUpAll(() async {
              await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                'project': 'pass',
                'server': 'cancel',
              }, run: '44');
              await lands.aMinutePasses();
              phase = (await lands.pool.landOf('S80')).phase;
              unit = await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              );
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              state = lands.gh.pull(1).state;
            });

            test('then its land failed, and S80 is still passed.', () {
              expect(
                (phase, unit.status),
                (LandPhase.failed, UnitStatus.passed),
              );
            });

            test('then you were woken with its run.', () {
              expect(
                wakes.last,
                'unit S80 not landed: GitHub cancelled its CI run (server) · '
                'its run https://github.com/owner/app/actions/runs/44 · '
                'ruddr unit findings S80 gives it back',
              );
            });

            test('then its pull request stays open.', () {
              expect(state, 'OPEN');
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its pull request open,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
          });

          group(
            'when its run 53 fails, its job server 1 of 4 cancelled as past its time, leaving no log, and checks failed after it, and a minute passes,',
            () {
              late TeamUnit unit;
              late String findings;
              late String worktree;

              setUpAll(() async {
                await lands.gh.checksOn(
                  await lands.headOf('unit/S80'),
                  {
                    'project': 'pass',
                    'server 1 of 4': 'cancel',
                    'checks': 'fail',
                  },
                  run: '53',
                  conclusion: 'failure',
                );
                await lands.gh.failedLogOf(
                  '53',
                  StandInGh.logLine(
                    'checks',
                    'Every job that ran passed',
                    'A job failed or was cancelled.',
                    first: true,
                  ),
                );
                await lands.aMinutePasses();
                final world = lands.pool.world;
                unit = await world.unitOf(lands.pool.coordinator, 'S80');
                findings = (await world.units.findingsOf(unit)).last.text!;
                worktree = (await lands.pool.landOf('S80')).worktree!;
              });

              test('then S80 went back to its member.', () {
                expect(unit.status, UnitStatus.fixing);
              });

              test(
                'then its findings say its CI failed on GitHub, with its run, then that server 1 of 4 was cancelled (S431).',
                () {
                  expect(
                    findings,
                    [
                      'blocker: its CI failed on GitHub (server 1 of 4 and checks) on main at '
                          '${lands.pool.before.substring(0, 7)} · its log '
                          'https://github.com/owner/app/actions/runs/53 · its worktree $worktree',
                      'server 1 of 4 · cancelled',
                    ].join('\n'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its pull request open,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
          });

          group(
            'when GitHub cancels its run 54 whole, its job server 1 of 4 cancelled and checks failed after it, and a minute passes,',
            () {
              late LandPhase phase;
              late TeamUnit unit;
              late List<String> wakes;

              setUpAll(() async {
                await lands.gh.checksOn(
                  await lands.headOf('unit/S80'),
                  {
                    'project': 'pass',
                    'server 1 of 4': 'cancel',
                    'checks': 'fail',
                  },
                  run: '54',
                  conclusion: 'cancelled',
                );
                await lands.aMinutePasses();
                phase = (await lands.pool.landOf('S80')).phase;
                unit = await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S80',
                );
                wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              });

              test('then its land failed, and S80 is still passed.', () {
                expect(
                  (phase, unit.status),
                  (LandPhase.failed, UnitStatus.passed),
                );
              });

              test(
                'then you were woken that GitHub cancelled its run, naming server 1 of 4 (S431).',
                () {
                  expect(
                    wakes.last,
                    'unit S80 not landed: GitHub cancelled its CI run (server 1 of 4) · '
                    'its run https://github.com/owner/app/actions/runs/54 · '
                    'ruddr unit findings S80 gives it back',
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, its units\' clock at 10:00, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI queued, not started,',
        () {
          late PullLands lands;
          var clock = DateTime.utc(2026, 12, 10, 10);

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
              now: () => clock,
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'queued',
            });
          });

          group(
            'when the clock reaches 10:10 and two minutes pass, one after the other,',
            () {
              late List<String> wakes;
              late LandPhase phase;

              setUpAll(() async {
                clock = DateTime.utc(2026, 12, 10, 10, 10);
                await lands.aMinutePasses();
                await lands.aMinutePasses();
                wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
                phase = (await lands.pool.landOf('S80')).phase;
              });

              test('then you were woken once, as its CI didn\'t start.', () {
                expect(wakes.where((line) => line.contains('its CI')), [
                  'unit S80 waits for its CI on GitHub, which didn\'t start within 10 minutes of its push · '
                      'its pull request https://github.com/owner/app/pull/1',
                ]);
              });

              test('then its land still waits.', () {
                expect(phase, LandPhase.queued);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, the first job of its CI passed, and GitHub listing none of the others yet,',
        () {
          late PullLands lands;
          late String head;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head, {'project': 'pass'}, ended: false);
          });

          test(
            'when a minute passes, '
            'then S80 isn\'t merged, as its CI goes on (S692).',
            () async {
              await lands.aMinutePasses();

              expect(lands.gh.callsOf('pr merge'), isEmpty);
              expect(lands.gh.pull(1).state, 'OPEN');
            },
          );

          test(
            'when a minute passes, its server job fails, and another minute passes, '
            'then S80 isn\'t landed (S692).',
            () async {
              await lands.aMinutePasses();
              await lands.gh.checksOn(head, {
                'project': 'pass',
                'server': 'fail',
              });
              await lands.gh.failedLogOf('7', 'server\tIts tests\tExpected: 1');
              await lands.aMinutePasses();

              final unit = await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              );
              expect(lands.gh.callsOf('pr merge'), isEmpty);
              expect(unit.status, isNot(UnitStatus.landed));
            },
          );

          test(
            'when a minute passes, GitHub cancels the run before it lists another job, and another minute passes, '
            'then S80 isn\'t landed, and you\'re told GitHub cancelled its CI run (S692).',
            () async {
              await lands.aMinutePasses();
              await lands.gh.checksOn(head, {
                'project': 'pass',
              }, conclusion: 'cancelled');
              await lands.aMinutePasses();

              expect(lands.gh.callsOf('pr merge'), isEmpty);
              expect(
                await lands.pool.world.wakesOf(lands.pool.coordinator),
                contains(
                  startsWith(
                    'unit S80 not landed: GitHub cancelled its CI run · '
                    'its run https://github.com/owner/app/actions/runs/7',
                  ),
                ),
              );
            },
          );

          test(
            'when a minute passes, its server job passes, and another minute passes, '
            'then S80 lands (S692).',
            () async {
              await lands.aMinutePasses();
              await lands.gh.checksOn(head, {
                'project': 'pass',
                'server': 'pass',
              });
              await lands.aMinutePasses();

              expect(await lands.pool.landed(), ['feat: Add S80']);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, and preview, another app\'s check, of no run, under way,',
        () {
          late PullLands lands;
          late String head;

          setUp(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(
              head,
              {'project': 'pass'},
              statuses: {'preview': 'running'},
            );
          });

          test(
            'when a minute passes, '
            'then S80 isn\'t merged, as that check goes on.',
            () async {
              await lands.aMinutePasses();

              expect(lands.gh.callsOf('pr merge'), isEmpty);
            },
          );

          test(
            'when that check passes, and a minute passes, '
            'then S80 lands.',
            () async {
              await lands.gh.checksOn(
                head,
                {'project': 'pass'},
                statuses: {'preview': 'pass'},
              );
              await lands.aMinutePasses();

              expect(await lands.pool.landed(), ['feat: Add S80']);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI running,',
        () {
          late PullLands lands;
          late String head;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head, {'project': 'running'});
          });

          group(
            'when you take S80 out of the queue and land it again after its CI passes,',
            () {
              late String stateAfterRemoval;
              late List<List<String>> closes;
              late List<List<String>> creates;
              late List<String> merge;
              late List<String> landed;

              setUpAll(() async {
                await lands.pool.world.units.move(
                  lands.pool.coordinator.token,
                  'S80',
                  out: true,
                );
                stateAfterRemoval = lands.gh.pull(1).state;
                closes = lands.gh.callsOf('pr close');

                await lands.gh.checksOn(head, {'project': 'pass'});
                await lands.land('S80');
                await lands.aMinutePasses();
                creates = lands.gh.callsOf('pr create');
                merge = lands.gh.callsOf('pr merge').single;
                landed = await lands.pool.landed();
              });

              test('then taking it out left its pull request open.', () {
                expect(stateAfterRemoval, 'OPEN');
                expect(closes, isEmpty);
              });

              test('then it reused its pull request, opening none.', () {
                expect(creates, hasLength(1));
              });

              test(
                'then it merged at its first head, its run kept, pushing nothing new.',
                () {
                  expect(merge.last, head);
                },
              );

              test('then main holds S80.', () {
                expect(landed, ['feat: Add S80']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its pull request open,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
          });

          test(
            'when you drop S80, then its pull request is closed, with nothing said on it.',
            () async {
              await lands.pool.world.units.drop(
                lands.pool.coordinator.token,
                'S80',
              );

              expect(lands.gh.callsOf('pr close'), [
                ['pr', 'close', '1'],
              ]);
              expect(lands.gh.pull(1).state, 'CLOSED');
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main by pull request, prs: true, pushed to its remote, '
        'and S80, writing server/s80.txt, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => '$_onMain    prs: true\n',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
          });

          test(
            'when you land S80 alone, with no --pr, then it lands by pull request.',
            () async {
              final printed = await lands.pool.land('S80');
              await lands.pool.world.units.lands;

              expect(
                (printed, lands.gh.pull(1).branch),
                ('S80 · landing on main by pull request', 'unit/S80'),
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main by pull request, prs: true, pushed to its remote, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => '$_onMain    prs: true\n',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
          });

          test(
            'when you land S80 and S81 together with --pr, then it\'s refused as without --pr, naming S80 to land first, as each unit goes by a pull request of its own (go-to-market/p2 A).',
            () async {
              final refused = lands.pool.world.units.land(
                lands.pool.coordinator.token,
                ['S80', 'S81'],
                message: 'feat: Add S80\nfeat: Add S81',
                pr: true,
              );

              await expectLater(
                refused,
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    'S80 and S81 land by pull request, as prs: true says, a '
                        'unit at a time: land S80 first',
                  ),
                ),
              );
            },
          );

          group('when you land S80 and S81 together, with no --pr,', () {
            late Object? refusal;
            late List<String> landed;
            late List<(String, bool)> queue;
            late List<List<String>> calls;
            late List<UnitStatus> statuses;

            setUpAll(() async {
              refusal = await lands.pool.world.units
                  .land(
                    lands.pool.coordinator.token,
                    ['S80', 'S81'],
                    message: 'feat: Add S80\nfeat: Add S81',
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);
              await lands.pool.world.units.lands;
              landed = await lands.pool.landed();
              queue = lands.pool.queue();
              calls = lands.gh.calls;
              statuses = [
                for (final name in ['S80', 'S81'])
                  (await lands.pool.world.unitOf(
                    lands.pool.coordinator,
                    name,
                  )).status,
              ];
            });

            test(
              'then it\'s refused, naming S80 to land first, as each unit goes by a pull request of its own (go-to-market/p2 A).',
              () {
                expect(
                  (refusal as AgentException?)?.message,
                  'S80 and S81 land by pull request, as prs: true says, a unit '
                  'at a time: land S80 first',
                );
              },
            );

            test(
              'then nothing is queued, committed or opened, and both stay passed.',
              () {
                expect(landed, isEmpty);
                expect(queue, isEmpty);
                expect(calls, isEmpty);
                expect(statuses, [UnitStatus.passed, UnitStatus.passed]);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and the server set to stop before its first write once its pull request merged,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            await lands.pool.world.restartStoppingBefore(
              () async => lands.gh.callsOf('pr merge').isNotEmpty,
            );
          });

          group(
            'when a minute passes, the server stops there, and it starts again,',
            () {
              late List<List<String>> merges;
              late List<String> landed;
              late UnitStatus status;

              setUpAll(() async {
                await lands.aMinutePasses();
                await lands.pool.world.restart();
                await lands.pool.world.units.lands;
                merges = lands.gh.callsOf('pr merge');
                landed = await lands.pool.landed();
                status = (await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S80',
                )).status;
              });

              test('then it merged once.', () {
                expect(merges, hasLength(1));
              });

              test('then main follows its merge, and S80 landed.', () {
                expect(landed, ['feat: Add S80']);
                expect(status, UnitStatus.landed);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, with a part app, of app/, whose check waits at a gate of its own, and a part server, of server/, whose check passes, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and S79, writing server/s79.txt, passed, landed as before after it, so main moved, '
        'and a minute passed since, so S80 runs its CI again at its turn, '
        'and S81, writing app/s81.txt and server/s81.txt, passed, landed as before,',
        () {
          late PullLands lands;
          late GatedCheck check;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '${_withAppGate(scripts)}'
                  '      server: { paths: [server/], check: \'true\' }\n',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n', 'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            await lands.pool.land('S79');
            await lands.pool.untilLanded('S79');
            await lands.pool.world.units.lands;
            await lands.aMinutePasses();
            await lands.pool.land('S81');
            check = (await untilGated(lands.pool.scripts, 1)).single;
          });

          group(
            'when S81\'s check passes and later S80\'s new CI run passes,',
            () {
              late List<String> landed;
              late LandPhase phase;
              late List<String> afterRerun;

              setUpAll(() async {
                await sayAt(check, 'pass');
                await lands.pool.untilPhase('S81', LandPhase.committing);
                await lands.pool.world.units.lands;
                landed = await lands.pool.landed();
                phase = (await lands.pool.landOf('S81')).phase;

                await lands.gh.checksOn(await lands.headOf('unit/S80'), {
                  'project': 'pass',
                });
                await lands.aMinutePasses();
                await lands.pool.untilLanded('S81');
                await lands.pool.world.units.lands;
                afterRerun = await lands.pool.landed();
              });

              test(
                'then S81 waits to commit, as S80\'s turn came first and S81\'s commit touches its part server (S620).',
                () {
                  expect(landed, ['feat: Add S79']);
                  expect(phase, LandPhase.committing);
                },
              );

              test('then main holds S79, S80 and S81, in that order.', () {
                expect(afterRerun, [
                  'feat: Add S79',
                  'feat: Add S80',
                  'feat: Add S81',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S81, writing server/s81.txt, passed, landed by pull request, its CI passed, '
        'and S80, writing server/s80.txt, passed, landed as before after it, so S81 was pushed again on its commit, '
        'and GitHub showing S81 at its first head yet,',
        () {
          late PullLands lands;
          late String again;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await lands.land('S81');
            final first = await lands.headOf('unit/S81');
            await lands.gh.checksOn(first, {'project': 'pass'});
            await lands.pool.land('S80');
            await lands.pool.untilLanded('S80');
            await lands.pool.world.units.lands;
            await lands.aMinutePasses();
            again = await lands.headOf('unit/S81');
            await lands.gh.showsAt(1, first);
          });

          group(
            'when Ruddr polls before and after GitHub reports a passing run for its new head,',
            () {
              late List<List<String>> merges;
              late LandPhase phase;
              late List<String> landed;

              setUpAll(() async {
                await lands.aMinutePasses();
                merges = lands.gh.callsOf('pr merge');
                phase = (await lands.pool.landOf('S81')).phase;

                await lands.gh.catchesUp(1);
                await lands.gh.checksOn(again, {'project': 'pass'});
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
              });

              test(
                'then S81 still runs its CI again, unmerged, its first head\'s run never read as its own.',
                () {
                  expect((merges.length, phase), (0, LandPhase.checking));
                },
              );

              test('then main holds S80 and S81, in that order.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, its units\' clock at 10:00, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI running,',
        () {
          late PullLands lands;
          var clock = DateTime.utc(2026, 12, 10, 10);

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
              now: () => clock,
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'running',
            });
          });

          test(
            'when the clock reaches 10:10 and a minute passes, then you weren\'t woken for its CI, as it started.',
            () async {
              clock = DateTime.utc(2026, 12, 10, 10, 10);
              await lands.aMinutePasses();

              expect(
                (await lands.pool.world.wakesOf(
                  lands.pool.coordinator,
                )).where((line) => line.contains('its CI')),
                isEmpty,
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, each gh call killed once 2 s passed, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and GitHub\'s merges stalling,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
              ghWait: const Duration(seconds: 2),
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            await lands.gh.mergesHang();
          });

          group('when a minute passes,', () {
            late List<String> wakes;
            late List<String> landed;
            late UnitStatus status;

            setUpAll(() async {
              lands.aMinuteTicks();
              // Its merge's 2 s pass once it's asked, by the units' timers
              // the test holds, however long its steps take (S451).
              await until(
                () => lands.gh.callsOf('pr merge').isNotEmpty,
                what: 'S80\'s merge asked',
              );
              await until(
                () => lands.timers.running.contains(const Duration(seconds: 2)),
                what: 'S80\'s merge timed',
              );
              lands.timers.fireFor(const Duration(seconds: 2));
              await lands.pool.world.units.lands;
              await lands.pool.world.units.steps;
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              landed = await lands.pool.landed();
              status = (await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              )).status;
            });

            test(
              'then you were woken: its merge was given up after 2 s, so nothing merged.',
              () {
                expect(
                  wakes.last,
                  'unit S80 not landed: its pull request #1 didn\'t merge: '
                  'gh pr merge didn\'t answer within 2 s · '
                  'ruddr unit findings S80 gives it back',
                );
              },
            );

            test('then main is where it was, and S80 is still passed.', () {
              expect(landed, isEmpty);
              expect(status, UnitStatus.passed);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with no push, '
        'and S79 and S80, writing server/s79.txt and server/s80.txt, passed, '
        'and S79 landed as before, so main moved here and not on its remote,',
        () {
          late PullLands lands;
          late String remoteBefore;
          late String here;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => 'projects:\n  app:\n    branch: main\n',
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            remoteBefore = await lands.headOf('main');
            await lands.pool.land('S79');
            await lands.pool.world.units.lands;
            here = await lands.pool.world.git(lands.pool.repository, [
              'rev-parse',
              'main',
            ]);
          });

          group('when you land S80 by pull request,', () {
            late LandPhase phase;
            late List<String> wakes;
            late List<List<String>> creates;
            late String remoteAfter;

            setUpAll(() async {
              await lands.land('S80');
              phase = (await lands.pool.landOf('S80')).phase;
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              creates = lands.gh.callsOf('pr create');
              remoteAfter = await lands.headOf('main');
            });

            test(
              'then its land failed, opening no pull request, as main here isn\'t main on its remote.',
              () {
                expect(phase, LandPhase.failed);
                expect(creates, isEmpty);
              },
            );

            test('then you were woken with where each main is.', () {
              expect(
                wakes.last,
                'unit S80 not landed: main is at ${here.substring(0, 7)} here, '
                'and at ${remoteBefore.substring(0, 7)} on its remote, so a pull '
                'request on it would carry what main there hasn\'t: push main, '
                'or land without --pr · ruddr unit findings S80 gives it back',
              );
            });

            test('then the remote\'s main is where it was.', () {
              expect(remoteAfter, remoteBefore);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and GitHub unreachable for its first read once it merged,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            await lands.gh.readFailsOnceMerged();
          });

          group('when two minutes pass, one after the other,', () {
            late (LandPhase, String) first;
            late List<List<String>> merges;
            late String here;
            late String remote;
            late UnitStatus status;

            setUpAll(() async {
              await lands.aMinutePasses();
              first = (
                (await lands.pool.landOf('S80')).phase,
                await lands.pool.world.git(lands.pool.repository, [
                  'rev-parse',
                  'main',
                ]),
              );
              await lands.aMinutePasses();
              merges = lands.gh.callsOf('pr merge');
              here = await lands.pool.world.git(lands.pool.repository, [
                'rev-parse',
                'main',
              ]);
              remote = await lands.headOf('main');
              status = (await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              )).status;
            });

            test(
              'then after the first, its land waited to read its merge again, main here where it was.',
              () {
                expect(first, (LandPhase.committing, lands.pool.before));
              },
            );

            test('then it merged once.', () {
              expect(merges, hasLength(1));
            });

            test('then main here follows its merge, and S80 landed.', () {
              expect(here, remote);
              expect(status, UnitStatus.landed);
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, '
        'and its CI failing in server 1 of 4 while server 2 of 4 still runs, run 45,',
        () {
          late PullLands lands;
          late String head;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head, {
              'server 1 of 4': 'fail',
              'server 2 of 4': 'running',
            }, run: '45');
          });

          group(
            'when a minute passes, and the run ends with its failed log "Expected 3 widgets, found 2.", and another minute passes,',
            () {
              late UnitStatus first;
              late UnitStatus status;
              late String findings;

              setUpAll(() async {
                await lands.aMinutePasses();
                first = (await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S80',
                )).status;
                await lands.gh.checksOn(head, {
                  'server 1 of 4': 'fail',
                  'server 2 of 4': 'pass',
                  'checks': 'fail',
                }, run: '45');
                await lands.gh.failedLogOf(
                  '45',
                  'server 1 of 4\tIts tests\tExpected 3 widgets, found 2.',
                );
                await lands.aMinutePasses();
                final unit = await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S80',
                );
                status = unit.status;
                findings = (await lands.pool.world.units.findingsOf(
                  unit,
                )).last.text!;
              });

              test(
                'then after the first, S80 was still passed, its run still running.',
                () {
                  expect(first, UnitStatus.passed);
                },
              );

              test(
                'then S80 went back to its member, its findings ending with the failed log.',
                () {
                  expect(status, UnitStatus.fixing);
                  expect(
                    findings,
                    endsWith('\nserver 1 of 4\nExpected 3 widgets, found 2.'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, never landed by pull request, '
        'and someone else\'s pull request open from unit/S80 to another branch,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.gh.openedByOthers(
              lands.pool.repository,
              branch: 'unit/S80',
              base: 'another-branch',
            );
          });

          test(
            'when you drop S80, then that pull request stays open, as none of S80\'s lands opened it.',
            () async {
              await lands.pool.world.units.drop(
                lands.pool.coordinator.token,
                'S80',
              );

              expect(lands.gh.pull(1).state, 'OPEN');
              expect(lands.gh.callsOf('pr close'), isEmpty);
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, '
        'and someone else\'s pull request open from unit/S80 to main,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.gh.openedByOthers(
              lands.pool.repository,
              branch: 'unit/S80',
              base: 'main',
            );
          });

          group('when you land S80 by pull request,', () {
            late LandPhase phase;
            late List<String> wakes;
            late List<String> branches;

            setUpAll(() async {
              await lands.land('S80');
              phase = (await lands.pool.landOf('S80')).phase;
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
              branches = (await lands.pool.world.git(lands.remote, [
                'for-each-ref',
                '--format=%(refname:short)',
                'refs/heads/',
              ])).split('\n');
            });

            test(
              'then its land failed, its branch never pushed over that pull request\'s.',
              () {
                expect(phase, LandPhase.failed);
                expect(branches, ['main']);
              },
            );

            test('then you were woken with whose pull request it is.', () {
              expect(
                wakes.last,
                'unit S80 not landed: its branch unit/S80 has pull request #1 '
                'open, not one a land of S80 opened, so it wasn\'t pushed '
                'over: close that one, or land without --pr · ruddr unit '
                'findings S80 gives it back',
              );
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, '
        'and its CI failed in a flaky job, so it went back to its member, '
        'and its member handed in the same patch, passed again in round 2, a second or more after its branch\'s commit,',
        () {
          late PullLands lands;
          late String first;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            final world = lands.pool.world;
            await lands.land('S80');
            first = await lands.headOf('unit/S80');
            await lands.gh.checksOn(first, {'project': 'fail'}, run: '46');
            await lands.gh.failedLogOf('46', 'project\tIts check\tflaked');
            await lands.aMinutePasses();
            final unit = await world.unitOf(lands.pool.coordinator, 'S80');
            await world.watchWith(lands.pool.implementer, 'unit S80 findings');
            await world.units.done(
              lands.pool.implementer.token,
              'S80',
              world.units.patchOf(unit, 1),
              '',
            );
            await world.endTurn(lands.pool.implementer);
            await world.watchWith(
              lands.pool.reviewer,
              'unit S80 to review, round 2',
            );
            await world.units.pass(lands.pool.reviewer.token, 'S80');
            await world.endTurn(lands.pool.reviewer);
            await lands.pastTheSecondOf('unit/S80');
          });

          group('when you land S80 by pull request again,', () {
            late String again;
            late (String, String) base;
            late List<List<String>> creates;

            setUpAll(() async {
              await lands.land('S80');
              again = await lands.headOf('unit/S80');
              base = (
                await lands.pool.world.git(lands.remote, [
                  'rev-parse',
                  '$first^',
                ]),
                await lands.pool.world.git(lands.remote, [
                  'rev-parse',
                  '$again^',
                ]),
              );
              creates = lands.gh.callsOf('pr create');
            });

            test(
              'then its branch was pushed again, a new head on the same tip, so its CI runs again.',
              () {
                expect(again, isNot(first));
                expect(base.$2, base.$1);
              },
            );

            test('then it reused its pull request, opening none.', () {
              expect(creates, hasLength(1));
            });
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, each gh call killed once 10 s passed, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI passed, '
        'and GitHub\'s merges stalling,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
              ghWait: const Duration(seconds: 10),
            );
            await lands.land('S80');
            await lands.gh.checksOn(await lands.headOf('unit/S80'), {
              'project': 'pass',
            });
            await lands.gh.mergesHang();
          });

          test(
            'when a minute passes and you drop S80 while its merge is asked, then the drop is refused, as it may merge still.',
            () async {
              lands.aMinuteTicks();
              // Its start is written before GitHub is asked.
              await until(
                () => lands.gh.callsOf('pr merge').isNotEmpty,
                what: 'S80\'s merge asked',
              );
              final dropping = lands.pool.world.units.drop(
                lands.pool.coordinator.token,
                'S80',
              );

              await expectLater(
                dropping,
                throwsA(
                  isA<AgentException>().having(
                    (error) => error.message,
                    'message',
                    'S80 merges on GitHub now: drop it once its land ends',
                  ),
                ),
              );
              // Its merge's 10 s pass only now, by the units' timers the
              // test holds, however long the drop took (S451); then its
              // land ends.
              await until(
                () =>
                    lands.timers.running.contains(const Duration(seconds: 10)),
                what: 'S80\'s merge timed',
              );
              lands.timers.fireFor(const Duration(seconds: 10));
              await lands.pool.world.units.lands;
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI running, '
        'and S80 taken out of the queue, '
        'and its run 47 then failed in its job project, its failed log "A server assertion failed.",',
        () {
          late PullLands lands;
          late String head;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head, {'project': 'running'}, run: '47');
            await lands.pool.world.units.move(
              lands.pool.coordinator.token,
              'S80',
              out: true,
            );
            await lands.gh.checksOn(head, {'project': 'fail'}, run: '47');
            await lands.gh.failedLogOf(
              '47',
              'project\tIts check\tA server assertion failed.',
            );
          });

          group(
            'when you land S80 by pull request again and a minute passes,',
            () {
              late String again;
              late UnitStatus status;
              late String findings;

              setUpAll(() async {
                await lands.land('S80');
                await lands.aMinutePasses();
                again = await lands.headOf('unit/S80');
                final unit = await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S80',
                );
                status = unit.status;
                findings = (await lands.pool.world.units.findingsOf(
                  unit,
                )).last.text!;
              });

              test(
                'then it kept its head, and the run it was taken out on, pushing nothing new (the coordinator\'s answer to S425\'s question 5).',
                () {
                  expect(again, head);
                },
              );

              test(
                'then S80 went back to its member, its findings ending with that run\'s failed log.',
                () {
                  expect(status, UnitStatus.fixing);
                  expect(
                    findings,
                    endsWith('\nproject\nA server assertion failed.'),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, writing server/s80.txt, passed, landed by pull request, '
        'and GitHub cancelled its CI run, so its land failed, a second or more after its branch\'s commit,',
        () {
          late PullLands lands;
          late String first;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await lands.land('S80');
            first = await lands.headOf('unit/S80');
            await lands.gh.checksOn(first, {'project': 'cancel'});
            await lands.aMinutePasses();
            await lands.pastTheSecondOf('unit/S80');
          });

          group('when you land S80 by pull request again,', () {
            late String again;
            late (String, String) base;

            setUpAll(() async {
              await lands.land('S80');
              again = await lands.headOf('unit/S80');
              base = (
                await lands.pool.world.git(lands.remote, [
                  'rev-parse',
                  '$first^',
                ]),
                await lands.pool.world.git(lands.remote, [
                  'rev-parse',
                  '$again^',
                ]),
              );
            });

            test(
              'then its branch was pushed again, a new head on the same tip, so its CI runs again.',
              () {
                expect(again, isNot(first));
                expect(base.$2, base.$1);
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, its units\' clock at 10:00, '
        'and S80, writing server/s80.txt, passed, landed by pull request, its CI queued, not started, '
        'and S80 taken out of the queue at 10:09 and landed by pull request again,',
        () {
          late PullLands lands;
          late String head;
          var clock = DateTime.utc(2026, 12, 10, 10);

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
              now: () => clock,
            );
            await lands.land('S80');
            head = await lands.headOf('unit/S80');
            await lands.gh.checksOn(head, {'project': 'queued'});
            clock = DateTime.utc(2026, 12, 10, 10, 9);
            await lands.pool.world.units.move(
              lands.pool.coordinator.token,
              'S80',
              out: true,
            );
            await lands.land('S80');
          });

          group('when the clock reaches 10:10 and a minute passes,', () {
            late String again;
            late List<String> wakes;

            setUpAll(() async {
              clock = DateTime.utc(2026, 12, 10, 10, 10);
              await lands.aMinutePasses();
              again = await lands.headOf('unit/S80');
              wakes = await lands.pool.world.wakesOf(lands.pool.coordinator);
            });

            test('then its head is the one pushed at 10:00.', () {
              expect(again, head);
            });

            test(
              'then you were woken, as its CI didn\'t start within 10 minutes of its push at 10:00, not of its land again.',
              () {
                expect(wakes.where((line) => line.contains('its CI')), [
                  'unit S80 waits for its CI on GitHub, which didn\'t start within 10 minutes of its push · '
                      'its pull request https://github.com/owner/app/pull/1',
                ]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The settings' `projects:` of a team whose project app lands on main,
/// pushed to its remote as main.
const _onMain = '''
projects:
  app:
    branch: main
    push: [main]
''';

/// [_onMain]'s, with a part app, of app/, whose check waits at a gate of
/// its own in [scripts] ([ownGateCheck]).
String _withAppGate(String scripts) =>
    '''
$_onMain    parts:
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
''';
