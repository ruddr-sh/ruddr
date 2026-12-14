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

/// The Mac in the land pool (S438; lands-speed/p1 C): a checker on a Mac
/// of 8 GB, asked as the server asks it, through `ssh` with the server's
/// environment, takes a land while it's idle and its guard words fit it,
/// its runs expected no higher than their cap; one whose guard words can
/// never fit it says why in the log and wakes its coordinator once, naming
/// the figures; one that's busy, then away, is skipped, its land checked
/// here, the log saying each why once; a check its guard there stops
/// checks again here, never failing its unit, and one that went away
/// checks on it again when no checker here takes its parts; and its
/// prepare's exports hold for its check, which runs at the tree's top.
void main() {
  withServerpod(
    'The Mac in the land pool',
    (sessionBuilder, _) {
      group(
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and its checkers here, then mac, on host mac-host, a Mac of 8192 MB with 5000 MB free under its load 3, its guard\'s small runs there peaking at 4000 MB in its history, past the cap of its guard words, sized for it, MAX_MEMORY=3G and MIN_AVAILABLE_MB=1024, '
        'and S80, writing app/s80.txt, and S81, writing server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '1.22', free: 5000);
            await Directory('$home/guard').create();
            await File(
              '$home/guard/history',
            ).writeAsString('small 11 4000 1700000000 300\n');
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
      mac: { host: mac-host, folder: checker, load: 3, jobs: 2, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=3G MIN_AVAILABLE_MB=1024 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, then S81 while S80\'s check waits, and both checks pass,',
            () {
              late GatedCheck s81;
              late List<String> told;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                s81 = (await untilGated(pool.scripts, 2)).last;
                await sayAt(s80, 'pass');
                await sayAt(s81, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                told = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('checker mac,')) line,
                ];
                landed = await pool.landed();
              });

              test(
                'then S81\'s check ran on mac, in mac-host\'s folder checker.',
                () {
                  expect(s81.worktree, '$home/checker');
                },
              );

              test(
                'then the log said once that mac takes lands, as it\'s idle.',
                () {
                  expect(told, [
                    'checker mac, on mac-host, takes lands: it\'s idle',
                  ]);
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
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, busy at its load 3.50, not under its load 3, then here, its timers held, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '3.50', free: 6000);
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
      mac: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=3G MIN_AVAILABLE_MB=1024 $scripts/guard.sh' }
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
            'when you land S80, mac-host asked and found busy, then S81 while S80\'s check waits, mac-host gone away and the minute its answer holds passed, mac-host asked again, and again a minute later, and each check passes,',
            () {
              late List<String> checked;
              late List<String> told;

              setUpAll(() async {
                await pool.land('S80');
                await until(
                  () => timers.running.contains(Units.hostAskEvery),
                  what: 'mac-host\'s first answer',
                );
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await hosts.away('mac-host');
                timers.fireFor(Units.hostAskEvery);
                await pool.land('S81');
                await until(
                  () =>
                      hosts.sessions('mac-host').length == 2 &&
                      timers.running.contains(Units.hostAskEvery),
                  what: 'mac-host\'s second answer',
                );
                timers.fireFor(Units.hostAskEvery);
                await until(
                  () =>
                      hosts.sessions('mac-host').length == 3 &&
                      timers.running.contains(Units.hostAskEvery),
                  what: 'mac-host\'s third answer',
                );
                await sayAt(s80, 'pass');
                final s81 = (await untilGated(pool.scripts, 2)).last;
                await sayAt(s81, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                checked = [
                  for (final check in gatedChecks(pool.scripts))
                    check.worktree == '$home/checker' ? 'mac' : 'here',
                ];
                told = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('checker mac,')) line,
                ];
              });

              test('then here checked S80, then S81.', () {
                expect(checked, ['here', 'here']);
              });

              test(
                'then the log said once why mac takes no land as it\'s busy, then once as it\'s away, ssh couldn\'t reach mac-host.',
                () {
                  expect(told, [
                    'checker mac, on mac-host, takes no land: it\'s busy: its '
                        'load is 3.50, not under its 3',
                    'checker mac, on mac-host, takes no land: it\'s away: '
                        'ssh: connect to host mac-host port 22: Connection refused',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers mac, on host mac-host, a Mac of 8192 MB, idle with 7000 MB free, its guard words of profile small alone, its checks expecting 6144 MB with no runs there and its guard keeping 6144 MB free, then here, its timers held, '
        'and S80 and S81, writing server/s80.txt and server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 7000);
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
      mac: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard $scripts/guard.sh' }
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
            'when you land S80, mac-host asked, then S81 once S80 landed and the minute mac-host\'s answer holds passed, mac-host asked again, and each check passes,',
            () {
              late List<String> wakes;
              late List<String> told;
              late List<String> checked;

              setUpAll(() async {
                await pool.land('S80');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith('checker mac, on mac-host,'),
                  ),
                  what: 'mac-host\'s answer',
                );
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await sayAt(s80, 'pass');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                timers.fireFor(Units.hostAskEvery);
                await pool.land('S81');
                await until(
                  () => hosts.sessions('mac-host').length == 2,
                  what: 'mac-host asked again',
                );
                final s81 = (await untilGated(pool.scripts, 2)).last;
                await sayAt(s81, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                wakes = [
                  for (final line in await pool.world.wakesOf(pool.coordinator))
                    if (line.startsWith('checker mac,')) line,
                ];
                told = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('checker mac,')) line,
                ];
                checked = [
                  for (final check in gatedChecks(pool.scripts))
                    check.worktree == '$home/checker' ? 'mac' : 'here',
                ];
              });

              test(
                'then you were woken once, with the figures that never fit mac-host and what in team.yaml sizes them.',
                () {
                  expect(wakes, [
                    'checker mac, on mac-host, never takes a land: the 6144 '
                        'MB its checks expect and the 6144 MB its guard keeps '
                        'free come to 12288 MB, not under its 8192 MB · size '
                        'its guard words in team.yaml to fit it: MAX_MEMORY, '
                        'what its checks expect with no runs there yet, and '
                        'MIN_AVAILABLE_MB, what its guard keeps free',
                  ]);
                },
              );

              test(
                'then the log said once why mac takes no land, with the same figures.',
                () {
                  expect(told, [
                    'checker mac, on mac-host, takes no land: its checks never '
                        'fit it: the 6144 MB they expect and the 6144 MB its '
                        'guard keeps free come to 12288 MB, not under its 8192 '
                        'MB',
                  ]);
                },
              );

              test('then here checked S80, then S81.', () {
                expect(checked, ['here', 'here']);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check waits at a gate of its own, passing once it says pass, '
        'and its checkers here, then mac, on host mac-host, idle with 5000 MB free, whose guard stops each run there as it starts, its free memory under the 1024 MB it keeps free, its timers held, '
        'and S80, S81 and S82, writing server/s80.txt, server/s81.txt and server/s82.txt, passed,',
        () {
          late StandInHosts hosts;
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            final home = await hosts.host('mac-host', load: '0.40', free: 5000);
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
      here: {}
      mac: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=3G MIN_AVAILABLE_MB=1024 $scripts/stopping.sh' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
                'S82': {'server/s82.txt': 'S82\n'},
              },
            );
            // A guard that stops its run as it starts, as the Mac's does
            // once its free memory falls under what it keeps free: it says
            // why in GUARD_STOPPED, and the run ends on its TERM.
            writeExecutable('${pool.scripts}/stopping.sh', r'''#!/bin/bash
echo "$(pwd -P)" >> "$(dirname "$0")/stopped-runs"
printf '%s\n' 'MemAvailable 900 MB < 1024 MB' > "$GUARD_STOPPED"
exit 143
''');
          });

          group(
            'when you land S80, checked here, then S81, checked on mac while S80\'s check waits, its guard stopping it, '
            'then, the minute mac-host\'s answer holds passed, S82, and each check here passes in turn,',
            () {
              late List<String> back;
              late List<String> checkedHere;
              late List<UnitStatus> statuses;
              late List<String> findings;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S81 goes back to the queue\'s front',
                    ),
                  ),
                  what: 'S81 back',
                );
                timers.fireFor(Units.hostAskEvery);
                await pool.land('S82');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S82 goes back to the queue\'s front',
                    ),
                  ),
                  what: 'S82 back',
                );
                await sayAt(s80, 'pass');
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                final third = (await untilGated(pool.scripts, 3)).last;
                await sayAt(third, 'pass');
                await pool.untilLanded('S82');
                await pool.world.units.lands;
                back = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('the land of ')) line,
                ];
                checkedHere = [
                  for (final check in [s80, second, third])
                    await pool.unitOf(check),
                ];
                statuses = [
                  for (final name in ['S80', 'S81', 'S82'])
                    (await pool.world.unitOf(pool.coordinator, name)).status,
                ];
                findings = [
                  for (final watch in pool.world.watchesOf(pool.implementer))
                    for (final line in watch)
                      if (line.contains(' findings')) line,
                ];
                landed = await pool.landed();
              });

              test(
                'then S81, then S82, went back to the queue\'s front as mac\'s guard stopped each, mac never taking S81 again.',
                () {
                  expect(back, [
                    'the land of S81 goes back to the queue\'s front: its '
                        'check on mac didn\'t end there: its guard there '
                        'stopped it: MemAvailable 900 MB < 1024 MB',
                    'the land of S82 goes back to the queue\'s front: its '
                        'check on mac didn\'t end there: its guard there '
                        'stopped it: MemAvailable 900 MB < 1024 MB',
                  ]);
                },
              );

              test('then here checked S80, then S81, then S82.', () {
                expect(checkedHere, ['S80', 'S81', 'S82']);
              });

              test(
                'then none of their units failed: all three landed, and server-implementer got no findings.',
                () {
                  expect(
                    [statuses, findings],
                    [
                      [UnitStatus.landed, UnitStatus.landed, UnitStatus.landed],
                      isEmpty,
                    ],
                  );
                },
              );

              test('then main holds S80, S81, then S82.', () {
                expect(landed, [
                  'feat: Add S80',
                  'feat: Add S81',
                  'feat: Add S82',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and its checkers here, of part server alone, then mac, on host mac-host, idle with 5000 MB free, its timers held, '
        'and S80, writing app/s80.txt, passed,',
        () {
          late StandInHosts hosts;
          late String home;
          late HeldTimers timers;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 5000);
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
      app: { paths: [app/], check: '${ownGateCheck(scripts, 'app')}' }
    checkers:
      here: { parts: [server] }
      mac: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=3G MIN_AVAILABLE_MB=1024 $scripts/guard.sh' }
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked on mac, its connection to mac-host dropped mid-check as mac-host goes away, mac-host back once the minute its answer holds passed, and S80\'s next check passes,',
            () {
              late List<String> checkedOn;
              late List<String> landed;

              setUpAll(() async {
                await pool.land('S80');
                final first = (await untilGated(pool.scripts, 1)).single;
                await hosts.away('mac-host');
                await hosts.dropCheck('mac-host');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S80 goes back to the queue\'s front',
                    ),
                  ),
                  what: 'S80 back',
                );
                await hosts.back('mac-host');
                timers.fireFor(Units.hostAskEvery);
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.untilLanded('S80');
                await pool.world.units.lands;
                checkedOn = [
                  for (final check in [first, second])
                    check.worktree == '$home/checker' ? 'mac' : 'here',
                ];
                landed = await pool.landed();
              });

              test(
                'then mac checked S80 again, as no checker here takes its part app.',
                () {
                  expect(checkedOn, ['mac', 'mac']);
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
        'Given a team whose project app lands on main, with parts server, of server/, and app, of app/, each part\'s check waiting at a gate of its own, passing once it says pass, '
        'and its checkers here, then mac, on host mac-host, idle with 5000 MB free, whose prepare fails there, its last line that ruddr_client needs a newer Dart, '
        'and S80, writing app/s80.txt, and S81, writing server/s81.txt, passed,',
        () {
          late StandInHosts hosts;
          late LandPool pool;

          setUpAll(() async {
            hosts = await StandInHosts.make();
            final home = await hosts.host('mac-host', load: '0.40', free: 5000);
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
      mac: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=3G MIN_AVAILABLE_MB=1024 $scripts/guard.sh', prepare: 'echo fetching the packages; echo "Because ruddr_client requires SDK version ^3.12.2, version solving failed." >&2; exit 65' }
''',
              passed: {
                'S80': {'app/s80.txt': 'S80\n'},
                'S81': {'server/s81.txt': 'S81\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group(
            'when you land S80, checked here, then S81, taken by mac while S80\'s check waits, its prepare failing, and each check here passes in turn,',
            () {
              late List<String> back;
              late List<String> checkedHere;
              late List<String> guarded;
              late UnitStatus s81;
              late List<String> findings;

              setUpAll(() async {
                await pool.land('S80');
                final s80 = (await untilGated(pool.scripts, 1)).single;
                await pool.land('S81');
                await until(
                  () => pool.world.logLines.any(
                    (line) => line.startsWith(
                      'the land of S81 goes back to the queue\'s front',
                    ),
                  ),
                  what: 'S81 back',
                );
                await sayAt(s80, 'pass');
                final second = (await untilGated(pool.scripts, 2)).last;
                await sayAt(second, 'pass');
                await pool.untilLanded('S81');
                await pool.world.units.lands;
                back = [
                  for (final line in pool.world.logLines)
                    if (line.startsWith('the land of ')) line,
                ];
                checkedHere = [
                  for (final check in [s80, second]) await pool.unitOf(check),
                ];
                guarded = guardedIn(pool.scripts);
                s81 = (await pool.world.unitOf(pool.coordinator, 'S81')).status;
                findings = [
                  for (final watch in pool.world.watchesOf(pool.implementer))
                    for (final line in watch)
                      if (line.contains(' findings')) line,
                ];
              });

              test(
                'then S81 went back to the queue\'s front, mac away for it, with its prepare\'s last line.',
                () {
                  expect(back, [
                    'the land of S81 goes back to the queue\'s front: its '
                        'check on mac didn\'t end there: its prepare failed '
                        'there (exit 65): Because ruddr_client requires SDK '
                        'version ^3.12.2, version solving failed.',
                  ]);
                },
              );

              test(
                'then nothing ran under mac\'s guard: its check never started there.',
                () {
                  expect(guarded, isEmpty);
                },
              );

              test('then here checked S80, then S81.', () {
                expect(checkedHere, ['S80', 'S81']);
              });

              test(
                'then S81\'s unit never failed: it landed, and server-implementer got no findings.',
                () {
                  expect([s81, findings], [UnitStatus.landed, isEmpty]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a team whose project app lands on main, with a part server, of server/, whose check runs s438-mark, then waits at a gate of its own, passing once it says pass, '
        'and its one checker mac, on host mac-host, idle, whose prepare enters the tree\'s folder server/, then puts its tools folder, holding s438-mark, first on its PATH, '
        'and S80, writing server/s80.txt, passed,',
        () {
          late String home;
          late LandPool pool;

          setUpAll(() async {
            final hosts = await StandInHosts.make();
            home = await hosts.host('mac-host', load: '0.40', free: 5000);
            await Directory('$home/tools').create();
            writeExecutable(
              '$home/tools/s438-mark',
              '#!/bin/sh\necho "marked in \$(pwd -P)" > "\$HOME/marked"\n',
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
      server: { paths: [server/], check: 's438-mark && ${ownGateCheck(scripts, 'server')}' }
    checkers:
      mac: { host: mac-host, folder: checker, load: 3, guard: 'GUARD_PROFILE=small GUARD_STATE=$home/guard MAX_MEMORY=3G MIN_AVAILABLE_MB=1024 $scripts/guard.sh', prepare: 'cd server && export PATH="\$HOME/tools:\$PATH"' }
''',
              passed: {
                'S80': {'server/s80.txt': 'S80\n'},
              },
            );
            await writeStandInGuard(pool.scripts);
          });

          group('when you land S80, and its check passes on mac,', () {
            late String marked;
            late List<String> landed;

            setUpAll(() async {
              await pool.land('S80');
              await sayAt((await untilGated(pool.scripts, 1)).single, 'pass');
              await pool.untilLanded('S80');
              await pool.world.units.lands;
              marked = await File('$home/marked').readAsString();
              landed = await pool.landed();
            });

            test(
              'then the check found s438-mark on the PATH its prepare exported, and ran it at the top of mac-host\'s folder checker, not in server/.',
              () {
                expect(marked, 'marked in $home/checker\n');
              },
            );

            test('then main holds S80.', () {
              expect(landed, ['feat: Add S80']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
