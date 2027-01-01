import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/backups/backups.dart';
import 'package:ruddr_server/src/changes/baked_changes.dart';
import 'package:ruddr_server/src/codex/codex_hooks.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:test/test.dart';

import '../../../tool/test/support/changelog_tool.dart';
import '../backups/support/backup_world.dart'
    show damageByte, keptIn, makeDatabase, rowsOf, writeRandom;
import '../support/iroh_library.dart' show irohLibraryPath;
import '../support/put_executables.dart' show putCopy, putExecutable;
import '../support/scratch_files.dart' show hashOf, sdkLock, writeFiles;
import '../support/server_process.dart' show compiledServer;
import '../support/windows_disk.dart';

/// tool/build_bundle.sh, tool/install.sh and tool/uninstall.sh (S138), and
/// tool/install_service.sh and tool/remove_service.sh, the developer's way
/// through them, run on copies in a scratch folder with spaces and a percent
/// sign in its name, with fakes for `dart build cli`, `systemctl` and
/// `loginctl`: nothing reaches the owner's systemd, data folder or login
/// (AGENTS.md).
void main() {
  late Directory root;
  var made = 0;

  setUpAll(() async {
    root = await Directory.systemTemp.createTemp('service.');
  });

  tearDownAll(() => root.delete(recursive: true));

  group(
    'Given the service scripts in a checkout whose path has a space and a percent sign,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'one');
      });

      group('when the service is installed,', () {
        late ProcessResult installed;
        late List<String>? verification;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          verification = _systemdAnalyze == null
              ? null
              : await scripts.verifyUnit();
        });

        test('then the script succeeds.', () {
          expect(
            (installed.exitCode, installed.stderr),
            (0, ''),
          );
        });

        test(
          'then it built the server and the agents\' CLI from the checkout into a bundle in its build/.',
          () {
            expect(scripts.dartCalls(), [
              '${scripts.source} | build cli --target bin/main.dart --output '
                  '${scripts.source}/build/bundle.part',
              '${scripts.client} | compile exe bin/ruddr.dart -o '
                  '${scripts.source}/build/bundle.part/ruddr',
              '${scripts.checkout} | run tool/notices.dart server --out '
                  '${scripts.source}/build/bundle.part/NOTICES',
            ]);
          },
        );

        test('then the bundle it built is gone, installed.', () {
          expect(Directory('${scripts.source}/build').listSync(), isEmpty);
        });

        test(
          'then the agents\' CLI is on PATH as ~/.local/bin/ruddr, the one file it put there.',
          () {
            expect(scripts.binFiles(), ['ruddr']);
            expect(
              File('${scripts.binHome}/ruddr').statSync().modeString(),
              'rwxr-xr-x',
            );
          },
        );

        test('then it wrote the unit, its paths escaped for systemd.', () {
          expect(scripts.unit.readAsStringSync(), '''
# Written by Ruddr's install.sh; the uninstall.sh beside its database removes
# it.
[Unit]
Description=The app's server, on 127.0.0.1

[Service]
Type=simple
WorkingDirectory=${scripts.serviceDir.replaceAll('%', '%%')}
ExecStartPre=/bin/sh -c '[ ! -d build.old ] && [ ! -e build.before/.back ] || exec /bin/sh ./install.sh --before-start'
ExecStart="${scripts.serviceDir.replaceAll('%', '%%')}/bundle/bin/main" --mode production --apply-migrations
ExecStopPost=/bin/sh -c 'printf "%%s %%s %%s\\n" "\$\$SERVICE_RESULT" "\$\$EXIT_CODE" "\$\$EXIT_STATUS" > last-end'
Environment="RUDDR_DART=${scripts.root.replaceAll('%', '%%')}/bin/dart"
Environment="XDG_DATA_HOME=${scripts.root.replaceAll('%', '%%')}/${scripts.dataFolder}"
Restart=on-failure
RestartSec=2
TimeoutStopSec=10

[Install]
WantedBy=default.target
''');
        });

        test(
          'then it reloaded systemd, enabled the unit and restarted it.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user daemon-reload',
              '--user enable ruddr-server.service',
              '--user restart ruddr-server.service',
            ]);
          },
        );

        test(
          'then the agents\' CLI was already in ~/.local/bin as it restarted the service, for the server to find as it starts.',
          () {
            expect(scripts.cliAtRestarts(), ['CLI there']);
          },
        );

        test(
          'then it turned lingering on for you, so the service runs with no session open.',
          () {
            expect(scripts.loginctlCalls(), [
              'show-user $_user --property=Linger --value',
              'enable-linger $_user',
            ]);
          },
        );

        test(
          'then the service\'s folder holds the server, its production config, model lists and installers, the migrations, the hooks and its install.sh, uninstall.sh and restore.sh, and nothing half made.',
          () {
            expect(scripts.serviceFiles(), [
              'bundle/bin/libirohdart_ffi.so',
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/fonts/geist/Geist-Regular.ttf',
              'config/fonts/geist/OFL.txt',
              'config/fonts/geist_mono/GeistMono-Regular.ttf',
              'config/fonts/geist_mono/OFL.txt',
              'config/fonts/jetbrains_mono/JetBrainsMono-Regular.ttf',
              'config/fonts/jetbrains_mono/OFL.txt',
              'config/fonts/literata/Literata-Italic.ttf',
              'config/fonts/literata/OFL.txt',
              'config/installers',
              'config/models.yaml',
              'config/production.yaml',
              'grok/package-lock.json',
              'grok/package.json',
              'grok/reader.mjs',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'hooks/start-core.sh',
              'install.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
              'restore.sh',
              'uninstall.sh',
            ]);
          },
        );

        test('then the hooks keep their mode, so agents can run them.', () {
          expect(
            File(
              '${scripts.serviceDir}/hooks/on-permission.sh',
            ).statSync().modeString(),
            'rwxr-xr-x',
          );
        });

        test(
          'then systemd-analyze, offline, finds nothing wrong in the unit.',
          () {
            expect(verification, isEmpty);
          },
          skip: _systemdAnalyze == null ? 'no systemd-analyze here' : false,
        );
      });
    },
  );

  group(
    'Given the service scripts in a checkout that is a git repository, whose commit at 2026-11-12 10:00 UTC landed S1\'s feature with a change to the server, and whose next, at 11:00, A1\'s fix with a change to the app,',
    () {
      late _Scripts scripts;
      late String server;
      late String app;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'repository');
        await scripts.makeRepository();
        server = await scripts.commit({
          'ruddr_server/lib/s1.dart': '// S1\n',
          'changelog.d/20261112100000-S1.md': '- feat: Adds the S1 call.\n',
        }, at: '2026-11-12T10:00:00Z');
        app = await scripts.commit({
          'ruddr_flutter/lib/a1.dart': '// A1\n',
          'changelog.d/20261112110000-A1.md': '- fix: Fixes the A1 screen.\n',
        }, at: '2026-11-12T11:00:00Z');
      });

      group('when the service is installed,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then the script succeeds.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
        });

        test(
          'then the service\'s folder holds the server\'s changes beside its config, and nothing half made.',
          () {
            expect(scripts.serviceFiles(), [
              'bundle/bin/libirohdart_ffi.so',
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/changes.json',
              'config/fonts/geist/Geist-Regular.ttf',
              'config/fonts/geist/OFL.txt',
              'config/fonts/geist_mono/GeistMono-Regular.ttf',
              'config/fonts/geist_mono/OFL.txt',
              'config/fonts/jetbrains_mono/JetBrainsMono-Regular.ttf',
              'config/fonts/jetbrains_mono/OFL.txt',
              'config/fonts/literata/Literata-Italic.ttf',
              'config/fonts/literata/OFL.txt',
              'config/installers',
              'config/models.yaml',
              'config/production.yaml',
              'grok/package-lock.json',
              'grok/package.json',
              'grok/reader.mjs',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'hooks/start-core.sh',
              'install.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
              'restore.sh',
              'uninstall.sh',
            ]);
          },
        );

        test(
          'then the server\'s config holds its build, A1\'s commit it was installed at, its number, 3, the commits in its history, and S1\'s entry alone, with its commit and time.',
          () {
            expect(
              jsonDecode(
                File(
                  '${scripts.serviceDir}/config/changes.json',
                ).readAsStringSync(),
              ),
              {
                'build': app,
                'buildNumber': 3,
                'changes': [
                  {
                    'file': '20261112100000-S1.md',
                    'unit': 'S1',
                    'type': 'feat',
                    'text': 'Adds the S1 call.',
                    'commit': server,
                    'at': '2026-11-12T10:00:00.000Z',
                    'only': null,
                    'version': null,
                  },
                ],
              },
            );
          },
        );
      });
    },
  );

  group(
    'Given the service scripts in a checkout that is a git repository of 2 commits, whose tool/build_offset holds 700,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'offset');
        await scripts.makeRepository();
        await scripts.commit({
          'tool/build_offset': '700\n',
        }, at: '2026-11-12T10:00:00Z');
      });

      test(
        'when the service is installed, '
        'then the server\'s config holds the build number 702, its 2 commits and the offset\'s 700.',
        () async {
          await scripts.run('install_service.sh');

          expect(
            jsonDecode(
              File(
                '${scripts.serviceDir}/config/changes.json',
              ).readAsStringSync(),
            ),
            containsPair('buildNumber', 702),
          );
        },
      );
    },
  );

  group(
    'Given an installed service whose server made its database and fetched the SDK of Grok\'s reader (S575),',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'two');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        await writeFiles(scripts.serviceDir, {
          'grok-sdk/a1b2/sdk.mjs': '// the SDK',
        });
      });

      group('when the service is installed again,', () {
        setUpAll(() async {
          await scripts.run('install_service.sh');
        });

        test('then the database stays as it was.', () {
          expect(
            File('${scripts.serviceDir}/ruddr.db').readAsStringSync(),
            'chats',
          );
        });

        test('then the SDK stays, for the new server to read by.', () {
          expect(
            File(
              '${scripts.serviceDir}/grok-sdk/a1b2/sdk.mjs',
            ).readAsStringSync(),
            '// the SDK',
          );
        });
      });
    },
  );

  group(
    'Given an installed service whose server made its database and fetched the SDK of Grok\'s reader (S575),',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'three');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        await writeFiles(scripts.serviceDir, {
          'grok-sdk/a1b2/sdk.mjs': '// the SDK',
        });
        scripts.clearCalls();
      });

      group('when the service is removed,', () {
        late ProcessResult removed;

        setUpAll(() async {
          removed = await scripts.run('remove_service.sh');
        });

        test('then it stopped and disabled the unit and reloaded systemd.', () {
          expect(scripts.systemctlCalls(), [
            '--user disable --now ruddr-server.service',
            '--user daemon-reload',
          ]);
        });

        test('then the unit is gone.', () {
          expect(scripts.unit.existsSync(), isFalse);
        });

        test('then only the database is left in the service\'s folder.', () {
          expect(scripts.serviceFiles(), ['ruddr.db']);
        });

        test('then it says where your data stays.', () {
          expect(
            removed.stdout,
            'Ruddr\'s server is removed. Your data stays in '
            '${scripts.serviceDir}.\n',
          );
        });

        test('then the agents\' CLI is gone from ~/.local/bin.', () {
          expect(scripts.binFiles(), isEmpty);
        });
      });
    },
  );

  group(
    'Given an installed service and the build.new/ and build.old/ an interrupted install left,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        for (final path in [
          'build.new/bundle/bin/main',
          'build.new/hooks/on-permission.sh',
          'build.old/config/production.yaml',
        ]) {
          File('${scripts.serviceDir}/$path')
            ..createSync(recursive: true)
            ..writeAsStringSync('left');
        }
      });

      group('when the service is removed,', () {
        late ProcessResult removed;

        setUpAll(() async {
          removed = await scripts.run('remove_service.sh');
        });

        test('then only the database is left in the service\'s folder.', () {
          expect(removed.exitCode, 0, reason: '${removed.stderr}');
          expect(scripts.serviceFiles(), ['ruddr.db']);
        });
      });
    },
  );

  test(
    'Given an installed service, its database with it, and hc, '
    'when the service is removed, '
    'then it says that your data stays, where, and hc too (S953).',
    () async {
      final scripts = await _Scripts.create(root, 'removed, hc there');
      await scripts.run('install_service.sh');
      File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('your data');
      await _Scripts._script('${scripts.binHome}/hc', '#!/bin/sh\n');

      final removed = await scripts.run('remove_service.sh');

      expect(
        removed.stdout,
        'Ruddr\'s server is removed. Your data stays in '
        '${scripts.serviceDir}. hc, which ran its agents, stays too.\n',
      );
    },
  );

  group(
    'Given a checkout shipping a new reviewer role and an installed coordinator role you have edited,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'roles');
        scripts.shipRole('coordinator', 'the checkout\'s coordinator');
        await scripts.run('install_service.sh');
        File(
          '${scripts.serviceDir}/roles/coordinator.md',
        ).writeAsStringSync('your coordinator');
        scripts.shipRole('reviewer', 'the checkout\'s reviewer');
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then your coordinator stays as you edited it.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            File(
              '${scripts.serviceDir}/roles/coordinator.md',
            ).readAsStringSync(),
            'your coordinator',
          );
        });

        test('then the reviewer is copied in, as the checkout has it.', () {
          expect(
            File('${scripts.serviceDir}/roles/reviewer.md').readAsStringSync(),
            'the checkout\'s reviewer',
          );
        });
      });
    },
  );

  group(
    'Given a service installed with no team.yaml and a checkout that ships one now,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'team new');
        await scripts.run('install_service.sh');
        scripts.shipTeam('stall: 15m\n');
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then its team.yaml is copied in, as the checkout has it.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            File('${scripts.serviceDir}/team.yaml').readAsStringSync(),
            'stall: 15m\n',
          );
        });
      });
    },
  );

  group(
    'Given a checkout that ships a team.yaml and the service\'s team.yaml you have edited,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'team kept');
        scripts.shipTeam('stall: 15m\n');
        await scripts.run('install_service.sh');
        File(
          '${scripts.serviceDir}/team.yaml',
        ).writeAsStringSync('stall: 30m\n');
        scripts.shipTeam('stall: 10m\n');
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then your team.yaml stays as you edited it.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            File('${scripts.serviceDir}/team.yaml').readAsStringSync(),
            'stall: 30m\n',
          );
        });
      });
    },
  );

  group('Given a service installed with the checkout\'s team.yaml,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'team removed');
      scripts.shipTeam('stall: 15m\n');
      await scripts.run('install_service.sh');
    });

    group('when the service is removed,', () {
      late ProcessResult removed;

      setUpAll(() async {
        removed = await scripts.run('remove_service.sh');
      });

      test('then the team.yaml is left in its folder.', () {
        expect(removed.exitCode, 0, reason: '${removed.stderr}');
        expect(scripts.serviceFiles(), ['team.yaml']);
      });
    });
  });

  group(
    'Given an installed service with the checkout\'s coordinator role and a database its server made,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'roles kept');
        scripts.shipRole('coordinator', 'the checkout\'s coordinator');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
      });

      group('when the service is removed,', () {
        late ProcessResult removed;

        setUpAll(() async {
          removed = await scripts.run('remove_service.sh');
        });

        test(
          'then the database, the roles and the record of what they were shipped as are left in its folder.',
          () {
            expect(removed.exitCode, 0, reason: '${removed.stderr}');
            expect(scripts.serviceFiles(), [
              'roles.shipped',
              'roles/coordinator.md',
              'ruddr.db',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a checkout that ships the reviewer role, and a service folder where a folder stands at the reviewer\'s copy, roles/.reviewer.md.part,',
    () {
      late _Scripts scripts;
      const role = '---\nagent: claude\n---\nReview the requested change.\n';

      setUp(() async {
        scripts = await _Scripts.create(root, 'partial-role ${made++}');
        scripts.shipRole('reviewer', role);
        await Directory(
          '${scripts.serviceDir}/roles/.reviewer.md.part',
        ).create(recursive: true);
      });

      test(
        'when the service is installed, '
        'then the install ends well, saying copying the roles failed, and how to copy them.',
        () async {
          final installed = await scripts.run('install_service.sh');

          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            installed.stderr,
            contains(
              'install.sh: copying the roles into ${scripts.serviceDir}/roles failed; the server runs without the missing ones. Run the install again to copy them.\n',
            ),
          );
        },
      );

      test('when the service is installed twice, '
          'then the reviewer role is in, whole.', () async {
        await scripts.run('install_service.sh');

        await scripts.run('install_service.sh');

        expect(
          File('${scripts.serviceDir}/roles/reviewer.md').readAsStringSync(),
          role,
        );
      });
    },
  );

  group('Given a machine where the service was never installed,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'four');
    });

    test('when the service is removed, '
        'then it succeeds without calling systemctl.', () async {
      final removed = await scripts.run('remove_service.sh');

      expect(removed.exitCode, 0);
      expect(scripts.systemctlCalls(), isEmpty);
    });
  });

  group(
    'Given a service install path containing a literal dollar variable,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, r'literal $USER');
      });

      group(
        'when the service is installed and systemd parses its unit offline,',
        () {
          late ProcessResult installed;
          late List<String> verification;

          setUpAll(() async {
            installed = await scripts.run('install_service.sh');
            verification = await scripts.verifyUnit();
          });

          test('then its executable is the file the installer built.', () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(verification, isEmpty);
          });
        },
      );
    },
    skip: _systemdAnalyze == null ? 'no systemd-analyze here' : false,
  );

  group('Given a service folder containing literal quote characters,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(
        root,
        'quoted-path',
        dataFolder: '''data "double" 'single' quotes''',
      );
    });

    group('when the service is installed,', () {
      late ProcessResult installed;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
      });

      test('then it is refused, naming the double quote.', () {
        expect(installed.exitCode, 1);
        expect(
          installed.stderr,
          'install.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a double quote ("), which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test(
        'then nothing was written, built or started, as it\'s refused before the build.',
        () {
          expect(scripts.systemctlCalls(), isEmpty);
          expect(scripts.dartCalls(), isEmpty);
          expect(Directory(scripts.serviceDir).existsSync(), isFalse);
          expect(scripts.unit.existsSync(), isFalse);
        },
      );
    });
  });

  group('Given a service folder containing a single quote,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(
        root,
        'single-quoted-path',
        dataFolder: "data 'single'",
      );
    });

    group('when the service is installed,', () {
      late ProcessResult installed;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
      });

      test('then it is refused, naming the single quote.', () {
        expect(installed.exitCode, 1);
        expect(
          installed.stderr,
          'install.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a single quote (\'), which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test(
        'then nothing was written, built or started, as it\'s refused before the build.',
        () {
          expect(scripts.systemctlCalls(), isEmpty);
          expect(scripts.dartCalls(), isEmpty);
          expect(Directory(scripts.serviceDir).existsSync(), isFalse);
          expect(scripts.unit.existsSync(), isFalse);
        },
      );
    });
  });

  group('Given a service folder containing a literal backslash,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(
        root,
        'backslash-path',
        dataFolder: r'data \backslash',
      );
    });

    group('when the service is installed,', () {
      late ProcessResult installed;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
      });

      test('then it is refused, naming the backslash.', () {
        expect(installed.exitCode, 1);
        expect(
          installed.stderr,
          'install.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a backslash (\\), which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test(
        'then nothing was written, built or started, as it\'s refused before the build.',
        () {
          expect(scripts.systemctlCalls(), isEmpty);
          expect(scripts.dartCalls(), isEmpty);
          expect(Directory(scripts.serviceDir).existsSync(), isFalse);
          expect(scripts.unit.existsSync(), isFalse);
        },
      );
    });
  });

  group('Given a service folder containing a tab,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(
        root,
        'tab-path',
        dataFolder: 'data\ttab',
      );
    });

    group('when the service is installed,', () {
      late ProcessResult installed;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
      });

      test('then it is refused, naming a control character.', () {
        expect(installed.exitCode, 1);
        expect(
          installed.stderr,
          'install.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a control character, which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test(
        'then nothing was written, built or started, as it\'s refused before the build.',
        () {
          expect(scripts.systemctlCalls(), isEmpty);
          expect(scripts.dartCalls(), isEmpty);
          expect(Directory(scripts.serviceDir).existsSync(), isFalse);
          expect(scripts.unit.existsSync(), isFalse);
        },
      );
    });
  });

  group(
    'Given the service scripts in a checkout, run from a shell with no XDG_DATA_HOME,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'default-data');
      });

      group('when the service is installed,', () {
        late ProcessResult installed;
        late String unit;

        setUpAll(() async {
          installed = await scripts.run(
            'install_service.sh',
            withDataHome: false,
          );
          unit = scripts.unit.readAsStringSync();
        });

        test(
          'then its unit names no XDG_DATA_HOME, as the server finds XDG\'s own folder by itself.',
          () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(unit, isNot(contains('XDG_DATA_HOME')));
          },
        );

        test(
          'then the service runs from ruddr in the home\'s .local/share.',
          () {
            expect(
              unit,
              contains(
                '\nWorkingDirectory=${scripts.root}/home/.local/share/ruddr\n',
              ),
            );
          },
        );
      });
    },
  );

  group(
    'Given a service folder containing a literal systemd percent specifier,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(
          root,
          'percent-path',
          dataFolder: 'data %n',
        );
      });

      group(
        'when the service is installed and systemd parses its unit offline,',
        () {
          late ProcessResult installed;
          late List<String> verification;

          setUpAll(() async {
            installed = await scripts.run('install_service.sh');
            verification = await scripts.verifyUnit();
          });

          test('then the percent sign stays part of the executable path.', () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(verification, isEmpty);
          });
        },
      );
    },
    skip: _systemdAnalyze == null ? 'no systemd-analyze here' : false,
  );

  group('Given an installed service still serving from its published hooks,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'live-update');
      await scripts.run('install_service.sh');
      scripts.clearCalls();
      await scripts.observeLiveMoves();
    });

    group('when the service is installed again while its old process runs,', () {
      late ProcessResult installed;
      late List<String> missing;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
        missing = _Scripts._lines('${scripts.root}/missing.log');
      });

      test(
        'then its published files stay available until it is stopped or restarted.',
        () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(missing, isEmpty);
        },
      );

      test(
        'then it stopped the service before the swap and started it after.',
        () {
          expect(scripts.systemctlCalls(), [
            '--user stop ruddr-server.service',
            '--user daemon-reload',
            '--user enable ruddr-server.service',
            '--user restart ruddr-server.service',
          ]);
        },
      );
    });
  });

  group(
    'Given an installed service and an update whose hook copy will fail,',
    () {
      late _Scripts scripts;
      late Map<String, String> published;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-copy');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        published = scripts.publishedContents();
        scripts.clearCalls();
        await File(
          '${scripts.root}/build-version',
        ).writeAsString(_server('new binary'));
        await scripts.failHookCopy();
      });

      group(
        'when reinstalling reaches the failed copy after a successful build,',
        () {
          late ProcessResult installed;
          late Map<String, String> after;

          setUpAll(() async {
            installed = await scripts.run('install_service.sh');
            after = scripts.publishedContents();
          });

          test(
            'then the previously working service and database remain intact.',
            () {
              expect(installed.exitCode, isNot(0));
              expect(after, published);
              expect(scripts.systemctlCalls(), isEmpty);
            },
          );

          test(
            'then it says the copy failed and the service is as it was.',
            () {
              expect(
                installed.stderr,
                'build_bundle.sh: copying hooks/ failed; no bundle was made.\n'
                'install_service.sh: building the bundle failed; '
                'the service is as it was.\n',
              );
            },
          );

          test('then nothing it staged is left.', () {
            expect(
              scripts.serviceFiles().where((file) => file.contains('.new/')),
              isEmpty,
            );
          });
        },
      );
    },
  );

  group(
    'Given an installed service and an update whose swap will fail at the hooks,',
    () {
      late _Scripts scripts;
      late Map<String, String> published;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-swap');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        published = scripts.publishedContents();
        scripts.clearCalls();
        await File(
          '${scripts.root}/build-version',
        ).writeAsString(_server('new binary'));
        await scripts.failHookSwap();
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;
        late Map<String, String> after;
        late List<String> files;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          after = scripts.publishedContents();
          files = scripts.serviceFiles();
        });

        test('then it fails, saying the service is as it was.', () {
          expect(installed.exitCode, 1);
          expect(
            installed.stderr,
            'install.sh: The update couldn\'t be installed. Nothing changed.\n',
          );
        });

        test('then the old server, config, migrations and hooks are back.', () {
          expect(after, published);
        });

        test('then nothing it staged or swapped out is left.', () {
          expect(
            files.where(
              (file) => file.contains('.new/') || file.contains('.old/'),
            ),
            isEmpty,
          );
        });

        test('then it stopped the service and started the old one again.', () {
          expect(scripts.systemctlCalls(), [
            '--user stop ruddr-server.service',
            '--user daemon-reload',
            '--user daemon-reload',
            '--user restart ruddr-server.service',
          ]);
        });
      });
    },
  );

  group(
    'Given a machine where the service was never installed, and a bundle whose hooks\' swap will fail,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'first-failed-swap');
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        scripts.clearCalls();
        await scripts.failHookSwap();
      });

      group('when the bundle is installed,', () {
        late ProcessResult installed;
        late List<String> files;

        setUpAll(() async {
          installed = await scripts.runAt(
            '${scripts.source}/tool/install.sh',
            arguments: [bundle],
          );
          files = scripts.serviceFiles();
        });

        test(
          'then it fails, saying the server couldn\'t be installed, and that nothing changed (S953).',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'install.sh: Ruddr\'s server couldn\'t be installed. '
                    'Nothing changed.\n',
              ),
            );
          },
        );

        test(
          'then the service\'s folder holds nothing, and there\'s no unit.',
          () {
            expect(files, isEmpty);
            expect(scripts.unit.existsSync(), isFalse);
          },
        );

        test('then it started nothing, and systemd has no unit again.', () {
          expect(scripts.systemctlCalls(), [
            '--user daemon-reload',
            '--user disable ruddr-server.service',
            '--user daemon-reload',
          ]);
        });
      });
    },
  );

  group(
    'Given an installed service that holds Cursor\'s SDK beside Grok\'s reader, as releases from before S575 did, and a checkout whose lock names the same SDK,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'sdk-kept');
        await scripts.run('install_service.sh');
        await writeFiles(scripts.serviceDir, {
          'grok/package-lock.json': sdkLock,
          'grok/node_modules/@cursor/sdk/package.json': '{}',
          'grok/node_modules/@cursor/sdk/index.js': '// the SDK',
          'grok/node_modules/zod/package.json': '{}',
        });
        await writeFiles(scripts.source, {'grok/package-lock.json': sdkLock});
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test(
          'then the new server finds that SDK where it looks for the one its lock names, and none beside the reader.',
          () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(
              scripts.serviceFiles().where(
                (file) =>
                    file.contains('node_modules/') &&
                    // The version before keeps its own.
                    !file.startsWith('build.before/'),
              ),
              [
                for (final file in [
                  '@cursor/sdk/index.js',
                  '@cursor/sdk/package.json',
                  'zod/package.json',
                ])
                  'grok-sdk/${hashOf(sdkLock)}/node_modules/$file',
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an installed service whose folder holds cursor/, Cursor\'s reader, and hooks/cursor/, Cursor\'s hooks, as an earlier release installed them,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'retired-cursor');
        await scripts.run('install_service.sh');
        await scripts.leaveCursorBehind();
        scripts.clearCalls();
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test(
          'then the script succeeds, and the service\'s folder holds neither cursor/ nor hooks/cursor/, and nothing it set aside.',
          () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(
              scripts.serviceFiles().where(
                (file) =>
                    file.startsWith('cursor/') ||
                    file.startsWith('hooks/cursor/') ||
                    file.contains('.old/'),
              ),
              isEmpty,
            );
          },
        );
      });
    },
  );

  group(
    'Given an installed service whose folder holds cursor/ and hooks/cursor/ as an earlier release installed them, and a newer server that systemd fails to start, once, with status 31,',
    () {
      late _Scripts scripts;
      late Map<String, String> published;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'retired-cursor-failed-start');
        await scripts.run('install_service.sh');
        await scripts.leaveCursorBehind();
        published = scripts.publishedContents();
        scripts.clearCalls();
        await scripts.failRestartOnce(31);
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test(
          'then it fails with systemd\'s status, and cursor/ and hooks/cursor/ are back with the rest as they were.',
          () {
            expect(installed.exitCode, 31, reason: '${installed.stderr}');
            expect(scripts.publishedContents(), published);
          },
        );
      });
    },
  );

  group(
    'Given an installed service, its server "old binary" and its CLI "old cli", and a newer server, "new binary", with its CLI "new cli", that systemd fails to start, once, with status 31,',
    () {
      late _Scripts scripts;
      late Map<String, String> published;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-start');
        await File(
          '${scripts.root}/build-version',
        ).writeAsString(_server('old binary'));
        await File('${scripts.root}/cli-version').writeAsString('old cli');
        await scripts.run('install_service.sh');
        published = scripts.publishedContents();
        scripts.clearCalls();
        await File(
          '${scripts.root}/build-version',
        ).writeAsString(_server('new binary'));
        await File('${scripts.root}/cli-version').writeAsString('new cli');
        await scripts.failRestartOnce(31);
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;
        late Map<String, String> after;
        late List<String> files;
        late String cli;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          after = scripts.publishedContents();
          files = scripts.serviceFiles();
          cli = File('${scripts.binHome}/ruddr').readAsStringSync();
        });

        test(
          'then it fails with systemd\'s status, saying that the update was taken back.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                31,
                'The new server couldn\'t be started.\n'
                    'install.sh: The update didn\'t start, so the version '
                    'before it runs again, with your data. Its log: '
                    'journalctl --user-unit=ruddr-server\n',
              ),
            );
          },
        );

        test('then the old server, config, migrations and hooks are back.', () {
          expect(after, published);
        });

        test('then nothing it staged or swapped out is left.', () {
          expect(
            files.where(
              (file) => file.contains('.new/') || file.contains('.old/'),
            ),
            isEmpty,
          );
        });

        test('then the agents\' CLI is still the old one.', () {
          expect(cli, 'old cli');
        });

        test(
          'then it ended the new server, reloaded the old unit and started the old server again.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user stop ruddr-server.service',
              '--user daemon-reload',
              '--user enable ruddr-server.service',
              '--user restart ruddr-server.service',
              '--user kill --signal=KILL ruddr-server.service',
              '--user stop ruddr-server.service',
              '--user reset-failed ruddr-server.service',
              '--user daemon-reload',
              '--user restart ruddr-server.service',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given an installed service whose unit\'s copy, to be put back from, will fail after writing part of it,',
    () {
      late _Scripts scripts;
      late String unit;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'partial-unit-copy');
        await scripts.run('install_service.sh');
        unit = scripts.unit.readAsStringSync();
        scripts.clearCalls();
        await _Scripts._script('${scripts.root}/bin/cp', r'''
#!/bin/sh
case "$3" in
  */build.new/old/ruddr-server.service)
    printf '%s' 'part of a unit' > "$3"
    exit 24
    ;;
esac
exec /usr/bin/cp "$@"
''');
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;
        late String after;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          after = scripts.unit.readAsStringSync();
        });

        test('then it fails, saying the service is as it was.', () {
          expect(
            (installed.exitCode, installed.stderr),
            (
              1,
              'install.sh: copying ruddr-server.service failed; '
                  'the service is as it was.\n',
            ),
          );
        });

        test('then its unit is whole, as it was.', () {
          expect(after, unit);
        });

        test('then the service was never stopped.', () {
          expect(scripts.systemctlCalls(), isEmpty);
        });
      });
    },
  );

  group(
    'Given an installed service and an update whose hooks\' swap will fail, and whose putting back of the old config will fail too,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-put-back');
        await scripts.run('install_service.sh');
        scripts.clearCalls();
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
case "$1" in
  */build.new/hooks) exit 25 ;;
  */build.old/config) exit 26 ;;
