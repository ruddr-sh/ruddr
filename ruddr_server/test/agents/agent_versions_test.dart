import 'dart:io';

import 'package:ruddr_server/src/agents/agent_versions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../chats/support/installed_programs.dart';
import '../hc/support/waits.dart';
import '../transcripts/support/fixtures.dart';

/// The versions of Claude Code and Codex installed (S147; agents.md, Onto a
/// new Claude Code or Codex): each program's `--version`, as the launch
/// runs it, read as the server starts and every 30 minutes, and when each
/// was first read as it is.
void main() {
  group(
    'Given claude printing "2.1.330 (Claude Code)", codex printing "codex-cli 0.169.0" and cursor-agent printing "2026.11.22-e9042b2",',
    () {
      late InstalledPrograms programs;

      setUpAll(() {
        programs = InstalledPrograms(
          claude: '2.1.330 (Claude Code)',
          codex: 'codex-cli 0.169.0',
          cursor: '2026.11.22-e9042b2',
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
          'then Claude Code\'s is 2.1.330, Codex\'s 0.169.0 and Cursor\'s 2026.11.22, each found at 17:00.',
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
                  versions.installed(AgentKind.cursor),
                  versions.foundAt(AgentKind.cursor),
                ),
              ],
              [
                ('2.1.330', DateTime.utc(2026, 11, 21, 17)),
                ('0.169.0', DateTime.utc(2026, 11, 21, 17)),
                ('2026.11.22', DateTime.utc(2026, 11, 21, 17)),
              ],
            );
          },
        );

        test('then each program was asked for its version.', () {
          expect(programs.asked, [
            'claude --version',
            'codex --version',
            'cursor-agent --version',
            'agy --version',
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
          await until(() => programs.asked.length == 5);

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
    'Given claude a program whose --version never ends, and codex printing "codex-cli 0.169.0", each found on the shell\'s PATH,',
    () {
      late List<String> shell;
      late File claudePid;

      setUp(() async {
        final folder = await scratchFolder();
        claudePid = File('${folder.path}/claude.pid');
        final claude = File('${folder.path}/claude')
          ..writeAsStringSync(
            '#!/bin/sh\necho \$\$ > "${claudePid.path}"\nexec sleep 600\n',
          );
        final codex = File('${folder.path}/codex')
          ..writeAsStringSync('#!/bin/sh\necho "codex-cli 0.169.0"\n');
        for (final program in [claude, codex]) {
          await Process.run('chmod', ['+x', program.path]);
        }
        shell = [
          '/bin/sh',
          '-c',
          'PATH="${folder.path}:\$PATH" exec "\$0" "\$@"',
        ];
        // The program this test started, by its own pid, should it stay.
        addTearDown(() {
          if (claudePid.existsSync()) {
            Process.killPid(
              int.parse(claudePid.readAsStringSync().trim()),
              ProcessSignal.sigkill,
            );
          }
        });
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
          final versions = AgentVersions(
            shell: shell,
            checkFor: const Duration(seconds: 1),
          );
          addTearDown(versions.close);

          await versions.read();
          await until(() => !runs(claudePid), what: 'claude\'s check to end');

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
