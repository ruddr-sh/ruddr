import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_programs.dart';
import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/installed_programs.dart';
import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../transcripts/support/fixtures.dart';
import 'support/codex_update_probe.dart';
import 'support/timer_gate.dart';

/// The versions of Claude Code and Codex installed (S147; agents.md, Onto a
/// new Claude Code or Codex): each program's `--version`, as the launch
/// runs it, read as the server starts and every 30 minutes, and when each
/// was first read as it is. Codex's own update, `codex update`, runs as
/// the server starts and a day after each run, the versions read again
/// at once (S436; other-agents.md, *Its updates*).
void main() {
  group(
    'Given claude printing "2.1.330 (Claude Code)", codex printing "codex-cli 0.169.0", agy printing "1.5.15" and no grok installed,',
    () {
      late InstalledPrograms programs;

      setUpAll(() {
        programs = InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: 'codex-cli 0.169.0',
          antigravity: '1.5.15',
          grok: null,
        );
      });

      group('when the versions are read at 17:00,', () {
        late AgentVersions versions;

        setUpAll(() async {
          versions = AgentVersions(
            run: programs.run,
            now: () => DateTime.utc(2026, 11, 21, 17),
          );
          addTearDown(versions.close);
          await versions.read();
        });

        test(
          'then Claude Code\'s is 2.1.330, Codex\'s 0.169.0 and Antigravity\'s 1.5.15, each found at 17:00.',
          () {
            expect(
              [
                (
                  versions.installed(AgentKind.claude),
                  versions.foundAt(AgentKind.claude),
                ),
                (
                  versions.installed(AgentKind.codex),
                  versions.foundAt(AgentKind.codex),
                ),
                (
                  versions.installed(AgentKind.antigravity),
                  versions.foundAt(AgentKind.antigravity),
                ),
              ],
              [
                ('2.1.330', DateTime.utc(2026, 11, 21, 17)),
                ('0.169.0', DateTime.utc(2026, 11, 21, 17)),
                ('1.5.15', DateTime.utc(2026, 11, 21, 17)),
              ],
            );
          },
        );

        test('then each program was asked for its version.', () {
          expect(programs.asked, [
            'claude --version',
            'codex --version',
            'agy --version',
            'grok --version',
          ]);
        });
      });
    },
  );

  test(
    'Given claude printing "2.1.330 (Claude Code)" and no codex installed, '
    'when the versions are read, '
    'then Claude Code\'s is 2.1.330 and Codex has none.',
    () async {
      final versions = AgentVersions(
        run: InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: null,
        ).run,
      );
      addTearDown(versions.close);

      await versions.read();

      expect(
        [
          versions.installed(AgentKind.claude),
          versions.installed(AgentKind.codex),
        ],
        ['2.1.330', null],
      );
    },
  );

  group(
    'Given a machine with claude printing "2.1.330 (Claude Code)", and no Codex on it,',
    () {
      late InstalledPrograms programs;
      late Set<AgentKind> here;
      late List<String> logged;
      late AgentVersions versions;

      setUp(() {
        programs = InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: null,
        );
        here = {AgentKind.claude};
        logged = [];
        versions = AgentVersions(
          run: programs.run,
          mayBeHere: (program) => here.contains(program.kind),
          log: logged.add,
        );
        addTearDown(versions.close);
      });

      test(
        'when the versions are read, and the programs\' updates run, '
        'then claude alone is asked, and the log tells of it alone.',
        () async {
          await versions.read();
          await versions.update();

          expect(
            [programs.asked, logged],
            [
              ['claude --version'],
              ['claude 2.1.330 is installed'],
            ],
          );
        },
      );

      test(
        'when you install Codex 0.169.0 after a read, and the versions are read again, '
        'then Codex\'s is 0.169.0.',
        () async {
          await versions.read();
          programs.codex = 'codex-cli 0.169.0';
          here.add(AgentKind.codex);
          await versions.read();

          expect(versions.installed(AgentKind.codex), '0.169.0');
        },
      );

      test(
        'when you remove claude after a read, and the versions are read again, '
        'then it has none.',
        () async {
          await versions.read();
          here.remove(AgentKind.claude);
          await versions.read();

          expect(versions.installed(AgentKind.claude), isNull);
        },
      );
    },
  );

  test(
    'Given a login shell whose own files print "nvm 0.39.0" before claude prints "2.1.330 (Claude Code)", '
    'when the versions are read, '
    'then Claude Code\'s is 2.1.330.',
    () async {
      final versions = AgentVersions(
        run: InstalledPrograms(
          claude: 'nvm 0.39.0\n2.1.330 (Claude Code)',
          codex: 'codex-cli 0.169.0',
        ).run,
      );
      addTearDown(versions.close);

      await versions.read();

      expect(versions.installed(AgentKind.claude), '2.1.330');
    },
  );

  group(
    'Given claude printing "2.1.330 (Claude Code)" as the versions start at 17:00,',
    () {
      late FakeClock clock;
      late InstalledPrograms programs;
      late AgentVersions versions;

      setUp(() async {
        clock = FakeClock(DateTime.utc(2026, 11, 21, 17));
        programs = InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: 'codex-cli 0.169.0',
        );
        versions = AgentVersions(
          run: programs.run,
          now: clock.now,
          timer: clock.timer,
        );
        addTearDown(versions.close);
        await versions.start();
      });

      test(
        'when claude prints "2.1.331 (Claude Code)" and the clock reaches 17:30, '
        'then Claude Code\'s is 2.1.331, found at 17:30.',
        () async {
          programs.claude = '2.1.331 (Claude Code)';

          clock.moveTo(DateTime.utc(2026, 11, 21, 17, 30));
          await until(() => versions.installed(AgentKind.claude) == '2.1.331');

          expect(
            versions.foundAt(AgentKind.claude),
            DateTime.utc(2026, 11, 21, 17, 30),
          );
        },
      );

      test(
        'when the clock reaches 17:30 with claude printing the same, '
        'then Claude Code\'s is still 2.1.330, found at 17:00.',
        () async {
          clock.moveTo(DateTime.utc(2026, 11, 21, 17, 30));
          await until(
            () =>
                programs.asked
                    .where((ask) => ask == 'claude --version')
                    .length ==
                2,
          );

          expect(
            (
              versions.installed(AgentKind.claude),
              versions.foundAt(AgentKind.claude),
            ),
            ('2.1.330', DateTime.utc(2026, 11, 21, 17)),
          );
        },
      );
    },
  );

  group(
    'Given claude a program whose --version never ends, and codex printing "codex-cli 0.169.0", each found on the shell\'s PATH, which holds them alone,',
    () {
      late List<String> shell;
      late File claudePid;

      setUp(() async {
        final folder = await scratchFolder();
        claudePid = File('${folder.path}/claude.pid');
        shell = await _shellFinding(
          folder,
          claude: _neverEnding(claudePid),
          codex: '#!/bin/sh\necho "codex-cli 0.169.0"\n',
        );
        addTearDown(() => _stopStandIn(claudePid));
      });

      /// Whether the process [pid] names, once it's written, still runs.
      bool runs(File pid) {
        final named = pid.existsSync() ? pid.readAsStringSync().trim() : '';
        return named.isNotEmpty && Directory('/proc/$named').existsSync();
      }

      test(
        'when the versions are read with a second for each check, '
        'then claude\'s check is killed at its second, and Claude Code has no version.',
        () async {
          final messages = <String>[];
          final second = TimerGate(const Duration(seconds: 1));
          final versions = AgentVersions(
            shell: shell,
            checkFor: second.delay,
            log: messages.add,
          );
          addTearDown(versions.close);

          final reading = second.run(versions.read);
          // Claude's check is the first, and the others wait for its end.
          await _secondPasses(second, once: () => runs(claudePid));
          await reading;
          await until(() => !runs(claudePid), what: 'claude\'s check to end');

          expect(messages, contains(contains('claude ran over its time')));
          expect(
            (
              versions.installed(AgentKind.claude),
              versions.installed(AgentKind.codex),
            ),
            (null, '0.169.0'),
          );
        },
      );

      test(
        'when the versions close as soon as a read begins, '
        'then the read ends, and claude\'s check doesn\'t stay running.',
        () async {
          final versions = AgentVersions(shell: shell);
          final reading = versions.read();

          await versions.close();
          await reading;

          expect(runs(claudePid), isFalse);
        },
      );

      test(
        'when the versions close while claude\'s check runs, '
        'then that check ends with them.',
        () async {
          final versions = AgentVersions(shell: shell);
          final reading = versions.read();
          await until(() => runs(claudePid), what: 'claude\'s check to start');

          await versions.close();
          await reading;

          expect(runs(claudePid), isFalse);
        },
      );
    },
  );

  group(
    'Given claude a program whose --version never ends, held once the shell has made its pid file and before it writes it, as a check killed there leaves the file, and codex printing "codex-cli 0.169.0", each found on the shell\'s PATH, which holds them alone,',
    () {
      late List<String> shell;
      late File claudePid;

      setUp(() async {
        final folder = await scratchFolder();
        claudePid = File('${folder.path}/claude.pid');
        // A fifo no test writes: its read waits for good.
        final gate = '${folder.path}/gate';
        final made = await Process.run('mkfifo', [gate]);
        if (made.exitCode != 0) throw StateError('${made.stderr}');
        shell = await _shellFinding(
          folder,
          claude:
              '#!/bin/sh\nexec 3> "${claudePid.path}"\nread -r held < "$gate"\n'
              'echo \$\$ >&3\nexec /bin/sleep 600\n',
          codex: '#!/bin/sh\necho "codex-cli 0.169.0"\n',
        );
        addTearDown(() => _stopStandIn(claudePid));
      });

      test(
        'when the versions close once claude\'s check has made its pid file, '
        'then the read ends, the file still empty.',
        () async {
          final versions = AgentVersions(shell: shell);
          final reading = versions.read();
          await until(
            () => claudePid.existsSync(),
            what: 'claude\'s check to make its pid file',
          );

          await versions.close();
          await reading;

          expect(claudePid.readAsStringSync(), '');
        },
      );
    },
  );

  group(
    'Given claude\'s stand-in that never ends, started through the shell, its pid written in its file,',
    () {
      late File claudePid;
      late Process standIn;

      setUp(() async {
        final folder = await scratchFolder();
        claudePid = File('${folder.path}/claude.pid');
        final shell = await _shellFinding(
          folder,
          claude: _neverEnding(claudePid),
          codex: '#!/bin/sh\necho "codex-cli 0.169.0"\n',
        );
        standIn = await Process.start(shell.first, [
          ...shell.skip(1),
          'claude',
          '--version',
        ]);
        addTearDown(() => standIn.kill(ProcessSignal.sigkill));
        await until(
          () =>
              claudePid.existsSync() &&
              claudePid.readAsStringSync().trim() == '${standIn.pid}',
          what: 'the stand-in\'s pid',
        );
      });

      test(
        'when the teardown stops claude\'s stand-in by that file, and the test then ends it with SIGTERM, '
        'then it ended by the teardown\'s SIGKILL.',
        () async {
          await _stopStandIn(claudePid);
          standIn.kill(ProcessSignal.sigterm);
          final ended = await standIn.exitCode.timeout(hangAfter);

          expect(ended, -ProcessSignal.sigkill.signalNumber);
        },
      );
    },
  );

  group(
    'Given a process the test started that isn\'t claude\'s stand-in, never ending, on the same PATH, its pid in claude\'s pid file, as a pid the system gave another since,',
    () {
      late File claudePid;
      late Process other;

      setUp(() async {
        final folder = await scratchFolder();
        claudePid = File('${folder.path}/claude.pid');
        other = await Process.start(
          '/bin/sleep',
          ['600'],
          environment: {'PATH': folder.path},
          includeParentEnvironment: false,
        );
        addTearDown(() => other.kill(ProcessSignal.sigkill));
        claudePid.writeAsStringSync('${other.pid}\n');
      });

      test(
        'when the teardown stops claude\'s stand-in by that file, and the test then ends that process with SIGTERM, '
        'then it ended by that SIGTERM: the teardown spared it.',
        () async {
          await _stopStandIn(claudePid);
          other.kill(ProcessSignal.sigterm);
          final ended = await other.exitCode.timeout(hangAfter);

          expect(ended, -ProcessSignal.sigterm.signalNumber);
        },
      );
    },
  );

  group(
    'Given claude printing "2.1.330 (Claude Code)", codex printing "codex-cli 0.169.0", agy printing "1.5.15" and grok printing "0.9.4", and codex update installing Codex 0.177.3, printing what S436\'s probe\'s did,',
    () {
      late FakeClock clock;
      late InstalledPrograms programs;
      late AgentVersions versions;

      setUp(() {
        clock = FakeClock(DateTime.utc(2026, 12, 11, 17));
        programs = InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: 'codex-cli 0.169.0',
          antigravity: '1.5.15',
          grok: '0.9.4',
        );
        programs.updates['codex'] = (
          exitCode: 0,
          stdout: CodexUpdateProbe.updated,
          stderr: '',
          installs: 'codex-cli 0.177.3',
        );
        versions = AgentVersions(
          run: programs.run,
          now: clock.now,
          timer: clock.timer,
        );
        addTearDown(versions.close);
      });

      group('when the versions start at 17:00,', () {
        setUp(() async {
          await versions.start();
          await until(
            () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
            what: 'the next update to wait for its day',
          );
        });

        test(
          'then codex update ran once, after the first read of each version, and Codex\'s alone was read again after it, no other program\'s update run (S436).',
          () {
            expect(programs.asked, [
              'claude --version',
              'codex --version',
              'agy --version',
              'grok --version',
              'codex update',
              'codex --version',
            ]);
          },
        );

        test('then Codex\'s is 0.177.3, found at 17:00 (S436).', () {
          expect(
            (
              versions.installed(AgentKind.codex),
              versions.foundAt(AgentKind.codex),
            ),
            ('0.177.3', DateTime.utc(2026, 12, 11, 17)),
          );
        });
      });

      group(
        'when the versions start at 17:00, and the clock then reaches 16:59 the next day,',
        () {
          setUp(() async {
            await versions.start();
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
              what: 'the next update to wait for its day',
            );
            clock.moveTo(DateTime.utc(2026, 12, 12, 16, 59));
            await until(
              () =>
                  programs.asked
                      .where((ask) => ask == 'grok --version')
                      .length ==
                  2,
              what: 'the read due at 17:30 to end',
            );
          });

          test('then codex update has run once alone (S436).', () {
            expect(
              programs.asked.where((ask) => ask == 'codex update').length,
              1,
            );
          });
        },
      );

      group(
        'when the versions start at 17:00, and the clock then reaches 17:00 the next day,',
        () {
          setUp(() async {
            await versions.start();
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
              what: 'the next update to wait for its day',
            );
            clock.moveTo(DateTime.utc(2026, 12, 12, 17));
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 13, 17)),
              what: 'the update after it to wait for its day',
            );
          });

          test('then codex update has run a second time (S436).', () {
            expect(
              programs.asked.where((ask) => ask == 'codex update').length,
              2,
            );
          });
        },
      );
    },
  );

  group(
    'Given codex printing "codex-cli 0.169.0", whose update ends 1 offline, printing what S436\'s probe\'s did, and no other program installed,',
    () {
      late FakeClock clock;
      late InstalledPrograms programs;
      late List<String> messages;
      late AgentVersions versions;

      setUp(() {
        clock = FakeClock(DateTime.utc(2026, 12, 11, 17));
        programs = InstalledPrograms(claude: null, codex: 'codex-cli 0.169.0');
        programs.updates['codex'] = (
          exitCode: 1,
          stdout: CodexUpdateProbe.offline,
          stderr: CodexUpdateProbe.offlineErrors,
          installs: null,
        );
        messages = <String>[];
        versions = AgentVersions(
          run: programs.run,
          now: clock.now,
          timer: clock.timer,
          log: messages.add,
        );
        addTearDown(versions.close);
      });

      group('when the versions start at 17:00,', () {
        setUp(() async {
          await versions.start();
          await until(
            () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
            what: 'the next update to wait for its day',
          );
        });

        test(
          'then its failure is logged with its exit and the last line it wrote to stderr (S436).',
          () {
            expect(
              messages,
              contains(
                r'codex update failed: exit 1, Error: `sh -c '
                r"'s=$(curl -fsSL https://chatgpt.com/codex/install.sh) && "
                r'CODEX_NON_INTERACTIVE=1 eval "$s"'
                r"'` failed with status exit status: 6",
              ),
            );
          },
        );

        test('then Codex\'s is still 0.169.0 (S436).', () {
          expect(versions.installed(AgentKind.codex), '0.169.0');
        });
      });

      group(
        'when the versions start at 17:00, and the clock then reaches 17:00 the next day,',
        () {
          setUp(() async {
            await versions.start();
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
              what: 'the next update to wait for its day',
            );
            clock.moveTo(DateTime.utc(2026, 12, 12, 17));
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 13, 17)),
              what: 'the update after it to wait for its day',
            );
          });

          test('then codex update has run again (S436).', () {
            expect(
              programs.asked.where((ask) => ask == 'codex update').length,
              2,
            );
          });
        },
      );
    },
  );

  group(
    'Given codex a program whose update starts a child and never ends, the two writing their pids, and whose --version prints "codex-cli 0.169.0", found on the shell\'s PATH, which holds it alone with claude printing "2.1.330 (Claude Code)",',
    () {
      late List<String> shell;
      late File pids;
      late FakeClock clock;
      late List<String> messages;

      setUp(() async {
        final folder = await scratchFolder();
        pids = File('${folder.path}/codex.pids');
        shell = await _shellFinding(
          folder,
          claude: '#!/bin/sh\necho "2.1.330 (Claude Code)"\n',
          codex: _updateNeverEnding(pids),
        );
        addTearDown(() => _stopStandIn(pids));
        clock = FakeClock(DateTime.utc(2026, 12, 11, 17));
        messages = <String>[];
      });

      group(
        'when the versions start at 17:00 with a second for each update, its group started by Linux\'s setsid,',
        () {
          late AgentVersions versions;

          setUp(() async {
            final second = TimerGate(const Duration(seconds: 1));
            versions = AgentVersions(
              shell: shell,
              updateFor: second.delay,
              group: AgentVersions.groupOn(macOS: false),
              now: clock.now,
              timer: clock.timer,
              log: messages.add,
            );
            addTearDown(versions.close);
            await second.run(versions.start);
            await _secondPasses(second, once: () => _pidsIn(pids).length == 2);
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
              what: 'the next update to wait for its day',
            );
            // Its time over, the versions send the group its kill, and each
            // process ends as the system takes it down after (L524).
            await until(
              () => !_pidsIn(pids).any(_alive),
              what: 'the update and its child to end',
            );
          });

          test(
            'then the update and the child it started have both ended (S436).',
            () {
              expect(_pidsIn(pids).map(_alive).toList(), [false, false]);
            },
          );

          test('then its run is logged as over its time (S436).', () {
            expect(messages, contains(contains('codex ran over its time')));
          });

          test('then Codex\'s is still 0.169.0 (S436).', () {
            expect(versions.installed(AgentKind.codex), '0.169.0');
          });
        },
      );

      group(
        'when the versions start at 17:00 with a second for each update, its group started by Linux\'s setsid, and the clock then reaches 17:00 the next day,',
        () {
          setUp(() async {
            final second = TimerGate(const Duration(seconds: 1));
            final versions = AgentVersions(
              shell: shell,
              updateFor: second.delay,
              group: AgentVersions.groupOn(macOS: false),
              now: clock.now,
              timer: clock.timer,
              log: messages.add,
            );
            addTearDown(versions.close);
            await second.run(versions.start);
            await _secondPasses(second, once: () => _pidsIn(pids).length == 2);
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
              what: 'the next update to wait for its day',
            );
            second.run(() => clock.moveTo(DateTime.utc(2026, 12, 12, 17)));
            await _secondPasses(second, once: () => _pidsIn(pids).length == 4);
            await until(
              () => clock.waiting.contains(DateTime.utc(2026, 12, 13, 17)),
              what: 'the update after it to wait for its day',
            );
          });

          test(
            'then its update has run again, its pids and its child\'s written a second time (S436).',
            () {
              expect(_pidsIn(pids), hasLength(4));
            },
          );
        },
      );

      test(
        'when the versions start with a second for each update, its group started by macOS\'s form, perl\'s setpgrp, '
        'then the update and the child it started have both ended (S436).',
        () async {
          final second = TimerGate(const Duration(seconds: 1));
          final versions = AgentVersions(
            shell: shell,
            updateFor: second.delay,
            group: AgentVersions.groupOn(macOS: true),
            now: clock.now,
            timer: clock.timer,
            log: messages.add,
          );
          addTearDown(versions.close);

          await second.run(versions.start);
          await _secondPasses(second, once: () => _pidsIn(pids).length == 2);
          await until(
            () => clock.waiting.contains(DateTime.utc(2026, 12, 12, 17)),
            what: 'the next update to wait for its day',
          );
          // Its time over, the versions send the group its kill, and each
          // process ends as the system takes it down after (L524).
          await until(
            () => !_pidsIn(pids).any(_alive),
            what: 'the update and its child to end',
          );

          expect(_pidsIn(pids).map(_alive).toList(), [false, false]);
        },
      );

      test(
        'when the versions close while its update runs, '
        'then the update and the child it started end with them (S436).',
        () async {
          final versions = AgentVersions(
            shell: shell,
            group: AgentVersions.groupOn(macOS: false),
            log: messages.add,
          );
          final updating = versions.update();
          await until(
            () => _pidsIn(pids).length == 2,
            what: 'the update and its child to write their pids',
          );

          await versions.close();
          await updating;
          // The close sends the group its kill, and each process ends as
          // the system takes it down after (L523).
          await until(
            () => !_pidsIn(pids).any(_alive),
            what: 'the update and its child to end',
          );

          expect(_pidsIn(pids).map(_alive).toList(), [false, false]);
        },
      );
    },
  );

  group(
    'Given codex a program whose update starts a child that holds its output open, then ends at once, the two writing their pids, found on the shell\'s PATH, which holds it alone with claude printing "2.1.330 (Claude Code)",',
    () {
      late File pids;
      late List<String> messages;
      late AgentVersions versions;
      late TimerGate second;

      setUp(() async {
        final folder = await scratchFolder();
        pids = File('${folder.path}/codex.pids');
        final shell = await _shellFinding(
          folder,
          claude: '#!/bin/sh\necho "2.1.330 (Claude Code)"\n',
          codex: _updateLeavingChild(pids),
        );
        addTearDown(() => _stopStandIn(pids));
        messages = <String>[];
        second = TimerGate(const Duration(seconds: 1));
        versions = AgentVersions(
          shell: shell,
          updateFor: second.delay,
          group: AgentVersions.groupOn(macOS: false),
          log: messages.add,
        );
        addTearDown(versions.close);
      });

      group('when the versions update with a second for each update,', () {
        setUp(() async {
          final updating = second.run(versions.update);
          // Both wrote their pids, and the update has ended, its child on.
          await _secondPasses(
            second,
            once: () =>
                _pidsIn(pids).length == 2 &&
                _pidsIn(pids).where(_alive).length == 1,
          );
          await updating;
          // Its time over, the versions send the group its kill, and the
          // child ends as the system takes it down after (L524).
          await until(
            () => !_pidsIn(pids).any(_alive),
            what: 'the update and its child to end',
          );
        });

        test(
          'then its run is logged as over its time, its output still open at its second (S436).',
          () {
            expect(messages, contains(contains('codex ran over its time')));
          },
        );

        test(
          'then the child that held its output has ended with its group (S436).',
          () {
            expect(_pidsIn(pids).map(_alive).toList(), [false, false]);
          },
        );
      });
    },
  );

  test(
    'Given codex a program whose update writes "no network" to stderr after a byte no UTF-8 holds, and ends with 1, found on the shell\'s PATH, which holds it alone with claude printing "2.1.330 (Claude Code)", '
    'when the versions update, '
    'then its failure is logged with that line, the byte read as any other (S436).',
    () async {
      final shell = await _shellFinding(
        await scratchFolder(),
        claude: '#!/bin/sh\necho "2.1.330 (Claude Code)"\n',
        codex:
            '#!/bin/sh\n'
            'if [ "\$1" = update ]; then\n'
            '  printf \'\\377no network\\n\' >&2\n'
            '  exit 1\n'
            'fi\n'
            'echo "codex-cli 0.169.0"\n',
      );
      final messages = <String>[];
      final versions = AgentVersions(
        shell: shell,
        group: AgentVersions.groupOn(macOS: false),
        log: messages.add,
      );
      addTearDown(versions.close);

      await versions.update();

      expect(
        messages,
        contains('codex update failed: exit 1, \u{FFFD}no network'),
      );
    },
  );

  test(
    'Given claude printing "2.1.330 (Claude Code)", its next check held until the test lets it answer, codex printing "codex-cli 0.169.0", and codex update installing 0.177.3, '
    'when the versions update, '
    'then Codex\'s 0.177.3 is read with claude\'s check still held, claude never asked (S436).',
    () async {
      final programs = InstalledPrograms(
        claude: '2.1.330 (Claude Code)',
        codex: 'codex-cli 0.169.0',
      );
      programs.updates['codex'] = (
        exitCode: 0,
        stdout: CodexUpdateProbe.updated,
        stderr: '',
        installs: 'codex-cli 0.177.3',
      );
      final claudeHeld = Completer<void>();
      programs.held['claude'] = claudeHeld;
      addTearDown(claudeHeld.complete);
      final versions = AgentVersions(run: programs.run);
      addTearDown(versions.close);

      await versions.update();

      expect(
        [versions.installed(AgentKind.codex), programs.asked],
        [
          '0.177.3',
          ['codex update', 'codex --version'],
        ],
      );
    },
  );

  test(
    'Given codex printing "codex-cli 0.169.0", its next check held once it has read its version, codex update installing 0.177.3, and no other program installed, '
    'when a read begins, the versions update while its check of codex is held, and that check then answers, '
    'then Codex\'s is 0.177.3, the held check\'s older answer telling nothing (S436).',
    () async {
      final programs = InstalledPrograms(
        claude: null,
        codex: 'codex-cli 0.169.0',
      );
      programs.updates['codex'] = (
        exitCode: 0,
        stdout: CodexUpdateProbe.updated,
        stderr: '',
        installs: 'codex-cli 0.177.3',
      );
      final codexHeld = Completer<void>();
      programs.held['codex'] = codexHeld;
      final versions = AgentVersions(run: programs.run);
      addTearDown(versions.close);

      final reading = versions.read();
      await until(
        () => programs.asked.contains('codex --version'),
        what: 'the read to check codex',
      );
      await versions.update();
      codexHeld.complete();
      await reading;

      expect(versions.installed(AgentKind.codex), '0.177.3');
    },
  );

  test(
    'Given the agents\' programs, '
    'when each is asked what updates it, '
    'then Codex names its update, and Claude Code, Antigravity and Grok, which update themselves, name none (S436).',
    () {
      expect(
        {
          for (final program in agentPrograms) program.kind: program.updateArgs,
        },
        {
          AgentKind.claude: null,
          AgentKind.codex: ['update'],
          AgentKind.antigravity: null,
          AgentKind.grok: null,
        },
      );
    },
  );

  test(
    'Given the versions 2.1.330, 2.2.0 and 0.169.0, '
    'when each is compared with the one it would move from, '
    'then it is newer only where a part, read as a number, is larger.',
    () {
      expect(
        [
          AgentVersions.newer('2.1.330', '2.1.99'),
          AgentVersions.newer('2.1.330', '2.1.330'),
          AgentVersions.newer('2.2.0', '2.1.330'),
          AgentVersions.newer('0.169.0', '0.170.0'),
        ],
        [true, false, true, false],
      );
    },
  );
}

