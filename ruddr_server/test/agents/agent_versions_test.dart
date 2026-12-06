import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/installed_programs.dart';
import '../hc/support/waits.dart';
import '../support/executables.dart' show writeExecutable;
import '../transcripts/support/fixtures.dart';

/// The versions of Claude Code and Codex installed (S147; agents.md, Onto a
/// new Claude Code or Codex): each program's `--version`, as the launch
/// runs it, read as the server starts and every 30 minutes, and when each
/// was first read as it is.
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
          final versions = AgentVersions(
            shell: shell,
            checkFor: const Duration(seconds: 1),
            log: messages.add,
          );
          addTearDown(versions.close);

          await versions.read();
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

/// Kills, should it stay, the stand-in claude that wrote its pid in
/// [pidFile] (S327): none when the file is empty, as a check killed
/// between the shell's making it and its echo leaves it, and none once
/// that pid is no longer the stand-in's, whose STAND_IN names [pidFile]
/// ([_neverEnding]), as when it ended and the system gave its pid to
/// another process. A pid that ends and is given again between the read
/// and the kill isn't caught: the pid counter would have to come round,
/// and dart:io signals by pid alone.
Future<void> _stopStandIn(File pidFile) async {
  final pid = int.tryParse(
    pidFile.existsSync() ? pidFile.readAsStringSync().trim() : '',
  );
  if (pid == null) return;
  final List<int> variables;
  try {
    variables = await File('/proc/$pid/environ').readAsBytes();
  } on FileSystemException {
    return; // It ended, or it isn't ours to read.
  }
  // Any process's bytes, read as they come.
  final entries = utf8.decode(variables, allowMalformed: true).split('\x00');
  if (entries.contains('STAND_IN=${pidFile.path}')) {
    Process.killPid(pid, ProcessSignal.sigkill);
  }
}