esac
exec /usr/bin/mv "$@"
''');
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;
        late List<String> setAside;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          setAside = _Scripts.filesIn('${scripts.serviceDir}/build.old');
        });

        test(
          'then it fails, saying the service is stopped, with the old config in build.old/ and the old unit, for the next start to put back.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'install.sh: The update couldn\'t be installed or undone, so '
                    'Ruddr\'s server is stopped. Run this again.\n',
              ),
            );
            expect(setAside, [
              'config/fonts/geist/Geist-Regular.ttf',
              'config/fonts/geist/OFL.txt',
              'config/fonts/geist_mono/GeistMono-Regular.ttf',
              'config/fonts/geist_mono/OFL.txt',
              'config/fonts/jetbrains_mono/JetBrainsMono-Regular.ttf',
              'config/fonts/jetbrains_mono/OFL.txt',
              'config/fonts/literata/Literata-Italic.ttf',
              'config/fonts/literata/OFL.txt',
              'config/installers',
              'config/models.yaml',
              'config/production.yaml',
              'install.sh',
              'restore.sh',
              'ruddr-server.service',
              'uninstall.sh',
            ]);
          },
        );

        test('then it starts nothing once it has stopped the service.', () {
          expect(scripts.systemctlCalls(), [
            '--user stop ruddr-server.service',
            '--user daemon-reload',
          ]);
        });
      });
    },
  );

  group(
    'Given a machine where the service was never installed, and a server that systemd fails to start, once, with status 31,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'first-failed-start');
        await scripts.failRestartOnce(31);
      });

      group('when the service is installed,', () {
        late ProcessResult installed;
        late List<String> files;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          files = scripts.serviceFiles();
        });

        test(
          'then it fails with systemd\'s status, saying that the install was taken back.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                31,
                'The new server couldn\'t be started.\n'
                    'install.sh: Ruddr\'s server didn\'t start, so nothing '
                    'was installed. Its log: journalctl '
                    '--user-unit=ruddr-server\n',
              ),
            );
          },
        );

        test(
          'then the service\'s folder holds nothing, and there\'s no unit or CLI.',
          () {
            expect(files, isEmpty);
            expect(scripts.unit.existsSync(), isFalse);
            expect(scripts.binFiles(), isEmpty);
          },
        );

        test(
          'then it disabled the unit it had enabled, and reloaded systemd.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user daemon-reload',
              '--user enable ruddr-server.service',
              '--user restart ruddr-server.service',
              '--user kill --signal=KILL ruddr-server.service',
              '--user stop ruddr-server.service',
              '--user reset-failed ruddr-server.service',
              '--user disable ruddr-server.service',
              '--user daemon-reload',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given an installed service, its server "old binary", and an update to "new binary" killed once it moved the new server in,',
    () {
      late _Scripts scripts;
      late Map<String, String> published;
      late ProcessResult interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-server');
        await File(
          '${scripts.root}/build-version',
        ).writeAsString(_server('old binary'));
        await scripts.run('install_service.sh');
        published = scripts.publishedContents();
        await File(
          '${scripts.root}/build-version',
        ).writeAsString(_server('new binary'));
        await scripts.killInstallAfterMove(from: '/ruddr/build.new/bundle');
        interrupted = await scripts.run('install_service.sh');
        await File('${scripts.root}/bin/mv').delete();
        scripts.clearCalls();
      });

      group('when the next install is of a bundle that isn\'t there,', () {
        late ProcessResult installed;
        late Map<String, String> after;

        setUpAll(() async {
          installed = await scripts.install('${scripts.root}/no bundle');
          after = scripts.publishedContents();
        });

        test(
          'then it fails after the interruption, as there\'s no bundle.',
          () {
            expect(interrupted.exitCode, isNot(0));
            expect(installed.exitCode, 1);
          },
        );

        test('then the old server, config, migrations and hooks are back.', () {
          expect(after, published);
        });

        test(
          'then it started the old server again, once nothing of the cut install ran.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user stop ruddr-server.service',
              '--user daemon-reload',
              '--user restart ruddr-server.service',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given an installed service, and a reinstall killed once it set the installed hooks aside,',
    () {
      late _Scripts scripts;
      late ProcessResult interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-hooks');
        await scripts.run('install_service.sh');
        await scripts.killInstallAfterMove(
          from: '/ruddr/hooks',
          to: '/ruddr/build.old/hooks',
        );
        interrupted = await scripts.run('install_service.sh');
        await File('${scripts.root}/bin/mv').delete();
      });

      group('when the next install\'s build fails,', () {
        late ProcessResult installed;
        late bool hooksThere;

        setUpAll(() async {
          await File('${scripts.root}/fail-build').writeAsString('fail');
          installed = await scripts.run('install_service.sh');
          hooksThere = File(
            '${scripts.serviceDir}/hooks/on-permission.sh',
          ).existsSync();
        });

        test(
          'then it fails after the interruption, saying the build failed.',
          () {
            expect(interrupted.exitCode, isNot(0));
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'build_bundle.sh: the build failed; no bundle was made.\n'
                    'install_service.sh: building the bundle failed; '
                    'the service is as it was.\n',
              ),
            );
          },
        );

        test('then the running agents still reach their hooks.', () {
          expect(hooksThere, isTrue);
        });
      });
    },
  );

  group(
    'Given an installed service whose next build fails after writing a partial bundle,',
    () {
      late _Scripts scripts;
      late Map<String, String> published;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-build');
        await scripts.run('install_service.sh');
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        published = scripts.publishedContents();
        scripts.clearCalls();
        await File('${scripts.root}/fail-build').writeAsString('fail');
      });

      group('when the failed reinstall is followed by removal,', () {
        late ProcessResult installed;
        late ProcessResult removed;
        late Map<String, String> afterBuild;
        late List<String> afterRemoval;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          afterBuild = scripts.publishedContents();
          removed = await scripts.run('remove_service.sh');
          afterRemoval = scripts.serviceFiles();
        });

        test(
          'then the failed build leaves the published service and database intact.',
          () {
            expect(installed.exitCode, isNot(0));
            expect(afterBuild, published);
          },
        );

        test(
          'then the install says the build failed and the service is as it was.',
          () {
            expect(
              installed.stderr,
              'build_bundle.sh: the build failed; no bundle was made.\n'
              'install_service.sh: building the bundle failed; '
              'the service is as it was.\n',
            );
          },
        );

        test(
          'then removal leaves only the database, including after that failed build.',
          () {
            expect(removed.exitCode, 0, reason: '${removed.stderr}');
            expect(afterRemoval, ['ruddr.db']);
          },
        );
      });
    },
  );

  group('Given an installed service and a new build of the agents\' CLI,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'new-cli');
      await scripts.run('install_service.sh');
      await File('${scripts.root}/cli-version').writeAsString('new cli');
    });

    test(
      'when the service is installed again, '
      'then ~/.local/bin/ruddr is the new build.',
      () async {
        await scripts.run('install_service.sh');

        expect(File('${scripts.binHome}/ruddr').readAsStringSync(), 'new cli');
      },
    );
  });

  group(
    'Given an installed service and a claude of yours linked in ~/.local/bin,',
    () {
      late _Scripts scripts;
      late String target;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'own-claude');
        target = '${scripts.root}/home/.local/share/claude/versions/2.1.0';
        File(target)
          ..createSync(recursive: true)
          ..writeAsStringSync('claude');
        Link('${scripts.binHome}/claude').createSync(target, recursive: true);
        await scripts.run('install_service.sh');
      });

      group('when the service is installed again and then removed,', () {
        late String afterInstall;
        late String afterRemoval;
        late List<String> left;

        setUpAll(() async {
          await scripts.run('install_service.sh');
          afterInstall = Link('${scripts.binHome}/claude').targetSync();
          await scripts.run('remove_service.sh');
          afterRemoval = Link('${scripts.binHome}/claude').targetSync();
          left = scripts.binFiles();
        });

        test('then your claude points where it did, after each.', () {
          expect((afterInstall, afterRemoval), (target, target));
        });

        test('then only your claude is left in ~/.local/bin.', () {
          expect(left, ['claude']);
        });
      });
    },
  );

  group('Given an installed service whose next CLI build fails,', () {
    late _Scripts scripts;
    late Map<String, String> published;
    late String cli;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'failed-cli');
      await scripts.run('install_service.sh');
      File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
      published = scripts.publishedContents();
      cli = File('${scripts.binHome}/ruddr').readAsStringSync();
      scripts.clearCalls();
      await File(
        '${scripts.root}/build-version',
      ).writeAsString(_server('new binary'));
      await File('${scripts.root}/fail-cli').writeAsString('fail');
    });

    group('when the service is installed again,', () {
      late ProcessResult installed;
      late Map<String, String> after;
      late String cliAfter;
      late List<String> files;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
        after = scripts.publishedContents();
        cliAfter = File('${scripts.binHome}/ruddr').readAsStringSync();
        files = scripts.serviceFiles();
      });

      test('then it fails, saying the service is as it was.', () {
        expect(installed.exitCode, 1);
        expect(
          installed.stderr,
          'build_bundle.sh: building ruddr failed; no bundle was made.\n'
          'install_service.sh: building the bundle failed; '
          'the service is as it was.\n',
        );
      });

      test(
        'then the service, its database and the CLI on PATH are as they were.',
        () {
          expect(after, published);
          expect(cliAfter, cli);
        },
      );

      test('then it neither stopped nor started the service.', () {
        expect(scripts.systemctlCalls(), isEmpty);
      });

      test('then nothing it staged is left.', () {
        expect(files.where((file) => file.contains('.new/')), isEmpty);
      });
    });
  });

  group(
    "Given a checkout that pins Flutter 9.9.9, which fvm hasn't, and none on PATH,",
    () {
      late _Scripts scripts;

      setUp(() async {
        scripts = await _Scripts.create(root, 'pinned');
        await writeFiles(scripts.checkout, {
          '.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
        });
      });

      test(
        'when its bundle is built with no Dart named, '
        'then it is refused, naming 9.9.9, with no bundle made.',
        () async {
          final built = await scripts.runAt(
            '${scripts.source}/tool/build_bundle.sh',
            arguments: ['${scripts.root}/bundle'],
            environment: {'DART': ''},
          );

          expect(
            (
              built.exitCode,
              built.stderr,
              Directory('${scripts.root}/bundle').existsSync(),
            ),
            (
              1,
              'build_bundle.sh: it builds with Flutter 9.9.9 alone, which fvm '
                  "hasn't, and PATH's is none: run fvm install 9.9.9; "
                  'no bundle was made.\n',
              false,
            ),
          );
        },
      );

      test(
        'when its bundle is built with a Dart named, '
        'then that one builds it.',
        () async {
          final built = await scripts.buildBundle('${scripts.root}/bundle');

          expect(
            (
              built.exitCode,
              Directory('${scripts.root}/bundle').existsSync(),
            ),
            (0, true),
          );
        },
      );
    },
  );

  group('Given a checkout with no ruddr_client beside ruddr_server,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'no-client');
      await Directory(scripts.client).delete(recursive: true);
    });

    group('when the service is installed,', () {
      late ProcessResult installed;

      setUpAll(() async {
        installed = await scripts.run('install_service.sh');
      });

      test('then it is refused, naming what it builds the CLI from.', () {
        expect(installed.exitCode, 1);
        expect(
          installed.stderr,
          'build_bundle.sh: there\'s no ruddr_client beside '
          'ruddr_server to build ruddr from; no bundle was made.\n'
          'install_service.sh: building the bundle failed; '
          'the service is as it was.\n',
        );
      });

      test('then nothing was built, written or started.', () {
        expect(scripts.dartCalls(), isEmpty);
        expect(scripts.systemctlCalls(), isEmpty);
        expect(scripts.unit.existsSync(), isFalse);
      });
    });
  });

  group(
    'Given a checkout on a machine with no iroh library (S479),',
    () {
      late _Scripts scripts;
      late String library;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'no-iroh');
        library = irohLibraryPath(home: '${scripts.root}/home');
        await File(library).delete();
      });

      group('when the service is installed,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test(
          'then it is refused, naming where the library goes and what builds it there.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'build_bundle.sh: Anywhere\'s endpoint has no iroh library '
                    'at $library: build it with '
                    'ruddr_server/tool/build_iroh.sh; no bundle was made.\n'
                    'install_service.sh: building the bundle failed; '
                    'the service is as it was.\n',
              ),
            );
          },
        );

        test('then nothing was built, written or started.', () {
          expect(
            [
              scripts.dartCalls(),
              scripts.systemctlCalls(),
              scripts.unit.existsSync(),
            ],
            [isEmpty, isEmpty, isFalse],
          );
        });
      });
    },
  );

  group(
    'Given a checkout on a machine whose one iroh library is iroh_quic\'s download, in iroh_quic\'s own cache, where its build would go too (S479),',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'downloaded-iroh');
        await File(
          irohLibraryPath(home: '${scripts.root}/home'),
        ).delete();
        await File(
          '${scripts.root}/home/.cache/${scripts.irohQuicCached}',
        ).create(recursive: true).then((it) => it.writeAsString('a download'));
      });

      group('when its bundle is built,', () {
        late ProcessResult built;
        late String bundle;

        setUpAll(() async {
          bundle = '${scripts.root}/bundle';
          built = await scripts.buildBundle(bundle);
        });

        test('then it is refused, and no bundle is made.', () {
          expect(
            [built.exitCode, built.stderr, Directory(bundle).existsSync()],
            [1, contains('has no iroh library'), isFalse],
          );
        });
      });
    },
  );

  group(
    'Given a checkout on a machine with no iroh library, and an iroh_quic:build that leaves one saying "from the source" in the cache it\'s given (S479),',
    () {
      late _Scripts scripts;
      late String library;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'builds-iroh');
        library = irohLibraryPath(home: '${scripts.root}/home');
        await File(library).delete();
        await File(
          '${scripts.root}/iroh-builds',
        ).writeAsString(scripts.irohQuicCached);
      });

      group('when tool/build_iroh.sh runs,', () {
        late ProcessResult built;
        late List<String> dartCalls;
        late List<String> cached;
        late String libraryContents;

        setUpAll(() async {
          built = await scripts.run('build_iroh.sh');
          dartCalls = scripts.dartCalls();
          cached = _Scripts.filesIn('${scripts.root}/home/.cache');
          libraryContents = File(library).readAsStringSync();
        });

        test('then it prints where the library is.', () {
          expect((built.exitCode, built.stdout), (0, '$library\n'));
        });

        test('then iroh_quic built it once, from ruddr_server\'s lock.', () {
          expect(dartCalls, ['${scripts.source} | run iroh_quic:build']);
        });

        test('then it is the one file in the caches, as it was built.', () {
          expect(
            [cached, libraryContents],
            [
              [library.substring('${scripts.root}/home/.cache/'.length)],
              'from the source',
            ],
          );
        });

        group('and it runs again,', () {
          late ProcessResult again;
          late List<String> secondBuildCalls;

          setUpAll(() async {
            scripts.clearCalls();
            again = await scripts.run('build_iroh.sh');
            secondBuildCalls = scripts.dartCalls();
          });

          test('then it prints the same, and builds nothing.', () {
            expect(
              [again.exitCode, again.stdout, secondBuildCalls],
              [0, '$library\n', isEmpty],
            );
          });
        });
      });
    },
  );

  group(
    'Given an installed service whose move of the agents\' CLI onto PATH will fail,',
    () {
      late _Scripts scripts;
      late String cli;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-cli-move');
        await scripts.run('install_service.sh');
        cli = File('${scripts.binHome}/ruddr').readAsStringSync();
        scripts.clearCalls();
        await File('${scripts.root}/cli-version').writeAsString('new cli');
        await scripts.failCliMove();
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;
        late List<String> bin;
        late String cliAfter;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          bin = scripts.binFiles();
          cliAfter = File('${scripts.binHome}/ruddr').readAsStringSync();
        });

        test(
          'then it succeeds, saying the agents can\'t call the CLI until it runs again.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                0,
                'install.sh: putting ruddr in ${scripts.binHome} '
                    'failed; the server runs, but its agents can\'t call it. '
                    'Run the install again.\n',
              ),
            );
          },
        );

        test(
          'then the CLI on PATH is the one before, with nothing beside it.',
          () {
            expect(bin, ['ruddr']);
            expect(cliAfter, cli);
          },
        );

        test('then it restarted the new server.', () {
          expect(scripts.systemctlCalls(), [
            '--user stop ruddr-server.service',
            '--user daemon-reload',
            '--user enable ruddr-server.service',
            '--user restart ruddr-server.service',
          ]);
        });
      });
    },
  );

  group(
    'Given a checkout that ships a coordinator role and a team.yaml,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'bundle folder');
        scripts.shipRole('coordinator', 'the checkout\'s coordinator');
        scripts.shipTeam('stall: 15m\n');
      });

      group('when its bundle is built into a folder,', () {
        late ProcessResult built;
        late String folder;

        setUpAll(() async {
          folder = '${scripts.root}/release';
          built = await scripts.buildBundle(folder);
        });

        test('then the script succeeds.', () {
          expect((built.exitCode, built.stderr), (0, ''));
        });

        test(
          'then the folder holds the server, the agents\' CLI, its config, migrations, hooks, roles and team.yaml, install.sh, uninstall.sh and restore.sh, and the NOTICES of it all.',
          () {
            expect(_Scripts.filesIn(folder), [
              'NOTICES',
              'bundle/bin/libirohdart_ffi.so',
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/fonts/geist/Geist-Regular.ttf',
              'config/fonts/geist/OFL.txt',
              'config/fonts/geist_mono/GeistMono-Regular.ttf',
              'config/fonts/geist_mono/OFL.txt',
              'config/fonts/jetbrains_mono/JetBrainsMono-Regular.ttf',
              'config/fonts/jetbrains_mono/OFL.txt',
              'config/fonts/literata/Literata-Italic.ttf',
              'config/fonts/literata/OFL.txt',
              'config/installers',
              'config/models.yaml',
              'config/production.yaml',
              'grok/package-lock.json',
              'grok/package.json',
              'grok/reader.mjs',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'hooks/start-core.sh',
              'install.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
              'restore.sh',
              'roles/coordinator.md',
              'ruddr',
              'team.yaml',
              'uninstall.sh',
            ]);
          },
        );

        test('then nothing half made is left beside it.', () {
          expect(Directory('$folder.part').existsSync(), isFalse);
        });
      });
    },
  );

  group('Given a checkout, and a shell in a folder outside it,', () {
    late _Scripts scripts;
    late String outside;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'relative-bundle');
      outside = '${scripts.root}/outside';
      await Directory(outside).create();
    });

    group(
      'when the bundle is built into release, a path from that folder,',
      () {
        late ProcessResult built;

        setUpAll(() async {
          built = await scripts.runAt(
            '${scripts.source}/tool/build_bundle.sh',
            arguments: ['release'],
            workingDirectory: outside,
          );
        });

        test('then that folder\'s release holds the bundle.', () {
          expect(built.exitCode, 0, reason: '${built.stderr}');
          expect(
            [
              for (final path in ['bundle/bin/main', 'ruddr', 'install.sh'])
                File('$outside/release/$path').existsSync(),
            ],
            [true, true, true],
          );
        });

        test('then nothing half made is left there or in the checkout.', () {
          expect(
            [
              [for (final entity in Directory(outside).listSync()) entity.path],
              Directory('${scripts.source}/release.part').existsSync(),
            ],
            [
              ['$outside/release'],
              false,
            ],
          );
        });
      },
    );
  });

  test(
    'Given a checkout whose notices can\'t be written, '
    'when its bundle is built, '
    'then the build fails, saying so, and leaves no bundle, whole or half made.',
    () async {
      final scripts = await _Scripts.create(root, 'no-notices');
      await File('${scripts.root}/fail-notices').writeAsString('fail');

      final built = await scripts.buildBundle('${scripts.root}/bundle');

      expect(
        [
          built.exitCode,
          built.stderr,
          Directory('${scripts.root}/bundle').existsSync(),
          Directory('${scripts.root}/bundle.part').existsSync(),
        ],
        [
          1,
          'build_bundle.sh: writing NOTICES failed; no bundle was made.\n',
          false,
          false,
        ],
      );
    },
  );

  group(
    'Given a bundle archive built from a checkout that ships a coordinator role,',
    () {
      late _Scripts scripts;
      late String archive;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'bundle archive');
        scripts.shipRole('coordinator', 'the checkout\'s coordinator');
        archive = '${scripts.root}/ruddr.tar.gz';
        await scripts.buildBundle(archive);
        scripts.clearCalls();
      });

      group('when install.sh installs it, from a shell with no Dart,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.install(archive);
        });

        test('then the script succeeds, running no Dart.', () {
          expect((installed.exitCode, installed.stderr), (0, ''));
          expect(scripts.dartCalls(), isEmpty);
        });

        test(
          'then the service\'s folder holds the bundle\'s server, config, migrations, hooks and role, its install.sh, uninstall.sh and restore.sh and the record of the role as shipped, and nothing it unpacked.',
          () {
            expect(scripts.serviceFiles(), [
              'bundle/bin/libirohdart_ffi.so',
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/fonts/geist/Geist-Regular.ttf',
              'config/fonts/geist/OFL.txt',
              'config/fonts/geist_mono/GeistMono-Regular.ttf',
              'config/fonts/geist_mono/OFL.txt',
              'config/fonts/jetbrains_mono/JetBrainsMono-Regular.ttf',
              'config/fonts/jetbrains_mono/OFL.txt',
              'config/fonts/literata/Literata-Italic.ttf',
              'config/fonts/literata/OFL.txt',
              'config/installers',
              'config/models.yaml',
              'config/production.yaml',
              'grok/package-lock.json',
              'grok/package.json',
              'grok/reader.mjs',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'hooks/start-core.sh',
              'install.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
              'restore.sh',
              'roles.shipped',
              'roles/coordinator.md',
              'uninstall.sh',
            ]);
          },
        );

        test(
          'then its unit names no RUDDR_DART, as the server finds a Dart by itself.',
          () {
            expect(
              scripts.unit.readAsStringSync(),
              isNot(contains('RUDDR_DART')),
            );
          },
        );

        test('then the agents\' CLI is on PATH as ~/.local/bin/ruddr.', () {
          expect(scripts.binFiles(), ['ruddr']);
        });

        test(
          'then it reloaded systemd, enabled the unit and restarted it.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user daemon-reload',
              '--user enable ruddr-server.service',
              '--user restart ruddr-server.service',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a checkout that is a git repository of two commits, the second A1\'s,',
    () {
      late _Scripts scripts;
      late String a1;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'stage');
        await scripts.makeRepository();
        a1 = await scripts.commit({
          'ruddr_flutter/lib/a1.dart': '// A1\n',
        }, at: '2026-11-12T11:00:00Z');
      });

      group('when the app\'s server is staged,', () {
        late ProcessResult staged;

        setUpAll(() async {
          staged = await scripts.stage();
        });

        test('then the stage ends well.', () {
          expect(staged.exitCode, 0, reason: '${staged.stderr}');
        });

        test(
          'then the app\'s server/ holds the archive, its install.sh and its changes.json, and nothing half made.',
          () {
            expect(
              [
                scripts.stagedFiles(),
                Directory('${scripts.staged}.part').existsSync(),
              ],
              [
                ['NOTICES', 'changes.json', 'install.sh', 'ruddr.tar.gz'],
                false,
              ],
            );
          },
        );

        test(
          'then its install.sh is the checkout\'s, as the archive holds it.',
          () {
            expect(
              File('${scripts.staged}/install.sh').readAsStringSync(),
              File('${scripts.source}/tool/install.sh').readAsStringSync(),
            );
          },
        );

        test('then its changes.json names A1\'s commit and its number, 2.', () {
          final changes =
              jsonDecode(
                    File('${scripts.staged}/changes.json').readAsStringSync(),
                  )
                  as Map<String, Object?>;

          expect([changes['build'], changes['buildNumber']], [a1, 2]);
        });
      });
    },
  );

  group(
    'Given a checkout whose changelog has the release 1.0.0, with the line "Brings harbor and tide.", over the install 0.9.2, which brought the server\'s "Opens harbor.",',
    () {
      late _Scripts scripts;

      setUp(() async {
        scripts = await _Scripts.create(root, 'staged ${made++}');
        await scripts.makeRepository();
        final landed = await scripts.commit({
          'ruddr_server/lib/a1.dart': '// A1\n',
          'changelog.d/20261112110000-S1.md': '- feat: Opens harbor.\n',
        }, at: '2026-11-12T11:00:00Z');
        await File(
          '${scripts.checkout}/changelog.d/20261112110000-S1.md',
        ).delete();
        await scripts.commit({
          'CHANGELOG.md':
              '# Changelog\n\n'
              '## 1.0.0\n'
              '<!-- at ${landed.substring(0, 8)} -->\n'
              '<!-- released 2026-11-12T12:00:00Z -->\n\n'
              '- feat: Brings harbor and tide.\n\n'
              '## 0.9.2\n'
              '<!-- at ${landed.substring(0, 8)} -->\n\n'
              '- feat: Opens harbor. <!-- 20261112110000-S1.md -->\n',
        }, at: '2026-11-12T12:00:00Z');
      });

      test(
        'when the app\'s server is staged for the release 1.0.0, '
        'then it says it\'s 1.0.0, with that release\'s line alone.',
        () async {
          await scripts.runAt(
            '${scripts.app}/tool/stage_server.sh',
            environment: {'RUDDR_RELEASE': '1.0.0'},
          );

          expect(await _saysItIs('${scripts.staged}/changes.json'), [
            '1.0.0',
            'Brings harbor and tide.',
          ]);
        },
      );

      test(
        'when the app\'s server is staged for a release 1.1.0, '
        'then nothing is staged, as the changelog\'s newest is 1.0.0.',
        () async {
          final staged = await scripts.runAt(
            '${scripts.app}/tool/stage_server.sh',
            environment: {'RUDDR_RELEASE': '1.1.0'},
          );

          expect(
            (
              staged.exitCode,
              staged.stderr,
              Directory(scripts.staged).existsSync(),
            ),
            (
              1,
              'build_bundle.sh: the changelog\'s newest release is 1.0.0, not '
                  '1.1.0; no bundle was made.\n'
                  'stage_server.sh: building the server\'s bundle failed; '
                  'nothing was staged.\n',
              false,
            ),
          );
        },
      );

      test(
        'when the app\'s server is staged for no release, '
        'then it says it\'s 0.9.2, with what that install brought.',
        () async {
          await scripts.runAt('${scripts.app}/tool/stage_server.sh');

          expect(await _saysItIs('${scripts.staged}/changes.json'), [
            '0.9.2',
            'Opens harbor.',
          ]);
        },
      );
    },
  );

  group('Given the app\'s server staged from a checkout,', () {
    late _Scripts scripts;

    setUp(() async {
      scripts = await _Scripts.create(root, 'staged ${made++}');
      await scripts.stage();
    });

    test('when it\'s staged with --none, '
        'then the app\'s server/ is gone.', () async {
      final unstaged = await scripts.stage(['--none']);

      expect(
        [unstaged.exitCode, Directory(scripts.staged).existsSync()],
        [0, false],
      );
    });

    test(
      'when it\'s staged again and the server\'s build fails, '
      'then the stage fails, saying nothing was staged, and the server staged before stays, whole.',
      () async {
        final before = scripts.stagedFiles();
        await File('${scripts.root}/fail-build').writeAsString('fail');

        final again = await scripts.stage();

        expect(
          [
            again.exitCode,
            again.stderr,
            scripts.stagedFiles(),
            Directory('${scripts.staged}.part').existsSync(),
          ],
          [
            1,
            contains(
              'stage_server.sh: building the server\'s bundle failed; nothing was staged.\n',
            ),
            before,
            false,
          ],
        );
      },
    );
  });

  group(
    'Given the app\'s server staged from a checkout that ships a coordinator role, and no service installed,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'staged first start');
        scripts.shipRole('coordinator', 'the checkout\'s coordinator');
        await scripts.stage();
        scripts.clearCalls();
      });

      group(
        'when its install.sh installs its archive from a shell with no Dart, as the app\'s first start runs it,',
        () {
          late ProcessResult installed;

          setUpAll(() async {
            installed = await scripts.runAt(
              '${scripts.staged}/install.sh',
              arguments: ['${scripts.staged}/ruddr.tar.gz'],
              withDart: false,
            );
          });

          test('then it ends well, running no Dart.', () {
            expect((installed.exitCode, installed.stderr), (0, ''));
            expect(scripts.dartCalls(), isEmpty);
          });

          test(
            'then the service\'s folder holds the server, its role and the record of it, with uninstall.sh and restore.sh.',
            () {
              expect(
                scripts.serviceFiles(),
                containsAll([
                  'bundle/bin/main',
                  'restore.sh',
                  'roles.shipped',
                  'roles/coordinator.md',
                  'uninstall.sh',
                ]),
              );
            },
          );

          test(
            'then it reloaded systemd, enabled the unit and restarted it.',
            () {
              expect(scripts.systemctlCalls(), [
                '--user daemon-reload',
                '--user enable ruddr-server.service',
                '--user restart ruddr-server.service',
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle that ships coordinator 1 and reviewer 1, your coordinator edited since, and a newer bundle that ships coordinator 2 and reviewer 2,',
    () {
      late _Scripts scripts;
      late String newer;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'role update');
        scripts.shipRole('coordinator', 'coordinator 1');
        scripts.shipRole('reviewer', 'reviewer 1');
        await scripts.buildBundle('${scripts.root}/first');
        await scripts.install('${scripts.root}/first');
        File(
          '${scripts.serviceDir}/roles/coordinator.md',
        ).writeAsStringSync('your coordinator');
        scripts.shipRole('coordinator', 'coordinator 2');
        scripts.shipRole('reviewer', 'reviewer 2');
        newer = '${scripts.root}/newer';
        await scripts.buildBundle(newer);
      });

      group('when the newer bundle is installed,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.install(newer);
        });

        test('then your coordinator stays as you edited it.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            File(
              '${scripts.serviceDir}/roles/coordinator.md',
            ).readAsStringSync(),
            'your coordinator',
          );
        });

        test(
          'then the reviewer, which you hadn\'t edited, is reviewer 2.',
          () {
            expect(
              File(
                '${scripts.serviceDir}/roles/reviewer.md',
              ).readAsStringSync(),
              'reviewer 2',
            );
          },
        );
      });
    },
  );

  group(
    "Given a service installed from a bundle whose reviewer names gpt-6.2-astra at xhigh, unedited since, and the checkout's reviewer, which names no model,",
    () {
      late _Scripts scripts;
      late String newer;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'reviewer unedited');
        scripts.shipRole('reviewer', _reviewerOnAstra);
        await scripts.buildBundle('${scripts.root}/first');
        await scripts.install('${scripts.root}/first');
        scripts.shipRole('reviewer', _shippedReviewer);
        newer = '${scripts.root}/newer';
        await scripts.buildBundle(newer);
      });

      group("when the checkout's bundle is installed,", () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.install(newer);
        });

        test("then your reviewer is the checkout's, with no model.", () {
          final reviewer = File(
            '${scripts.serviceDir}/roles/reviewer.md',
          ).readAsStringSync();

          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(reviewer, _shippedReviewer);
          expect(reviewer, isNot(contains('model:')));
        });
      });
    },
  );

  group(
    "Given a service installed from a bundle whose reviewer names gpt-6.2-astra at xhigh, your reviewer edited since to name gpt-6-astra, and the checkout's reviewer, which names no model,",
    () {
      late _Scripts scripts;
      late String newer;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'reviewer edited');
        scripts.shipRole('reviewer', _reviewerOnAstra);
        await scripts.buildBundle('${scripts.root}/first');
        await scripts.install('${scripts.root}/first');
        File(
          '${scripts.serviceDir}/roles/reviewer.md',
        ).writeAsStringSync(_yourReviewer);
        scripts.shipRole('reviewer', _shippedReviewer);
        newer = '${scripts.root}/newer';
        await scripts.buildBundle(newer);
      });

      group("when the checkout's bundle is installed,", () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.install(newer);
        });

        test('then your reviewer stays as you edited it, on gpt-6-astra.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            File('${scripts.serviceDir}/roles/reviewer.md').readAsStringSync(),
            _yourReviewer,
          );
        });
      });
    },
  );

  group(
    'Given a service whose coordinator role you wrote before roles.shipped recorded any, and a bundle that ships coordinator 2,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'role before record');
        File('${scripts.serviceDir}/roles/coordinator.md')
          ..createSync(recursive: true)
          ..writeAsStringSync('your coordinator');
        scripts.shipRole('coordinator', 'coordinator 2');
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      test(
        'when the bundle is installed, '
        'then your coordinator stays as it was, as nothing says it was shipped so.',
        () async {
          final installed = await scripts.install(bundle);

          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(
            File(
              '${scripts.serviceDir}/roles/coordinator.md',
            ).readAsStringSync(),
            'your coordinator',
          );
        },
      );
    },
  );

  group(
    'Given a service whose coordinator role from before roles.shipped is coordinator 1, as a bundle ships it, that bundle, and a newer one that ships coordinator 2,',
    () {
      late _Scripts scripts;
      late String first;
      late String newer;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'role recorded');
        File('${scripts.serviceDir}/roles/coordinator.md')
          ..createSync(recursive: true)
          ..writeAsStringSync('coordinator 1');
        scripts.shipRole('coordinator', 'coordinator 1');
        first = '${scripts.root}/first';
        await scripts.buildBundle(first);
        scripts.shipRole('coordinator', 'coordinator 2');
        newer = '${scripts.root}/newer';
        await scripts.buildBundle(newer);
      });

      group(
        'when the first bundle is installed, and the newer one after it,',
        () {
          late List<ProcessResult> installed;

          setUpAll(() async {
            installed = [
              await scripts.install(first),
              await scripts.install(newer),
            ];
          });

          test(
            'then the coordinator is coordinator 2, as the first recorded it as shipped.',
            () {
              expect(
                [for (final run in installed) run.exitCode],
                [0, 0],
                reason: installed.map((run) => run.stderr).join(),
              );
              expect(
                File(
                  '${scripts.serviceDir}/roles/coordinator.md',
                ).readAsStringSync(),
                'coordinator 2',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle that is gone since, a database its server made, and Ruddr\'s hooks in your Codex,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'bundle gone');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        await Directory(bundle).delete(recursive: true);
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
        await installCodexHooks(
          codexHome: '${scripts.root}/home/.codex',
          entries: const [codexSessionStartEntry, codexPermissionEntry],
        );
        scripts.clearCalls();
      });

      group('when the uninstall.sh beside the database is run,', () {
        late ProcessResult removed;

        setUpAll(() async {
          removed = await scripts.runAt('${scripts.serviceDir}/uninstall.sh');
        });

        test('then it stopped and disabled the unit and reloaded systemd.', () {
          expect(removed.exitCode, 0, reason: '${removed.stderr}');
          expect(scripts.systemctlCalls(), [
            '--user disable --now ruddr-server.service',
            '--user daemon-reload',
          ]);
        });

        test(
          'then only the database is left in the service\'s folder, the uninstall.sh and restore.sh gone too.',
          () {
            expect(scripts.serviceFiles(), ['ruddr.db']);
          },
        );

        test('then the agents\' CLI is gone from ~/.local/bin.', () {
          expect(scripts.binFiles(), isEmpty);
        });

        test("then Codex has no hooks of Ruddr's (L709).", () {
          expect(
            File('${scripts.root}/home/.codex/hooks.json').existsSync(),
            isFalse,
          );
        });
      });
    },
  );

  group(
    'Given a service installed from a bundle, its database with its log, its marks\' key, its decision and its workflow, and a backup of other data, with its own database, marks\' key, decision, workflow and a page,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        makeDatabase('${scripts.serviceDir}/ruddr.db', const ['your note']);
        File(
          '${scripts.serviceDir}/ruddr.db-wal',
        ).writeAsStringSync('your database\'s log');
        File(
          '${scripts.serviceDir}/marks.key',
        ).writeAsStringSync('your marks\' key');
        File('${scripts.serviceDir}/decisions/3/1/decision.md')
          ..createSync(recursive: true)
          ..writeAsStringSync('your decision');
        File(
          '${scripts.serviceDir}/team.yaml',
        ).writeAsStringSync('your workflow');
        final backedUp = '${scripts.root}/backed up';
        File('$backedUp/decisions/3/1/decision.md')
          ..createSync(recursive: true)
          ..writeAsStringSync('the backup\'s decision');
        File('$backedUp/pages/2/1/page.md')
          ..createSync(recursive: true)
          ..writeAsStringSync('the backup\'s page');
        File('$backedUp/team.yaml').writeAsStringSync('the backup\'s workflow');
        File(
          '$backedUp/marks.key',
        ).writeAsStringSync('the backup\'s marks\' key');
        makeDatabase('$backedUp/ruddr.db', const ['the backup\'s note']);
        backup = (await Backups(
          dataFolder: backedUp,
          database: '$backedUp/ruddr.db',
          folder: () async => '${scripts.root}/backups',
          now: () => DateTime.utc(2026, 11, 23, 10),
        ).take())!;
        scripts.clearCalls();
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;
        late List<String> asides;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
          );
          asides = [
            for (final entity in Directory(scripts.serviceDir).listSync())
              if (entity.path.contains('/before-restore-')) entity.path,
          ];
        });

        test(
          'then it succeeds, saying the server runs on the backup, where what it replaced is, and what to do for the agents.',
          () {
            expect(
              (restored.exitCode, restored.stdout, restored.stderr),
              (
                0,
                'ruddr-server runs on $backup; what it replaced is in '
                    '${asides.single}\n'
                    'Now resume your agents, and Bring in the sessions newer '
                    'than the backup: restore.sh --help says why.\n',
                '',
              ),
            );
          },
        );

        test(
          'then it found the unit, stopped it for the swap, then restarted it.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user cat ruddr-server.service',
              '--user stop ruddr-server.service',
              '--user restart ruddr-server.service',
            ]);
          },
        );

        test(
          'then the data folder holds the backup\'s database, decision, page and workflow, no log of the database it replaced, and no marks\' key, so that the server makes another (S819).',
          () {
            final service = scripts.serviceDir;
            expect(
              [
                rowsOf('$service/ruddr.db', 'note', 'text'),
                File('$service/decisions/3/1/decision.md').readAsStringSync(),
                File('$service/pages/2/1/page.md').readAsStringSync(),
                File('$service/team.yaml').readAsStringSync(),
                File('$service/ruddr.db-wal').existsSync(),
                File('$service/marks.key').existsSync(),
              ],
              [
                ['the backup\'s note'],
                'the backup\'s decision',
                'the backup\'s page',
                'the backup\'s workflow',
                false,
                false,
              ],
            );
          },
        );

        test(
          'then what it replaced is set aside: your database with its log, your marks\' key, your decision and your workflow.',
          () {
            final aside = asides.single;
            expect(
              [
                _Scripts.filesIn(aside),
                rowsOf('$aside/ruddr.db', 'note', 'text'),
                File('$aside/ruddr.db-wal').readAsStringSync(),
                File('$aside/marks.key').readAsStringSync(),
                File('$aside/decisions/3/1/decision.md').readAsStringSync(),
                File('$aside/team.yaml').readAsStringSync(),
              ],
              [
                [
                  'decisions/3/1/decision.md',
                  'marks.key',
                  'ruddr.db',
                  'ruddr.db-wal',
                  'team.yaml',
                ],
                ['your note'],
                'your database\'s log',
                'your marks\' key',
                'your decision',
                'your workflow',
              ],
            );
          },
        );

        test(
          'then the service keeps its server, and nothing unpacked is left.',
          () {
            expect(
              (
                File('${scripts.serviceDir}/bundle/bin/main').existsSync(),
                Directory('${scripts.serviceDir}/restore.new').existsSync(),
              ),
              (true, false),
            );
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, and an archive that holds no ruddr.db,',
    () {
      late _Scripts scripts;
      late String archive;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore refused');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        makeDatabase('${scripts.serviceDir}/ruddr.db', const ['your note']);
        final folder = '${scripts.root}/no database';
        File('$folder/team.yaml')
          ..createSync(recursive: true)
          ..writeAsStringSync('a workflow');
        archive = '${scripts.root}/other.tar.gz';
        await Process.run('tar', ['-czf', archive, '-C', folder, 'team.yaml']);
        scripts.clearCalls();
      });

      group('when the restore.sh beside the database is run with it,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [archive],
          );
        });

        test(
          'then it fails, saying it\'s no backup of Ruddr\'s, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: $archive is no backup of Ruddr\'s: it holds no '
                    'ruddr.db; nothing changed.\n',
              ),
            );
          },
        );

        test(
          'then the unit was never stopped, and the database is yours, nothing set aside.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                [
                  for (final entity in Directory(scripts.serviceDir).listSync())
                    if (entity.path.contains('/before-restore-') ||
                        entity.path.endsWith('/restore.new'))
                      entity.path,
                ],
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an installed service with your note and a backup with its own note and a 1 MiB picture on a disk that refuses reads over 32 KiB,',
    () {
      late _Scripts scripts;
      late String backup;
      late Map<String, String> onWindows;
      late List<int> picture;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore from Windows');
        await scripts.installWithNote('your note');
        final source = '${scripts.root}/backed up/images/picture.png';
        await writeRandom(source, 1);
        picture = await File(source).readAsBytes();
        backup = await scripts.backUpNote('the backup\'s note');
        onWindows = await windowsDisk(File(backup).parent.path);
      });

      group(
        'when the restore.sh beside the database is run with the backup,',
        () {
          late ProcessResult restored;
          late List<String> notes;
          late List<int>? restoredPicture;
          late bool stagingRemains;

          setUpAll(() async {
            restored = await scripts.runAt(
              '${scripts.serviceDir}/restore.sh',
              arguments: [backup],
              environment: onWindows,
            );
            notes = rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text');
            final file = File('${scripts.serviceDir}/images/picture.png');
            restoredPicture = await file.exists()
                ? await file.readAsBytes()
                : null;
            stagingRemains = Directory(
              '${scripts.serviceDir}/restore.new',
            ).existsSync();
          });

          test('then it succeeds, with nothing said to have failed.', () {
            expect((restored.exitCode, restored.stderr), (0, ''));
          });

          test('then the restored database holds the backup\'s note.', () {
            expect(notes, ['the backup\'s note']);
          });

          test('then the restored picture has all its original bytes.', () {
            expect(restoredPicture, picture);
          });

          test('then no copy of the archive remains in staging.', () {
            expect(stagingRemains, isFalse);
          });
        },
      );
    },
    skip: noWindowsDisk,
  );

  group(
    'Given a service installed from a bundle, its database with your note, and a backup with a note of its own that can\'t be read,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore unread');
        await scripts.installWithNote('your note');
        backup = await scripts.backUpNote('the backup\'s note');
        await Process.run('chmod', ['000', backup]);
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
          );
        });

        test(
          'then it fails, saying in one sentence why and what to do, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: copying $backup to ${scripts.serviceDir} failed '
                    '(Permission denied)'
                    ', so check that its disk answers and that yours has room '
                    'for it, then run it again; nothing changed.\n',
              ),
            );
          },
        );

        test(
          'then the service was never stopped, and the database is yours, nothing set aside and no copy left.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                scripts.restoreLeft(),
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an installed service with your note, and a backup with its own note that the hourly backup drops as soon as it is copied,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore dropped');
        await scripts.installWithNote('your note');
        backup = await scripts.backUpNote('the backup\'s note');
        await putExecutable(
          '${scripts.root}/bin/dd',
          '#!/bin/sh\n/bin/dd "\$@" && rm "\${1#if=}"\n',
        );
      });

      group(
        'when the restore.sh beside the database is run with the backup,',
        () {
          late ProcessResult restored;
          late bool sourceRemains;
          late List<String> notes;

          setUpAll(() async {
            restored = await scripts.runAt(
              '${scripts.serviceDir}/restore.sh',
              arguments: [backup],
            );
            sourceRemains = File(backup).existsSync();
            notes = rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text');
          });

          test('then it succeeds, with nothing said to have failed.', () {
            expect((restored.exitCode, restored.stderr), (0, ''));
          });

          test('then it restores the note from the copy after rotation.', () {
            expect(sourceRemains, isFalse);
            expect(notes, ['the backup\'s note']);
          });
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, and a backup with a note of its own, whose copy stops at its first 200 bytes with no failure said,',
    () {
      late _Scripts scripts;
      late String backup;
      late int size;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore cut short');
        await scripts.installWithNote('your note');
        backup = await scripts.backUpNote('the backup\'s note');
        size = File(backup).lengthSync();
        await putExecutable(
          '${scripts.root}/bin/dd',
          '#!/bin/sh\nhead -c 200 "\${1#if=}" > "\${2#of=}"\n',
        );
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
          );
        });

        test(
          'then it fails, saying in one sentence why and what to do, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: copying $backup to ${scripts.serviceDir} failed '
                    '(the copy holds 200 bytes of its $size)'
                    ', so check that its disk answers and that yours has room '
                    'for it, then run it again; nothing changed.\n',
              ),
            );
          },
        );

        test(
          'then the service was never stopped, and the database is yours, nothing set aside and no copy left.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                scripts.restoreLeft(),
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, and a backup with a note of its own that lost its last 100 bytes,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore damaged');
        await scripts.installWithNote('your note');
        backup = await scripts.backUpNote('the backup\'s note');
        final file = await File(backup).open(mode: FileMode.append);
        await file.truncate(await file.length() - 100);
        await file.close();
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
          );
        });

        test(
          'then it fails, saying in one sentence why and what to do, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: $backup is damaged and can\'t be read whole, so '
                    'run it again with another backup; nothing changed.\n',
              ),
            );
          },
        );

        test(
          'then the service was never stopped, and the database is yours, nothing set aside and no copy left.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                scripts.restoreLeft(),
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, and a backup with its own whose 1 MiB picture, kept beside it, has a byte wrong,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore a picture damaged');
        await scripts.installWithNote('your note');
        await writeRandom('${scripts.root}/backed up/images/picture.png', 1);
        backup = await scripts.backUpNote('the backup\'s note');
        damageByte(keptIn(File(backup).parent.path).single, at: 500000);
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
          );
        });

        test(
          'then it fails, saying in one sentence which file and what to do, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: unpacking $backup failed: images/picture.png, '
                    'kept beside it in kept, is gone or damaged, so run it '
                    'again with another backup; nothing changed.\n',
              ),
            );
          },
        );

        test(
          'then the service was never stopped, and the database is yours, nothing set aside and no copy left.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                scripts.restoreLeft(),
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, a restore.sh from before S841, and a backup with its own note whose 1 MiB picture is kept beside it,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore by an older one');
        await scripts.installWithNote('your note');
        await File(
          'test/service/fixtures/restore_before_s841.sh',
        ).copy('${scripts.serviceDir}/restore.sh');
        await writeRandom('${scripts.root}/backed up/images/picture.png', 1);
        backup = await scripts.backUpNote('the backup\'s note');
      });

      group('when that restore.sh is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '/bin/sh',
            arguments: ['${scripts.serviceDir}/restore.sh', backup],
          );
        });

        test('then it fails, saying that nothing changed.', () {
          expect(
            (restored.exitCode, restored.stderr),
            (
              1,
              'restore.sh: $backup is no backup of Ruddr\'s: it holds no '
                  'ruddr.db; nothing changed.\n',
            ),
          );
        });

        test(
          'then the service was never stopped, and the database is yours, nothing set aside and no copy left.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                scripts.restoreLeft(),
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an installed service with your note, its server from before S841, and a backup with its own note whose 1 MiB picture is kept beside it,',
    () {
      late _Scripts scripts;
      late String backup;
      late File served;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore on an older server');
        await scripts.installWithNote('your note');
        served = File('${scripts.root}/served');
        // It serves whatever it's given that it doesn't know.
        await putExecutable(
          '${scripts.serviceDir}/bundle/bin/main',
          '#!/bin/sh\n: > "${served.path}"\n',
        );
        await writeRandom('${scripts.root}/backed up/images/picture.png', 1);
        backup = await scripts.backUpNote('the backup\'s note');
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
          );
        });

        test(
          'then it fails, saying in one sentence why and what to do, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: the server installed here is older than $backup '
                    'and can\'t read what it keeps in kept/, so update Ruddr, '
                    'then run it again; nothing changed.\n',
              ),
            );
          },
        );

        test('then that server was never started.', () {
          expect(served.existsSync(), isFalse);
        });

        test(
          'then the service was never stopped, and the database is yours, nothing set aside and no copy left.',
          () {
            expect(
              [
                scripts.systemctlCalls(),
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                scripts.restoreLeft(),
              ],
              [
                <String>[],
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an installed service with your note, its server this checkout\'s own build, and a backup with its own note whose 1 MiB picture is kept beside it,',
    () {
      late _Scripts scripts;
      late String backup;
      late List<int> picture;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore by the built server');
        await scripts.installWithNote('your note');
        final bundle = '${scripts.serviceDir}/bundle';
        await Directory(bundle).delete(recursive: true);
        await Link(bundle).create(File(await _realServer).parent.parent.path);
        final source = '${scripts.root}/backed up/images/picture.png';
        await writeRandom(source, 1);
        picture = await File(source).readAsBytes();
        backup = await scripts.backUpNote('the backup\'s note');
      });

      group(
        'when the restore.sh beside the database is run with the backup,',
        () {
          late ProcessResult restored;

          setUpAll(() async {
            restored = await scripts.runAt(
              '${scripts.serviceDir}/restore.sh',
              arguments: [backup],
            );
          });

          test('then it succeeds, with nothing said to have failed.', () {
            expect((restored.exitCode, restored.stderr), (0, ''));
          });

          test(
            'then the data folder holds the backup\'s note and its picture whole.',
            () {
              final file = File('${scripts.serviceDir}/images/picture.png');
              expect(
                [
                  rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                  file.readAsBytesSync(),
                ],
                [
                  ['the backup\'s note'],
                  picture,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, and a backup from before S841, one archive holding its note and a 1 MiB picture,',
    () {
      late _Scripts scripts;
      late String backup;
      late List<int> picture;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore an older one');
        await scripts.installWithNote('your note');
        final data = '${scripts.root}/backed up';
        await writeRandom('$data/images/picture.png', 1);
        picture = await File('$data/images/picture.png').readAsBytes();
        makeDatabase('$data/ruddr.db', const ['the backup\'s note']);
        backup = '${scripts.root}/ruddr-2026-11-23T100000Z.tar.gz';
        final made = await Process.run('tar', [
          '-czf',
          backup,
          '-C',
          data,
          'ruddr.db',
          'images',
        ]);
        if (made.exitCode != 0) throw StateError('tar: ${made.stderr}');
      });

      group(
        'when the restore.sh beside the database is run with the backup,',
        () {
          late ProcessResult restored;

          setUpAll(() async {
            restored = await scripts.runAt(
              '${scripts.serviceDir}/restore.sh',
              arguments: [backup],
            );
          });

          test('then it succeeds, with nothing said to have failed.', () {
            expect((restored.exitCode, restored.stderr), (0, ''));
          });

          test(
            'then the data folder holds the backup\'s note and its picture whole.',
            () {
              final file = File('${scripts.serviceDir}/images/picture.png');
              expect(
                [
                  rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                  file.readAsBytesSync(),
                ],
                [
                  ['the backup\'s note'],
                  picture,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, a backup with its own and a workflow, and a mv that fails to move your database,',
    () {
      late _Scripts scripts;
      late String backup;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore undone');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        makeDatabase('${scripts.serviceDir}/ruddr.db', const ['your note']);
        final backedUp = '${scripts.root}/backed up';
        File('$backedUp/team.yaml')
          ..createSync(recursive: true)
          ..writeAsStringSync('the backup\'s workflow');
        makeDatabase('$backedUp/ruddr.db', const ['the backup\'s note']);
        backup = (await Backups(
          dataFolder: backedUp,
          database: '$backedUp/ruddr.db',
          folder: () async => '${scripts.root}/backups',
          now: () => DateTime.utc(2026, 11, 23, 10),
        ).take())!;
        await putExecutable(
          '${scripts.root}/fakes/mv',
          '#!/bin/sh\n'
              'if [ "\$1" = "${scripts.serviceDir}/ruddr.db" ]; then exit 1; fi\n'
              'exec /bin/mv "\$@"\n',
        );
        scripts.clearCalls();
      });

      group(
        'when the restore.sh beside the database is run with the backup,',
        () {
          late ProcessResult restored;

          setUpAll(() async {
            restored = await scripts.runAt(
              '${scripts.serviceDir}/restore.sh',
              arguments: [backup],
            );
          });

          test('then it fails, saying the data is as it was.', () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: putting $backup in place failed; the data is as '
                    'it was.\n',
              ),
            );
          });

          test(
            'then your database is in place with your note, no workflow brought in, nothing set aside and nothing unpacked left.',
            () {
              expect(
                [
                  rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                  File('${scripts.serviceDir}/team.yaml').existsSync(),
                  [
                    for (final entity in Directory(
                      scripts.serviceDir,
                    ).listSync())
                      if (entity.path.contains('/before-restore-') ||
                          entity.path.endsWith('/restore.new'))
                        entity.path,
                  ],
                ],
                [
                  ['your note'],
                  false,
                  <String>[],
                ],
              );
            },
          );

          test('then it stopped the unit, then started it again.', () {
            expect(scripts.systemctlCalls(), [
              '--user cat ruddr-server.service',
              '--user stop ruddr-server.service',
              '--user restart ruddr-server.service',
            ]);
          });
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle, its database with your note, a backup with its own, and a systemctl that can\'t reach its user bus,',
    () {
      late _Scripts scripts;
      late String backup;
      late String unreachable;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore without bus');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        makeDatabase('${scripts.serviceDir}/ruddr.db', const ['your note']);
        final backedUp = '${scripts.root}/backed up';
        Directory(backedUp).createSync(recursive: true);
        makeDatabase('$backedUp/ruddr.db', const ['the backup\'s note']);
        backup = (await Backups(
          dataFolder: backedUp,
          database: '$backedUp/ruddr.db',
          folder: () async => '${scripts.root}/backups',
          now: () => DateTime.utc(2026, 11, 23, 10),
        ).take())!;
        unreachable = '${scripts.root}/fakes/systemctl without bus';
        await putExecutable(
          unreachable,
          '#!/bin/sh\n'
          'echo "Failed to connect to bus: No medium found" >&2\n'
          'exit 1\n',
        );
      });

      group('when the restore.sh beside the database is run with the backup,', () {
        late ProcessResult restored;

        setUpAll(() async {
          restored = await scripts.runAt(
            '${scripts.serviceDir}/restore.sh',
            arguments: [backup],
            environment: {'SYSTEMCTL': unreachable},
          );
        });

        test(
          'then it fails, saying systemd\'s user manager doesn\'t answer, and that nothing changed.',
          () {
            expect(
              (restored.exitCode, restored.stderr),
              (
                1,
                'restore.sh: systemd\'s user manager doesn\'t answer here, so '
                    'ruddr-server.service can\'t be stopped: run it from your '
                    'own login, where systemctl --user works; nothing '
                    'changed.\n',
              ),
            );
          },
        );

        test(
          'then your database is in place with your note, nothing set aside and nothing unpacked left.',
          () {
            expect(
              [
                rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                [
                  for (final entity in Directory(scripts.serviceDir).listSync())
                    if (entity.path.contains('/before-restore-') ||
                        entity.path.endsWith('/restore.new'))
                      entity.path,
                ],
              ],
              [
                ['your note'],
                <String>[],
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle from a shell whose XDG_DATA_HOME names its data folder and whose RUDDR_DART names a Dart, its database with your note,',
    () {
      late _Scripts scripts;
      late String dart;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'kept environment');
        dart = '${scripts.root}/a dart "100%"';
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle, environment: {'RUDDR_DART': dart});
        makeDatabase('${scripts.serviceDir}/ruddr.db', const ['your note']);
      });

      group(
        'when it\'s installed again from a shell that names neither, as the app runs it,',
        () {
          late ProcessResult updated;

          setUpAll(() async {
            updated = await scripts.install(
              '${scripts.root}/bundle',
              withDataHome: false,
            );
          });

          test('then the update ends well.', () {
            expect(updated.exitCode, 0, reason: '${updated.stderr}');
          });

          test(
            'then the unit still names that data folder and that Dart.',
            () {
              expect(
                scripts.unit
                    .readAsLinesSync()
                    .where((line) => line.startsWith('Environment='))
                    .toList(),
                [
                  'Environment="RUDDR_DART=${dart.replaceAll('%', '%%').replaceAll('"', r'\"')}"',
                  'Environment="XDG_DATA_HOME=${scripts.root.replaceAll('%', '%%')}/${scripts.dataFolder}"',
                ],
              );
            },
          );

          test(
            'then the service still runs from that data folder, beside your database.',
            () {
              expect(
                [
                  scripts.unit.readAsStringSync().contains(
                    '\nWorkingDirectory=${scripts.serviceDir.replaceAll('%', '%%')}\n',
                  ),
                  rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                ],
                [
                  true,
                  ['your note'],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a service installed from a bundle from a shell whose XDG_DATA_HOME names its data folder,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'named environment');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
      });

      group(
        'when it\'s installed again from a shell whose XDG_DATA_HOME names another folder, and whose RUDDR_DART names a Dart,',
        () {
          setUpAll(() async {
            await scripts.install(
              '${scripts.root}/bundle',
              environment: {
                'XDG_DATA_HOME': '${scripts.root}/another',
                'RUDDR_DART': '${scripts.root}/another dart',
              },
            );
          });

          test(
            'then the unit names that folder and that Dart, as the shell does.',
            () {
              expect(
                scripts.unit
                    .readAsLinesSync()
                    .where((line) => line.startsWith('Environment='))
                    .toList(),
                [
                  'Environment="RUDDR_DART=${scripts.root.replaceAll('%', '%%')}/another dart"',
                  'Environment="XDG_DATA_HOME=${scripts.root.replaceAll('%', '%%')}/another"',
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    "Given a service that an app on this computer put in from its bundle, naming itself linux:/home/ana's 100% \"apps\",",
    () {
      late _Scripts scripts;
      late String bundle;

      /// The line of the unit that names the app, none without one.
      List<String> named() => [
        for (final line in scripts.unit.readAsLinesSync())
          if (line.contains('RUDDR_APP')) line,
      ];

      setUp(() async {
        scripts = await _Scripts.create(root, 'app');
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(
          bundle,
          environment: {'RUDDR_APP': 'linux:/home/ana\'s 100% "apps"'},
        );
      });

      test(
        "when it's installed again by hand, from a shell that names no app, "
        'then its unit names the same app still (A554).',
        () async {
          await scripts.install(bundle);

          expect(named(), [
            r'''Environment="RUDDR_APP=linux:/home/ana's 100%% \"apps\""''',
          ]);
        },
      );

      test(
        "when it's updated by an app that gives no name of its own, "
        'then its unit names no app (A554).',
        () async {
          await scripts.install(bundle, environment: {'RUDDR_APP': ''});

          expect(named(), isEmpty);
        },
      );
    },
  );

  group('Given a service installed by hand from its bundle,', () {
    late _Scripts scripts;
    late String bundle;

    setUp(() async {
      scripts = await _Scripts.create(root, 'by hand');
      bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
      await scripts.install(bundle);
    });

    test("when it's updated by hand, "
        'then its unit names no app (A554).', () async {
      await scripts.install(bundle);

      expect(
        scripts.unit.readAsStringSync(),
        isNot(contains('RUDDR_APP')),
      );
    });

    test('when an app on this computer updates it, '
        'then its unit names that app (A554).', () async {
      await scripts.install(
        bundle,
        environment: {'RUDDR_APP': 'windows:Tide.Ruddr_0a1b2c3d4e5f6'},
      );

      expect(
        scripts.unit.readAsLinesSync(),
        contains('Environment="RUDDR_APP=windows:Tide.Ruddr_0a1b2c3d4e5f6"'),
      );
    });
  });

  group(
    'Given a service installed from a bundle into the data folder XDG_DATA_HOME named, its database with your note, another data folder in ~/.local/share with its own, and a backup,',
    () {
      late _Scripts scripts;
      late String backup;
      late String other;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'restore elsewhere');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        makeDatabase('${scripts.serviceDir}/ruddr.db', const ['your note']);
        other = '${scripts.root}/home/.local/share/ruddr';
        Directory(other).createSync(recursive: true);
        makeDatabase('$other/ruddr.db', const ['the other\'s note']);
        final backedUp = '${scripts.root}/backed up';
        Directory(backedUp).createSync(recursive: true);
        makeDatabase('$backedUp/ruddr.db', const ['the backup\'s note']);
        backup = (await Backups(
          dataFolder: backedUp,
          database: '$backedUp/ruddr.db',
          folder: () async => '${scripts.root}/backups',
          now: () => DateTime.utc(2026, 11, 23, 10),
        ).take())!;
      });

      group(
        'when its restore.sh is run with the backup from a shell with no XDG_DATA_HOME,',
        () {
          late ProcessResult restored;

          setUpAll(() async {
            restored = await scripts.runAt(
              '${scripts.serviceDir}/restore.sh',
              arguments: [backup],
              withDataHome: false,
            );
          });

          test(
            'then the backup is in the data folder restore.sh is in, and the other keeps its own.',
            () {
              expect(
                [
                  restored.exitCode,
                  rowsOf('${scripts.serviceDir}/ruddr.db', 'note', 'text'),
                  rowsOf('$other/ruddr.db', 'note', 'text'),
                ],
                [
                  0,
                  ['the backup\'s note'],
                  ['the other\'s note'],
                ],
              );
            },
          );
        },
      );
    },
  );

  group('Given a service installed from a bundle,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'restore help');
      final bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
      await scripts.install(bundle);
      scripts.clearCalls();
    });

    test(
      'when its restore.sh is run with no backup, '
      'then it fails with its help, which says what to do for the agents around a restore.',
      () async {
        final restored = await scripts.runAt(
          '${scripts.serviceDir}/restore.sh',
        );

        expect(
          (restored.exitCode, restored.stderr),
          (
            2,
            '''