/// The shell a check runs through, as hc's login shell would run it, with
/// [folder] alone on its PATH, where it writes the programs `claude` and
/// `codex`, the scripts [claude] and [codex]: no program installed here,
/// such as Antigravity's `agy`, is found (AGENTS.md, hc).
Future<List<String>> _shellFinding(
  Directory folder, {
  required String claude,
  required String codex,
}) async {
  for (final MapEntry(key: name, value: script) in {
    'claude': claude,
    'codex': codex,
  }.entries) {
    writeExecutable('${folder.path}/$name', script);
  }
  return ['/bin/sh', '-c', 'PATH="${folder.path}" exec "\$0" "\$@"'];
}

/// A stand-in claude whose `--version` never ends: it writes its pid in
/// [pidFile] and sleeps on, with STAND_IN naming [pidFile] among its
/// variables from its start, its sleep's too (S327), so the pid in that
/// file is known for its while it runs ([_stopStandIn]).
String _neverEnding(File pidFile) =>
    '#!/bin/sh\nSTAND_IN="${pidFile.path}" exec /bin/sh -c '
    '\'echo \$\$ > "\$STAND_IN"; exec /bin/sleep 600\'\n';

/// A stand-in codex whose `--version` prints "codex-cli 0.169.0", and
/// whose update starts a child that sleeps on and sleeps on itself, each
/// writing its pid in [pidFile], a line each, with STAND_IN naming
/// [pidFile] among their variables, so that [_stopStandIn] knows them
/// (S436).
String _updateNeverEnding(File pidFile) =>
    '#!/bin/sh\nexport STAND_IN="${pidFile.path}"\n'
    'if [ "\$1" = update ]; then\n'
    '  /bin/sh -c \'echo \$\$ >> "\$STAND_IN"; exec /bin/sleep 600\' &\n'
    '  echo \$\$ >> "\$STAND_IN"\n'
    '  exec /bin/sleep 600\n'
    'fi\n'
    'echo "codex-cli 0.169.0"\n';

