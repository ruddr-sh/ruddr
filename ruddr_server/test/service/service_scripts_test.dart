import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

/// tool/install_service.sh and tool/remove_service.sh, run on copies in a
/// scratch folder with spaces and a percent sign in its name, with fakes for
/// `dart build cli` and `systemctl`: nothing reaches the owner's systemd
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
          'then it built the server and the agents\' CLI from the checkout into the service\'s folder.',
          () {
            expect(scripts.dartCalls(), [
              '${scripts.source} | build cli --target bin/main.dart --output '
                  '${scripts.serviceDir}/build.new',
              '${scripts.client} | compile exe bin/ruddr.dart -o '
                  '${scripts.serviceDir}/build.new/ruddr',
            ]);
          },
        );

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
# Written by ruddr_server/tool/install_service.sh; tool/remove_service.sh
# removes it.
[Unit]
Description=The app's server, on 127.0.0.1
Documentation=file://${scripts.source.replaceAll('%', '%%25').replaceAll(' ', '%%20')}/README.md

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
          'then the service\'s folder holds the server, its production config and model lists, the migrations and the hooks, and nothing half made.',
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

        test('then the database and the roles are left in its folder.', () {
          expect(removed.exitCode, 0, reason: '${removed.stderr}');
          expect(scripts.serviceFiles(), [
            'roles/coordinator.md',
            'ruddr.db',
          ]);
        });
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
        await scripts.failRoleCopyOnce();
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
          'install_service.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a double quote ("), which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test('then nothing was built, written or started.', () {
        expect(scripts.dartCalls(), isEmpty);
        expect(scripts.systemctlCalls(), isEmpty);
        expect(Directory(scripts.serviceDir).existsSync(), isFalse);
        expect(scripts.unit.existsSync(), isFalse);
      });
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
          'install_service.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a single quote (\'), which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test('then nothing was built, written or started.', () {
        expect(scripts.dartCalls(), isEmpty);
        expect(scripts.systemctlCalls(), isEmpty);
        expect(Directory(scripts.serviceDir).existsSync(), isFalse);
        expect(scripts.unit.existsSync(), isFalse);
      });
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
          'install_service.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a backslash (\\), which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test('then nothing was built, written or started.', () {
        expect(scripts.dartCalls(), isEmpty);
        expect(scripts.systemctlCalls(), isEmpty);
        expect(Directory(scripts.serviceDir).existsSync(), isFalse);
        expect(scripts.unit.existsSync(), isFalse);
      });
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
          'install_service.sh: the service\'s folder, ${scripts.serviceDir}, '
          'holds a control character, which systemd refuses in the path of the '
          'program it runs; nothing changed. Set XDG_DATA_HOME to a folder '
          'without one.\n',
        );
      });

      test('then nothing was built, written or started.', () {
        expect(scripts.dartCalls(), isEmpty);
        expect(scripts.systemctlCalls(), isEmpty);
        expect(Directory(scripts.serviceDir).existsSync(), isFalse);
        expect(scripts.unit.existsSync(), isFalse);
      });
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
                'install_service.sh: copying hooks/ failed; '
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
            'install_service.sh: swapping the new server in failed; '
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
              'install_service.sh: the build failed; the service is as it was.\n',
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
          'install_service.sh: building ruddr failed; '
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
          'install_service.sh: there\'s no ruddr_client beside '
          'ruddr_server to build ruddr from; the service is as it was.\n',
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
                'install_service.sh: putting ruddr in ${scripts.binHome} '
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
    'Given command-server, the service from before the rename, installed with its database, write-ahead log, roles and hooks,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'switch');
        scripts.installBeforeTheRename();
      });

      group('when the service is installed,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then the script succeeds.', () {
          expect((installed.exitCode, installed.stderr), (0, ''));
        });

        test(
          'then it stopped command-server before the swap and removed it before starting ruddr-server.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user stop command-server.service',
              '--user disable command-server.service',
              '--user daemon-reload',
              '--user enable ruddr-server.service',
              '--user restart ruddr-server.service',
            ]);
          },
        );

        test('then command-server\'s unit is gone.', () {
          expect(scripts.formerUnit.existsSync(), isFalse);
        });

        test(
          'then its database, with its write-ahead log and index, is the service\'s, as ruddr.db.',
          () {
            expect(
              {
                for (final name in ['ruddr.db', 'ruddr.db-wal', 'ruddr.db-shm'])
                  name: File('${scripts.serviceDir}/$name').readAsStringSync(),
              },
              {
                'ruddr.db': 'chats',
                'ruddr.db-wal': 'log',
                'ruddr.db-shm': 'index',
              },
            );
          },
        );

        test('then its roles are the service\'s.', () {
          expect(
            File(
              '${scripts.serviceDir}/roles/coordinator.md',
            ).readAsStringSync(),
            'a role',
          );
        });

        test(
          'then its folder holds only its hooks\' path, a link to the service\'s hooks, for the agents it launched.',
          () {
            expect(
              Link('${scripts.formerDir}/hooks').targetSync(),
              '${scripts.serviceDir}/hooks',
            );
            expect(scripts.formerContents(), {
              'hooks/claude-settings.json': '{"hooks": {}}\n',
              'hooks/on-permission.sh': '#!/bin/sh\nexit 0\n',
            });
          },
        );

        test('then it says the database moved.', () {
          expect(
            installed.stdout,
            endsWith(
              'ruddr-server runs; its database is ${scripts.serviceDir}/ruddr.db\n'
              'It is ${scripts.formerDir}/command.db, from before the rename, moved here.\n',
            ),
          );
        });
      });
    },
  );

  group(
    'Given command-server, from before the rename, installed, and an install whose swap will fail at the hooks,',
    () {
      late _Scripts scripts;
      late Map<String, String> before;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-switch');
        scripts.installBeforeTheRename();
        before = scripts.formerContents();
        await scripts.failHookSwap();
      });

      group('when the service is installed,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then it fails, saying the service is as it was.', () {
          expect(installed.exitCode, 1);
          expect(
            installed.stderr,
            'install_service.sh: swapping the new server in failed; '
            'the service is as it was.\n',
          );
        });

        test(
          'then command-server\'s database, roles, hooks and build are back in its folder.',
          () {
            expect(scripts.formerContents(), before);
            expect(
              FileSystemEntity.isLinkSync('${scripts.formerDir}/hooks'),
              isFalse,
            );
          },
        );

        test('then it stopped command-server and started it again.', () {
          expect(scripts.systemctlCalls(), [
            '--user stop command-server.service',
            '--user restart command-server.service',
          ]);
        });

        test('then command-server\'s unit stays.', () {
          expect(scripts.formerUnit.existsSync(), isTrue);
        });
      });
    },
  );

  group(
    'Given command-server, from before the rename, installed, and an install whose swap will fail as it puts the link to the new hooks in command-server\'s folder,',
    () {
      late _Scripts scripts;
      late Map<String, String> before;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'failed-link');
        scripts.installBeforeTheRename();
        before = scripts.formerContents();
        await scripts.failHooksLink();
      });

      group('when the service is installed,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then it fails, saying the service is as it was.', () {
          expect(installed.exitCode, 1);
          expect(
            installed.stderr,
            'install_service.sh: swapping the new server in failed; '
            'the service is as it was.\n',
          );
        });

        test(
          'then command-server\'s database, roles, hooks and build are back in its folder, its hooks a folder again.',
          () {
            expect(scripts.formerContents(), before);
            expect(
              FileSystemEntity.isLinkSync('${scripts.formerDir}/hooks'),
              isFalse,
            );
          },
        );

        test('then it stopped command-server and started it again.', () {
          expect(scripts.systemctlCalls(), [
            '--user stop command-server.service',
            '--user restart command-server.service',
          ]);
        });
      });
    },
  );

  group(
    'Given the service installed over command-server, and a command.db the folder from before the rename got back,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'switched');
        scripts.installBeforeTheRename();
        await scripts.run('install_service.sh');
        File('${scripts.formerDir}/command.db').writeAsStringSync('older');
      });

      group('when the service is installed again,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then each database stays where it is.', () {
          expect(
            [
              File('${scripts.serviceDir}/ruddr.db').readAsStringSync(),
              File('${scripts.formerDir}/command.db').readAsStringSync(),
            ],
            ['chats', 'older'],
          );
        });

        test('then it says the database from before the rename stays.', () {
          expect(
            installed.stdout,
            endsWith(
              '${scripts.formerDir}/command.db, from before the rename, '
              'stays there: this service already had its own.\n',
            ),
          );
        });
      });
    },
  );

  group(
    'Given the service installed over command-server, from before the rename,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'switched-removal');
        scripts.installBeforeTheRename();
        await scripts.run('install_service.sh');
        scripts.clearCalls();
      });

      group('when the service is removed,', () {
        late ProcessResult removed;

        setUpAll(() async {
          removed = await scripts.run('remove_service.sh');
        });

        test(
          'then only the database and roles are left in the service\'s folder.',
          () {
            expect(removed.exitCode, 0, reason: '${removed.stderr}');
            expect(scripts.serviceFiles(), [
              'roles/coordinator.md',
              'ruddr.db',
              'ruddr.db-shm',
              'ruddr.db-wal',
            ]);
          },
        );

        test(
          'then the folder from before the rename is left empty, its hooks\' link gone.',
          () {
            expect(Directory(scripts.formerDir).listSync(), isEmpty);
          },
        );
      });
    },
  );

  group(
    'Given command-server, from before the rename, installed where ruddr-server never was,',
    () {
      late _Scripts scripts;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'former-removal');
        scripts.installBeforeTheRename();
      });

      group('when the service is removed,', () {
        late ProcessResult removed;

        setUpAll(() async {
          removed = await scripts.run('remove_service.sh');
        });

        test(
          'then it stopped and disabled command-server and reloaded systemd.',
          () {
            expect(scripts.systemctlCalls(), [
              '--user disable --now command-server.service',
              '--user daemon-reload',
            ]);
          },
        );

        test('then only its database and roles are left in its folder.', () {
          expect(scripts.formerContents().keys, [
            'command.db',
            'command.db-shm',
            'command.db-wal',
            'roles/coordinator.md',
          ]);
        });

        test('then it says where that database stays.', () {
          expect(
            removed.stdout,
            'ruddr-server is removed\n'
            'The database from before the rename stays at '
            '${scripts.formerDir}/command.db\n',
          );
        });
      });
    },
  );

  group(
    'Given the former service and an install interrupted while linking its agents\' hooks,',
    () {
      late _Scripts scripts;
      late int interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-former-hooks');
        scripts.installBeforeTheRename();
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
/usr/bin/mv "$@" || exit $?
case "$2" in
  */command/hooks.old) kill -TERM "$PPID" ;;
esac
''');
        interrupted = (await scripts.run('install_service.sh')).exitCode;
        await File('${scripts.root}/bin/mv').delete();
      });

      group('when the installation is retried,', () {
        late ProcessResult installed;
        late bool formerHookExists;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
          formerHookExists = File(
            '${scripts.formerDir}/hooks/on-permission.sh',
          ).existsSync();
        });

        test('then the retry succeeds after the interruption.', () {
          expect(interrupted, isNot(0));
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
        });

        test('then the old agents still reach their hook.', () {
          expect(formerHookExists, isTrue);
        });
      });
    },
  );

  group(
    'Given the former service and an install interrupted as it made the link to the new hooks, before it set the old ones aside,',
    () {
      late _Scripts scripts;
      late int interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-former-link');
        scripts.installBeforeTheRename();
        await _Scripts._script('${scripts.root}/bin/ln', r'''
#!/bin/sh
/usr/bin/ln "$@" || exit $?
case "$3" in
  */command/hooks.new) kill -TERM "$PPID" ;;