usage: restore.sh <backup>.tar.gz | ruddr.db.before-update

Puts the backup, or your data's copy from before the last update, in place in
the data folder restore.sh is in: what it replaces is set aside in
before-restore-<UTC time>/ there, and the service starts again on it.

The folder kept/ beside the backup goes with it: it holds the files the
backups keep once, and a backup can't be put back without them. To copy a
backup aside, copy the whole folder it's in, kept/ with it.

Around it, for your agents:
  1. Before it, Pause all in the app, so no agent works on what it replaces.
  2. After it, resume your agents: each resume gives its agent a token the
     restored data knows, as one launched or resumed since the backup
     carries a token it doesn't.
  3. Bring in the sessions newer than the backup: their chats aren't in it.
''',
          ),
        );
      },
    );
  });

  group('Given lingering already on for you,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'lingering');
      await File('${scripts.root}/linger').writeAsString('yes');
    });

    test(
      'when the service is installed, '
      'then it only asks whether lingering is on.',
      () async {
        final installed = await scripts.run('install_service.sh');

        expect(installed.exitCode, 0, reason: '${installed.stderr}');
        expect(scripts.loginctlCalls(), [
          'show-user $_user --property=Linger --value',
        ]);
      },
    );
  });

  group('Given lingering that can\'t be turned on for you,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'no lingering');
      await File('${scripts.root}/fail-linger').writeAsString('fail');
    });

    test(
      'when the service is installed, '
      'then it succeeds, saying that Ruddr and its agents stop when you sign out, and how to keep them running (S953).',
      () async {
        final installed = await scripts.run('install_service.sh');

        expect(
          (installed.exitCode, installed.stderr),
          (
            0,
            'install.sh: Ruddr stops when you sign out, and its agents with '
                'it. To keep them running, run: '
                'sudo loginctl enable-linger $_user\n',
          ),
        );
      },
    );
  });

  test(
    'Given WSL, its systemd on, and lingering that can\'t be turned on for you, '
    'when the service is installed, '
    'then it succeeds, and says nothing of signing out, as WSL keeps your session open as long as it runs (S953).',
    () async {
      final scripts = await _Scripts.create(root, 'no lingering in wsl');
      await scripts.onWsl(systemd: true);
      await File('${scripts.root}/fail-linger').writeAsString('fail');

      final installed = await scripts.run('install_service.sh');

      expect((installed.exitCode, installed.stderr), (0, ''));
    },
  );

  group('Given a bundle, and a shell that your own systemd doesn\'t answer,', () {
    late _Scripts scripts;
    late String bundle;

    setUp(() async {
      scripts = await _Scripts.create(root, 'no own systemd ${made++}');
      bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
      scripts.clearCalls();
    });

    test(
      'when it\'s installed on a Linux that runs systemd, '
      'then it says to sign out and in again, and nothing is installed (S953).',
      () async {
        await scripts.noOwnSystemd(running: true);

        final installed = await scripts.install(bundle);

        expect(
          (
            installed.exitCode,
            installed.stderr,
            Directory(scripts.serviceDir).existsSync(),
            scripts.unit.existsSync(),
          ),
          (
            1,
            'install.sh: Ruddr\'s server runs on your own systemd, which '
                'doesn\'t answer; nothing changed. Sign out and in again as '
                '$_user, not by su or sudo, then try again.\n',
            false,
            false,
          ),
        );
      },
    );

    test(
      'when it\'s installed on a Linux that runs without systemd, '
      'then it says which run it, and nothing is installed (S953).',
      () async {
        await scripts.noOwnSystemd(running: false);

        final installed = await scripts.install(bundle);

        expect(
          (
            installed.exitCode,
            installed.stderr,
            Directory(scripts.serviceDir).existsSync(),
            scripts.unit.existsSync(),
          ),
          (
            1,
            'install.sh: Ruddr\'s server runs on systemd, which this Linux '
                'runs without; nothing changed. Ubuntu, Debian and Fedora run '
                'it.\n',
            false,
            false,
          ),
        );
      },
    );

    test(
      'when it\'s installed in WSL, its systemd on, '
      'then it says to restart WSL, and nothing is installed (S953).',
      () async {
        await scripts.onWsl(systemd: true);
        await scripts.noOwnSystemd(running: true);

        final installed = await scripts.install(bundle);

        expect(
          (
            installed.exitCode,
            installed.stderr,
            Directory(scripts.serviceDir).existsSync(),
            scripts.unit.existsSync(),
          ),
          (
            1,
            'install.sh: Ruddr\'s server runs on your own systemd, which '
                'doesn\'t answer; nothing changed. Run wsl.exe --shutdown in '
                'Windows, which ends every program in WSL, then try again.\n',
            false,
            false,
          ),
        );
      },
    );

    test(
      'when it\'s installed over a service installed before, '
      'then that one stays as it was, and is never stopped (S953).',
      () async {
        await scripts.install(bundle);
        scripts.clearCalls();
        final published = scripts.publishedContents();
        await scripts.noOwnSystemd(running: true);

        final installed = await scripts.install(bundle);

        expect(
          [
            installed.exitCode,
            scripts.publishedContents(),
            scripts.systemctlCalls(),
          ],
          [1, published, <String>[]],
        );
      },
    );
  });

  test(
    'Given an installed service, an update whose swap will fail, and a systemd that will refuse to start the old server again, '
    'when the service is installed again, '
    'then it says that the version before is back, but couldn\'t be started (S953).',
    () async {
      final scripts = await _Scripts.create(root, 'swap and start fail');
      await scripts.run('install_service.sh');
      final published = scripts.publishedContents();
      await scripts.failHookSwap();
      await scripts.failRestartOnce(31);

      final installed = await scripts.run('install_service.sh');

      expect(
        [installed.exitCode, installed.stderr, scripts.publishedContents()],
        [
          1,
          'install.sh: The update couldn\'t be installed. The version before it '
              'is back, but couldn\'t be started. Run this again. Its log: '
              'journalctl --user-unit=ruddr-server\n',
          published,
        ],
      );
    },
  );

  test(
    'Given an installed service, and a disk with no room left as an update is swapped in, '
    'when the service is installed again, '
    'then it says that the disk is full, and that nothing changed (S953).',
    () async {
      final scripts = await _Scripts.create(root, 'no room to swap');
      await scripts.run('install_service.sh');
      final published = scripts.publishedContents();
      await scripts.noRoomToSwap();

      final installed = await scripts.run('install_service.sh');

      expect(
        [installed.exitCode, installed.stderr, scripts.publishedContents()],
        [
          1,
          'install.sh: The update couldn\'t be installed: No space left on '
              'device. Nothing changed.\n',
          published,
        ],
      );
    },
  );

  group('Given a disk with no room left as systemd enables the service,', () {
    late _Scripts scripts;

    setUp(() async {
      scripts = await _Scripts.create(root, 'no room to enable ${made++}');
    });

    test(
      'when it\'s installed for the first time, '
      'then its last sentence says that the disk is full, and that nothing was installed (S953).',
      () async {
        await scripts.noRoomToEnable();

        final installed = await scripts.run('install_service.sh');

        expect(
          [
            installed.exitCode,
            installed.stderr,
            scripts.serviceFiles(),
            scripts.unit.existsSync(),
          ],
          [
            1,
            'install.sh: Ruddr\'s server couldn\'t be started: No space left '
                'on device; nothing was installed.\n',
            <String>[],
            false,
          ],
        );
      },
    );

    test(
      'when it\'s installed over a service installed before, '
      'then its last sentence says that the disk is full, and that the version before runs again (S953).',
      () async {
        await scripts.run('install_service.sh');
        final published = scripts.publishedContents();
        await scripts.noRoomToEnable();

        final installed = await scripts.run('install_service.sh');

        expect(
          [installed.exitCode, installed.stderr, scripts.publishedContents()],
          [
            1,
            'install.sh: The update couldn\'t be started: No space left on '
                'device. The version before it runs again, with your data.\n',
            published,
          ],
        );
      },
    );
  });

  group(
    'Given a bundle archive, and a disk with no room left as it\'s unpacked, which tar says after it warns of a file\'s time,',
    () {
      late _Scripts scripts;
      late String archive;

      setUp(() async {
        scripts = await _Scripts.create(root, 'no room ${made++}');
        archive = '${scripts.root}/ruddr.tar.gz';
        await scripts.buildBundle(archive);
      });

      test(
        'when it\'s installed for the first time, '
        'then it says once that the disk is full, and that nothing was installed (S953).',
        () async {
          await scripts.noRoomToUnpack();

          final installed = await scripts.install(archive);

          expect(
            (installed.exitCode, installed.stderr),
            (
              1,
              'install.sh: unpacking Ruddr\'s server failed: No space left on '
                  'device; nothing was installed.\n',
            ),
          );
        },
      );

      test(
        'when it\'s installed over a service installed before, '
        'then it says once that the disk is full, and that the service is as it was (S953).',
        () async {
          await scripts.install(archive);
          await scripts.noRoomToUnpack();

          final installed = await scripts.install(archive);

          expect(
            (installed.exitCode, installed.stderr),
            (
              1,
              'install.sh: unpacking Ruddr\'s server failed: No space left on '
                  'device; the service is as it was.\n',
            ),
          );
        },
      );
    },
  );

  group(
    'Given WSL running without systemd, its /etc/wsl.conf holding an [automount] section, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'wsl ${made++}');
        await scripts.onWsl(
          systemd: false,
          wslConf: '[automount]\nenabled = true\n',
        );
        await scripts.standInMachine(const {});
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        scripts.clearCalls();
      });

      group('when it\'s installed and you decline turning systemd on,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(bundle, answers: ['n']);
        });

        test('then it stops, saying what to do.', () {
          expect(
            [installed.exitCode, installed.stderr],
            [
              1,
              'install.sh: Ruddr\'s service runs on systemd, which this WSL '
                  'runs without; nothing changed. To turn it on, put [boot] '
                  'and systemd=true in /etc/wsl.conf on two lines, run '
                  'wsl.exe --shutdown in Windows, open WSL again, and run '
                  'this install again.\n',
            ],
          );
        });

        test(
          'then /etc/wsl.conf is as it was, and nothing ran through sudo.',
          () {
            expect(
              [scripts.wslConf(), scripts.sudoCalls()],
              [
                '[automount]\nenabled = true\n',
                <String>[],
              ],
            );
          },
        );

        test(
          'then nothing of the service is installed, and systemd wasn\'t asked.',
          () {
            expect(
              [
                Directory(scripts.serviceDir).existsSync(),
                scripts.unit.existsSync(),
                scripts.systemctlCalls(),
              ],
              [false, false, <String>[]],
            );
          },
        );
      });

      group('when it\'s installed and you take turning systemd on,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(bundle, answers: ['y']);
        });

        test('then it asked first, saying what that takes.', () {
          expect(_Scripts.offers(installed.stdout as String), [
            'WSL runs without systemd, which Ruddr\'s service runs on. Turn '
                'it on? That writes [boot] systemd=true in /etc/wsl.conf, '
                'which takes sudo, and then WSL needs a restart, which ends '
                'every program running in it. [y/N] y',
          ]);
        });

        test(
          'then /etc/wsl.conf keeps its [automount] section and turns systemd on in [boot], written beside it through sudo and moved over it.',
          () {
            final conf = '${scripts.systemRoot}/etc/wsl.conf';

            expect(
              [scripts.wslConf(), scripts.sudoCalls()],
              [
                '[automount]\nenabled = true\n\n[boot]\nsystemd=true\n',
                ['tee $conf.ruddr.new', 'mv -f $conf.ruddr.new $conf'],
              ],
            );
          },
        );

        test('then it stops, saying to restart WSL.', () {
          expect(
            [installed.exitCode, installed.stderr],
            [
              1,
              'install.sh: systemd is on in /etc/wsl.conf from WSL\'s next '
                  'start; nothing else changed. Restart WSL: run wsl.exe '
                  '--shutdown in Windows, open WSL again, and run this '
                  'install again.\n',
            ],
          );
        });

        test(
          'then WSL wasn\'t restarted, and nothing of the service is installed.',
          () {
            expect(
              [
                scripts.wslCalls(),
                Directory(scripts.serviceDir).existsSync(),
                scripts.systemctlCalls(),
              ],
              [<String>[], false, <String>[]],
            );
          },
        );
      });
    },
  );

  group(
    'Given WSL running without systemd, its /etc/wsl.conf holding an [automount] section, a write through sudo that fails partway, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'wsl ${made++}');
        await scripts.onWsl(
          systemd: false,
          wslConf: '[automount]\nenabled = true\n',
        );
        await scripts.standInMachine(const {});
        await scripts.failTeePartway();
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      group('when it\'s installed and you take turning systemd on,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(bundle, answers: ['y']);
        });

        test(
          'then /etc/wsl.conf is as it was, with nothing of the write left beside it.',
          () {
            expect(
              [
                scripts.wslConf(),
                File(
                  '${scripts.systemRoot}/etc/wsl.conf.ruddr.new',
                ).existsSync(),
              ],
              ['[automount]\nenabled = true\n', false],
            );
          },
        );

        test('then it stops, saying the write failed and what to do.', () {
          expect(
            [installed.exitCode, installed.stderr],
            [
              1,
              'install.sh: writing /etc/wsl.conf failed; nothing changed. Put '
                  '[boot] and systemd=true in it on two lines, run wsl.exe '
                  '--shutdown in Windows, open WSL again, and run this install '
                  'again.\n',
            ],
          );
        });
      });
    },
  );

  group(
    'Given WSL running without systemd, its /etc/wsl.conf\'s [boot] section turning systemd off before another setting, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'wsl ${made++}');
        await scripts.onWsl(
          systemd: false,
          wslConf:
              '[boot]\nsystemd=false\ncommand = echo hi\n[user]\n'
              'default = you\n',
        );
        await scripts.standInMachine(const {});
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      test(
        'when it\'s installed and you take turning systemd on, '
        'then systemd=true takes the place of systemd=false, and the rest stays.',
        () async {
          await scripts.install(bundle, answers: ['y']);

          expect(
            scripts.wslConf(),
            '[boot]\nsystemd=true\ncommand = echo hi\n[user]\ndefault = you\n',
          );
        },
      );
    },
  );

  group(
    'Given WSL running without systemd, its /etc/wsl.conf holding an [automount] section,',
    () {
      late _Scripts scripts;

      setUp(() async {
        scripts = await _Scripts.create(root, 'wsl ${made++}');
        await scripts.onWsl(
          systemd: false,
          wslConf: '[automount]\nenabled = true\n',
        );
        await scripts.standInMachine(const {});
      });

      group('when the Windows app has it turn systemd on alone,', () {
        late ProcessResult turned;

        setUp(() async => turned = await scripts.turnSystemdOn());

        test('then it ends well, having said nothing (A510).', () {
          expect(
            [turned.exitCode, turned.stdout, turned.stderr],
            [0, '', ''],
          );
        });

        test(
          'then /etc/wsl.conf keeps its [automount] section and turns systemd on in [boot] (A510).',
          () {
            expect(
              scripts.wslConf(),
              '[automount]\nenabled = true\n\n[boot]\nsystemd=true\n',
            );
          },
        );

        test('then nothing of the service is installed (A510).', () {
          expect(
            [
              Directory(scripts.serviceDir).existsSync(),
              scripts.systemctlCalls(),
            ],
            [false, <String>[]],
          );
        });
      });

      test(
        'when the Windows app has it turn systemd on alone, and the write fails partway, '
        'then it says so, and /etc/wsl.conf is as it was (A510).',
        () async {
          await scripts.failTeePartway();

          final turned = await scripts.turnSystemdOn();

          expect(
            [turned.exitCode, turned.stderr, scripts.wslConf()],
            [
              1,
              'install.sh: writing /etc/wsl.conf failed\n',
              '[automount]\nenabled = true\n',
            ],
          );
        },
      );
    },
  );

  group('Given WSL running with systemd, and a bundle,', () {
    late _Scripts scripts;
    late String bundle;

    setUp(() async {
      scripts = await _Scripts.create(root, 'wsl ${made++}');
      await scripts.onWsl(systemd: true);
      await scripts.standInMachine(const {});
      bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
      scripts.clearCalls();
    });

    test(
      'when it\'s installed, '
      'then it asks nothing of systemd, and the service runs.',
      () async {
        final installed = await scripts.install(bundle, answers: const []);

        expect(
          [
            _Scripts.offers(installed.stdout as String),
            installed.exitCode,
            scripts.systemctlCalls().last,
          ],
          [<String>[], 0, '--user restart ruddr-server.service'],
        );
      },
    );
  });

  group('Given a machine with no hc, claude there, and a bundle,', () {
    late _Scripts scripts;
    late String bundle;

    setUp(() async {
      scripts = await _Scripts.create(root, 'tools ${made++}');
      await scripts.standInMachine({
        'hc': Tool.hc.off,
        'claude': Tool.named('claude').off,
      });
      await scripts.has('claude');
      bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
    });

    group('when it\'s installed and you take hc\'s offer,', () {
      late ProcessResult installed;

      setUp(() async {
        installed = await scripts.install(bundle, answers: ['y']);
      });

      test(
        'then it asked, naming what hc\'s absence turns off and hc\'s own installer.',
        () {
          expect(_Scripts.offers(installed.stdout as String), [
            'hc is missing: ${Tool.hc.about}. ${Tool.hc.off}. Install it with its official '
                'installer, curl -fsSL '
                'https://releases.herdr.dev/core/install.sh | sh? [y/N] y',
          ]);
        },
      );

      test('then hc\'s own installer ran.', () {
        expect(scripts.curlCalls(), [
          '-fsSL https://releases.herdr.dev/core/install.sh',
        ]);
      });

      test(
        'then hc\'s core was started with the hc it installed, as nothing answered on its socket.',
        () {
          expect(scripts.hcCalls(), ['server start']);
        },
      );

      test('then the service runs, with nothing left lacking.', () {
        expect(
          [installed.exitCode, _Scripts.lacks(installed.stdout as String)],
          [0, <String>[]],
        );
      });
    });
  });

  group(
    'Given hc there, its core silent, and a bundle, installed from an agent\'s session, whose RUDDR_AGENT, CLAUDECODE and HC_SESSION are set,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'core ${made++}');
        await scripts.standInMachine({'hc': Tool.hc.off});
        await scripts.has('hc');
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      group('when it\'s installed,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(
            bundle,
            environment: {
              'RUDDR_AGENT': '1',
              'CLAUDECODE': '1',
              'HC_SESSION': 'agent',
            },
          );
        });

        test(
          'then it asked your user manager, then started hc\'s core with hc\'s own command, both in your login shell.',
          () {
            expect(
              [scripts.loginShellCalls(), scripts.hcCalls()],
              [
                [
                  '-l -c exec "\$@" sh busctl --user --timeout=1 get-property org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager Version',
                  '-l -c exec "\$@" sh ${scripts.programs}/hc server start',
                ],
                ['server start'],
              ],
            );
          },
        );

        test(
          'then the core started with your home and runtime folder, and none of the agent\'s variables.',
          () {
            final environment = scripts.hcEnvironment();

            expect(
              {
                for (final name in [
                  'HOME',
                  'XDG_RUNTIME_DIR',
                  'RUDDR_AGENT',
                  'CLAUDECODE',
                  'HC_SESSION',
                ])
                  name: environment[name],
              },
              {
                'HOME': '${scripts.root}/home',
                'XDG_RUNTIME_DIR': scripts.runtime,
                'RUDDR_AGENT': null,
                'CLAUDECODE': null,
                'HC_SESSION': null,
              },
            );
          },
        );

        test('then the service runs, with nothing left lacking.', () {
          expect(
            [installed.exitCode, _Scripts.lacks(installed.stdout as String)],
            [0, <String>[]],
          );
        });
      });
    },
  );

  group(
    'Given hc there, its core silent, a start of it that fails, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'core ${made++}');
        await scripts.standInMachine({'hc': Tool.hc.off});
        await scripts.has('hc');
        await scripts.failCoreStart();
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      group('when it\'s installed,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(bundle);
        });

        test('then it says the start failed, and installs the service.', () {
          expect(
            [installed.exitCode, installed.stderr],
            [
              0,
              'install.sh: starting hc\'s core failed; the install goes on.\n',
            ],
          );
        });

        test(
          'then it ends saying hc\'s core doesn\'t run, and how to start it.',
          () {
            expect(_Scripts.lacks(installed.stdout as String), [
              '- hc\'s core doesn\'t run, so agents can\'t start: run '
                  '${scripts.programs}/hc server start in a terminal of yours.',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given hc there, its core silent, no systemd user manager answering, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'core ${made++}');
        await scripts.standInMachine({'hc': Tool.hc.off});
        await scripts.has('hc');
        await scripts.noUserManager();
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      test(
        'when it\'s installed, '
        'then it starts no core, saying why, and installs the service.',
        () async {
          final installed = await scripts.install(bundle);

          expect(
            [installed.exitCode, installed.stderr, scripts.hcCalls()],
            [
              0,
              'start-core.sh: no systemd user manager answers here, so hc '
                  'can\'t give its core a unit of its own, and the core would '
                  'end with whatever started it: nothing started\n'
                  'install.sh: starting hc\'s core failed; the install goes '
                  'on.\n',
              <String>[],
            ],
          );
        },
      );
    },
  );

  group(
    'Given hc there, its core silent, the server\'s check finding your login shell as settings.yaml names it, SHELL and RUDDR_SHELL naming another, and a bundle,',
    () {
      late _Scripts scripts;
      late String configured;
      late String other;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'core ${made++}');
        await scripts.standInMachine({'hc': Tool.hc.off});
        await scripts.has('hc');
        configured = '${scripts.root}/fakes/configured-shell';
        other = '${scripts.root}/fakes/other-shell';
        await scripts.loginShell(configured);
        await scripts.loginShell(other);
        await scripts.checkFindsShell(configured);
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      test(
        'when it\'s installed, '
        'then the ask of your user manager and hc\'s core\'s start go through the shell the check found, and not the other.',
        () async {
          await scripts.install(
            bundle,
            environment: {'SHELL': other, 'RUDDR_SHELL': other},
          );

          expect(
            [scripts.callsOf(configured), scripts.callsOf(other)],
            [
              [
                '-l -c exec "\$@" sh busctl --user --timeout=1 get-property org.freedesktop.systemd1 /org/freedesktop/systemd1 org.freedesktop.systemd1.Manager Version',
                '-l -c exec "\$@" sh ${scripts.programs}/hc server start',
              ],
              <String>[],
            ],
          );
        },
      );
    },
  );

  group('Given hc there, its core answering, and a bundle,', () {
    late _Scripts scripts;
    late String bundle;

    setUp(() async {
      scripts = await _Scripts.create(root, 'core ${made++}');
      await scripts.standInMachine({'hc': Tool.hc.off}, coreRuns: true);
      await scripts.has('hc');
      bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
    });

    test(
      'when it\'s installed, '
      'then hc is asked to start nothing.',
      () async {
        await scripts.install(bundle);

        expect(
          [scripts.loginShellCalls(), scripts.hcCalls()],
          [
            <String>[],
            <String>[],
          ],
        );
      },
    );

    test(
      'when it\'s installed from a shell in another folder, '
      'then the bundle\'s check runs in the bundle\'s folder, where its hooks are, as the service runs in its own.',
      () async {
        final elsewhere = await Directory('${scripts.root}/elsewhere').create();

        await scripts.install(bundle, from: elsewhere.path);

        expect(
          File('${scripts.root}/check-ran-in').readAsStringSync(),
          '$bundle\n',
        );
      },
    );

    test(
      'when it\'s installed by its folder\'s name, from the folder that holds it, '
      'then the service runs with nothing left lacking, as the check, run in the bundle\'s folder, finds the bundle\'s own CLI.',
      () async {
        final installed = await scripts.install('bundle', from: scripts.root);

        expect(
          [installed.exitCode, _Scripts.lacks(installed.stdout as String)],
          [0, <String>[]],
        );
      },
    );
  });

  group(
    'Given hc there, its core answering, a bundle named ruddr in a shell\'s folder, and another named ruddr in a folder the shell\'s CDPATH names,',
    () {
      late _Scripts scripts;
      late String shell;
      late String other;

      setUp(() async {
        scripts = await _Scripts.create(root, 'cdpath ${made++}');
        await scripts.standInMachine({'hc': Tool.hc.off}, coreRuns: true);
        await scripts.has('hc');
        shell = (await Directory('${scripts.root}/shell').create()).path;
        other = (await Directory('${scripts.root}/archive').create()).path;
        await scripts.buildBundle('$shell/ruddr');
        await scripts.buildBundle('$other/ruddr');
      });

      test(
        'when it\'s installed as ruddr from that folder, '
        'then the check runs in the folder\'s own bundle, the one it installs.',
        () async {
          await scripts.install(
            'ruddr',
            from: shell,
            environment: {'CDPATH': other},
          );

          expect(
            File('${scripts.root}/check-ran-in').readAsStringSync(),
            '$shell/ruddr\n',
          );
        },
      );
    },
  );

  group(
    'Given claude and git missing on Debian, hc there with its core answering, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'tools ${made++}');
        await scripts.onSystem('debian');
        await scripts.standInMachine({
          'hc': Tool.hc.off,
          'claude': Tool.named('claude').off,
          'git': Tool.git.off,
        }, coreRuns: true);
        await scripts.has('hc');
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
      });

      group('when it\'s installed and you take both offers,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(bundle, answers: ['y', 'y']);
        });

        test(
          'then each was offered in turn, with what it turns off and its installer, git\'s saying it takes sudo.',
          () {
            expect(_Scripts.offers(installed.stdout as String), [
              'claude is missing: ${Tool.named('claude').about}. ${Tool.named('claude').off}. Install it with its '
                  'official installer, curl -fsSL https://claude.ai/install.sh '
                  '| bash? [y/N] y',
              'git is missing: ${Tool.git.about}. ${Tool.git.off}. Install it with your '
                  'system\'s packages, which takes sudo, sudo apt-get install '
                  '-y git? [y/N] y',
            ]);
          },
        );

        test(
          'then claude came from its own installer, and git from apt through sudo.',
          () {
            expect(
              [scripts.curlCalls(), scripts.sudoCalls(), scripts.aptCalls()],
              [
                ['-fsSL https://claude.ai/install.sh'],
                ['apt-get install -y git'],
                ['install -y git'],
              ],
            );
          },
        );

        test('then the service runs, with nothing left lacking.', () {
          expect(
            [installed.exitCode, _Scripts.lacks(installed.stdout as String)],
            [0, <String>[]],
          );
        });
      });
    },
  );

  group(
    'Given hc, claude, codex, git, gh, Chromium and orca missing on Ubuntu, and a bundle,',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'tools ${made++}');
        await scripts.onSystem('ubuntu');
        await scripts.standInMachine({
          for (final tool in [
            Tool.hc,
            Tool.named('claude'),
            Tool.named('codex'),
            Tool.git,
            Tool.gh,
            Tool.orca,
            Tool.chromium,
          ])
            tool.name: tool.off,
        });
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        scripts.clearCalls();
      });

      group('when it\'s installed and you decline every offer,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(
            bundle,
            answers: ['n', 'n', 'n', 'n', 'n', 'n'],
          );
        });

        test(
          'then each tool with an installer was offered in turn, Chromium as Ubuntu\'s snap, and orca not.',
          () {
            expect(_Scripts.offers(installed.stdout as String), [
              'hc is missing: ${Tool.hc.about}. ${Tool.hc.off}. Install it with its official '
                  'installer, curl -fsSL '
                  'https://releases.herdr.dev/core/install.sh | sh? [y/N] n',
              'claude is missing: ${Tool.named('claude').about}. ${Tool.named('claude').off}. Install it with its '
                  'official installer, curl -fsSL https://claude.ai/install.sh '
                  '| bash? [y/N] n',
              'codex is missing: ${Tool.named('codex').about}. ${Tool.named('codex').off}. Install it with its '
                  'official installer, curl -fsSL '
                  'https://chatgpt.com/codex/install.sh | sh? [y/N] n',
              'git is missing: ${Tool.git.about}. ${Tool.git.off}. Install it with your '
                  'system\'s packages, which takes sudo, sudo apt-get install '
                  '-y git? [y/N] n',
              'gh is missing: ${Tool.gh.about}. ${Tool.gh.off}. Install it with your system\'s '
                  'packages, which takes sudo, sudo apt-get install -y gh? '
                  '[y/N] n',
              'chromium is missing: ${Tool.chromium.about}. ${Tool.chromium.off}. Install it with your '
                  'system\'s packages, which takes sudo, sudo snap install '
                  'chromium? [y/N] n',
            ]);
          },
        );

        test('then nothing was installed, nor run through sudo.', () {
          expect(
            [
              scripts.curlCalls(),
              scripts.sudoCalls(),
              scripts.aptCalls(),
              scripts.snapCalls(),
            ],
            [<String>[], <String>[], <String>[], <String>[]],
          );
        });

        test('then the service is installed all the same.', () {
          expect(
            [installed.exitCode, scripts.systemctlCalls()],
            [
              0,
              [
                '--user daemon-reload',
                '--user enable ruddr-server.service',
                '--user restart ruddr-server.service',
              ],
            ],
          );
        });

        test(
          'then it ends with what\'s still lacking, each with what it turns off and its installer.',
          () {
            expect(_Scripts.lacks(installed.stdout as String), [
              '- ${Tool.hc.off}: there\'s no hc here.',
              '  Its installer: curl -fsSL '
                  'https://releases.herdr.dev/core/install.sh | sh',
              '- ${Tool.named('claude').off}: there\'s no claude here.',
              '  Its installer: curl -fsSL https://claude.ai/install.sh | bash',
              '- ${Tool.named('codex').off}: there\'s no codex here.',
              '  Its installer: curl -fsSL '
                  'https://chatgpt.com/codex/install.sh | sh',
              '- ${Tool.git.off}: there\'s no git here.',
              '  Its installer: sudo apt-get install -y git',
              '- ${Tool.gh.off}: there\'s no gh here.',
              '  Its installer: sudo apt-get install -y gh',
              '- ${Tool.orca.off}: there\'s no orca here.',
              '- ${Tool.chromium.off}: there\'s no chromium here.',
              '  Its installer: sudo snap install chromium',
            ]);
          },
        );
      });
    },
  );

  group('Given claude missing, and a bundle,', () {
    late _Scripts scripts;
    late String bundle;

    setUp(() async {
      scripts = await _Scripts.create(root, 'tools ${made++}');
      await scripts.standInMachine({'claude': Tool.named('claude').off});
      bundle = '${scripts.root}/bundle';
      await scripts.buildBundle(bundle);
    });

    group('when it\'s installed with no terminal to ask in,', () {
      late ProcessResult installed;

      setUp(() async {
        installed = await scripts.install(bundle);
      });

      test('then nothing is asked, nor installed.', () {
        expect(
          [_Scripts.offers(installed.stdout as String), scripts.curlCalls()],
          [<String>[], <String>[]],
        );
      });

      test('then it ends naming claude, with its installer.', () {
        expect(_Scripts.lacks(installed.stdout as String), [
          '- ${Tool.named('claude').off}: there\'s no claude here.',
          '  Its installer: curl -fsSL https://claude.ai/install.sh | bash',
        ]);
      });
    });
  });

  group(
    'Given grok and agy missing, and a bundle, its list naming their makers\' installers (S580),',
    () {
      late _Scripts scripts;
      late String bundle;

      setUp(() async {
        scripts = await _Scripts.create(root, 'tools ${made++}');
        await scripts.standInMachine({
          'grok': Tool.named('grok').off,
          'agy': Tool.named('agy').off,
        });
        bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        scripts.clearCalls();
      });

      group('when it\'s installed and you decline both offers,', () {
        late ProcessResult installed;

        setUp(() async {
          installed = await scripts.install(bundle, answers: ['n', 'n']);
        });

        test(
          'then each was offered in turn, with what it turns off and its maker\'s own installer.',
          () {
            expect(_Scripts.offers(installed.stdout as String), [
              'grok is missing: ${Tool.named('grok').about}. ${Tool.named('grok').off}. Install it with its '
                  'official installer, curl -fsSL '
                  'https://x.ai/cli/unified/install.sh | bash? [y/N] n',
              'agy is missing: ${Tool.named('agy').about}. ${Tool.named('agy').off}. Install it with its '
                  'official installer, curl -fsSL '
                  'https://antigravity.google/cli/install.sh | bash? [y/N] n',
            ]);
          },
        );

        test('then nothing was installed.', () {
          expect(scripts.curlCalls(), isEmpty);
        });
      });
    },
  );
}

/// The version a server whose `config/changes.json` is [path] says it is, as
/// it answers it, then the text of each change it tells.
Future<List<String>> _saysItIs(String path) async {
  final baked = BakedChanges(path: path);
  return [
    await baked.version(),
    for (final change in (await baked.read()).changes) change.text,
  ];
}

/// A stand-in for a build of the server named [name]: a program, as the
/// install runs the bundle's server for its check (S139), that checks
/// nothing.
String _server(String name) => '#!/bin/sh\n# $name\n';

/// The server from this checkout, compiled once, which the bundles' stand-in
/// servers hand the install's fill of the roles and team.yaml to (S282).
final Future<String> _realServer = compiledServer();

/// Who runs the tests, as the install asks `loginctl` of: `id -un`.
final String _user = (Process.runSync('id', ['-un']).stdout as String).trim();

final String? _systemdAnalyze = [
  '/usr/bin/systemd-analyze',
  '/bin/systemd-analyze',
].where((path) => File(path).existsSync()).firstOrNull;

/// A copy of the scripts in a checkout of their own, with fake `dart`,
/// `systemctl` and `loginctl` commands that log their calls, and scratch
/// XDG folders.
final class _Scripts {
  _Scripts._(this.root, this.source, this.dataFolder);

  static Future<_Scripts> create(
    Directory parent,
    String name, {
    String dataFolder = 'data home',
  }) async {
    final root = '${parent.path}/$name';
    final source = '$root/check out %1/ruddr_server';
    final scripts = _Scripts._(root, source, dataFolder);
    for (final folder in [
      '$source/../ruddr_client/bin',
      '$source/tool',
      '$source/config',
      '$source/migrations/20261107054943678',
      '$source/hooks',
      '$source/grok',
      '$root/bin',
      '$root/$dataFolder',
      '$root/config home',
      '$root/run',
      '$root/fakes/programs',
      '$root/system',
    ]) {
      await Directory(folder).create(recursive: true);
    }
    for (final script in [
      'build_bundle.sh',
      'build_iroh.sh',
      'install.sh',
      'uninstall.sh',
      'restore.sh',
      'install_service.sh',
      'remove_service.sh',
    ]) {
      await putCopy('tool/$script', '$source/tool/$script');
    }
    // The Linux and Windows apps' stage of the server they carry (S282).
    await putCopy(
      '../ruddr_flutter/tool/stage_server.sh',
      '${scripts.app}/tool/stage_server.sh',
    );
    // What gives a release's bundle its changes (S651).
    await putCopy(
      '../ruddr_flutter/tool/release_steps.sh',
      '${scripts.app}/tool/release_steps.sh',
    );
    await File(
      'config/production.yaml',
    ).copy('$source/config/production.yaml');
    await File('config/models.yaml').copy('$source/config/models.yaml');
    await File('config/installers').copy('$source/config/installers');
    // The app's letters, which the bundle carries for a page's pictures
    // (A633), stand-ins.
    await writeFiles('${scripts.app}/assets/fonts', {
      'geist/Geist-Regular.ttf': 'Geist\n',
      'geist/OFL.txt': 'Geist\'s licence\n',
      'geist_mono/GeistMono-Regular.ttf': 'Geist Mono\n',
      'geist_mono/OFL.txt': 'Geist Mono\'s licence\n',
      'jetbrains_mono/JetBrainsMono-Regular.ttf': 'JetBrains Mono\n',
      'jetbrains_mono/OFL.txt': 'JetBrains Mono\'s licence\n',
      'literata/Literata-Italic.ttf': 'Literata\n',
      'literata/OFL.txt': 'Literata\'s licence\n',
      'seti/seti.ttf': 'Seti\n',
    });
    await File('$source/config/development.yaml').writeAsString('dev\n');
    // The lock, which pins iroh_quic, and iroh's library where
    // tool/build_iroh.sh puts it in the scratch home's caches, a stand-in,
    // which the bundle carries beside its server (S479).
    await File('pubspec.lock').copy('$source/pubspec.lock');
    await File(irohLibraryPath(home: '$root/home'))
        .create(recursive: true)
        .then((library) => library.writeAsString('iroh\'s library\n'));
    await File(
      '$source/migrations/20261107054943678/migration.sql',
    ).writeAsString('-- a migration\n');
    await File(
      '$source/migrations/migration_registry.txt',
    ).writeAsString('20261107054943678\n');
    await File(
      '$source/hooks/claude-settings.json',
    ).writeAsString('{"hooks": {}}\n');
    await putExecutable(
      '$source/hooks/on-permission.sh',
      '#!/bin/sh\nexit 0\n',
    );
    // The start of hc's core the install runs (S232), as it ships.
    await putCopy('hooks/start-core.sh', '$source/hooks/start-core.sh');
    // Grok's reader and the lock of the SDK it runs on, beside what an
    // earlier build installed of that SDK, which no build carries (S575).
    await File('$source/grok/reader.mjs').writeAsString('// reads\n');
    await File('$source/grok/package-lock.json').writeAsString('{}\n');
    await File('$source/grok/package.json').writeAsString('{}\n');
    await File(
      '$source/grok/node_modules/@cursor/sdk/package.json',
    ).create(recursive: true).then((left) => left.writeAsString('{}\n'));
    await _script('$root/bin/dart', r'''
