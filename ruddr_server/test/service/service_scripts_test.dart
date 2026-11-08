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
          'then it built the server from the checkout into the service\'s folder.',
          () {
            expect(scripts.dartCalls(), [
              '${scripts.source} | build cli --target bin/main.dart --output '
                  '${scripts.serviceDir}/build.new',
            ]);
          },
        );

        test('then it wrote the unit, its paths escaped for systemd.', () {
          expect(scripts.unit.readAsStringSync(), '''
# Written by command_server/tool/install_service.sh; tool/remove_service.sh
# removes it.
[Unit]
Description=The app's server, on 127.0.0.1:8740
Documentation=file://${scripts.source.replaceAll('%', '%%25').replaceAll(' ', '%%20')}/README.md

[Service]
Type=simple
WorkingDirectory=${scripts.serviceDir.replaceAll('%', '%%')}
ExecStart="${scripts.serviceDir.replaceAll('%', '%%')}/bundle/bin/main" --mode production --apply-migrations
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
              '--user enable command-server.service',
              '--user restart command-server.service',
            ]);
          },
        );

        test(
          'then the service\'s folder holds the server, its production config, the migrations and the hooks, and nothing half made.',
          () {
            expect(scripts.serviceFiles(), [
              'bundle/bin/main',
              'bundle/lib/libsqlite3.so',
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

  group('Given an installed service whose server made its database,', () {
    late _Scripts scripts;

    setUpAll(() async {
      scripts = await _Scripts.create(root, 'two');
      await scripts.run('install_service.sh');
      File('${scripts.serviceDir}/command.db').writeAsStringSync('chats');
    });

    group('when the service is installed again,', () {
      setUpAll(() async {
        await scripts.run('install_service.sh');
      });

      test('then the database stays as it was.', () {
        expect(
          File('${scripts.serviceDir}/command.db').readAsStringSync(),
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
      File('${scripts.serviceDir}/command.db').writeAsStringSync('chats');
      scripts.clearCalls();
    });

    group('when the service is removed,', () {
      late ProcessResult removed;

      setUpAll(() async {
        removed = await scripts.run('remove_service.sh');
      });

      test('then it stopped and disabled the unit and reloaded systemd.', () {
        expect(scripts.systemctlCalls(), [
          '--user disable --now command-server.service',
          '--user daemon-reload',
        ]);
      });

      test('then the unit is gone.', () {
        expect(scripts.unit.existsSync(), isFalse);
      });

      test('then only the database is left in the service\'s folder.', () {
        expect(scripts.serviceFiles(), ['command.db']);
      });

      test('then it says where the database stays.', () {
        expect(
          removed.stdout,
          'command-server is removed; its database stays at '
          '${scripts.serviceDir}/command.db\n',
        );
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
        File('${scripts.serviceDir}/command.db').writeAsStringSync('chats');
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
          expect(scripts.serviceFiles(), ['command.db']);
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
            '--user stop command-server.service',
            '--user daemon-reload',
            '--user enable command-server.service',
            '--user restart command-server.service',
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
        File('${scripts.serviceDir}/command.db').writeAsStringSync('chats');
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
        File('${scripts.serviceDir}/command.db').writeAsStringSync('chats');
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
            '--user stop command-server.service',
            '--user restart command-server.service',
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
        File('${scripts.serviceDir}/command.db').writeAsStringSync('chats');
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
            expect(afterRemoval, ['command.db']);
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
    final source = '$root/check out %1/command_server';
    final scripts = _Scripts._(root, source, dataFolder);
    for (final folder in [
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

  /// The checkout's command_server folder.
  final String source;

  String get serviceDir => '$root/$dataFolder/command';

  File get unit =>
      File('$root/config home/systemd/user/command-server.service');

  /// Runs [script] from the checkout, as the owner would, in a clean
  /// environment.
  Future<ProcessResult> run(String script) => Process.run(
    '$source/tool/$script',
    [],
    environment: {
      'HOME': '$root/home',
      'PATH': '$root/bin:/usr/bin:/bin',
      'XDG_DATA_HOME': '$root/$dataFolder',
      'XDG_CONFIG_HOME': '$root/config home',
      'DART': '$root/bin/dart',
      'SYSTEMCTL': '$root/bin/systemctl',
      'LOGS': root,
      'SERVICE_DIR': serviceDir,
    },
    includeParentEnvironment: false,
  );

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
          if (line.contains('command-server')) line,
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

  static Future<void> _script(String path, String text) async {
    await File(path).writeAsString(text);
    await Process.run('chmod', ['755', path]);
  }
}