/// A stand-in codex whose update starts a child that sleeps on, holding
/// the update's output open, and ends at once, each writing its pid in
/// [pidFile] as [_updateNeverEnding]'s do (S436).
String _updateLeavingChild(File pidFile) =>
    '#!/bin/sh\nexport STAND_IN="${pidFile.path}"\n'
    'if [ "\$1" = update ]; then\n'
    '  /bin/sh -c \'echo \$\$ >> "\$STAND_IN"; exec /bin/sleep 600\' &\n'
    '  echo \$\$ >> "\$STAND_IN"\n'
    '  exit 0\n'
    'fi\n'
    'echo "codex-cli 0.169.0"\n';

/// Has the [second] of a check or an update pass [once] its program is
/// where the test stops it, however late this machine runs it (S800;
/// mechanics only).
Future<void> _secondPasses(
  TimerGate second, {
  required bool Function() once,
}) async {
  await until(
    () => second.pending && once(),
    what: 'the program to be where its second ends it',
  );
  second.fire();
}

/// The pids written in [pidFile], one a line, none before it's made.
List<int> _pidsIn(File pidFile) => [
  if (pidFile.existsSync())
    for (final line in pidFile.readAsLinesSync()) ?int.tryParse(line.trim()),
];

/// Whether process [pid] still runs: there, and not ended, as one its
/// parent hasn't reaped yet has (its state `Z` in its `stat`).
bool _alive(int pid) {
  final String stat;
  try {
    stat = File('/proc/$pid/stat').readAsStringSync();
  } on FileSystemException {
    return false;
  }
  return !stat.substring(stat.lastIndexOf(')') + 2).startsWith('Z');
}

