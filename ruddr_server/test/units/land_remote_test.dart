import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/units.dart' show Units;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/executables.dart' show writeExecutable;
import 'support/land_gates.dart';
import 'support/land_pool.dart';
import 'support/stand_in_hosts.dart';
import 'support/unit_world.dart' show HeldTimers;

/// A checker on another machine (S281; SPEC §19, Checkers, a pool),
/// through a stand-in `ssh` that reaches a folder of this machine as its
/// host: it's reached over SSH and checks in its own folder there, its log
/// coming back here, while the commit stays here. A host that's away, or
/// over its idle rule, its load over its threshold or its free memory not
/// above what its checks expect, is skipped; one that leaves mid-check
/// sends its land back to the queue's front.
void main() {
  withServerpod(
    'A remote checker',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its one checker mac, on host mac-host, idle under its load 2, with 3 cores and 2 test jobs, checking in its folder checker there under guard words of its own, of profile small, '
        'and S80, writing server/s80.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, cores: 3, jobs: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group('when you land S80, and its check passes on mac,', () {
            late GatedCheck check;
            late List<String> guarded;
            late List<String> landed;
            late String there;

            setUpAll(() async {
              await pool.land('S80');
              check = (await untilGated(pool.scripts, 1)).single;
              await sayAt(check, 'pass');
              await pool.untilLanded('S80');
              await pool.world.units.lands;
              guarded = guardedIn(pool.scripts);
              landed = await pool.landed();
              there = await pool.world.git('$home/checker', [
                'rev-parse',
                'HEAD',
              ]);
            });

            test(
              'then its check ran in mac-host\'s folder checker, its server folder holding S80\'s s80.txt, with mac\'s 3 cores and 2 test jobs.',
              () {
                expect(
                  [check.worktree, check.files, check.cores, check.jobs],
                  [
                    '$home/checker',
                    ['s80.txt'],
                    '3',
                    '2',
                  ],
                );
              },
            );

            test(
              'then its check ran there under mac\'s own guard words, of profile small.',
              () {
                expect(guarded, ['small $home/checker']);
              },
            );

            test(
              'then S80 landed on main here, while mac-host\'s folder stayed at main as it was, its patch never committed there.',
              () {
                expect(
                  [landed, there],
                  [
                    ['feat: Add S80'],
                    pool.before,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, in that order, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and its checkers one, here, and mac, on host mac-host, idle under its load 2 and its guard words, checking in its folder checker there, '
        'and S80, writing server/s80.txt and app/s80.txt, and S81, writing app/s81.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n', 'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, its server check waiting on one, then S81, and each check passes in turn,',
            () {
              late List<List<Object>> onMac;
              late String tip;
              late ({
                String head,
                String parent,
                List<String> committed,
                List<String> staged,
              })
              macTree;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                tip = await pool.world.git(pool.repository, [
                  'rev-parse',
                  'main',
                ]);
                macTree = await worktreeOf(s81);
                await sayAt(s81, 'pass');
                await sayAt(s80, 'pass');
                await sayAt((await untilGated(pool.scripts, 3)).last, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                onMac = [
                  for (final check in gatedChecks(pool.scripts))
                    if (check.worktree == '$home/checker')
                      [check.name, check.files],
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 checked on mac, in mac-host\'s folder checker, over S80: its app check alone, its own patch\'s part, its app folder holding S80\'s s80.txt beside its own.',
                () {
                  expect(onMac, [
                    [
                      'app',
                      ['s80.txt', 's81.txt'],
                    ],
                  ]);
                },
              );

              test(
                'then mac-host\'s folder had S80\'s patch committed over main\'s tip as its HEAD, shipped from here, and S81\'s own app/s81.txt alone staged against it.',
                () {
                  expect(
                    [macTree.parent, macTree.committed, macTree.staged],
                    [
                      tip,
                      ['app/s80.txt', 'server/s80.txt'],
                      ['app/s81.txt'],
                    ],
                  );
                },
              );

              test('then main holds S80, then S81.', () {
                expect(landed, ['feat: Add S80', 'feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, in that order, each part\'s check waiting at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and its checkers one, here, and mac, on host mac-host, idle under its load 2 and its guard words, checking in its folder checker there, its lands\' runners here given a TMPDIR of their own, '
        'and S80, writing server/s80.txt and app/s80.txt, and S81, writing app/s81.txt, passed,',
        () {
          late String home;
          late String temp;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            final made = await Directory.systemTemp.createTemp('land-temp.');
            addTearDown(() => made.delete(recursive: true));
            temp = made.path;
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              landTemp: temp,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      one: {}
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n', 'app/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, its server check waiting on one, then S81, checked on mac over S80, S80\'s check fails, '
            'and S81\'s next check passes,',
            () {
              late List<Object> whileOnMac;
              late List<String> leftAfter;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                whileOnMac = [s81.worktree, Directory(temp).listSync().length];
                await sayAt(s80, 'fail');
                await sayAt((await untilGated(pool.scripts, 3)).last, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                leftAfter = [
                  for (final entry in Directory(temp).listSync())
                    entry.path.substring(temp.length + 1),
                ];
                landed = await pool.landed();
              });

              test(
                'then while S81 checked in mac-host\'s folder checker, its runner here held a folder of its own in that TMPDIR, beside the one S80\'s check held here for its steps (S469).',
                () {
                  expect(whileOnMac, ['$home/checker', 2]);
                },
              );

              test(
                'then once S81 landed, its runners here had left nothing in that TMPDIR, the one stopped as S80 failed too.',
                () {
                  expect(leftAfter, isEmpty);
                },
              );

              test('then main holds S81 alone.', () {
                expect(landed, ['feat: Add S81']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, else failing with exit 3, '
        'and its one checker mac, on host mac-host, idle under its load 2 and its guard words, checking in its folder checker there, and S80, writing server/s80.txt, passed,',
        () {
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            final home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          test(
            'when you land S80, and its check fails on mac, '
            'then S80 goes back to server-implementer with the check\'s exit, its last line, from the log that came back from mac-host, then what ssh said reaching it.',
            () async {
              await pool.land('S80');
              await sayAt((await untilGated(pool.scripts, 1)).single, 'fail');
              await pool.world.units.lands;
              final s80 = await pool.world.unitOf(pool.coordinator, 'S80');
              final findings = await pool.world.lineIn(
                pool.implementer,
                'unit S80 findings',
              );

              expect(
                [
                  s80.status,
                  findings[1],
                  findings.sublist(findings.length - 2),
                ],
                [
                  UnitStatus.fixing,
                  startsWith(
                    'blocker: the server part\'s check failed with exit 3 on '
                    'main at ',
                  ),
                  ['server is fail', checkWord],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, away, then here, and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            final home = await hosts.host(
              'mac-host',
              load: '0.40',
              free: 6000,
            );
            await hosts.away('mac-host');
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, then S81, while mac-host is asked whether it takes it, and S80\'s check passes, then S81\'s,',
            () {
              late List<String> checked;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final first = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'checker mac, on mac-host, takes no land: it\'s away',
                    ),
                  ),
                  what: 'mac-host asked',
                );
                await sayAt(first, 'pass');
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in [first, second]) await pool.unitOf(check),
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 was checked here once S80\'s check passed, and both landed.',
                () {
                  expect(
                    [checked, landed],
                    [
                      ['S80', 'S81'],
                      ['feat: Add S80', 'feat: Add S81'],
                    ],
                  );
                },
              );

              test(
                'then mac-host was only asked whether it takes a land: nothing was shipped, pushed or checked there.',
                () {
                  expect(
                    hosts.sessions('mac-host'),
                    everyElement(startsWith("'/bin/sh' '-s' '--' 'checker'")),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, whose load is 3.50, not under its 2, its guard words leading with MARK=\$(mark.sh), which leaves mark.txt in mac-host\'s home when it runs, then here, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '3.50', free: 6000);
            writeExecutable(
              '$home/mark.sh',
              '#!/bin/sh\ntouch "$home/mark.txt"\n',
            );
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'MARK=\$($home/mark.sh) GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, then S81, while mac-host is asked whether it takes it, and S80\'s check passes, then S81\'s,',
            () {
              late List<String> checked;
              late List<String> sessions;
              late bool marked;

              setUpAll(() async {
                await pool.land('S80');
                final first = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.contains(
                    'checker mac, on mac-host, takes no land: it\'s busy: its '
                    'load is 3.50, not under its 2',
                  ),
                  what: 'mac-host asked',
                );
                await sayAt(first, 'pass');
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in [first, second]) await pool.unitOf(check),
                ];
                sessions = hosts.sessions('mac-host');
                marked = await File('$home/mark.txt').exists();
              });

              test('then S81 was checked here once S80\'s check passed.', () {
                expect(checked, ['S80', 'S81']);
              });

              test(
                'then nothing of mac\'s guard words ran on mac-host: there\'s no mark.txt in its home.',
                () {
                  expect(marked, isFalse);
                },
              );

              test(
                'then mac-host was only asked whether it takes a land: nothing was shipped, pushed or checked there.',
                () {
                  expect(
                    sessions,
                    everyElement(startsWith("'/bin/sh' '-s' '--' 'checker'")),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, its guard\'s small runs there peaking at 2000 MB at most in its history, its guard words keeping MIN_AVAILABLE_MB="500" MB free, in quotes, 2800 MB free, then here, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            final home = await hosts.host(
              'mac-host',
              load: '0.40',
              free: 2800,
            );
            await Directory('$home/guard').create();
            await File('$home/guard/history').writeAsString(
              'small 11 1500 1700000000 300\n'
              'small 12 2000 1700000100 300\n'
              'suite 13 7000 1700000200 300\n',
            );
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MIN_AVAILABLE_MB="500" $scripts/guard.sh' }
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, then S81, while mac-host is asked whether it takes it, and S80\'s check passes, then S81\'s,',
            () {
              late List<String> checked;
              late List<String> sessions;

              setUpAll(() async {
                await pool.land('S80');
                final first = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.contains(
                    'checker mac, on mac-host, takes no land: it\'s short of '
                    'memory: 2800 MB free, not above the 2500 MB its checks '
                    'expect and the 500 MB its guard keeps free',
                  ),
                  what: 'mac-host asked',
                );
                await sayAt(first, 'pass');
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in [first, second]) await pool.unitOf(check),
                ];
                sessions = hosts.sessions('mac-host');
              });

              test('then S81 was checked here once S80\'s check passed.', () {
                expect(checked, ['S80', 'S81']);
              });

              test(
                'then mac-host was only asked whether it takes a land: nothing was shipped, pushed or checked there.',
                () {
                  expect(
                    sessions,
                    everyElement(startsWith("'/bin/sh' '-s' '--' 'checker'")),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and its checkers here, then mac, on host mac-host, idle, taking server lands, '
        'and S80, writing server/s80.txt, S81, writing app/s81.txt, and S82, writing server/s82.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      here: {}
      mac: { host: mac-host, folder: checker, parts: [server], load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'app/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, S81, which waits, and S82, checked on mac, mac-host goes away mid-check, '
            'and each check here passes in turn,',
            () {
              late GatedCheck onMac;
              late bool runsThere;
              late List<String> checkedHere;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await pool.land('S82');
                onMac = (await untilGated(pool.scripts, 2)).last;
                await hosts.away('mac-host');
                await hosts.dropCheck('mac-host');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S82 goes back to the queue\'s front',
                    ),
                  ),
                  what: 'S82 back',
                );
                await untilDone(() async {
                  while (await checkRuns(onMac)) {}
                }(), 'S82\'s check on mac-host to stop');
                runsThere = await checkRuns(onMac);
                await sayAt(s80, 'pass');
                final third = (await untilGated(pool.scripts, 3)).last;
                await sayAt(third, 'pass');
                final fourth = (await untilGated(pool.scripts, 4)).last;
                await sayAt(fourth, 'pass');
                await pool.world.units.lands;
                checkedHere = [
                  for (final check in [s80, third, fourth])
                    await pool.unitOf(check),
                ];
                landed = await pool.landed();
              });

              test('then S82\'s check had started in mac-host\'s folder.', () {
                expect(onMac.worktree, '$home/checker');
              });

              test(
                'then S82\'s check on mac-host stopped there once its runner here no longer beat on it.',
                () {
                  expect(runsThere, isFalse);
                },
              );

              test(
                'then S82 went back to the queue\'s front: here checked it after S80, before S81, which waited longer.',
                () {
                  expect(checkedHere, ['S80', 'S82', 'S81']);
                },
              );

              test('then main holds S80, S82, then S81.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S82',
                  'feat: Add S81',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, idle, whose folder checker there holds notes.txt, not Ruddr\'s, then here, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            await Directory('$home/checker').create();
            await File('$home/checker/notes.txt').writeAsString('mine\n');
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
      here: {}
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, then S81, while mac-host is asked whether it takes it, and S80\'s check passes, then S81\'s,',
            () {
              late List<String> checked;
              late List<String> sessions;
              late List<String> kept;

              setUpAll(() async {
                await pool.land('S80');
                final first = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'checker mac, on mac-host, takes no land: its folder '
                      'checker holds what isn\'t a checker\'s',
                    ),
                  ),
                  what: 'mac-host asked',
                );
                await sayAt(first, 'pass');
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.world.units.lands;
                checked = [
                  for (final check in [first, second]) await pool.unitOf(check),
                ];
                sessions = hosts.sessions('mac-host');
                kept = [
                  for (final entry in Directory('$home/checker').listSync())
                    entry.path.substring(entry.path.lastIndexOf('/') + 1),
                ];
              });

              test('then S81 was checked here once S80\'s check passed.', () {
                expect(checked, ['S80', 'S81']);
              });

              test(
                'then mac-host was only asked whether it takes a land, and its folder checker holds notes.txt alone, as it did.',
                () {
                  expect(
                    [sessions, kept],
                    [
                      everyElement(startsWith("'/bin/sh' '-s' '--' 'checker'")),
                      ['notes.txt'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, idle, under its load 2, and here, taking app lands, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            final home = await hosts.host(
              'mac-host',
              load: '0.40',
              free: 6000,
            );
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
      here: { parts: [app] }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked on mac, its check passes, mac-host\'s load rises to 3.50, and you land S81 within the minute,',
            () {
              late List<String> asked;
              late List<GatedCheck> checks;

              setUpAll(() async {
                await pool.land('S80');
                await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                await hosts.loadOf('mac-host', '3.50');
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'checker mac, on mac-host, takes no land: it\'s busy',
                    ),
                  ),
                  what: 'mac-host asked again',
                );
                await pool.world.units.lands;
                asked = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('checker mac, on mac-host,')) line,
                ];
                checks = gatedChecks(pool.scripts);
              });

              test(
                'then mac-host was asked again before S81: it took S80\'s land as idle, and is busy now.',
                () {
                  expect(asked, [
                    'checker mac, on mac-host, takes lands: it\'s idle',
                    'checker mac, on mac-host, takes no land: it\'s busy: its '
                        'load is 3.50, not under its 2',
                  ]);
                },
              );

              test('then S81 waits, unchecked: S80\'s check alone ran.', () {
                expect(checks, hasLength(1));
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its one checker mac, on host mac-host, away, its timers held, and S80, writing server/s80.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            await hosts.away('mac-host');
            timers = HeldTimers();
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              timers: timers,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, mac-host is found away, then comes back, the minute its answer holds passes, and S80\'s check passes,',
            () {
              late GatedCheck check;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'checker mac, on mac-host, takes no land: it\'s away',
                    ),
                  ),
                  what: 'mac-host asked',
                );
                await hosts.back('mac-host');
                timers.fireFor(Units.hostAskEvery);
                check = (await untilGated(pool.scripts, 1)).single;
                await sayAt(check, 'pass');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                landed = await pool.landed();
              });

              test(
                'then S80 was checked on mac, in mac-host\'s folder checker.',
                () {
                  expect(check.worktree, '$home/checker');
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
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers low-load, under load 1, then roomy, under load 3, both on host mac-host, whose load is 2.00, in its one folder checker there, under their guard words, '
        'and S80, writing server/s80.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '2.00', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      low-load: { host: mac-host, folder: checker, load: 1, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
      roomy: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group('when you land S80, and its check passes,', () {
            late GatedCheck check;
            late List<String> asked;
            late List<String> landed;

            setUpAll(() async {
              await pool.land('S80');
              check = (await untilGated(pool.scripts, 1)).single;
              await sayAt(check, 'pass');
              await pool.untilLanded('S80');
              await pool.world.units.lands;
              asked = [
                for (final line in pool.world.logLines)
                  if (line.startsWith('checker ')) line,
              ];
              landed = await pool.landed();
            });

            test(
              'then mac-host was asked by each checker\'s rule: low-load takes no land, and roomy takes it.',
              () {
                expect(
                  asked,
                  unorderedEquals([
                    'checker low-load, on mac-host, takes no land: it\'s busy: '
                        'its load is 2.00, not under its 1',
                    'checker roomy, on mac-host, takes lands: it\'s idle',
                  ]),
                );
              },
            );

            test(
              'then S80 was checked in mac-host\'s folder checker, and main holds it.',
              () {
                expect(
                  [check.worktree, landed],
                  [
                    '$home/checker',
                    ['feat: Add S80'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac-1 and mac-2, both on host mac-host, idle under their load 2 and their guard words, checking in its one folder checker there, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 6000);
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac-1: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
      mac-2: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, then S81, and S80\'s check passes, then the next check\'s,',
            () {
              late GatedCheck second;
              late List<String> sentBack;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final first = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await sayAt(first, 'pass');
                await pool.untilLanded('S80');
                second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                sentBack = [
                  for (final line in pool.world.logLines)
                    if (line.contains('goes back to the queue\'s front')) line,
                ];
                landed = await pool.landed();
              });

              test(
                'then S81 was checked in the folder once S80 landed, its tree holding s80.txt beside its own s81.txt.',
                () {
                  expect(
                    [second.worktree, second.files],
                    [
                      '$home/checker',
                      ['s80.txt', 's81.txt'],
                    ],
                  );
                },
              );

              test(
                'then no check there was cut short and sent back, and main holds S80, then S81.',
                () {
                  expect(
                    [sentBack, landed],
                    [
                      isEmpty,
                      ['feat: Add S80', 'feat: Add S81'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its one checker mac, on host mac-host, whose login shell is fish, idle under its load 2 and its guard words, checking in its folder checker there, '
        'and S80, writing server/s80.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host(
              'mac-host',
              load: '0.40',
              free: 6000,
              shell: _fish!,
            );
            pool = await LandPool.start(
              sessionBuilder,
              landSsh: hosts.ssh,
              projects: (scripts) =>
                  '''
projects:
  app:
    branch: main
    parts:
      server: { paths: [server/], check: '${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=1G MIN_AVAILABLE_MB=512 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group('when you land S80, and its check passes on mac,', () {
            late GatedCheck check;
            late List<String> landed;

            setUpAll(() async {
              await pool.land('S80');
              check = (await untilGated(pool.scripts, 1)).single;
              await sayAt(check, 'pass');
              await pool.untilLanded('S80');
              await pool.world.units.lands;
              landed = await pool.landed();
            });

            test('then its check ran in mac-host\'s folder checker.', () {
              expect(check.worktree, '$home/checker');
            });

            test('then main holds S80.', () {
              expect(landed, ['feat: Add S80']);
            });
          });
        },
        skip: _fish == null ? 'no fish here to stand in a login shell' : null,
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Where `fish` is on this machine, for a host whose login shell is fish;
/// null for none (mechanics only).
final String? _fish = switch (Process.runSync('sh', [
  '-c',
  'command -v fish',
])) {
  ProcessResult(exitCode: 0, :final String stdout) => stdout.trim(),
  _ => null,
};
