import 'dart:io';

import 'package:hc_client/testing.dart';
import 'package:ruddr_server/src/machine/machine_check.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import 'support/scratch_machine.dart';

/// The installer's check, the server's binary run with `--check` at install
/// (S139; platform.md, The installer's check): this machine as the installed
/// server finds it, a line per tool found and per gap, with what each turns
/// off, and whether hc's core answers on the socket the service reaches.
/// Every folder is a scratch one, the system's own under a scratch root,
/// every program a stand-in, and the core hc_client's fake: the owner's
/// tools, ports and core are never asked.
void main() {
  group(
    'Given an installed server\'s Linux, its login shell\'s PATH holding claude and git alone, no agents\' CLI in its home, hc\'s core answering on the default session\'s socket in its runtime folder, and an agent\'s hc session named in its environment,',
    () {
      late String folder;
      late String claude;
      late String git;
      late String shell;
      late String runtime;
      late String socket;

      setUpAll(() async {
        folder = await machineScratch();
        runtime = await runtimeScratch();
        claude = await stubProgram('$folder/shell-bin/claude');
        git = await stubProgram('$folder/shell-bin/git');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        socket = '$runtime/herdr-core/default.sock';
        await Link(socket).create(core.socketPath, recursive: true);
      });

      group('when the check runs,', () {
        late List<String> lines;

        setUpAll(() async {
          lines = await machineCheck(
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
              'XDG_RUNTIME_DIR': runtime,
              'HC_SESSION': 'agent',
            },
            serverFolder: folder,
            os: MachineOs.linux,
            root: folder,
          );
        });

        test('then it names claude and git found, at their paths.', () {
          expect(
            [
              for (final line in lines)
                if (line.startsWith('found\t')) line,
            ],
            ['found\tclaude\t$claude', 'found\tgit\t$git'],
          );
        });

        test(
          'then it names each other tool missing, with what that turns off, then the agents\' CLI.',
          () {
            expect(
              [
                for (final line in lines)
                  if (line.startsWith('missing\t'))
                    line.split('\t').sublist(1, 3),
              ],
              [
                for (final tool in [
                  Tool.hc,
                  Tool.named('codex'),
                  Tool.named('cursor-agent'),
                  Tool.gh,
                  Tool.orca,
                  Tool.chromium,
                  Tool.dart,
                ])
                  [tool.name, tool.off],
                ['cli', ''],
              ],
            );
          },
        );

        test(
          'then a missing tool\'s line ends with its words, as the server\'s start logs them.',
          () {
            expect(
              lines.where((line) => line.startsWith('missing\tcodex\t')),
              [
                'missing\tcodex\t${Tool.named('codex').off}\t${Tool.named('codex').off}: '
                    'there\'s no codex on your login shell\'s PATH or in the '
                    'usual places. Install it, or name it in settings.yaml.',
              ],
            );
          },
        );

        test('then it names your login shell, RUDDR_SHELL\'s.', () {
          expect(lines.where((line) => line.startsWith('shell\t')), [
            'shell\t$shell',
          ]);
        });

        test(
          'then it says hc\'s core answers on the default session\'s socket, not the agent\'s.',
          () {
            expect(lines.last, 'core\tanswers\t$socket');
          },
        );
      });
    },
  );

  group(
    'Given an installed server\'s Linux, its settings.yaml naming your login shell, and the system another,',
    () {
      late String folder;
      late String configured;
      late String system;

      setUp(() async {
        folder = await machineScratch();
        configured = await stubLoginShell(
          '$folder/configured-shell',
          path: ['$folder/shell-bin'],
        );
        system = await stubLoginShell(
          '$folder/system-shell',
          path: ['$folder/shell-bin'],
        );
        await File(
              '$folder/home/.local/share/ruddr/settings.yaml',
            )
            .create(recursive: true)
            .then(
              (file) => file.writeAsString('shell: $configured\n'),
            );
      });

      test(
        'when the check runs, '
        'then it names the login shell settings.yaml names, as the server takes it.',
        () async {
          final lines = await machineCheck(
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
            },
            serverFolder: folder,
            os: MachineOs.linux,
            root: folder,
            systemShell: () async => system,
          );

          expect(lines.where((line) => line.startsWith('shell\t')), [
            'shell\t$configured',
          ]);
        },
      );
    },
  );

  group(
    'Given an installed server\'s Linux, and nothing on the default session\'s socket in its runtime folder,',
    () {
      late String folder;
      late String shell;
      late String runtime;

      setUp(() async {
        folder = await machineScratch();
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        runtime = await runtimeScratch();
      });

      test(
        'when the check runs, '
        'then it says hc\'s core is silent on that socket.',
        () async {
          final lines = await machineCheck(
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
              'XDG_RUNTIME_DIR': runtime,
            },
            serverFolder: folder,
            os: MachineOs.linux,
            root: folder,
          );

          expect(
            lines.last,
            'core\tsilent\t$runtime/herdr-core/default.sock',
          );
        },
      );
    },
  );

  group('Given an installed server\'s Linux, and no runtime folder named,', () {
    late String folder;
    late String shell;

    setUp(() async {
      folder = await machineScratch();
      shell = await stubLoginShell(
        '$folder/shell',
        path: ['$folder/shell-bin'],
      );
    });

    test(
      'when the check runs, '
      'then it says hc\'s core is silent, on no socket it knows.',
      () async {
        final lines = await machineCheck(
          environment: {
            'HOME': '$folder/home',
            'PATH': '$folder/server-bin',
            'RUDDR_SHELL': shell,
          },
          serverFolder: folder,
          os: MachineOs.linux,
          root: folder,
        );

        expect(lines.last, 'core\tsilent\t');
      },
    );
  });
}