/// Kills, should it stay, each stand-in that wrote its pid in [pidFile], a
/// line each (S327, S436): none when the file is empty, as a check killed
/// between the shell's making it and its echo leaves it, and none once
/// that pid is no longer a stand-in's, whose STAND_IN names [pidFile]
/// ([_neverEnding], [_updateNeverEnding], [_updateLeavingChild]), as when
/// it ended and the system gave its pid to another process. A pid that ends and is given again
/// between the read and the kill isn't caught: the pid counter would have
/// to come round, and dart:io signals by pid alone.
Future<void> _stopStandIn(File pidFile) async {
  for (final pid in _pidsIn(pidFile)) {
    if ((await _variablesOf(pid)).contains('STAND_IN=${pidFile.path}')) {
      Process.killPid(pid, ProcessSignal.sigkill);
    }
  }
}

/// Process [pid]'s variables, as `/proc` shows them once any exec it is in
/// has set its new program up: none once it ended, or when it isn't ours
/// to read.
///
/// A stand-in writes its pid and then execs its sleep, and from the moment
/// the sleep replaces its memory until the kernel has laid out the sleep's
/// stack, its `environ` reads empty (L489: 209 of 1,000 reads right after
/// the pid was written, at a load of 34, each with `exe` already the
/// sleep). The kernel marks that stretch: `env_end` in its `stat` stays 0
/// until the stack is laid out, so an empty read is read again while it
/// does. A process whose variables are truly none has its `env_end` set,
/// and neither a kernel thread nor one ended has an exec under way.
Future<List<String>> _variablesOf(int pid) async {
  var variables = const <String>[];
  await until(() async {
    final environ = File('/proc/$pid/environ');
    try {
      var read = await environ.readAsBytes();
      if (read.isEmpty) {
        if (_execUnderWay(pid)) return false;
        // Its exec may have laid out the stack between the two reads.
        read = await environ.readAsBytes();
      }
      // Any process's bytes, read as they come.
      variables = utf8.decode(read, allowMalformed: true).split('\x00');
    } on FileSystemException {
      // It ended, or it isn't ours to read.
    }
    return true;
  }, what: 'process $pid\'s exec to set its program up');
  return variables;
}

/// Whether process [pid] is in an exec that hasn't laid out its new
/// program's stack yet ([_variablesOf]): running, not a kernel thread
/// (`PF_KTHREAD` in its flags), and its `env_end` still 0, the 9th and the
/// 51st of its `stat` (proc(5)).
bool _execUnderWay(int pid) {
  final String stat;
  try {
    stat = File('/proc/$pid/stat').readAsStringSync();
  } on FileSystemException {
    return false;
  }
  // The fields after the name, the 3rd on, whose parentheses may hold any.
  final fields = stat.substring(stat.lastIndexOf(')') + 2).split(' ');
  const kernelThread = 0x00200000;
  return fields[0] != 'Z' &&
      int.parse(fields[9 - 3]) & kernelThread == 0 &&
      fields[51 - 3].trim() == '0';
}
