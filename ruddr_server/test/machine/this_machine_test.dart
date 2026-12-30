import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart';
import '../support/process_runs.dart' show runs;
import 'support/scratch_machine.dart';

/// This machine as the server finds it at its start (S137; platform.md,
/// What every machine needs): its data folder, the port, the login shell
/// and each tool, with settings.yaml's overrides and the variables over
/// them, and what it couldn't find, and its languages' servers (S149).
/// Every folder is a scratch one, the
/// system's own under a scratch root, every program a stand-in, and every
/// port's listener one its scenario names, but the real probe's own two:
/// sockets held on ports the system gives, and port 0, which it binds to a
/// free port of its own, so none is let go for another to take (S313). The
/// owner's machine, shell and ports are never read.
void main() {
  group('Given an installed server on macOS, with a scratch home,', () {
    late String home;

    setUp(() async {
      home = await machineScratch();
    });

    test(
      'when the machine is found, '
      'then its data folder is Ruddr in the home\'s Library/Application Support.',
      () async {
        final machine = await _find(
          home,
          environment: {'HOME': home, 'PATH': '$home/server-bin'},
          os: MachineOs.macOS,
          installed: true,
        );

        expect(machine.dataFolder, '$home/Library/Application Support/Ruddr');
      },
    );
  });

  group('Given a development run from a scratch folder,', () {
    late String folder;

    setUp(() async {
      folder = await machineScratch();
    });

    test(
      'when the machine is found, '
      'then its data folder is that folder.',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
        );

        expect(machine.dataFolder, folder);
      },
    );
  });

  group('Given three free ports, another listener on the first,', () {
    const ports = [10000, 10001, 10002];
    final isFree = _listenersOn({10000});
    late String folder;

    setUp(() async {
      folder = await machineScratch();
    });

    test(
      'when the machine is found, '
      'then its port is the second.',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
          ports: ports,
          isFree: isFree,
        );

        expect(machine.port, ports[1]);
      },
    );
  });

  group(
    'Given three free ports, none taken, and a development run whose port\'s file names the second, where it served last,',
    () {
      const ports = [10000, 10001, 10002];
      final isFree = _listenersOn({});
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/port').writeAsString('${ports[1]}\n');
      });

      test(
        'when the machine is found, '
        'then its port is the second, the address each agent was given kept.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
            ports: ports,
            isFree: isFree,
          );

          expect(machine.port, ports[1]);
        },
      );
    },
  );

  group(
    'Given three free ports, another listener on the second, and a development run whose port\'s file names the second,',
    () {
      const ports = [10000, 10001, 10002];
      final isFree = _listenersOn({10001});
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/port').writeAsString('${ports[1]}\n');
      });

      test(
        'when the machine is found, '
        'then its port is the first.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
            ports: ports,
            isFree: isFree,
          );

          expect(machine.port, ports[0]);
        },
      );
    },
  );

  group(
    'Given three free ports, other listeners on the first and the second,',
    () {
      const ports = [10000, 10001, 10002];
      final isFree = _listenersOn({10000, 10001});
      late String folder;

      setUp(() async {
        folder = await machineScratch();
      });

      test(
        'when the machine is found, '
        'then its port is the third.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
            ports: ports,
            isFree: isFree,
          );

          expect(machine.port, ports[2]);
        },
      );
    },
  );

  group('Given three free ports, other listeners on all three,', () {
    late String folder;
    late List<int> ports;

    setUp(() async {
      folder = await machineScratch();
      ports = await _heldPorts(3);
    });

    test(
      'when the machine is found, '
      'then it fails, saying the three are taken and where to name a port.',
      () async {
        final found = _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
          ports: ports,
        );

        await expectLater(
          found,
          throwsA(
            isA<MachineException>().having(
              (error) => error.message,
              'message',
              'ports ${ports.first} to ${ports.last} are all taken: name a '
                  'free one as `port:` in $folder/settings.yaml',
            ),
          ),
        );
      },
    );
  });

  test(
    'Given port 0, for which the system binds a port of its own that is free, '
    'when 127.0.0.1 is tried on it, '
    'then it can bind.',
    () async {
      final bound = await ThisMachine.canBind(0);

      expect(bound, isTrue);
    },
  );

  group(
    'Given three free ports, none taken, and a development run whose settings.yaml names port 9341,',
    () {
      const ports = [10000, 10001, 10002];
      final isFree = _listenersOn({});
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/settings.yaml').writeAsString('port: 9341\n');
      });

      test(
        'when the machine is found, '
        'then its port is 9341.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
            ports: ports,
            isFree: isFree,
          );

          expect(machine.port, 9341);
        },
      );

      test(
        'when the machine is found with SERVERPOD_API_SERVER_PORT naming 9342, '
        'then it names no port of its own, as Serverpod serves on its variable\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'SERVERPOD_API_SERVER_PORT': '9342',
            },
            os: MachineOs.linux,
            ports: ports,
            isFree: isFree,
          );

          expect(machine.port, isNull);
        },
      );
    },
  );

  group(
    'Given an installed server on Linux, with a scratch home and no settings,',
    () {
      late String home;

      setUp(() async {
        home = await machineScratch();
      });

      test(
        'when the machine is found, '
        'then its proxy for localhost links is on 8743 (S375).',
        () async {
          final machine = await _find(
            home,
            environment: {'HOME': home, 'PATH': '$home/server-bin'},
            os: MachineOs.linux,
            installed: true,
          );

          expect(machine.proxyPort, 8743);
        },
      );

      test(
        'when the machine is found, '
        'then its Wi-Fi listener is on 8744 (S448).',
        () async {
          final machine = await _find(
            home,
            environment: {'HOME': home, 'PATH': '$home/server-bin'},
            os: MachineOs.linux,
            installed: true,
          );

          expect(machine.wifiPort, 8744);
        },
      );
    },
  );

  group('Given a development run from a scratch folder, with no settings,', () {
    late String folder;

    setUp(() async {
      folder = await machineScratch();
    });

    test(
      'when the machine is found, '
      'then it has no proxy for localhost links, as the installed server holds 8743 (S375).',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
        );

        expect(machine.proxyPort, isNull);
      },
    );

    test(
      'when the machine is found, '
      'then it has no Wi-Fi listener, as the installed server holds 8744 (S448).',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
        );

        expect(machine.wifiPort, isNull);
      },
    );

    test(
      'when the machine is found, '
      'then Ruddr\'s cloud is at https://api.ruddr.sh/ (S418).',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
        );

        expect(machine.cloud, 'https://api.ruddr.sh/');
      },
    );
  });

  group(
    'Given a development run whose settings.yaml names cloud https://cloud.example.test,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File(
          '$folder/settings.yaml',
        ).writeAsString('cloud: https://cloud.example.test\n');
      });

      test(
        'when the machine is found, '
        'then Ruddr\'s cloud is at https://cloud.example.test/ (S418 answer 3).',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );

          expect(machine.cloud, 'https://cloud.example.test/');
        },
      );

      test(
        'when the machine is found with RUDDR_CLOUD naming http://127.0.0.1:9750, '
        'then Ruddr\'s cloud is at http://127.0.0.1:9750/, as the variable wins (S418 answer 3).',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_CLOUD': 'http://127.0.0.1:9750',
            },
            os: MachineOs.linux,
          );

          expect(machine.cloud, 'http://127.0.0.1:9750/');
        },
      );
    },
  );

  group(
    'Given a development run whose settings.yaml names proxyPort 9343,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/settings.yaml').writeAsString('proxyPort: 9343\n');
      });

      test(
        'when the machine is found, '
        'then its proxy for localhost links is on 9343.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );

          expect(machine.proxyPort, 9343);
        },
      );

      test(
        'when the machine is found with RUDDR_PROXY_PORT naming 9344, '
        'then its proxy for localhost links is on 9344, as the variable wins.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_PROXY_PORT': '9344',
            },
            os: MachineOs.linux,
          );

          expect(machine.proxyPort, 9344);
        },
      );
    },
  );

  group(
    'Given a development run whose settings.yaml names wifiPort 9345,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/settings.yaml').writeAsString('wifiPort: 9345\n');
      });

      test(
        'when the machine is found, '
        'then its Wi-Fi listener is on 9345.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );

          expect(machine.wifiPort, 9345);
        },
      );

      test(
        'when the machine is found with RUDDR_WIFI_PORT naming 9346, '
        'then its Wi-Fi listener is on 9346, as the variable wins.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_WIFI_PORT': '9346',
            },
            os: MachineOs.linux,
          );

          expect(machine.wifiPort, 9346);
        },
      );
    },
  );

  group('Given a settings.yaml that names the machine Studio PC,', () {
    late String folder;

    setUp(() async {
      folder = await machineScratch();
      await File('$folder/settings.yaml').writeAsString('name: Studio PC\n');
    });

    test(
      'when the machine is found, '
      'then you named it Studio PC, as a phone calls it (S448).',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
        );

        expect(machine.name, 'Studio PC');
      },
    );
  });

  group('Given a settings.yaml that has the computer kept awake always,', () {
    late String folder;

    setUp(() async {
      folder = await machineScratch();
      await File('$folder/settings.yaml').writeAsString('awake: always\n');
    });

    test(
      'when the machine is found, as a server that starts again finds it, '
      'then it\'s kept awake always (S892).',
      () async {
        final machine = await _find(
          folder,
          environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
          os: MachineOs.linux,
        );

        expect(machine.awake, AwakePick.always);
      },
    );
  });

  group(
    'Given gh only in Homebrew\'s folder on macOS, a login shell whose PATH holds neither it nor the server\'s,',
    () {
      late String folder;
      late String homebrew;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        homebrew = await stubProgram('$folder/opt/homebrew/bin/gh');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then gh is Homebrew\'s, by its full path.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.macOS,
          );

          expect(machine[Tool.gh], homebrew);
        },
      );
    },
  );

  group(
    'Given gh in Homebrew\'s folder on macOS, and another on the login shell\'s PATH,',
    () {
      late String folder;
      late String own;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/opt/homebrew/bin/gh');
        own = await stubProgram('$folder/shell-bin/gh');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then gh is the login shell\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.macOS,
          );

          expect(machine[Tool.gh], own);
        },
      );
    },
  );

  group(
    'Given Google Chrome on the login shell\'s PATH, and Chromium in Homebrew\'s folder on macOS,',
    () {
      late String folder;
      late String chrome;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        chrome = await stubProgram('$folder/shell-bin/google-chrome');
        await stubProgram('$folder/opt/homebrew/bin/chromium');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then Chromium is the login shell\'s Google Chrome, as its PATH comes before the usual places.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.macOS,
          );

          expect(machine[Tool.chromium], chrome);
        },
      );
    },
  );

  group(
    'Given claude only in the home\'s .local/bin on Linux, a login shell whose PATH doesn\'t hold it,',
    () {
      late String folder;
      late String claude;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        claude = await stubProgram('$folder/home/.local/bin/claude');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then claude is the .local/bin one.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(machine[Tool.named('claude')], claude);
        },
      );
    },
  );

  group(
    'Given Google Chrome only as an app in macOS\'s Applications, a login shell whose PATH doesn\'t hold it,',
    () {
      late String folder;
      late String chrome;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        chrome = await stubProgram(
          '$folder/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
        );
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then Chromium is the app\'s program.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.macOS,
          );

          expect(machine[Tool.chromium], chrome);
        },
      );
    },
  );

  group(
    'Given gh on the login shell\'s PATH, a development run whose settings.yaml names a gh at ~/tools/gh, and a third gh elsewhere,',
    () {
      late String folder;
      late String named;
      late String third;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/shell-bin/gh');
        named = await stubProgram('$folder/home/tools/gh');
        third = await stubProgram('$folder/variable-bin/gh');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        await File(
          '$folder/settings.yaml',
        ).writeAsString('tools:\n  gh: ~/tools/gh\n');
      });

      test(
        'when the machine is found, '
        'then gh is the settings\', its ~ read as the home.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(machine[Tool.gh], named);
        },
      );

      test(
        'when the machine is found with RUDDR_GH naming the third, '
        'then gh is RUDDR_GH\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
              'RUDDR_GH': third,
            },
            os: MachineOs.linux,
          );

          expect(machine[Tool.gh], third);
        },
      );
    },
  );

  group(
    'Given gh on the login shell\'s PATH, and a development run whose settings.yaml names gh at /nowhere/gh, where none is,',
    () {
      late String folder;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/shell-bin/gh');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        await File(
          '$folder/settings.yaml',
        ).writeAsString('tools:\n  gh: /nowhere/gh\n');
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );
        });

        test('then it has no gh.', () {
          expect(machine[Tool.gh], isNull);
        });

        test(
          'then gh is missing, as settings.yaml names a path where no program is.',
          () {
            expect(_wordsOf(machine.missing, 'gh'), [
              'Reviews of pull requests can\'t read GitHub: there is no program '
                  'at /nowhere/gh, which settings.yaml gives for gh.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given no orca on the login shell\'s PATH, in the usual places or on the server\'s PATH, on Linux,',
    () {
      late String folder;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      group('when the machine is found,', () {
        late ThisMachine machine;
        late List<String> logged;

        setUp(() async {
          logged = [];
          machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
            log: logged.add,
          );
        });

        test(
          'then orca is missing, with what that turns off and why.',
          () {
            expect(_wordsOf(machine.missing, 'orca'), [
              'Bring in lists no Orca worktrees: orca isn\'t installed. '
                  'Install it, or give its place in settings.yaml.',
            ]);
          },
        );

        test('then the log names orca missing once.', () {
          expect(
            logged.where((line) => line.contains('orca isn\'t installed')),
            [
              'Bring in lists no Orca worktrees: orca isn\'t installed. '
                  'Install it, or give its place in settings.yaml.',
            ],
          );
        });
      });
    },
  );

  group(
    'Given a development run whose settings.yaml isn\'t YAML, and gh on the login shell\'s PATH,',
    () {
      late String folder;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/shell-bin/gh');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        await File('$folder/settings.yaml').writeAsString('port: [9341\n');
      });

      test(
        'when the machine is found, '
        'then its settings are missing, naming the line of the mistake, and Ruddr ignores the file.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(_wordsOf(machine.missing, 'settings'), [
            'settings.yaml has a mistake on line 2, so Ruddr ignores it.',
          ]);
        },
      );
    },
  );

  group(
    'Given the system naming one login shell as the user\'s, and SHELL another,',
    () {
      late String folder;
      late String system;
      late String variable;

      setUp(() async {
        folder = await machineScratch();
        system = await stubLoginShell('$folder/system-shell', path: []);
        variable = await stubLoginShell('$folder/variable-shell', path: []);
      });

      test(
        'when the machine is found, '
        'then its login shell is the system\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'SHELL': variable,
            },
            os: MachineOs.linux,
            systemShell: system,
          );

          expect(machine.shell, system);
        },
      );
    },
  );

  group('Given the system naming no login shell, and SHELL naming one,', () {
    late String folder;
    late String variable;

    setUp(() async {
      folder = await machineScratch();
      variable = await stubLoginShell('$folder/variable-shell', path: []);
    });

    test(
      'when the machine is found, '
      'then its login shell is SHELL\'s.',
      () async {
        final machine = await _find(
          folder,
          environment: {
            'HOME': '$folder/home',
            'PATH': '$folder/server-bin',
            'SHELL': variable,
          },
          os: MachineOs.linux,
        );

        expect(machine.shell, variable);
      },
    );
  });

  group(
    'Given the system naming one login shell, a development run whose settings.yaml names another, and RUDDR_SHELL a third,',
    () {
      late String folder;
      late String system;
      late String named;
      late String variable;

      setUp(() async {
        folder = await machineScratch();
        system = await stubLoginShell('$folder/system-shell', path: []);
        named = await stubLoginShell('$folder/named-shell', path: []);
        variable = await stubLoginShell('$folder/variable-shell', path: []);
        await File('$folder/settings.yaml').writeAsString('shell: $named\n');
      });

      test(
        'when the machine is found, '
        'then its login shell is RUDDR_SHELL\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': variable,
            },
            os: MachineOs.linux,
            systemShell: system,
          );

          expect(machine.shell, variable);
        },
      );

      test(
        'when the machine is found with no RUDDR_SHELL, '
        'then its login shell is the settings\'.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
            systemShell: system,
          );

          expect(machine.shell, named);
        },
      );
    },
  );

  group(
    'Given bash as the login shell, its scratch home\'s .profile printing a greeting, then putting a folder holding orca on its PATH,',
    () {
      late String folder;
      late String orca;

      setUp(() async {
        folder = await machineScratch();
        orca = await stubProgram('$folder/home/tools/orca/bin/orca');
        await File('$folder/home/.profile').writeAsString(
          'echo "Welcome back"\nPATH="\$HOME/tools/orca/bin:\$PATH"\n',
        );
      });

      test(
        'when the machine is found, '
        'then orca is that folder\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '/usr/bin:/bin',
              'RUDDR_SHELL': '/bin/bash',
            },
            os: MachineOs.linux,
          );

          expect(machine[Tool.orca], orca);
        },
      );
    },
  );

  group(
    'Given bash as the login shell, its scratch home\'s .profile setting its PATH to /usr/bin:/bin, and the server\'s own PATH holding server-tools before them,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await Directory('$folder/home').create();
        await Directory('$folder/server-tools').create();
        await File(
          '$folder/home/.profile',
        ).writeAsString('export PATH="/usr/bin:/bin"\n');
      });

      test(
        'when the machine is found, '
        'then the PATH it gives your programs, as the server\'s git, is the login shell\'s alone.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-tools:/usr/bin:/bin',
              'RUDDR_SHELL': '/bin/bash',
            },
            os: MachineOs.linux,
          );

          expect(machine.toolEnvironment, {'PATH': '/usr/bin:/bin'});
        },
      );
    },
  );

  group(
    'Given bash as the login shell, its scratch home\'s .profile never answering, orca in the home\'s .local/bin, and a second for the shell to answer in,',
    () {
      late String folder;
      late String orca;

      setUp(() async {
        folder = await machineScratch();
        orca = await stubProgram('$folder/home/.local/bin/orca');
        await File('$folder/home/.profile').writeAsString(
          'echo runs > "\$HOME/runs"\nexec sleep 600\n',
        );
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _secondPasses(
            (second) => _find(
              folder,
              environment: {
                'HOME': '$folder/home',
                'PATH': '/usr/bin:/bin',
                'RUDDR_SHELL': '/bin/bash',
              },
              os: MachineOs.linux,
              shellWait: second,
            ),
            once: () => _wrote('$folder/home/runs').isNotEmpty,
          );
        });

        test('then orca is the .local/bin one.', () {
          expect(machine[Tool.orca], orca);
        });

        test(
          'then the login shell is missing, as it didn\'t answer within the second.',
          () {
            expect(_wordsOf(machine.missing, 'shell'), [
              'Ruddr couldn\'t read your shell\'s settings, so it may miss some '
                  'programs.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given bash as the login shell, its scratch home\'s .profile leaving a child running that holds the shell\'s output and putting orca on its PATH, and a second for the shell to answer in,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/home/tools/orca/bin/orca');
        await File('$folder/home/.profile').writeAsString(
          'sleep 600 &\necho \$! \$\$ > "\$HOME/child.pid"\n'
          'PATH="\$HOME/tools/orca/bin:\$PATH"\n',
        );
        addTearDown(() async {
          final wrote = _wrote('$folder/home/child.pid');
          if (wrote.isEmpty) return;
          Process.killPid(int.parse(wrote.first), ProcessSignal.sigkill);
        });
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _secondPasses(
            (second) => _find(
              folder,
              environment: {
                'HOME': '$folder/home',
                'PATH': '/usr/bin:/bin',
                'RUDDR_SHELL': '/bin/bash',
              },
              os: MachineOs.linux,
              shellWait: second,
            ),
            // The shell has ended, and its child alone holds its output.
            once: () => switch (_wrote('$folder/home/child.pid')) {
              [final child, final shell] =>
                runs(int.parse(child)) && !runs(int.parse(shell)),
              _ => false,
            },
          );
        });

        test('then it has no orca, as the shell\'s PATH went unread.', () {
          expect(machine[Tool.orca], isNull);
        });

        test(
          'then the login shell is missing, as it didn\'t answer within the second.',
          () {
            expect(_wordsOf(machine.missing, 'shell'), [
              'Ruddr couldn\'t read your shell\'s settings, so it may miss some '
                  'programs.',
            ]);
          },
        );
      });
    },
  );

  test(
    'Given getent\'s passwd entry for a user whose shell is /usr/bin/fish, '
    'when its shell is read, '
    'then it is /usr/bin/fish.',
    () {
      final shell = ThisMachine.shellInPasswd(
        'me:x:1000:1000:Me,,,:/home/me:/usr/bin/fish\n',
      );

      expect(shell, '/usr/bin/fish');
    },
  );

  test(
    'Given dscl\'s answer for a user whose shell is /bin/zsh, '
    'when its shell is read, '
    'then it is /bin/zsh.',
    () {
      final shell = ThisMachine.shellInDscl('UserShell: /bin/zsh\n');

      expect(shell, '/bin/zsh');
    },
  );

  test(
    'Given a Linux machine of its own, its os-release naming "Ubuntu" version "24.04" and its kernel its own, '
    'when the machine is found, '
    'then its system is Ubuntu 24.04, with no VM, and its name the host\'s.',
    () async {
      final folder = await machineScratch();
      await File('$folder/etc/os-release').create(recursive: true);
      await File('$folder/etc/os-release').writeAsString(
        'PRETTY_NAME="Ubuntu 24.04.3 LTS"\nNAME="Ubuntu"\nVERSION_ID="24.04"\n',
      );
      await File('$folder/proc/version').create(recursive: true);
      await File(
        '$folder/proc/version',
      ).writeAsString(
        'Linux version 6.8.0-49-generic (buildd@lcy02-amd64-103)\n',
      );

      final machine = await _find(
        folder,
        environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
        os: MachineOs.linux,
      );

      expect(
        [machine.system, machine.vm, machine.host],
        ['Ubuntu 24.04', null, Platform.localHostname],
      );
    },
  );

  test(
    'Given a Linux whose kernel is Microsoft\'s, as WSL\'s is, its os-release naming "Ubuntu" version "24.04", '
    'when the machine is found, '
    'then its VM is WSL, and its system is left to Windows\' loop.',
    () async {
      final folder = await machineScratch();
      await File('$folder/etc/os-release').create(recursive: true);
      await File(
        '$folder/etc/os-release',
      ).writeAsString('NAME="Ubuntu"\nVERSION_ID="24.04"\n');
      await File('$folder/proc/version').create(recursive: true);
      await File('$folder/proc/version').writeAsString(
        'Linux version 6.18.58.1-microsoft-standard-WSL2 (root@probe)\n',
      );

      final machine = await _find(
        folder,
        environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
        os: MachineOs.linux,
      );

      expect([machine.vm, machine.system], ['WSL', null]);
    },
  );

  test(
    'Given a Mac whose SystemVersion.plist says ProductVersion 27.0.1, '
    'when the machine is found, '
    'then its system is macOS 27, with no VM.',
    () async {
      final folder = await machineScratch();
      final plist = File(
        '$folder/System/Library/CoreServices/SystemVersion.plist',
      );
      await plist.create(recursive: true);
      await plist.writeAsString(
        '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0">\n<dict>\n'
        '\t<key>ProductName</key>\n\t<string>macOS</string>\n'
        '\t<key>ProductVersion</key>\n\t<string>27.0.1</string>\n'
        '</dict>\n</plist>\n',
      );

      final machine = await _find(
        folder,
        environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
        os: MachineOs.macOS,
      );

      expect([machine.system, machine.vm], ['macOS 27', null]);
    },
  );

  test(
    'Given a Mac whose /Volumes holds Macintosh HD, linked to /, Backup, a disk of its own, and Photos, linked to another disk, '
    'when the machine is found, '
    'then its main disk is Macintosh HD.',
    () async {
      final folder = await machineScratch();
      await Directory('$folder/Volumes/Backup').create(recursive: true);
      await Link('$folder/Volumes/Macintosh HD').create('/');
      await Link('$folder/Volumes/Photos').create('/Volumes/Backup');

      final machine = await _find(
        folder,
        environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
        os: MachineOs.macOS,
      );

      expect(machine.diskName, 'Macintosh HD');
    },
  );

  test(
    'Given a Linux machine, '
    'when the machine is found, '
    'then its main disk is /.',
    () async {
      final folder = await machineScratch();

      final machine = await _find(
        folder,
        environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
        os: MachineOs.linux,
      );

      expect(machine.diskName, '/');
    },
  );

  test(
    'Given a Mac, its home on a disk that tells case apart, '
    'when the machine is found, '
    'then it reads /private\'s folders as the ones macOS links to them, and tells names apart by their case.',
    () async {
      final folder = await machineScratch();
      await Directory('$folder/home').create();

      final machine = await _find(
        folder,
        environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
        os: MachineOs.macOS,
      );

      expect(
        [
          machine.paths.same('/private/tmp/sled', '/tmp/sled'),
          machine.paths.same('/tmp/Sled', '/tmp/sled'),
        ],
        [true, false],
      );
    },
    testOn: 'linux',
  );

  group(
    'Given dart and yaml-language-server on the login shell\'s PATH, and no other language\'s server anywhere, on Linux,',
    () {
      late String folder;
      late String dart;
      late String yaml;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        dart = await stubProgram('$folder/shell-bin/dart');
        yaml = await stubProgram('$folder/shell-bin/yaml-language-server');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );
        });

        test(
          'then its languages are Dart\'s, by that dart\'s `language-server --protocol=lsp`, and YAML\'s, by that program run with --stdio.',
          () {
            expect(
              [
                for (final language in machine.languages.all)
                  [language.id, language.command],
              ],
              [
                [
                  'dart',
                  [dart, 'language-server', '--protocol=lsp'],
                ],
                [
                  'yaml',
                  [yaml, '--stdio'],
                ],
              ],
            );
          },
        );

        test(
          'then config/sled.yaml and config/sled.yml are both YAML\'s.',
          () {
            expect(
              [
                machine.languages.of('config/sled.yaml')?.id,
                machine.languages.of('config/sled.yml')?.id,
              ],
              ['yaml', 'yaml'],
            );
          },
        );

        test(
          'then YAML\'s server starts with the PATH it was found on, the login shell\'s first.',
          () {
            expect(
              machine.languages
                  .of('config/sled.yaml')
                  ?.environment['PATH']
                  ?.split(':')
                  .first,
              '$folder/shell-bin',
            );
          },
        );

        test(
          'then cmd/sled/main.go has no language, and no server of one is missing: Go\'s is left out quietly.',
          () {
            expect(
              [
                machine.languages.of('cmd/sled/main.go'),
                _wordsOf(machine.missing, 'languages'),
              ],
              [null, isEmpty],
            );
          },
        );
      });
    },
  );

  group(
    'Given serverpod on the login shell\'s PATH, on Linux,',
    () {
      late String folder;
      late String serverpod;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        serverpod = await stubProgram('$folder/shell-bin/serverpod');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then sled.spy.yaml\'s server is that serverpod run with -q --no-analytics language-server, under CI=true and the PATH it was found on (L395).',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          final language = machine.languages.of(
            'sled_server/lib/src/models/sled.spy.yaml',
          );
          expect(
            (
              command: language?.command.join(' '),
              ci: language?.environment['CI'],
              path: language?.environment['PATH']?.split(':').first,
            ),
            (
              command: '$serverpod -q --no-analytics language-server',
              ci: 'true',
              path: '$folder/shell-bin',
            ),
          );
        },
      );
    },
    testOn: 'linux',
  );

  group(
    'Given gopls in ~/go/bin alone, where go install puts it, not on the login shell\'s PATH, on Linux,',
    () {
      late String folder;
      late String gopls;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        gopls = await stubProgram('$folder/home/go/bin/gopls');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
      });

      test(
        'when the machine is found, '
        'then cmd/sled/main.go is Go\'s, by that gopls.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(machine.languages.of('cmd/sled/main.go')?.command, [gopls]);
        },
      );
    },
  );

  group(
    'Given sled-server on the login shell\'s PATH, and a development run whose settings.yaml adds sled, its extensions sled and .sleds, its command `sled-server --stdio` in one line,',
    () {
      late String folder;
      late String sled;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        sled = await stubProgram('$folder/shell-bin/sled-server');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        await File('$folder/settings.yaml').writeAsString(
          'languages:\n'
          '  sled:\n'
          '    extensions: [sled, .sleds]\n'
          '    command: sled-server --stdio\n',
        );
      });

      test(
        'when the machine is found, '
        'then lib/brake.sled and lib/brakes.sleds are sled\'s, by that sled-server, found as a tool is, with --stdio, and bin/bobsled has no language: sled got its dot.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(
            [
              for (final path in [
                'lib/brake.sled',
                'lib/brakes.sleds',
                'bin/bobsled',
              ])
                [
                  machine.languages.of(path)?.id,
                  machine.languages.of(path)?.command,
                ],
            ],
            [
              [
                'sled',
                [sled, '--stdio'],
              ],
              [
                'sled',
                [sled, '--stdio'],
              ],
              [null, null],
            ],
          );
        },
      );
    },
  );

  group(
    'Given typescript-language-server and deno on the login shell\'s PATH, and a development run whose settings.yaml adds deno, its extension .ts, its command `deno lsp`,',
    () {
      late String folder;
      late String deno;
      late String typescript;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        deno = await stubProgram('$folder/shell-bin/deno');
        typescript = await stubProgram(
          '$folder/shell-bin/typescript-language-server',
        );
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        await File('$folder/settings.yaml').writeAsString(
          'languages:\n'
          '  deno:\n'
          '    extensions: [.ts]\n'
          '    command: deno lsp\n',
        );
      });

      test(
        'when the machine is found, '
        'then web/sled.ts is deno\'s, before TypeScript\'s, and web/sled.tsx still TypeScript\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(
            [
              for (final path in ['web/sled.ts', 'web/sled.tsx'])
                [
                  machine.languages.of(path)?.id,
                  machine.languages.of(path)?.command,
                ],
            ],
            [
              [
                'deno',
                [deno, 'lsp'],
              ],
              [
                'typescript',
                [typescript, '--stdio'],
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given yaml-language-server on the login shell\'s PATH, and a development run whose settings.yaml names YAML\'s command [~/tools/yls, --stdio], where one is,',
    () {
      late String folder;
      late String named;
      late String shell;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/shell-bin/yaml-language-server');
        named = await stubProgram('$folder/home/tools/yls');
        shell = await stubLoginShell(
          '$folder/shell',
          path: ['$folder/shell-bin'],
        );
        await File('$folder/settings.yaml').writeAsString(
          'languages:\n'
          '  yaml:\n'
          '    command: [~/tools/yls, --stdio]\n',
        );
      });

      test(
        'when the machine is found, '
        'then config/sled.yml is still YAML\'s, by the settings\' server, its ~ read as the home.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_SHELL': shell,
            },
            os: MachineOs.linux,
          );

          expect(
            [
              machine.languages.of('config/sled.yml')?.id,
              machine.languages.of('config/sled.yml')?.command,
            ],
            [
              'yaml',
              [named, '--stdio'],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a development run whose settings.yaml adds sled, its extension .sled, its command /nowhere/sled-server, where none is,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/settings.yaml').writeAsString(
          'languages:\n'
          '  sled:\n'
          '    extensions: [.sled]\n'
          '    command: [/nowhere/sled-server]\n',
        );
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );
        });

        test('then lib/brake.sled has no language.', () {
          expect(machine.languages.of('lib/brake.sled'), isNull);
        });

        test(
          'then sled\'s server is missing, as settings.yaml names a path where no program is.',
          () {
            expect(_wordsOf(machine.missing, 'languages'), [
              'Files and reviews read sled with no definitions or hovers: '
                  'settings.yaml names /nowhere/sled-server for its server, '
                  'which isn\'t a program here.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a development run whose settings.yaml adds sled with its extension .sled alone, and names Go\'s extensions .go alone, no gopls anywhere,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await File('$folder/settings.yaml').writeAsString(
          'languages:\n'
          '  sled:\n'
          '    extensions: [.sled]\n'
          '  go:\n'
          '    extensions: [.go]\n',
        );
      });

      group('when the machine is found,', () {
        late ThisMachine machine;
        late List<String> logged;

        setUp(() async {
          logged = [];
          machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
            log: logged.add,
          );
        });

        test('then neither lib/brake.sled nor main.go has a language.', () {
          expect(
            [
              machine.languages.of('lib/brake.sled'),
              machine.languages.of('main.go'),
            ],
            [null, null],
          );
        });

        test(
          'then the log names each as naming no command, none found.',
          () {
            expect(logged.where((line) => line.contains('`languages: ')), [
              '$folder/settings.yaml: `languages: sled` names no command, '
                  'and no server of it was found',
              '$folder/settings.yaml: `languages: go` names no command, '
                  'and no server of it was found',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a development run, its home holding the agents\' CLI at .local/bin/ruddr, where the install puts it,',
    () {
      late String folder;
      late String installed;

      setUp(() async {
        folder = await machineScratch();
        installed = await stubProgram('$folder/home/.local/bin/ruddr');
      });

      test(
        'when the machine is found, '
        'then its CLI is that one.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );

          expect(machine.cli, installed);
        },
      );
    },
  );

  group(
    'Given a home holding the agents\' CLI at .local/bin/ruddr, a development run whose settings.yaml names another as its cli, and RUDDR_CLI a third,',
    () {
      late String folder;
      late String named;
      late String variable;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/home/.local/bin/ruddr');
        named = await stubProgram('$folder/named/ruddr');
        variable = await stubProgram('$folder/variable/ruddr');
        await File('$folder/settings.yaml').writeAsString('cli: $named\n');
      });

      test(
        'when the machine is found, '
        'then its CLI is RUDDR_CLI\'s.',
        () async {
          final machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_CLI': variable,
            },
            os: MachineOs.linux,
          );

          expect(machine.cli, variable);
        },
      );

      test(
        'when the machine is found with no RUDDR_CLI, '
        'then its CLI is the settings\'.',
        () async {
          final machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );

          expect(machine.cli, named);
        },
      );
    },
  );

  group(
    'Given a development run whose home holds no agents\' CLI, and nothing naming one,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _find(
            folder,
            environment: {'HOME': '$folder/home', 'PATH': '$folder/server-bin'},
            os: MachineOs.linux,
          );
        });

        test('then it has no CLI.', () {
          expect(machine.cli, isNull);
        });

        test(
          'then the CLI is missing, with what that turns off and where it was looked for.',
          () {
            expect(_wordsOf(machine.missing, 'cli'), [
              'Agents can\'t call Ruddr: there\'s none at '
                  '~/.local/bin/ruddr, where the install puts it. Install '
                  'Ruddr again, or name it as `cli:` in settings.yaml.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a home holding the agents\' CLI at .local/bin/ruddr, and RUDDR_CLI naming /nowhere/ruddr, where none is,',
    () {
      late String folder;

      setUp(() async {
        folder = await machineScratch();
        await stubProgram('$folder/home/.local/bin/ruddr');
      });

      group('when the machine is found,', () {
        late ThisMachine machine;

        setUp(() async {
          machine = await _find(
            folder,
            environment: {
              'HOME': '$folder/home',
              'PATH': '$folder/server-bin',
              'RUDDR_CLI': '/nowhere/ruddr',
            },
            os: MachineOs.linux,
          );
        });

        test('then it has no CLI, the home\'s left aside.', () {
          expect(machine.cli, isNull);
        });

        test(
          'then the CLI is missing, as RUDDR_CLI names a path where no program is.',
          () {
            expect(_wordsOf(machine.missing, 'cli'), [
              'Agents can\'t call Ruddr: RUDDR_CLI names /nowhere/ruddr for '
                  'it, which isn\'t a program here.',
            ]);
          },
        );
      });
    },
  );
}

/// Finds the machine for a server run from [folder], [installed] or a
/// development run, on [os], with [environment] and the system's own
/// folders under [folder]. No port of the owner's is probed: [ports] when
/// given, each free as [isFree] finds it, 127.0.0.1's own probe when it
/// isn't given; else Serverpod's variable names one. The system names
/// [systemShell] as the user's login shell, none when it isn't given.
Future<ThisMachine> _find(
  String folder, {
  required Map<String, String> environment,
  required MachineOs os,
  bool installed = false,
  List<int>? ports,
  Future<bool> Function(int port)? isFree,
  String? systemShell,
  Duration shellWait = const Duration(seconds: 10),
  void Function(String message)? log,
}) => ThisMachine.find(
  environment: {
    if (ports == null) ThisMachine.portVariable: '0',
    ...environment,
  },
  installed: installed,
  serverFolder: folder,
  os: os,
  ports: ports ?? const [],
  isFree: isFree ?? ThisMachine.canBind,
  root: folder,
  systemShell: () async => systemShell,
  shellWait: shellWait,
  log: log,
);

/// The machine [find] finds with a second for the login shell to answer in,
/// which passes [once] the shell is where the test stops it, however late
/// this machine runs it (S800; mechanics only).
Future<ThisMachine> _secondPasses(
  Future<ThisMachine> Function(Duration second) find, {
  required bool Function() once,
}) async {
  final second = TimerGate(const Duration(seconds: 1));
  final found = second.run(() => find(second.delay));
  await until(
    () => second.pending && once(),
    what: 'the login shell to be where its second ends it',
  );
  second.fire();
  return untilDone(found, 'the machine');
}

/// The words a stand-in wrote to [path], none before its line is whole.
List<String> _wrote(String path) {
  final file = File(path);
  final text = file.existsSync() ? file.readAsStringSync() : '';
  return text.endsWith('\n') ? text.trim().split(' ') : const [];
}

/// The words of each of [missing] about [what].
List<String> _wordsOf(List<MachineGap> missing, String what) => [
  for (final gap in missing)
    if (gap.what == what) gap.words,
];

/// A port's probe that finds each of [taken] held by another listener
/// and every other port free (S313), as the machine would at that instant:
/// whatever the machine has free, these scenarios read the same.
Future<bool> Function(int port) _listenersOn(Set<int> taken) =>
    (port) async => !taken.contains(port);

/// [count] ports on 127.0.0.1, each one the system gives free, held from
/// then on by another listener, until the test that found them ends: for
/// the real probe to find taken.
Future<List<int>> _heldPorts(int count) async {
  final ports = <int>[];
  for (var index = 0; index < count; index++) {
    final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(socket.close);
    ports.add(socket.port);
  }
  return ports;
}