esac
''');
        interrupted = (await scripts.run('install_service.sh')).exitCode;
        await File('${scripts.root}/bin/ln').delete();
      });

      group('when the installation is retried,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then the retry succeeds after the interruption.', () {
          expect(interrupted, isNot(0));
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
        });

        test(
          'then the former folder\'s hooks are a link to the service\'s, and nothing else is left there.',
          () {
            expect(
              Link('${scripts.formerDir}/hooks').targetSync(),
              '${scripts.serviceDir}/hooks',
            );
            expect(scripts.formerContents(), {
              'hooks/claude-settings.json': '{"hooks": {}}\n',
              'hooks/on-permission.sh': '#!/bin/sh\nexit 0\n',
            });
          },
        );
      });
    },
  );

  group(
    'Given the service installed over the former one, and a reinstall interrupted after it set the installed hooks aside,',
    () {
      late _Scripts scripts;
      late int interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-hooks-swap');
        scripts.installBeforeTheRename();
        await scripts.run('install_service.sh');
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
/usr/bin/mv "$@" || exit $?
case "$2" in
  */ruddr/build.old/hooks) kill -TERM "$PPID" ;;
esac
''');
        interrupted = (await scripts.run('install_service.sh')).exitCode;
        await File('${scripts.root}/bin/mv').delete();
      });

      group('when the next install\'s build fails,', () {
        late ProcessResult installed;
        late List<bool> hooksThere;

        setUpAll(() async {
          await File('${scripts.root}/fail-build').writeAsString('fail');
          installed = await scripts.run('install_service.sh');
          hooksThere = [
            File('${scripts.formerDir}/hooks/on-permission.sh').existsSync(),
            File('${scripts.serviceDir}/hooks/on-permission.sh').existsSync(),
          ];
        });

        test(
          'then it fails after the interruption, saying the build failed.',
          () {
            expect(interrupted, isNot(0));
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'install_service.sh: the build failed; the service is as it was.\n',
              ),
            );
          },
        );

        test(
          'then the old agents and the service\'s own still reach their hooks.',
          () {
            expect(hooksThere, [true, true]);
          },
        );
      });
    },
  );

  group(
    'Given the former service and an install interrupted after it moved the first of the database\'s files,',
    () {
      late _Scripts scripts;
      late int interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-database');
        scripts.installBeforeTheRename();
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
/usr/bin/mv "$@" || exit $?
case "$2" in
  */ruddr/ruddr.db*) kill -TERM "$PPID" ;;
esac
''');
        interrupted = (await scripts.run('install_service.sh')).exitCode;
        await File('${scripts.root}/bin/mv').delete();
      });

      group('when the installation is retried,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then the retry succeeds after the interruption.', () {
          expect(interrupted, isNot(0));
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
        });

        test(
          'then the service\'s database is the former one, with its write-ahead log and index.',
          () {
            expect(
              {
                for (final name in ['ruddr.db', 'ruddr.db-wal', 'ruddr.db-shm'])
                  name: File('${scripts.serviceDir}/$name').existsSync()
                      ? File('${scripts.serviceDir}/$name').readAsStringSync()
                      : null,
              },
              {
                'ruddr.db': 'chats',
                'ruddr.db-wal': 'log',
                'ruddr.db-shm': 'index',
              },
            );
          },
        );

        test('then none of the database is left in the former folder.', () {
          expect(
            [
              for (final path in scripts.formerContents().keys)
                if (path.startsWith('command.db')) path,
            ],
            isEmpty,
          );
        });
      });
    },
  );

  group(
    'Given the former service and an install interrupted after it moved the first of the database\'s files, and a build that will fail,',
    () {
      late _Scripts scripts;
      late int interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(
          root,
          'interrupted-database-failed-build',
        );
        scripts.installBeforeTheRename();
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
/usr/bin/mv "$@" || exit $?
case "$2" in
  */ruddr/ruddr.db*) kill -TERM "$PPID" ;;
esac
''');
        interrupted = (await scripts.run('install_service.sh')).exitCode;
        await File('${scripts.root}/bin/mv').delete();
        await File('${scripts.root}/fail-build').writeAsString('fail');
      });

      group('when the installation is retried,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test(
          'then it fails after the interruption, saying the build failed.',
          () {
            expect(interrupted, isNot(0));
            expect(
              (installed.exitCode, installed.stderr),
              (
                1,
                'install_service.sh: the build failed; the service is as it was.\n',
              ),
            );
          },
        );

        test(
          'then the former folder holds the whole database again, and the service none of it.',
          () {
            expect(
              [
                for (final name in [
                  'command/command.db',
                  'command/command.db-wal',
                  'command/command.db-shm',
                  'ruddr/ruddr.db',
                  'ruddr/ruddr.db-wal',
                  'ruddr/ruddr.db-shm',
                ])
                  File(
                        '${scripts.root}/${scripts.dataFolder}/$name',
                      ).existsSync()
                      ? File(
                          '${scripts.root}/${scripts.dataFolder}/$name',
                        ).readAsStringSync()
                      : null,
              ],
              ['chats', 'log', 'index', null, null, null],
            );
          },
        );
      });
    },
  );

  group(
    'Given the former service and an install whose swap fails at the hooks and is interrupted as it moves the database back, after the first of its files,',
    () {
      late _Scripts scripts;
      late int interrupted;

      setUpAll(() async {
        scripts = await _Scripts.create(root, 'interrupted-rollback');
        scripts.installBeforeTheRename();
        await _Scripts._script('${scripts.root}/bin/mv', r'''
#!/bin/sh
case "$*" in
  *'/build.new/hooks '*) exit 25 ;;
esac
/usr/bin/mv "$@" || exit $?
case "$2" in
  */command/command.db*) kill -TERM "$PPID" ;;
esac
''');
        interrupted = (await scripts.run('install_service.sh')).exitCode;
        await File('${scripts.root}/bin/mv').delete();
      });

      group('when the installation is retried,', () {
        late ProcessResult installed;

        setUpAll(() async {
          installed = await scripts.run('install_service.sh');
        });

        test('then the retry succeeds after the interruption.', () {
          expect(interrupted, isNot(0));
          expect(installed.exitCode, 0, reason: '${installed.stderr}');
        });

        test(
          'then the service\'s database is the former one, with its write-ahead log and index.',
          () {
            expect(
              {
                for (final name in ['ruddr.db', 'ruddr.db-wal', 'ruddr.db-shm'])
                  name: File('${scripts.serviceDir}/$name').existsSync()
                      ? File('${scripts.serviceDir}/$name').readAsStringSync()
                      : null,
              },
              {
                'ruddr.db': 'chats',
                'ruddr.db-wal': 'log',
                'ruddr.db-shm': 'index',
              },
            );
          },
        );
      });
    },
  );
}