#!/bin/sh
printf '%s | %s\n' "$PWD" "$*" >> "$LOGS/dart.log"
if [ "$*" = 'run iroh_quic:build' ]; then
  built=$IROHDART_CACHE_DIR/$(cat "$LOGS/iroh-builds")
  mkdir -p "$(dirname "$built")"
  printf 'from the source' > "$built"
  exit 0
fi
# The notices of the packages a build holds, whose locks a scratch checkout
# hasn't (tool/notices.dart, S584).
if [ "$1 $2" = 'run tool/notices.dart' ]; then
  if [ -e "$LOGS/fail-notices" ]; then exit 27; fi
  printf 'the notices\n' > "$5"
  exit 0
fi
if [ "$1" = run ]; then exec "$REAL_DART" "$@"; fi
if [ "$1" = compile ]; then
  out=""
  while [ $# -gt 0 ]; do
    case "$1" in
      -o) out="$2"; shift 2 ;;
      *) shift ;;
    esac
  done
  if [ -e "$LOGS/fail-cli" ]; then exit 26; fi
  if [ -e "$LOGS/cli-version" ]; then
    cat "$LOGS/cli-version" > "$out"
  else
    printf '#!/bin/sh\nexit 0\n' > "$out"
  fi
  chmod 755 "$out"
  exit 0
