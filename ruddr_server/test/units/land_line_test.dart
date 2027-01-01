import 'dart:convert';

import 'package:ruddr_client/ruddr_client.dart' as app;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/laid_lines.dart';
import 'support/land_pulls.dart';
import 'support/unit_world.dart' show briefOf;

/// A line of units (S806; lands.md, *A line of units*): units that stand one
/// over another, joined on this PC, each a commit whose subject starts with
/// its unit's name, land as one pull request, checked once as they stand and
/// merged with their commits kept, each unit landed as its own commit there.
void main() {
  withServerpod(
    'A line of units',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and with an after-land script and a part server, of server/, whose after-step, each noting what it\'s handed, '
        'and S80, S81, S82 and S83 passed, writing server/s80.txt, server/s81.txt, app/s82.txt and server/s83.txt, '
        'and those laid in that order as a line on main, S83 joined by hand there, as "S83, beside S82",',
        () {
          late PullLands lands;
          late LaidLine line;
          late Map<String, String> laid;
          late String joined;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    push: [main]
    after: sh $scripts/note.sh after
    parts:
      server: { paths: [server/], after: 'sh $scripts/note.sh step' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'app/s82.txt': 'S82\n'},
                'S83': {'server/s83.txt': 'S83\n'},
              },
            );
            line = await LaidLine.on(lands.pool.world, lands.pool.repository);
            laid = {
              'S80': await line.commit('S80: Adds it', {
                'server/s80.txt': 'S80\n',
              }),
              'S81': await line.commit('S81: Adds it', {
                'server/s81.txt': 'S81\n',
              }),
              'S82': await line.commit('S82: Adds it', {
                'app/s82.txt': 'S82\n',
              }),
              'S83': await line.commit('S83: Adds it', {
                'server/s83.txt': 'S83, beside S82\n',
              }),
            };
            joined = await line.patchIdOf(laid['S83']!);
          });

          group(
            'when you land the line, each unit with its message and S83 read by server-reviewer, and its checks later pass,',
            () {
              late String printed;
              late List<StateLand> queue;
              late List<String> pullOf;
              late List<String> pushed;
              late List<List<String>> merges;
              late List<String> mainLog;
              late Map<String, String> made;
              late Map<String, String?> landedAs;
              late Map<String, List<String>> noted;
              late List<(UnitStepKind, String?)> steps;
              late String remoteTip;

              setUpAll(() async {
                final world = lands.pool.world;
                printed = await lands.landLine(
                  line,
                  messages: {
                    'S80': 'feat(server): Add S80',
                    'S81': 'fix(server): Add S81',
                    'S82': 'feat(app): Add S82',
                    'S83': 'perf(server): Add S83',
                  },
                  reads: 'S83 $joined server-reviewer\n',
                );
                queue = world.units.stateLandsOf(lands.pool.coordinator.chatId);
                final pull = lands.gh.pull(1);
                pullOf = [pull.base, pull.title, pull.body, pull.state];
                final head = await lands.headOf(pull.branch);
                pushed = (await world.git(lands.remote, [
                  'log',
                  '--reverse',
                  '--format=%H %s',
                  '${lands.pool.before}..$head',
                ])).split('\n');

                await lands.gh.checksOn(head, {
                  'project': 'pass',
                  'server': 'pass',
                  'checks': 'pass',
                });
                await lands.aMinutePasses();
                merges = [
                  for (final call in lands.gh.callsOf('pr merge'))
                    [...call.where((each) => each != head)],
                ];
                mainLog = (await world.git(lands.pool.repository, [
                  'log',
                  '--reverse',
                  '--format=%H %s',
                  '${lands.pool.before}..main',
                ])).split('\n');
                made = {
                  for (final (at, name) in [
                    'S80',
                    'S81',
                    'S82',
                    'S83',
                  ].indexed)
                    name: mainLog[at].split(' ').first,
                };
                landedAs = {
                  for (final name in made.keys)
                    name: await lands.landedAs(name),
                };
                noted = {
                  'after': lands.notedAs('after'),
                  'step': lands.notedAs('step'),
                };
                steps = await lands.stepsOf('S83');
                remoteTip = await lands.headOf('main');
              });

              test(
                'then it prints that 4 units land on main by pull request.',
                () {
                  expect(printed, '4 units · landing on main by pull request');
                },
              );

              test(
                'then an app of today reads one land of those four units, not checking yet.',
                () {
                  final read = [
                    for (final land in queue)
                      app.StateLand.fromJson(
                        jsonDecode(jsonEncode(land.toJsonForProtocol()))
                            as Map<String, dynamic>,
                      ),
                  ].single;
                  expect(
                    [for (final unit in read.units) unit.name],
                    ['S80', 'S81', 'S82', 'S83'],
                  );
                  expect(read.checking, isFalse);
                },
              );

              test(
                'then one pull request goes to main, saying how many units it holds, its body naming each with its message.',
                () {
                  expect(pullOf, [
                    'main',
                    '4 units, each a commit of its own',
                    '- S80 feat(server): Add S80\n'
                        '- S81 fix(server): Add S81\n'
                        '- S82 feat(app): Add S82\n'
                        '- S83 perf(server): Add S83',
                    'OPEN',
                  ]);
                },
              );

              test(
                'then it holds a commit for each unit, on main, with its message.',
                () {
                  expect(
                    [
                      for (final each in pushed)
                        each.substring(each.indexOf(' ') + 1),
                    ],
                    [
                      'feat(server): Add S80',
                      'fix(server): Add S81',
                      'feat(app): Add S82',
                      'perf(server): Add S83',
                    ],
                  );
                },
              );

              test('then it merged once, its commits kept.', () {
                expect(merges, [
                  ['pr', 'merge', '1', '--rebase', '--match-head-commit'],
                ]);
              });

              test(
                'then main holds each unit\'s commit, in the line\'s order, each made again by GitHub under another id.',
                () {
                  expect(
                    [
                      for (final each in mainLog)
                        each.substring(each.indexOf(' ') + 1),
                    ],
                    [
                      'feat(server): Add S80',
                      'fix(server): Add S81',
                      'feat(app): Add S82',
                      'perf(server): Add S83',
                    ],
                  );
                  expect(
                    {
                      for (final each in mainLog) each.split(' ').first,
                    }.intersection({
                      for (final each in pushed) each.split(' ').first,
                    }),
                    isEmpty,
                  );
                },
              );

              test('then each unit landed as its own commit there.', () {
                expect(landedAs, {
                  for (final MapEntry(key: name, value: commit) in made.entries)
                    name: commit.substring(0, 7),
                });
              });

              test(
                'then the after-land script ran for each unit, handed its commit, and the part\'s after-step once, handed the last and the four.',
                () {
                  expect(noted, {
                    'after': [
                      for (final MapEntry(key: name, value: commit)
                          in made.entries)
                        '$commit $name',
                    ],
                    'step': ['${made['S83']} S80 S81 S82 S83'],
                  });
                },
              );

              test(
                'then S83\'s steps say it was joined by hand and who read it, just before it landed.',
                () {
                  expect(steps.sublist(steps.length - 2), [
                    (
                      UnitStepKind.moved,
                      'joined by hand, read by server-reviewer',
                    ),
                    (UnitStepKind.landed, made['S83']!.substring(0, 7)),
                  ]);
                },
              );

              test('then main on the remote is the last of them.', () {
                expect(remoteTip, made['S83']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, its server a Dart package with a test of its own, test/hours_test.dart, which imports lib/clock.dart, '
        'and S80 writing lib/clock.dart, S81 a test of it, test/clock_test.dart, and S82 notes of its own, passed and laid as a line on main, '
        'and that line landed, its pull request open,',
        () {
          late PullLands lands;
          late LaidLine line;
          late String onS80;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              committed: {
                'server/pubspec.yaml': 'name: clocks\n',
                'server/test/hours_test.dart': _clockTest,
              },
              passed: {
                'S80': {'server/lib/clock.dart': _clock},
                'S81': {'server/test/clock_test.dart': _clockTest},
                'S82': {'server/NOTES.md': 'S82\n'},
              },
            );
            line = await LaidLine.on(lands.pool.world, lands.pool.repository);
            onS80 = await line.commit('S80: A clock', {
              'server/lib/clock.dart': _clock,
            });
            await line.commit('S81: Its test', {
              'server/test/clock_test.dart': _clockTest,
            });
            await line.commit('S82: Notes', {'server/NOTES.md': 'S82\n'});
            await lands.landLine(line, messages: _threeMessages);
          });

          group(
            'when its checks fail in S81\'s test, and in test/hours_test.dart as it loads, the line is mended in S81 and read by server-reviewer, landed again, and its checks pass,',
            () {
              late String wake;
              late List<UnitStatus> after;
              late List<String> landedThen;
              late List<List<String>> opened;
              late (String, String) mended;
              late List<String> landed;

              setUpAll(() async {
                final world = lands.pool.world;
                final branch = lands.gh.pull(1).branch;
                await lands.gh.checksOn(await lands.headOf(branch), {
                  'project': 'pass',
                  'server 1 of 1': 'fail',
                  'checks': 'fail',
                }, run: '41');
                await lands.gh.failedLogOf('41', _failedClock);
                await lands.aMinutePasses();
                wake = (await world.wakesButRestsOf(
                  lands.pool.coordinator,
                )).last;
                after = await lands.statusesOf(['S80', 'S81', 'S82']);
                landedThen = await lands.pool.landed();

                await line.backTo(onS80);
                final again = await line.commit('S81: Its test', {
                  'server/test/clock_test.dart': '$_clockTest// Mended.\n',
                });
                await line.commit('S82: Notes', {'server/NOTES.md': 'S82\n'});
                await lands.landLine(
                  line,
                  messages: _threeMessages,
                  reads: 'S81 ${await line.patchIdOf(again)} server-reviewer\n',
                );
                opened = lands.gh.callsOf('pr create');
                final head = await lands.headOf(branch);
                await lands.gh.checksOn(head, {'project': 'pass'});
                await lands.aMinutePasses();
                mended = (
                  lands.gh.pull(1).state,
                  await world.git(lands.pool.repository, [
                    'show',
                    'main:server/test/clock_test.dart',
                  ]),
                );
                landed = await lands.pool.landed();
              });

              test(
                'then nothing had merged as they failed, and each unit stayed passed.',
                () {
                  expect(landedThen, isEmpty);
                  expect(after, [
                    UnitStatus.passed,
                    UnitStatus.passed,
                    UnitStatus.passed,
                  ]);
                },
              );

              test(
                'then you heard each failed test: S81\'s, with S81, whose commit changes it, and S80, whose commit changes what it imports, and the one that didn\'t load, with S80 alone.',
                () {
                  expect(
                    wake,
                    'the line of 3 units not landed: its CI failed on GitHub '
                    '(server 1 of 1 and checks), so nothing was merged · its '
                    'log https://github.com/owner/app/actions/runs/41\n'
                    'server/test/clock_test.dart · S81 changes it · S80 '
                    'changes what it imports\n'
                    '  Given a clock, when a minute passes, then it says so.\n'
                    'server/test/hours_test.dart · S80 changes what it imports\n'
                    '  as it loaded',
                  );
                },
              );

              test('then the mended line took the same pull request.', () {
                expect(opened, hasLength(1));
                expect(mended.$1, 'MERGED');
              });

              test('then main holds the three, S81 as it was mended.', () {
                expect(landed, [
                  'feat: A clock',
                  'test: Its test',
                  'docs: Notes',
                ]);
                expect(mended.$2, endsWith('// Mended.'));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81 passed and laid as a line on main, that line landed, its checks passed, '
        'and someone else\'s commit put on the remote\'s main since,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: _two,
            );
            await lands.landLine(
              await _lineOfTwo(lands),
              messages: _twoMessages,
            );
            await lands.gh.checksOn(
              await lands.headOf(lands.gh.pull(1).branch),
              {'project': 'pass'},
            );
            theirs = await lands.theirCommit(
              'docs: Theirs',
              path: 'theirs.txt',
              text: 'Theirs\n',
            );
            await lands.theyPush(theirs);
          });

          group('when its turn comes,', () {
            late List<List<String>> merges;
            late List<String> landed;
            late String wake;
            late List<UnitStatus> statuses;

            setUpAll(() async {
              await lands.aMinutePasses();
              merges = lands.gh.callsOf('pr merge');
              landed = await lands.pool.landed();
              wake = (await lands.pool.world.wakesButRestsOf(
                lands.pool.coordinator,
              )).last;
              statuses = await lands.statusesOf(['S80', 'S81']);
            });

            test(
              'then nothing of it merged, as it was joined and checked on another tip, and both units stay passed.',
              () {
                expect(merges, isEmpty);
                expect(landed, ['docs: Theirs']);
                expect(statuses, [UnitStatus.passed, UnitStatus.passed]);
              },
            );

            test(
              'then you hear from where main moved, and to lay it again.',
              () {
                expect(
                  wake,
                  'the line of 2 units not landed: main moved from '
                  '${lands.pool.before.substring(0, 7)}, which it was laid on, '
                  'to ${theirs.substring(0, 7)}, so nothing was merged: lay it '
                  'again on main',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81 passed and laid as a line on main, that line landed, its checks passed, '
        'and someone else\'s commit put on the remote\'s main once its turn began, before its merge is asked,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: _two,
            );
            await lands.landLine(
              await _lineOfTwo(lands),
              messages: _twoMessages,
            );
            await lands.gh.checksOn(
              await lands.headOf(lands.gh.pull(1).branch),
              {'project': 'pass'},
            );
            theirs = await lands.theirCommit(
              'docs: Theirs',
              path: 'theirs.txt',
              text: 'Theirs\n',
            );
            // Its first view reads its checks, its second its state, to merge.
            await lands.gh.viewRuns(
              1,
              'git -C "${lands.remote}" update-ref refs/heads/main $theirs',
              after: 1,
            );
          });

          group('when its turn comes,', () {
            late List<List<String>> merges;
            late String wake;
            late List<UnitStatus> statuses;

            setUpAll(() async {
              await lands.aMinutePasses();
              merges = lands.gh.callsOf('pr merge');
              wake = (await lands.pool.world.wakesButRestsOf(
                lands.pool.coordinator,
              )).last;
              statuses = await lands.statusesOf(['S80', 'S81']);
            });

            test('then no merge is asked, and both units stay passed.', () {
              expect(merges, isEmpty);
              expect(statuses, [UnitStatus.passed, UnitStatus.passed]);
            });

            test(
              'then you hear from where main moved, and to lay it again.',
              () {
                expect(
                  wake,
                  'the line of 2 units not landed: main moved from '
                  '${lands.pool.before.substring(0, 7)}, which it was laid on, '
                  'to ${theirs.substring(0, 7)}, so nothing was merged: lay it '
                  'again on main',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81 passed and laid as a line on main, that line landed, its checks passed, '
        'and someone else\'s commit put on the remote\'s main just before GitHub merges it,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: _two,
            );
            await lands.landLine(
              await _lineOfTwo(lands),
              messages: _twoMessages,
            );
            await lands.gh.checksOn(
              await lands.headOf(lands.gh.pull(1).branch),
              {'project': 'pass'},
            );
            theirs = await lands.theirCommit(
              'docs: Theirs',
              path: 'theirs.txt',
              text: 'Theirs\n',
            );
            await lands.gh.mergeRuns(
              1,
              before:
                  'git -C "${lands.remote}" update-ref refs/heads/main $theirs',
            );
          });

          group('when its turn comes and it merges,', () {
            late List<String> landed;
            late Map<String, String?> landedAs;
            late Map<String, String> made;
            late String wake;

            setUpAll(() async {
              await lands.aMinutePasses();
              landed = await lands.pool.landed();
              made = {
                for (final (name, at) in [('S80', 'main^'), ('S81', 'main')])
                  name: (await lands.pool.world.git(lands.pool.repository, [
                    'rev-parse',
                    at,
                  ])).substring(0, 7),
              };
              landedAs = {
                for (final name in made.keys) name: await lands.landedAs(name),
              };
              wake = (await lands.pool.world.wakesButRestsOf(
                lands.pool.coordinator,
              )).last;
            });

            test('then main here holds theirs, then the two units.', () {
              expect(landed, ['docs: Theirs', 'feat: Add S80', 'fix: Add S81']);
            });

            test(
              'then each unit landed as the commit that holds its change, theirs as nobody\'s.',
              () {
                expect(landedAs, made);
              },
            );

            test(
              'then you hear what came under it, which its checks never ran over.',
              () {
                expect(
                  wake,
                  'the line of 2 units merged on GitHub over '
                  '${theirs.substring(0, 7)} docs: Theirs, which came onto '
                  'main as it merged: its checks never ran over it',
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 and S81 passed and laid as a line on main, that line landed, its checks passed, '
        'and someone else\'s commit with S80\'s very change put on the remote\'s main just before GitHub merges it,',
        () {
          late PullLands lands;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: _two,
            );
            await lands.landLine(
              await _lineOfTwo(lands),
              messages: _twoMessages,
            );
            await lands.gh.checksOn(
              await lands.headOf(lands.gh.pull(1).branch),
              {'project': 'pass'},
            );
            final theirs = await lands.theirCommit(
              'docs: Theirs',
              path: 'server/s80.txt',
              text: 'S80\n',
            );
            await lands.gh.mergeRuns(
              1,
              before:
                  'git -C "${lands.remote}" update-ref refs/heads/main $theirs',
            );
          });

          group(
            'when its turn comes, and GitHub merges it without S80\'s commit, which changes nothing there,',
            () {
              late Map<String, String?> landedAs;
              late Map<String, String> made;

              setUpAll(() async {
                await lands.aMinutePasses();
                made = {
                  for (final (name, at) in [('S80', 'main^'), ('S81', 'main')])
                    name: (await lands.pool.world.git(lands.pool.repository, [
                      'rev-parse',
                      at,
                    ])).substring(0, 7),
                };
                landedAs = {
                  for (final name in made.keys)
                    name: await lands.landedAs(name),
                };
              });

              test(
                'then S80 landed as the commit that holds its change, and S81 as its own, never one place on.',
                () {
                  expect(landedAs, made);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, which changes the fourth line of notes.txt, passed and laid as a line on main, that line landed, its checks passed, '
        'and someone else\'s commit, which changes its second, put on the remote\'s main just before GitHub merges it,',
        () {
          late PullLands lands;
          late String theirs;

          setUpAll(() async {
            const s80 = {'server/notes.txt': 'one\ntwo\nthree\nS80\nfive\n'};
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              committed: {'server/notes.txt': 'one\ntwo\nthree\nfour\nfive\n'},
              passed: {'S80': s80},
            );
            final line = await LaidLine.on(
              lands.pool.world,
              lands.pool.repository,
            );
            await line.commit('S80: Changes it', s80);
            await lands.landLine(line, messages: {'S80': 'fix: Change it'});
            await lands.gh.checksOn(
              await lands.headOf(lands.gh.pull(1).branch),
              {'project': 'pass'},
            );
            theirs = await lands.theirCommit(
              'docs: Theirs',
              path: 'server/notes.txt',
              text: 'one\ntheirs\nthree\nfour\nfive\n',
            );
            await lands.gh.mergeRuns(
              1,
              before:
                  'git -C "${lands.remote}" update-ref refs/heads/main $theirs',
            );
          });

          test(
            'when its turn comes and it merges, '
            'then you hear first what came under it, and that no commit there is S80\'s as it was read, so main here didn\'t follow.',
            () async {
              await lands.aMinutePasses();

              final wake = (await lands.pool.world.wakesButRestsOf(
                lands.pool.coordinator,
              )).last;
              final merged = await lands.headOf('main');
              expect(
                wake,
                'the line of 1 unit not landed: it merged on GitHub as '
                '${merged.substring(0, 7)} over ${theirs.substring(0, 7)} '
                'docs: Theirs, which came onto main as it merged: its checks '
                'never ran over it, but of the 2 commits that came, for 1 '
                'unit, none is S80\'s in its order, so main didn\'t follow '
                'the merge',
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S79 passed and landed by pull request, its checks passed, '
        'and S80 and S81 passed and laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S79': {'server/s79.txt': 'S79\n'},
                ..._two,
                'S78': {'server/s78.txt': 'S78\n'},
              },
            );
            await lands.land('S79');
            await lands.gh.checksOn(await lands.headOf('unit/S79'), {
              'project': 'pass',
            });
            line = await _lineOfTwo(lands);
          });

          group(
            'when you land the line, then S78, two minutes pass, the line\'s checks pass, and each other\'s after it,',
            () {
              late String printed;
              late (List<(String, bool)>, List<String>, List<String?>) waiting;
              late List<String> landed;

              setUpAll(() async {
                await lands.landLine(line, messages: _twoMessages);
                printed = await lands.land('S78');
                await lands.aMinutePasses();
                await lands.aMinutePasses();
                waiting = (
                  lands.pool.queue(),
                  await lands.pool.landed(),
                  [for (final call in lands.gh.callsOf('pr create')) call[5]],
                );
                await lands.gh.checksOn(
                  await lands.headOf(lands.gh.pull(2).branch),
                  {'project': 'pass'},
                );
                await lands.aMinutePasses();
                for (final unit in ['S79', 'S78']) {
                  await lands.gh.checksOn(
                    await lands.headOf('unit/$unit'),
                    {'project': 'pass'},
                  );
                }
                await lands.aMinutePasses();
                await lands.aMinutePasses();
                landed = await lands.pool.landed();
              });

              test('then S78 waits behind the line, and behind S79.', () {
                expect(
                  printed,
                  'S78 · queued to land on main by pull request, behind S80, '
                  'S81 and S79',
                );
              });

              test(
                'then nothing else merged or opened while the line was open, S79 as green as it was.',
                () {
                  expect(waiting.$1, [
                    ('S80 S81', false),
                    ('S79', false),
                    ('S78', false),
                  ]);
                  expect(waiting.$2, isEmpty);
                  expect(waiting.$3, ['unit/S79', lands.gh.pull(2).branch]);
                },
              );

              test('then main holds the line, then S79 and S78.', () {
                expect(landed, [
                  'feat: Add S80',
                  'fix: Add S81',
                  'feat: Add S79',
                  'feat: Add S78',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80 passed, and S81, held until S80 lands, never handed in, laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;
          late String read;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            final (:world, :coordinator) = (
              world: lands.pool.world,
              coordinator: lands.pool.coordinator,
            );
            await world.units.add(
              coordinator.token,
              member: world.memberNameOf(lands.pool.implementer),
              brief: briefOf('S81', 'Adds S81'),
            );
            await world.units.hold(coordinator.token, [
              'S81',
            ], untilLand: 'S80');
            line = await LaidLine.on(world, lands.pool.repository);
            await line.commit('S80: Adds it', {'server/s80.txt': 'S80\n'});
            read = await line.patchIdOf(
              await line.commit('S81: Adds it', {'server/s81.txt': 'S81\n'}),
            );
          });

          group(
            'when you land it, S81 read by mail by server-reviewer, and its checks pass,',
            () {
              late (UnitStatus, String?) unit;
              late List<(UnitStepKind, String?)> steps;
              late String made;

              setUpAll(() async {
                await lands.landLine(
                  line,
                  messages: _twoMessages,
                  reads: 'S81 $read server-reviewer\n',
                );
                await lands.gh.checksOn(
                  await lands.headOf(lands.gh.pull(1).branch),
                  {'project': 'pass'},
                );
                await lands.aMinutePasses();
                final now = await lands.pool.world.unitOf(
                  lands.pool.coordinator,
                  'S81',
                );
                unit = (now.status, now.heldUntil);
                steps = await lands.stepsOf('S81');
                made = await lands.headOf('main');
              });

              test('then S81 landed, its hold gone.', () {
                expect(unit, (UnitStatus.landed, null));
              });

              test(
                'then its steps say who read it by mail, as its pass, just before it landed.',
                () {
                  expect(steps.sublist(steps.length - 2), [
                    (
                      UnitStepKind.passed,
                      'read by mail by server-reviewer, in the line',
                    ),
                    (UnitStepKind.landed, made.substring(0, 7)),
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, pushed to its remote, '
        'and S80, never handed in, passed to go in with the seventh part and laid as a line on main,',
        () {
          late PullLands lands;
          late LaidLine line;
          late String read;

          setUpAll(() async {
            lands = await PullLands.start(
              sessionBuilder,
              projects: (_) => _onMain,
              passed: const {},
            );
            final world = lands.pool.world;
            await world.units.add(
              lands.pool.coordinator.token,
              member: world.memberNameOf(lands.pool.implementer),
              brief: briefOf('S80', 'Adds S80'),
            );
            await world.units.passIn(
              lands.pool.coordinator.token,
              ['S80'],
              goesInWith: 'the seventh part',
              reader: 'server-reviewer',
            );
            line = await LaidLine.on(world, lands.pool.repository);
            read = await line.patchIdOf(
              await line.commit('S80: Adds it', {'server/s80.txt': 'S80\n'}),
            );
          });

          test(
            'when you land it, S80 read by mail by server-reviewer, and its checks pass, '
            'then S80 landed, and goes in with nothing more (S1031).',
            () async {
              await lands.landLine(
                line,
                messages: {'S80': 'feat: Add S80'},
                reads: 'S80 $read server-reviewer\n',
              );
              await lands.gh.checksOn(
                await lands.headOf(lands.gh.pull(1).branch),
                {'project': 'pass'},
              );
              await lands.aMinutePasses();

              final unit = await lands.pool.world.unitOf(
                lands.pool.coordinator,
                'S80',
              );
              expect(
                (unit.status, unit.goesInWith),
                (UnitStatus.landed, null),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A project app that lands on main, pushed to its remote.
const _onMain = '''
projects:
  app:
    branch: main
    push: [main]
''';

/// Two units, each writing a file of its own.
const _two = {
  'S80': {'server/s80.txt': 'S80\n'},
  'S81': {'server/s81.txt': 'S81\n'},
};

const _twoMessages = {'S80': 'feat: Add S80', 'S81': 'fix: Add S81'};

/// [_two] laid as a line on [lands]' main (mechanics only).
Future<LaidLine> _lineOfTwo(PullLands lands) async {
  final line = await LaidLine.on(lands.pool.world, lands.pool.repository);
  for (final MapEntry(key: name, value: files) in _two.entries) {
    await line.commit('$name: Adds it', files);
  }
  return line;
}

const _threeMessages = {
  'S80': 'feat: A clock',
  'S81': 'test: Its test',
  'S82': 'docs: Notes',
};

const _clock = 'int minutes = 0;\n';

const _clockTest = '''
import 'package:clocks/clock.dart';

void main() => minutes;
''';

/// What the job that ran the two tests said of them.
const _failedClock =
    'server 1 of 1\tIts tests\t##[group]❌ test/clock_test.dart: Given a '
    'clock, when a minute passes, then it says so. (failed)\n'
    'server 1 of 1\tIts tests\tExpected: <1>\n'
    'server 1 of 1\tIts tests\t##[endgroup]\n'
    'server 1 of 1\tIts tests\t##[group]❌ test/hours_test.dart\n'
    'server 1 of 1\tIts tests\tFailed to load "test/hours_test.dart"\n'
    'server 1 of 1\tIts tests\t##[endgroup]\n';