final String? _systemdAnalyze = [
  '/usr/bin/systemd-analyze',
  '/bin/systemd-analyze',
].where((path) => File(path).existsSync()).firstOrNull;

/// A copy of the scripts in a checkout of their own, with fake `dart` and
/// `systemctl` commands that log their calls, and scratch XDG folders.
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
    for (final script in ['install_service.sh', 'remove_service.sh']) {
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

  /// The folder of the service from before the rename to Ruddr.
  String get formerDir => '$root/$dataFolder/command';

  File get formerUnit =>
      File('$root/config home/systemd/user/command-server.service');

  /// What the installer from before the rename left: command-server's unit,
  /// and its folder with its build, hooks and roles, and its database as a
  /// running server leaves it, with its write-ahead log and index.
  void installBeforeTheRename() {
    for (final (path, text) in [
      ('bundle/bin/main', 'former server'),
      ('config/production.yaml', 'former config'),
      ('migrations/migration_registry.txt', 'former migrations'),
      ('hooks/on-permission.sh', 'former hook'),
      ('roles/coordinator.md', 'a role'),
      ('command.db', 'chats'),
      ('command.db-wal', 'log'),
      ('command.db-shm', 'index'),
    ]) {
      File('$formerDir/$path')
        ..createSync(recursive: true)
        ..writeAsStringSync(text);
    }
    formerUnit
      ..createSync(recursive: true)
      ..writeAsStringSync('[Unit]\n');
  }

  /// Every file under the former service's folder, through links, relative
  /// to it, sorted, with its contents.
  Map<String, String> formerContents() => {
    for (final entity in Directory(
      formerDir,
    ).listSync(recursive: true)..sort((a, b) => a.path.compareTo(b.path)))
      if (entity is File)
        entity.path.substring(formerDir.length + 1): entity.readAsStringSync(),
  };

  /// Runs [script] from the checkout, as the owner would, in a clean
  /// environment, with XDG_DATA_HOME naming [dataFolder] unless
  /// [withDataHome] is false.
  Future<ProcessResult> run(String script, {bool withDataHome = true}) =>
      Process.run(
        '$source/tool/$script',
        [],
        environment: {
          'HOME': '$root/home',
          'PATH': '$root/bin:/usr/bin:/bin',
          if (withDataHome) 'XDG_DATA_HOME': '$root/$dataFolder',
          'XDG_CONFIG_HOME': '$root/config home',
          'DART': '$root/bin/dart',
          // What the fake runs a script with, as `dart run` (S90's bake).
          'REAL_DART': Platform.resolvedExecutable,
          'SYSTEMCTL': '$root/bin/systemctl',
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

  void clearCalls() {
    for (final log in ['dart.log', 'systemctl.log']) {
      final file = File('$root/$log');
      if (file.existsSync()) file.deleteSync();
    }
  }

  /// Every file under the service's folder, relative to it, sorted.
  List<String> serviceFiles() => [
    for (final entity in Directory(serviceDir).listSync(recursive: true))
      if (entity is File) entity.path.substring(serviceDir.length + 1),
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

  /// Makes `mv` fail when it moves the staged hooks in.
  Future<void> failHookSwap() => _script('$root/bin/mv', r'''
#!/bin/sh
case "$*" in
  *'/build.new/hooks '*) exit 25 ;;
esac
exec /usr/bin/mv "$@"
''');

  /// Makes `mv` fail when it puts the link to the new hooks in the folder
  /// from before the rename, once that folder's hooks moved aside.
  Future<void> failHooksLink() => _script('$root/bin/mv', r'''
#!/bin/sh
case "$*" in
  *'/hooks.new '*) exit 26 ;;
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

  Future<void> failRoleCopyOnce() async {
    await File('$root/fail-role-copy').writeAsString('fail');
    await _script('$root/bin/cp', r'''
#!/bin/sh
case "$2" in
  */roles/*.md)
    if [ -e "$LOGS/fail-role-copy" ]; then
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