fi
out=""
while [ $# -gt 0 ]; do
  case "$1" in
    --output) out="$2"; shift 2 ;;
    *) shift ;;
  esac
done
mkdir -p "$out/bundle/bin" "$out/bundle/lib"
# The bundle's server: the install's fill of the roles and team.yaml is
# the real server's, from this checkout (S282), as are its keeping of
# Cursor's SDK (S575), what it puts back for a restore (S841), and its
# taking of Ruddr's lines out of the agents' files (L709); anything
# else is the stand-in's, build-version's when
# there's one.
{
  printf '#!/bin/sh\n'
  printf 'case "$1" in\n'
  printf -- '--fill-roles | --keep-grok-sdk | --put-kept | --leave-agents) exec "$REAL_SERVER" "$@" ;;\n'
  printf 'esac\n'
  if [ -e "$LOGS/build-version" ]; then
    tail -n +2 "$LOGS/build-version"
  else
    printf 'exit 0\n'
  fi
} > "$out/bundle/bin/main"
chmod 755 "$out/bundle/bin/main"
: > "$out/bundle/lib/libsqlite3.so"
if [ -e "$LOGS/fail-build" ]; then exit 23; fi
''');
    // Each restart notes whether the agents' CLI was in ~/.local/bin as
    // the server started, which looks for it then. It answers, unless
    // [noOwnSystemd] says so.
    await _script('$root/bin/systemctl', r'''
