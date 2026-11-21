import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// tool/build_bundle.sh, tool/install.sh and tool/uninstall.sh (S138), and
/// tool/install_service.sh and tool/remove_service.sh, the developer's way
/// through them, run on copies in a scratch folder with spaces and a percent
/// sign in its name, with fakes for `dart build cli`, `systemctl` and
/// `loginctl`: nothing reaches the owner's systemd, data folder or login
/// (AGENTS.md).
void main() {
  late Directory root;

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
ExecStart="${scripts.serviceDir.replaceAll('%', '%%')}/bundle/bin/main" --mode production --apply-migrations
Environment="RUDDR_DART=${scripts.root.replaceAll('%', '%%')}/bin/dart"
Environment="XDG_DATA_HOME=${scripts.root.replaceAll('%', '%%')}/${scripts.dataFolder}"
Restart=on-failure
RestartSec=2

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
          'then it turned lingering on for you, so the service runs with no session open.',
          () {
            expect(scripts.loginctlCalls(), [
              'show-user $_user --property=Linger --value',
              'enable-linger $_user',
            ]);
          },
        );

        test(
          'then the service\'s folder holds the server, its production config and model lists, the migrations, the hooks and its uninstall.sh, and nothing half made.',
          () {
            expect(scripts.serviceFiles(), [
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/models.yaml',
              'config/production.yaml',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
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
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/changes.json',
              'config/models.yaml',
              'config/production.yaml',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
              'uninstall.sh',
            ]);
          },
        );

        test(
          'then the server\'s config holds its build, A1\'s commit it was installed at, and S1\'s entry alone, with its commit and time.',
          () {
            expect(
              jsonDecode(
                File(
                  '${scripts.serviceDir}/config/changes.json',
                ).readAsStringSync(),
              ),
              {
                'build': app,
                'changes': [
                  {
                    'file': '20261112100000-S1.md',
                    'unit': 'S1',
                    'type': 'feat',
                    'text': 'Adds the S1 call.',
                    'commit': server,
                    'at': '2026-11-12T10:00:00.000Z',
                    'only': null,
                  },
                ],
              },
            );
          },
        );
      });
    },
  );

  group('Given an installed service whose server made its database,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'two');
      await scripts.run('install_service.sh');
      File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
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
    });
  });

  group('Given an installed service whose server made its database,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'three');
      await scripts.run('install_service.sh');
      File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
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

      test('then it says where the database stays.', () {
        expect(
          removed.stdout,
          'ruddr-server is removed; its database stays at '
          '${scripts.serviceDir}/ruddr.db\n',
        );
      });

      test('then the agents\' CLI is gone from ~/.local/bin.', () {
        expect(scripts.binFiles(), isEmpty);
      });
    });
  });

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
    'Given an install whose new role copy failed after writing part of it,',
    () {
      late _Scripts scripts;
      late ProcessResult first;
      const role = '---\nagent: claude\n---\nReview the requested change.\n';

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'partial-role');
        scripts.shipRole('reviewer', role);
        await scripts.failRoleCopyOnce(name: 'reviewer');
        first = await scripts.run('install_service.sh');
      });

      group('when installation is retried after copying recovers,', () {
        late ProcessResult retried;
        late String installed;

        setUpAll(() async {
          retried = await scripts.run('install_service.sh');
          installed = await File(
            '${scripts.serviceDir}/roles/reviewer.md',
          ).readAsString();
        });

        test('then the retry installs the whole missing role.', () {
          expect(retried.exitCode, 0, reason: '${retried.stderr}');
          expect(installed, role);
        });

        test('then the first attempt reported the failed role copy.', () {
          expect(first.stderr, contains('copying the roles'));
        });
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
        await File('${scripts.root}/build-version').writeAsString('new binary');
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
        await File('${scripts.root}/build-version').writeAsString('new binary');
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
            'install.sh: swapping the new server in failed; '
            'the service is as it was.\n',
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

        test('then it fails, saying the service is as it was.', () {
          expect(
            (installed.exitCode, installed.stderr),
            (
              1,
              'install.sh: swapping the new server in failed; '
                  'the service is as it was.\n',
            ),
          );
        });

        test(
          'then the service\'s folder holds nothing, and there\'s no unit.',
          () {
            expect(files, isEmpty);
            expect(scripts.unit.existsSync(), isFalse);
          },
        );

        test('then it started nothing.', () {
          expect(scripts.systemctlCalls(), isEmpty);
        });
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
        await File('${scripts.root}/build-version').writeAsString('old binary');
        await File('${scripts.root}/cli-version').writeAsString('old cli');
        await scripts.run('install_service.sh');
        published = scripts.publishedContents();
        scripts.clearCalls();
        await File('${scripts.root}/build-version').writeAsString('new binary');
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
          'then it fails with systemd\'s status, saying the service is as it was.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                31,
                'install.sh: starting the new server failed; '
                    'the service is as it was.\n',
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
          'then it reloaded the old unit and started the old server again.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user stop ruddr-server.service',
              '--user daemon-reload',
              '--user enable ruddr-server.service',
              '--user restart ruddr-server.service',
              '--user daemon-reload',
              '--user restart ruddr-server.service',
            ]);
          },
        );
      });
    },
  );

  group(
    'Given an installed service whose unit\'s copy into build.old/ will fail after writing part of it,',
    () {
      late _Scripts scripts;
      late String unit;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'partial-unit-copy');
        await scripts.run('install_service.sh');
        unit = scripts.unit.readAsStringSync();
        await _Scripts._script('${scripts.root}/bin/cp', r'''
#!/bin/sh
case "$3" in
  */build.old/ruddr-server.service*)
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
              'install.sh: swapping the new server in failed; '
                  'the service is as it was.\n',
            ),
          );
        });

        test('then its unit is whole, as it was.', () {
          expect(after, unit);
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
          'then it fails, saying the service is stopped with the old config in build.old/.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'install.sh: swapping the new server in failed, and putting '
                    'back what ran failed: the service is stopped, and what '
                    'it can\'t put back is in ${scripts.serviceDir}/build.old. '
                    'Run the install again to put it back.\n',
              ),
            );
            expect(setAside, ['config/models.yaml', 'config/production.yaml']);
          },
        );

        test('then it starts nothing once it has stopped the service.', () {
          expect(scripts.systemctlCalls(), [
            '--user stop ruddr-server.service',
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
          'then it fails with systemd\'s status, saying the service is as it was.',
          () {
            expect(
              (installed.exitCode, installed.stderr),
              (
                31,
                'install.sh: starting the new server failed; '
                    'the service is as it was.\n',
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
        await File('${scripts.root}/build-version').writeAsString('old binary');
        await scripts.run('install_service.sh');
        published = scripts.publishedContents();
        await File('${scripts.root}/build-version').writeAsString('new binary');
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
          'then it started the old server again, which the cut install had stopped.',
          () {
            expect(scripts.systemctlCalls(), [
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
      await File('${scripts.root}/build-version').writeAsString('new binary');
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
          'then the folder holds the server, the agents\' CLI, its config, migrations, hooks, roles and team.yaml, and install.sh and uninstall.sh.',
          () {
            expect(_Scripts.filesIn(folder), [
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/models.yaml',
              'config/production.yaml',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'install.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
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
          'then the service\'s folder holds the bundle\'s server, config, migrations, hooks and role, its uninstall.sh and the record of the role as shipped, and nothing it unpacked.',
          () {
            expect(scripts.serviceFiles(), [
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
              'config/models.yaml',
              'config/production.yaml',
              'hooks/claude-settings.json',
              'hooks/on-permission.sh',
              'migrations/20261107054943678/migration.sql',
              'migrations/migration_registry.txt',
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
    'Given a service installed from a bundle that ships coordinator 1 and reviewer 1, then an install of coordinator 2 and reviewer 2 whose copy of the reviewer failed, and a bundle that ships coordinator 3 and reviewer 3,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'roles-half-updated');
        scripts.shipRole('coordinator', 'coordinator 1');
        scripts.shipRole('reviewer', 'reviewer 1');
        await scripts.run('install_service.sh');
        scripts.shipRole('coordinator', 'coordinator 2');
        scripts.shipRole('reviewer', 'reviewer 2');
        await scripts.failRoleCopyOnce(name: 'reviewer');
        await scripts.run('install_service.sh');
        await File('${scripts.root}/bin/cp').delete();
        scripts.shipRole('coordinator', 'coordinator 3');
        scripts.shipRole('reviewer', 'reviewer 3');
      });

      group('when that bundle is installed,', () {
        late ProcessResult installed;
        late List<String> roles;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          roles = [
            for (final name in ['coordinator', 'reviewer'])
              File('${scripts.serviceDir}/roles/$name.md').readAsStringSync(),
          ];
        });

        test(
          'then both are coordinator 3 and reviewer 3, as you edited neither.',
          () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(roles, ['coordinator 3', 'reviewer 3']);
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle that ships coordinator 1, then an install of coordinator 2 whose writing of roles.shipped failed, and a bundle that ships coordinator 3,',
    () {
      late _Scripts scripts;
      late ProcessResult failed;
      late String afterFailed;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'roles-record-failed');
        scripts.shipRole('coordinator', 'coordinator 1');
        await scripts.run('install_service.sh');
        scripts.shipRole('coordinator', 'coordinator 2');
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
case "$2" in
  */roles.shipped.new) exit 28 ;;
esac
exec /usr/bin/mv "$@"
''');
        failed = await scripts.run('install_service.sh');
        afterFailed = File(
          '${scripts.serviceDir}/roles/coordinator.md',
        ).readAsStringSync();
        await File('${scripts.root}/bin/mv').delete();
        scripts.shipRole('coordinator', 'coordinator 3');
      });

      group('when that bundle is installed,', () {
        late ProcessResult installed;
        late String coordinator;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          coordinator = File(
            '${scripts.serviceDir}/roles/coordinator.md',
          ).readAsStringSync();
        });

        test(
          'then the install of coordinator 2 before it had said its roles failed, and left coordinator 1, as its record came first.',
          () {
            expect(
              (failed.exitCode, failed.stderr, afterFailed),
              (
                0,
                'install.sh: copying the roles into '
                    '${scripts.serviceDir}/roles failed; the server runs '
                    'without the missing ones. Run the install again to '
                    'copy them.\n',
                'coordinator 1',
              ),
            );
          },
        );

        test(
          'then the coordinator is coordinator 3, as you never edited it.',
          () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(coordinator, 'coordinator 3');
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle that ships coordinator 1, then an install of coordinator 2 killed once it moved coordinator 2 in, and a bundle that ships coordinator 3,',
    () {
      late _Scripts scripts;
      late ProcessResult cut;
      late String afterCut;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'roles-cut-short');
        scripts.shipRole('coordinator', 'coordinator 1');
        await scripts.run('install_service.sh');
        scripts.shipRole('coordinator', 'coordinator 2');
        await scripts.killInstallAfterMove(
          from: '/roles/.coordinator.md.part',
          to: '/roles/coordinator.md',
        );
        cut = await scripts.run('install_service.sh');
        afterCut = File(
          '${scripts.serviceDir}/roles/coordinator.md',
        ).readAsStringSync();
        await File('${scripts.root}/bin/mv').delete();
        scripts.shipRole('coordinator', 'coordinator 3');
      });

      group('when that bundle is installed,', () {
        late ProcessResult installed;
        late String coordinator;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          coordinator = File(
            '${scripts.serviceDir}/roles/coordinator.md',
          ).readAsStringSync();
        });

        test(
          'then the install of coordinator 2 before it had been cut short, with coordinator 2 in place.',
          () {
            expect(cut.exitCode, isNot(0));
            expect(afterCut, 'coordinator 2');
          },
        );

        test(
          'then the coordinator is coordinator 3, as you never edited it.',
          () {
            expect(installed.exitCode, 0, reason: '${installed.stderr}');
            expect(coordinator, 'coordinator 3');
          },
        );
      });
    },
  );

  group(
    'Given a service installed from a bundle that ships coordinator 1, then an install of coordinator 2 during which you write "your coordinator" over it just after the install reads coordinator 2 for its record, and a bundle that ships coordinator 3,',
    () {
      late _Scripts scripts;
      late ProcessResult edited;
      late String afterEdit;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'roles-edited-meanwhile');
        scripts.shipRole('coordinator', 'coordinator 1');
        await scripts.run('install_service.sh');
        scripts.shipRole('coordinator', 'coordinator 2');
        // Your write comes once the install has hashed coordinator 2 where
        // it's installed, as its record reads it.
        await _Scripts._script('${scripts.root}/bin/sha256sum', r'''
#!/bin/sh
value=$(cat)
printf '%s' "$value" | /usr/bin/sha256sum
role=$SERVICE_DIR/roles/coordinator.md
if [ "$value" = 'coordinator 2' ] && [ "$(cat "$role")" = 'coordinator 2' ] &&
  [ ! -e "$LOGS/edited" ]; then
  printf '%s' 'your coordinator' > "$role.yours"
  /usr/bin/mv "$role.yours" "$role"
  : > "$LOGS/edited"
fi
''');
        edited = await scripts.run('install_service.sh');
        afterEdit = File(
          '${scripts.serviceDir}/roles/coordinator.md',
        ).readAsStringSync();
        await File('${scripts.root}/bin/sha256sum').delete();
        scripts.shipRole('coordinator', 'coordinator 3');
      });

      group('when that bundle is installed,', () {
        late ProcessResult installed;
        late String coordinator;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          coordinator = File(
            '${scripts.serviceDir}/roles/coordinator.md',
          ).readAsStringSync();
        });

        test(
          'then the install of coordinator 2 before it had ended with your write in place.',
          () {
            expect(edited.exitCode, 0, reason: '${edited.stderr}');
            expect(afterEdit, 'your coordinator');
          },
        );

        test('then your coordinator stays as you wrote it.', () {
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
          expect(coordinator, 'your coordinator');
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
    'Given a service installed from a bundle that is gone since, and a database its server made,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'bundle gone');
        final bundle = '${scripts.root}/bundle';
        await scripts.buildBundle(bundle);
        await scripts.install(bundle);
        await Directory(bundle).delete(recursive: true);
        File('${scripts.serviceDir}/ruddr.db').writeAsStringSync('chats');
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
          'then only the database is left in the service\'s folder, the uninstall.sh gone too.',
          () {
            expect(scripts.serviceFiles(), ['ruddr.db']);
          },
        );

        test('then the agents\' CLI is gone from ~/.local/bin.', () {
          expect(scripts.binFiles(), isEmpty);
        });
      });
    },
  );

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
      'then it succeeds, saying the service runs only while you\'re logged in, and how to keep it running.',
      () async {
        final installed = await scripts.run('install_service.sh');

        expect(
          (installed.exitCode, installed.stderr),
          (
            0,
            'install.sh: turning lingering on for $_user failed, so '
                'ruddr-server runs only while you\'re logged in. Run loginctl '
                'enable-linger $_user to keep it running.\n',
          ),
        );
      },
    );
  });
}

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
      '$root/bin',
      '$root/$dataFolder',
      '$root/config home',
      '$root/run',
    ]) {
      await Directory(folder).create(recursive: true);
    }
    for (final script in [
      'build_bundle.sh',
      'install.sh',
      'uninstall.sh',
      'install_service.sh',
      'remove_service.sh',
    ]) {
      await File('tool/$script').copy('$source/tool/$script');
      await Process.run('chmod', ['755', '$source/tool/$script']);
    }
    await File(
      'config/production.yaml',
    ).copy('$source/config/production.yaml');
    await File('config/models.yaml').copy('$source/config/models.yaml');
    await File('$source/config/development.yaml').writeAsString('dev\n');
    await File(
      '$source/migrations/20261107054943678/migration.sql',
    ).writeAsString('-- a migration\n');
    await File(
      '$source/migrations/migration_registry.txt',
    ).writeAsString('20261107054943678\n');
    await File(
      '$source/hooks/claude-settings.json',
    ).writeAsString('{"hooks": {}}\n');
    await File(
      '$source/hooks/on-permission.sh',
    ).writeAsString('#!/bin/sh\nexit 0\n');
    await Process.run('chmod', ['755', '$source/hooks/on-permission.sh']);
    await _script('$root/bin/dart', r'''
#!/bin/sh
printf '%s | %s\n' "$PWD" "$*" >> "$LOGS/dart.log"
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
printf '#!/bin/sh\nexit 0\n' > "$out/bundle/bin/main"
chmod 755 "$out/bundle/bin/main"
: > "$out/bundle/lib/libsqlite3.so"
if [ -e "$LOGS/build-version" ]; then cat "$LOGS/build-version" > "$out/bundle/bin/main"; fi
if [ -e "$LOGS/fail-build" ]; then exit 23; fi
''');
    await _script('$root/bin/systemctl', r'''
#!/bin/sh
printf '%s\n' "$*" >> "$LOGS/systemctl.log"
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

  /// Builds the checkout's bundle into [out], a folder or a `.tar.gz`, with
  /// the checkout's tool/build_bundle.sh.
  Future<ProcessResult> buildBundle(String out) =>
      runAt('$source/tool/build_bundle.sh', arguments: [out]);

  /// Installs the bundle at [bundle], a folder or a `.tar.gz`, with the
  /// checkout's tool/install.sh, from a shell with no Dart, as on a machine
  /// that has only the bundle.
  Future<ProcessResult> install(String bundle) => runAt(
    '$source/tool/install.sh',
    arguments: [bundle],
    withDart: false,
  );

  /// Runs [executable] with [arguments] in a clean environment, with
  /// XDG_DATA_HOME naming [dataFolder] unless [withDataHome] is false, and
  /// the fake Dart and the fake commands on PATH unless [withDart] is false,
  /// when only the fakes for systemd and logins are named.
  Future<ProcessResult> runAt(
    String executable, {
    List<String> arguments = const [],
    bool withDataHome = true,
    bool withDart = true,
    String? workingDirectory,
  }) => Process.run(
    executable,
    arguments,
    workingDirectory: workingDirectory,
    environment: {
      'HOME': '$root/home',
      'PATH': withDart ? '$root/bin:/usr/bin:/bin' : '/usr/bin:/bin',
      if (withDataHome) 'XDG_DATA_HOME': '$root/$dataFolder',
      'XDG_CONFIG_HOME': '$root/config home',
      if (withDart) 'DART': '$root/bin/dart',
      // What the fake runs a script with, as `dart run` (S90's bake).
      if (withDart) 'REAL_DART': Platform.resolvedExecutable,
      'SYSTEMCTL': '$root/bin/systemctl',
      'LOGINCTL': '$root/bin/loginctl',
      'LOGS': root,
      'SERVICE_DIR': serviceDir,
    },
    includeParentEnvironment: false,
  );

  /// The checkout's root, where ruddr_server and ruddr_client are.
  String get checkout => '$root/check out %1';

  /// Makes the checkout a git repository of its own, as a clone is, with
  /// the repository's changelog tool (tool/changelog.dart) and an empty
  /// changelog.d, all in a first commit.
  Future<void> makeRepository() async {
    final tool = await Directory('$checkout/tool').create();
    await File('../tool/changelog.dart').copy('${tool.path}/changelog.dart');
    await File('$checkout/changelog.d/README.md')
        .create(recursive: true)
        .then((file) => file.writeAsString('# Changelog.d\n'));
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
    final result = await Process.run(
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

  List<String> systemctlCalls() => _lines('$root/systemctl.log');

  List<String> loginctlCalls() => _lines('$root/loginctl.log');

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

  /// Makes the next copy of the role [name] into the service fail, once,
  /// after writing part of it.
  Future<void> failRoleCopyOnce({required String name}) async {
    await File('$root/fail-role-copy').writeAsString('$name.md');
    await _script('$root/bin/cp', r'''
#!/bin/sh
case "$2" in
  */roles/*.md)
    if [ -e "$LOGS/fail-role-copy" ] &&
      [ "${2##*/}" = "$(cat "$LOGS/fail-role-copy")" ]; then
      printf '%s' 'partial role' > "$3"
      rm "$LOGS/fail-role-copy"
      exit 24
    fi
    ;;
esac
exec /usr/bin/cp "$@"
''');
  }

  static List<String> _lines(String path) {
    final file = File(path);
    if (!file.existsSync()) return const [];
    return file.readAsLinesSync();
  }

  static Future<void> _script(String path, String text) async {
    await File(path).writeAsString(text);
    await Process.run('chmod', ['755', path]);
  }
}