#!/bin/sh
case "$*" in *show-environment) [ ! -e "$LOGS/no-own-systemd" ]; exit ;; esac
printf '%s\n' "$*" >> "$LOGS/systemctl.log"
case "$*" in
  *restart*)
    if [ -x "$HOME/.local/bin/ruddr" ]; then echo 'CLI there'; else echo 'no CLI'; fi \
      >> "$LOGS/cli-at-restart.log"
    ;;
esac
''');
    // Lingering is off until it's turned on, which fails while fail-linger
    // is there.
    await _script('$root/bin/loginctl', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/loginctl.log"
case "$1" in
  show-user) if [ -e "$LOGS/linger" ]; then echo yes; else echo no; fi ;;
  enable-linger)
    if [ -e "$LOGS/fail-linger" ]; then exit 1; fi
    : > "$LOGS/linger"
    ;;
esac
''');
    return scripts;
  }

  final String root;
  final String dataFolder;

  /// The checkout's ruddr_server folder.
  final String source;

  /// The checkout's ruddr_client folder, beside [source].
  String get client => '$root/check out %1/ruddr_client';

  /// The folder on PATH the agents' CLI goes to: `~/.local/bin`.
  String get binHome => '$root/home/.local/bin';

  /// Every file and link in [binHome], by name, sorted.
  List<String> binFiles() {
    final folder = Directory(binHome);
    if (!folder.existsSync()) return const [];
    return [
      for (final entity in folder.listSync())
        entity.path.substring(binHome.length + 1),
    ]..sort();
  }

  String get serviceDir => '$root/$dataFolder/ruddr';

  /// Puts the role [name], holding [text], in the checkout's roles/.
  void shipRole(String name, String text) {
    File('$source/roles/$name.md')
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
  }

  /// Puts [text] in the checkout's team.yaml, the team's workflow (S79).
  void shipTeam(String text) =>
      File('$source/team.yaml').writeAsStringSync(text);

  File get unit => File('$root/config home/systemd/user/ruddr-server.service');

  /// Runs [script] from the checkout, as the owner would, in a clean
  /// environment, with XDG_DATA_HOME naming [dataFolder] unless
  /// [withDataHome] is false.
  Future<ProcessResult> run(String script, {bool withDataHome = true}) =>
      runAt('$source/tool/$script', withDataHome: withDataHome);

  /// The checkout's ruddr_flutter folder.
  String get app => '$root/check out %1/ruddr_flutter';

  /// Where the app's stage puts the server its Linux and Windows builds
  /// carry.
  String get staged => '$app/server';

  /// Runs the app's tool/stage_server.sh with [arguments], as you run it
  /// before the Linux or Windows build.
  Future<ProcessResult> stage([List<String> arguments = const []]) =>
      runAt('$app/tool/stage_server.sh', arguments: arguments);

  /// Each file in [staged], by its path there, sorted; none when it's not
  /// there.
  List<String> stagedFiles() =>
      Directory(staged).existsSync() ? filesIn(staged) : const [];

  /// Builds the checkout's bundle into [out], a folder or a `.tar.gz`, with
  /// the checkout's tool/build_bundle.sh.
  Future<ProcessResult> buildBundle(String out) =>
      runAt('$source/tool/build_bundle.sh', arguments: [out]);

  /// Installs the bundle at [bundle], a folder or a `.tar.gz`, with the
  /// checkout's tool/install.sh, from a shell with no Dart, as on a machine
  /// that has only the bundle, in [from] when given, with XDG_DATA_HOME
  /// naming [dataFolder] unless [withDataHome] is false, and [environment]
  /// besides. Its offers are answered with [answers], in turn; with none,
  /// there's no terminal to ask in.
  Future<ProcessResult> install(
    String bundle, {
    List<String>? answers,
    String? from,
    bool withDataHome = true,
    Map<String, String> environment = const {},
  }) async {
    if (answers != null) {
      await File('$root/answers').writeAsString('${answers.join('\n')}\n');
    }
    return runAt(
      '$source/tool/install.sh',
      arguments: [bundle],
      withDart: false,
      withDataHome: withDataHome,
      workingDirectory: from,
      environment: {
        if (answers != null) 'ANSWERS': '$root/answers',
        ...environment,
      },
    );
  }

  /// Installs the service from a bundle of the checkout, its database
  /// holding [note].
  Future<void> installWithNote(String note) async {
    await buildBundle('$root/bundle');
    await install('$root/bundle');
    makeDatabase('$serviceDir/ruddr.db', [note]);
    clearCalls();
  }

  /// Takes a backup, as the server does, of other data whose database holds
  /// [note]; returns its path.
  Future<String> backUpNote(String note) async {
    final data = '$root/backed up';
    Directory(data).createSync(recursive: true);
    makeDatabase('$data/ruddr.db', [note]);
    return (await Backups(
      dataFolder: data,
      database: '$data/ruddr.db',
      folder: () async => '$root/backups',
      now: () => DateTime.utc(2026, 11, 23, 10),
    ).take())!;
  }

  /// What a restore made in the data folder and left there: what it set
  /// aside, and what it copied or unpacked.
  List<String> restoreLeft() => [
    for (final entity in Directory(serviceDir).listSync())
      if (entity.path.contains('/before-restore-') ||
          entity.path.endsWith('/restore.new'))
        entity.path,
  ];

  /// Has install.sh turn systemd on alone, as the Windows app does: given to
  /// `sh` through its input.
  Future<ProcessResult> turnSystemdOn() => runAt(
    '/bin/sh',
    arguments: [
      '-c',
      r'exec sh -s -- --systemd < "$1"',
      'sh',
      '$source/tool/install.sh',
    ],
    withDart: false,
  );

  /// Runs [executable] with [arguments] in a clean environment, with
  /// XDG_DATA_HOME naming [dataFolder] unless [withDataHome] is false, and
  /// the fake Dart and the fake commands on PATH unless [withDart] is false,
  /// when only the fakes for systemd and logins are named. The machine's
  /// stand-ins ([standInMachine]) are on PATH first, its system's own files
  /// are under [systemRoot], `REAL_SERVER` names this checkout's server
  /// ([_realServer]), and [environment] comes last.
  Future<ProcessResult> runAt(
    String executable, {
    List<String> arguments = const [],
    bool withDataHome = true,
    bool withDart = true,
    String? workingDirectory,
    Map<String, String> environment = const {},
  }) async => Starts.here.run(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    environment: {
      'REAL_SERVER': await _realServer,
      'HOME': '$root/home',
      'PATH': withDart
          ? '$root/fakes:$root/bin:/usr/bin:/bin'
          : '$root/fakes:/usr/bin:/bin',
      if (withDataHome) 'XDG_DATA_HOME': '$root/$dataFolder',
      'XDG_CONFIG_HOME': '$root/config home',
      if (withDart) 'DART': '$root/bin/dart',
      // What the fake runs a script with, as `dart run` (S90's bake).
      if (withDart) 'REAL_DART': Platform.resolvedExecutable,
      'SYSTEMCTL': '$root/bin/systemctl',
      'LOGINCTL': '$root/bin/loginctl',
      'LOGS': root,
      'SERVICE_DIR': serviceDir,
      'INSTALL_ROOT': systemRoot,
      'XDG_RUNTIME_DIR': runtime,
      ...environment,
    },
    includeParentEnvironment: false,
    // A whole install takes what it takes.
    within: null,
  );

  /// The checkout's root, where ruddr_server and ruddr_client are.
  String get checkout => '$root/check out %1';

  /// Makes the checkout a git repository of its own, as a clone is, with
  /// the repository's changelog tool (tool/changelog.dart) and an empty
  /// changelog.d, all in a first commit.
  Future<void> makeRepository() async {
    await writeFiles(checkout, {
      ...await changelogTool(),
      'changelog.d/README.md': '# Changelog.d\n',
    });
    await _git(['init', '--quiet', '--initial-branch=main']);
    await commit(const {}, at: '2026-11-12T09:00:00Z');
  }

  /// Writes [files], by their path in the checkout, and commits them with
  /// everything else changed, made [at]; returns its commit.
  Future<String> commit(Map<String, String> files, {required String at}) async {
    for (final MapEntry(key: path, value: text) in files.entries) {
      await File('$checkout/$path').create(recursive: true);
      await File('$checkout/$path').writeAsString(text);
    }
    await _git(['add', '--all']);
    await _git(['commit', '--quiet', '--message', 'Landed at $at'], at: at);
    return (await _git(['rev-parse', 'HEAD'])).trim();
  }

  /// Runs git in the checkout with no configuration of yours, its dates
  /// [at] when given; returns what it printed.
  Future<String> _git(List<String> arguments, {String? at}) async {
    final result = await Starts.here.run(
      'git',
      arguments,
      workingDirectory: checkout,
      environment: {
        'GIT_CONFIG_GLOBAL': '/dev/null',
        'GIT_CONFIG_NOSYSTEM': '1',
        'GIT_AUTHOR_NAME': 'Ruddr test',
        'GIT_AUTHOR_EMAIL': 'test@example.invalid',
        'GIT_COMMITTER_NAME': 'Ruddr test',
        'GIT_COMMITTER_EMAIL': 'test@example.invalid',
        'GIT_AUTHOR_DATE': ?at,
        'GIT_COMMITTER_DATE': ?at,
      },
    );
    if (result.exitCode != 0) {
      throw StateError('git ${arguments.join(' ')}: ${result.stderr}');
    }
    return result.stdout as String;
  }

  List<String> dartCalls() => _lines('$root/dart.log');

  /// Where iroh_quic keeps its library in a cache, whether its `build` made
  /// it or its `setup` downloaded it: `iroh_quic/v<version>/<target>/`, at
  /// the version and target Ruddr's own path names (S479).
  String get irohQuicCached {
    final parts = irohLibraryPath(home: '$root/home').split('/');
    final [version, target, file] = parts.sublist(parts.length - 3);
    return 'iroh_quic/v$version/$target/$file';
  }

  /// What the scripts had systemd do, each call's arguments, in order: not what
  /// they asked it, which changes nothing, and which an install does as often as
  /// it takes for its server to answer (S942).
  List<String> systemctlCalls() => [
    for (final call in _lines('$root/systemctl.log'))
      if (!call.startsWith('--user show')) call,
  ];

  /// Whether the agents' CLI was in ~/.local/bin at each restart of the
  /// service, as the fake systemctl saw it.
  List<String> cliAtRestarts() => _lines('$root/cli-at-restart.log');

  List<String> loginctlCalls() => _lines('$root/loginctl.log');

  /// The folder the install reads the system's own files under: /proc,
  /// /run and /etc.
  String get systemRoot => '$root/system';

  /// The runtime folder hc's socket is in, `XDG_RUNTIME_DIR`.
  String get runtime => '$root/run';

  /// The folder the installers put their programs in, as Claude's does:
  /// `~/.local/bin`.
  String get programs => '$root/home/.local/bin';

  /// This machine as a WSL whose systemd is on when [systemd] says, with
  /// [wslConf] as its /etc/wsl.conf when given.
  Future<void> onWsl({required bool systemd, String? wslConf}) async {
    await File(
          '$systemRoot/proc/sys/kernel/osrelease',
        )
        .create(recursive: true)
        .then(
          (file) => file.writeAsString('6.6.87.2-microsoft-standard-WSL2\n'),
        );
    if (systemd) {
      await Directory('$systemRoot/run/systemd/system').create(recursive: true);
    }
    if (wslConf != null) {
      await File(
        '$systemRoot/etc/wsl.conf',
      ).create(recursive: true).then((file) => file.writeAsString(wslConf));
    }
  }

  /// /etc/wsl.conf as it is now.
  String wslConf() => File('$systemRoot/etc/wsl.conf').readAsStringSync();

  /// This machine's system as os-release names it: `ubuntu`, `debian`…
  Future<void> onSystem(String id) => File('$systemRoot/etc/os-release')
      .create(recursive: true)
      .then((file) => file.writeAsString('NAME="$id"\nID=$id\n'));

  /// Stand-ins for the machine the install checks, for the bundles built
  /// from now on, as the server's check finds it: each of [tools], by its
  /// name, with what it turns off, is found when it's in [programs] and
  /// missing when it isn't, the agents' CLI is RUDDR_CLI's, else the one in
  /// the home's `.local/bin`, and missing when that's no program (S267),
  /// your login shell is the stand-in's, or the one
  /// [checkFindsShell] names, and hc's core answers once its `server start`
  /// has run, or from the start when [coreRuns]. The check logs the folder
  /// it runs in to `check-ran-in`.
  ///
  /// On PATH, first, each logging its calls: `curl`, which hands out the
  /// installers of hc, Claude and Codex, each putting its program in
  /// [programs]; `sudo`, which runs only these stand-ins and the system's
  /// `tee`, `mv` and `rm`, and refuses anything else; `apt-get` and `snap`,
  /// which put the package's program there; `wsl.exe`; and the login shell,
  /// which runs what it's given with `sh`. hc's program logs its calls and
  /// its environment. Nothing reaches the owner's machine, packages or
  /// core.
  Future<void> standInMachine(
    Map<String, String> tools, {
    bool coreRuns = false,
  }) async {
    await File('$root/check-tools').writeAsString(
      [
        for (final MapEntry(:key, :value) in tools.entries)
          '$key\t$value\t${Tool.named(key).about ?? ''}\n',
      ].join(),
    );
    if (coreRuns) await File('$root/core-runs').writeAsString('');
    await checkFindsShell('$root/fakes/login-shell');
    await File('$root/build-version').writeAsString(r'''
#!/bin/sh
[ "$1" = --check ] || exit 0
pwd > "$LOGS/check-ran-in"
tab=$(printf '\t')
while IFS="$tab" read -r name off about; do
  if [ -x "$HOME/.local/bin/$name" ]; then
    printf 'found\t%s\t%s\n' "$name" "$HOME/.local/bin/$name"
  else
    printf "missing\t%s\t%s\t%s: there's no %s here.\t%s\n" "$name" "$off" "$off" "$name" "$about"
  fi
done < "$LOGS/check-tools"
cli=${RUDDR_CLI:-$HOME/.local/bin/ruddr}
[ -x "$cli" ] ||
  printf "missing\tcli\t\tAgents can't call Ruddr: there's none at %s.\n" "$cli"
printf 'shell\t%s\n' "$(cat "$LOGS/check-shell")"
if [ -e "$LOGS/core-runs" ]; then state=answers; else state=silent; fi
printf 'core\t%s\t%s\n' "$state" "$XDG_RUNTIME_DIR/herdr-core/default.sock"
''');
    await _script('$root/fakes/programs/any', '#!/bin/sh\nexit 0\n');
    // hc runs in a clean environment, so its logs are named whole.
    await _script(
      '$root/fakes/programs/hc',
      '#!/bin/sh\n'
          "printf '%s\\n' \"\$*\" >> '$root/hc.log'\n"
          'case "\$*" in\n'
          "  'server start')\n"
          "    if [ -e '$root/fail-core-start' ]; then exit 1; fi\n"
          "    env > '$root/hc-env.log'; : > '$root/core-runs' ;;\n"
          'esac\n',
    );
    // Your systemd user manager, as start-core.sh asks it in a clean
    // environment, so its answer is named whole: it answers, unless
    // [noUserManager] says none does.
    await _script(
      '$root/fakes/busctl',
      '#!/bin/sh\n'
          "if [ -e '$root/no-user-manager' ]; then exit 1; fi\n",
    );
    await _script('$root/fakes/curl', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/curl.log"
for url; do :; done
case $url in
  https://releases.herdr.dev/core/install.sh) tool=hc ;;
  https://claude.ai/install.sh) tool=claude ;;
  https://chatgpt.com/codex/install.sh) tool=codex ;;
  *) exit 22 ;;
esac
program=any
if [ "$tool" = hc ]; then program=hc; fi
printf 'mkdir -p "$HOME/.local/bin" && cp "%s" "$HOME/.local/bin/%s"\n' \
  "$LOGS/fakes/programs/$program" "$tool"
''');
    await _script('$root/fakes/sudo', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/sudo.log"
case $(command -v "$1") in
  "$LOGS"/fakes/*) exec "$@" ;;
esac
case $1 in tee | mv | rm) exec "$@" ;; esac
printf 'sudo: %s has no stand-in here\n' "$1" >&2
exit 1
''');
    for (final manager in ['apt-get', 'snap']) {
      await _script('$root/fakes/$manager', '''
#!/bin/sh
printf '%s\\n' "\$*" >> "\$LOGS/$manager.log"
for package; do :; done
mkdir -p "\$HOME/.local/bin" &&
  cp "\$LOGS/fakes/programs/any" "\$HOME/.local/bin/\$package"
''');
    }
    await _script('$root/fakes/wsl.exe', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/wsl.log"
''');
    await loginShell('$root/fakes/login-shell');
  }

  /// Makes the server's check find your login shell at [path], as
  /// settings.yaml or the system names it.
  Future<void> checkFindsShell(String path) =>
      File('$root/check-shell').writeAsString(path);

  /// A login shell at [path] that logs its calls to a file of its own
  /// name ([callsOf]; [loginShellCalls] for the default one), and runs what
  /// it's given with `sh`, the stand-ins first on its PATH, as a profile
  /// puts your own tools there.
  Future<void> loginShell(String path) => _script(
    path,
    '#!/bin/sh\n'
    "printf '%s\\n' \"\$*\" >> '$path.log'\n"
    "PATH='$root/fakes':\"\$PATH\"\n"
    'export PATH\n'
    '[ "\$1" = -l ] && shift\n'
    'exec /bin/sh "\$@"\n',
  );

  /// The calls the login shell at [path], made by [loginShell], logged.
  List<String> callsOf(String path) => _lines('$path.log');

  /// Makes a write through `tee` fail partway: it writes the start of
  /// what it's given, then fails.
  Future<void> failTeePartway() => _script('$root/fakes/tee', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/tee.log"
head -c 6 > "$1"
exit 1
''');

  /// Makes hc's `server start` fail, as a core that can't start makes it.
  Future<void> failCoreStart() =>
      File('$root/fail-core-start').writeAsString('');

  /// Makes your systemd user manager answer none of start-core.sh's asks,
  /// as on a machine where none runs.
  Future<void> noUserManager() =>
      File('$root/no-user-manager').writeAsString('');

  /// Makes your own systemd answer nothing, as in a shell of su's, on a system
  /// that runs systemd itself when [running] says.
  Future<void> noOwnSystemd({required bool running}) async {
    await File('$root/no-own-systemd').writeAsString('');
    if (running) {
      await Directory('$systemRoot/run/systemd/system').create(recursive: true);
    }
  }

  /// Leaves the disk no room as an archive is unpacked: tar warns of a file's
  /// time first, then says so for each file, as GNU's does.
  Future<void> noRoomToUnpack() => _script('$root/fakes/tar', r'''
#!/bin/sh
echo 'tar: ruddr/bundle: time stamp 2031-05-02 10:00:00 is 86400 s in the future' >&2
for each in bundle/bin/main config/production.yaml hooks/cli.sh; do
  echo "tar: ruddr/$each: Cannot write: No space left on device" >&2
done
echo 'tar: Exiting with failure status due to previous errors' >&2
exit 2
''');

  /// Puts the stand-in for [tool] in [programs], as its installer would.
  Future<void> has(String tool) async {
    await putCopy(
      '$root/fakes/programs/${tool == 'hc' ? 'hc' : 'any'}',
      '$programs/$tool',
    );
  }

  List<String> curlCalls() => _lines('$root/curl.log');

  List<String> sudoCalls() => _lines('$root/sudo.log');

  List<String> aptCalls() => _lines('$root/apt-get.log');

  List<String> snapCalls() => _lines('$root/snap.log');

  List<String> wslCalls() => _lines('$root/wsl.log');

  List<String> hcCalls() => _lines('$root/hc.log');

  List<String> loginShellCalls() => callsOf('$root/fakes/login-shell');

  /// The environment hc's `server start` ran with, by name.
  Map<String, String> hcEnvironment() => {
    for (final line in _lines('$root/hc-env.log'))
      if (line.indexOf('=') case final at when at > 0)
        line.substring(0, at): line.substring(at + 1),
  };

  /// The offers an install's [stdout] asked, each with its answer.
  static List<String> offers(String stdout) => [
    for (final line in stdout.split('\n'))
      if (line.contains(' [y/N] ')) line,
  ];

  /// What an install's [stdout] ends with as still lacking: its lines after
  /// "What your PC still lacks:"; none when it says nothing lacks.
  static List<String> lacks(String stdout) {
    final lines = stdout.trimRight().split('\n');
    final at = lines.indexOf('What your PC still lacks:');
    return at < 0 ? const [] : lines.sublist(at + 1);
  }

  void clearCalls() {
    for (final log in ['dart.log', 'systemctl.log', 'loginctl.log']) {
      final file = File('$root/$log');
      if (file.existsSync()) file.deleteSync();
    }
  }

  /// Every file under the service's folder, relative to it, sorted.
  List<String> serviceFiles() => filesIn(serviceDir);

  /// Every file under [folder], relative to it, sorted.
  static List<String> filesIn(String folder) => [
    for (final entity in Directory(folder).listSync(recursive: true))
      if (entity is File) entity.path.substring(folder.length + 1),
  ]..sort();

  /// What `systemd-analyze --user verify` says about the unit, offline: a
  /// scratch runtime folder, so no manager is reachable.
  Future<List<String>> verifyUnit() async {
    final runtime = await Directory('/dev/shm').createTemp('sv.');
    try {
      final result = await Process.run(
        _systemdAnalyze!,
        ['--user', '--man=no', 'verify', unit.path],
        environment: {
          'HOME': '$root/home',
          'PATH': '/usr/bin:/bin',
          'XDG_RUNTIME_DIR': runtime.path,
        },
        includeParentEnvironment: false,
      );
      return [
        for (final line in '${result.stdout}${result.stderr}'.split('\n'))
          if (line.contains('ruddr-server')) line,
      ];
    } finally {
      await runtime.delete(recursive: true);
    }
  }

  Map<String, String> publishedContents() => {
    for (final file in serviceFiles())
      if (!file.contains('.new/') && !file.contains('.old/'))
        file: File('$serviceDir/$file').readAsStringSync(),
  };

  /// Puts in the service's folder what a release from before S316 installed
  /// of Cursor's: its reader, cursor/, and its hooks, hooks/cursor/
  /// (mechanics only).
  Future<void> leaveCursorBehind() async {
    for (final (path, text) in const [
      ('cursor/reader.mjs', '// reads\n'),
      ('hooks/cursor/launch.sh', '#!/bin/sh\nexit 0\n'),
    ]) {
      final file = File('$serviceDir/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
  }

  /// Observes the real filesystem immediately after each rename while the
  /// fake systemctl reports that the old service has not yet been stopped.
  Future<void> observeLiveMoves() async {
    await File('$root/live').writeAsString('running');
    await _script('$root/bin/mv', r'''
#!/bin/sh
/usr/bin/mv "$@" || exit $?
if [ -e "$LOGS/live" ]; then
  for path in bundle/bin/main config/production.yaml migrations/migration_registry.txt hooks/on-permission.sh; do
    if [ ! -f "$SERVICE_DIR/$path" ]; then printf '%s\n' "$path" >> "$LOGS/missing.log"; fi
  done
fi
''');
    await _script('$root/bin/systemctl', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/systemctl.log"
case "$*" in
  *restart*|*stop*|*'disable --now'*) rm -f "$LOGS/live" ;;
esac
''');
  }

  /// Leaves the disk no room as systemd enables the service, once, for the link
  /// it makes: it says so as it does.
  Future<void> noRoomToEnable() async {
    await File('$root/fail-enable').writeAsString('');
    await _script('$root/bin/systemctl', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/systemctl.log"
case "$*" in
  *enable*)
    if [ -e "$LOGS/fail-enable" ]; then
      rm "$LOGS/fail-enable"
      echo 'Failed to enable unit: No space left on device' >&2
      exit 1
    fi
    ;;
esac
''');
  }

  /// Leaves the disk no room as the hooks are swapped, as `mv` says it.
  Future<void> noRoomToSwap() => _script('$root/bin/mv', r'''
#!/bin/sh
case "$*" in
  *'/build.new/hooks '*)
    echo "mv: cannot move 'hooks': No space left on device" >&2
    exit 1
    ;;
esac
exec /usr/bin/mv "$@"
''');

  /// Makes systemd's restart fail once, with [status], as a server that
  /// can't start makes it.
  Future<void> failRestartOnce(int status) async {
    await File('$root/fail-restart').writeAsString('$status');
    await _script('$root/bin/systemctl', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/systemctl.log"
case "$*" in
  *restart*)
    if [ -e "$LOGS/fail-restart" ]; then
      status=$(cat "$LOGS/fail-restart")
      rm "$LOGS/fail-restart"
      exit "$status"
    fi
    ;;
esac
''');
  }

  /// Makes `mv` kill the install that runs it, as a machine going down
  /// would cut it, once it has moved a path ending in [from] to one ending
  /// in [to].
  Future<void> killInstallAfterMove({
    required String from,
    String to = '',
  }) => _script(
    '$root/bin/mv',
    '#!/bin/sh\n'
        '/usr/bin/mv "\$@" || exit \$?\n'
        'case "\$*" in\n'
        '  *"$from "*"$to") kill -KILL "\$PPID" ;;\n'
        'esac\n',
  );

  /// Makes `mv` fail when it moves the staged hooks in.
  Future<void> failHookSwap() => _script('$root/bin/mv', r'''
#!/bin/sh
case "$*" in
  *'/build.new/hooks '*) exit 25 ;;
esac
exec /usr/bin/mv "$@"
''');

  /// Makes `mv` fail when it moves the agents' CLI onto PATH.
  Future<void> failCliMove() => _script('$root/bin/mv', r'''
#!/bin/sh
case "$*" in
  *'/.ruddr.new '*) exit 27 ;;
esac
exec /usr/bin/mv "$@"
''');

  Future<void> failHookCopy() => _script('$root/bin/cp', r'''
#!/bin/sh
case "$*" in
  *'/hooks/.'*) exit 24 ;;
esac
exec /usr/bin/cp "$@"
''');

  static List<String> _lines(String path) {
    final file = File(path);
    if (!file.existsSync()) return const [];
    return file.readAsLinesSync();
  }

  static Future<void> _script(String path, String text) =>
      putExecutable(path, text);
}

/// The reviewer role as Ruddr shipped it until L275: on gpt-6.2-astra at
/// xhigh.
const _reviewerOnAstra =
    '---\nagent: codex\nmodel: gpt-6.2-astra\neffort: xhigh\n---\n'
    'You review the change named below.\n';

/// Your reviewer, edited from the one shipped to run on gpt-6-astra.
const _yourReviewer =
    '---\nagent: codex\nmodel: gpt-6-astra\neffort: xhigh\n---\n'
    'You review the change named below.\n';

/// The reviewer role as the checkout ships it, in `roles/`.
final _shippedReviewer = File('roles/reviewer.md').readAsStringSync();
