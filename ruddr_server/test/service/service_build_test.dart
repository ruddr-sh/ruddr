@Tags(['service'])
@Timeout(Duration(minutes: 5))
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';

import 'package:cryptography/cryptography.dart' show Ed25519;
import 'package:ruddr_client/endpoint_id.dart';
import 'package:ruddr_server/src/pairing/anywhere_endpoint.dart';
import 'package:ruddr_server/src/machine/this_machine.dart';
import 'package:ruddr_server/src/pairing/endpoint_key.dart';

import '../../../ruddr_client/test/support/free_ports.dart';
import '../../../ruddr_client/test/support/server_ports.dart';
import '../hc/support/waits.dart' show until, untilDone;
import '../pairing/support/anywhere_phones.dart'
    show anywhereBound, anywhereEnvironment, signedInWithAnywhere;
import '../support/executables.dart' show writeExecutable;
import '../support/iroh_library.dart';
import '../support/scratch_files.dart' show writeFiles;
import '../support/server_process.dart'
    show noWindows, proxyPortSaid, serverEnvironment, wifiPortSaid;
import 'support/linux_pc.dart' show StandInSystemd;

/// The real `tool/install_service.sh` from this checkout, building the
/// server's bundle for production and installing it into scratch XDG folders
/// with a [StandInSystemd], a fake `loginctl`, and a stand-in for hc, which
/// the install's check finds and starts its core with (S139), where a
/// systemd user manager answers, as a stand-in for busctl on the scratch
/// profile's PATH says to sh, the login shell it names (S232), then the unit's command run as systemd
/// would: `dart test -P service`.
/// It never reaches the owner's systemd, folders, hc or ports, 8740 to 8744
/// (AGENTS.md; [serverPortsNamed]).
void main() {
  group(
    'Given the service installed from this checkout into scratch folders, your login shell sh, as RUDDR_SHELL names it, whose profile there puts a busctl first on its PATH that says your systemd user manager answers, which hc\'s start asks since S232 (5d867ab5),',
    () {
      late Directory root;
      late String serviceDir;
      late Map<String, String> unit;
      late Map<String, String> unitEnvironment;
      late File hc;

      setUpAll(() async {
        root = await Directory.systemTemp.createTemp('service.');
        addTearDown(() => root.delete(recursive: true));
        final bin = await Directory('${root.path}/bin').create();
        // The install waits for its server to answer (S814), so its systemd
        // runs it, in a home of its own with no hc.
        final systemd = await StandInSystemd.create(
          '${root.path}/systemd',
          unit: '${root.path}/config/systemd/user/ruddr-server.service',
          environment: {
            ...serverEnvironment('${root.path}/first', carrying: const {}),
            'RUDDR_SHELL': '/bin/sh',
            'RUDDR_PROXY_PORT': '0',
            ...await anywhereEnvironment()
              ..remove(AnywhereEndpoint.libraryVariable),
          },
        );
        // Lingering, as the install asks, is on already: it turns none on.
        final loginctl = writeExecutable(
          '${bin.path}/loginctl',
          '#!/bin/sh\necho yes\n',
        );
        // hc, as the install's check finds it, logs what it's asked to do,
        // whatever environment it runs in.
        hc = writeExecutable(
          '${bin.path}/hc',
          "#!/bin/sh\nprintf '%s\\n' \"\$*\" >> '${root.path}/hc.log'\n",
        );
        // Your systemd user manager, as hc's start asks it in your login
        // shell, answers: the scratch home's profile, which sh reads as a
        // login shell whatever this machine's own shell is, puts this busctl
        // first.
        writeExecutable('${bin.path}/busctl', '#!/bin/sh\nexit 0\n');
        await Directory('${root.path}/home').create();
        // iroh's library, as this machine built it, where the build looks
        // for it in the scratch home (S479).
        final iroh = File(irohLibraryPath(home: '${root.path}/home'));
        await iroh.parent.create(recursive: true);
        await File(irohLibrary()).copy(iroh.path);
        await File(
          '${root.path}/home/.profile',
        ).writeAsString('PATH="${bin.path}:\$PATH"\nexport PATH\n');
        final installed = await Process.run(
          'tool/install_service.sh',
          [],
          environment: {
            'HOME': '${root.path}/home',
            'PATH': '/usr/local/bin:/usr/bin:/bin',
            'PUB_CACHE':
                Platform.environment['PUB_CACHE'] ??
                '${Platform.environment['HOME']}/.pub-cache',
            'XDG_RUNTIME_DIR': '${root.path}/run',
            'XDG_STATE_HOME': '${root.path}/state',
            'XDG_DATA_HOME': '${root.path}/data',
            'XDG_CONFIG_HOME': '${root.path}/config',
            'SYSTEMCTL': systemd.command,
            'LOGINCTL': loginctl.path,
            'RUDDR_HC': hc.path,
            'RUDDR_SHELL': '/bin/sh',
            'DART': Platform.resolvedExecutable,
          },
          includeParentEnvironment: false,
        );
        if (installed.exitCode != 0) {
          throw StateError(
            'install failed: ${installed.stdout}${installed.stderr}',
          );
        }
        serviceDir = '${root.path}/data/ruddr';
        // The service stopped, and the data and the port of that first start
        // gone, for the start below to be the first.
        await systemd.run(['stop']);
        for (final name in [
          'ruddr.db',
          'ruddr.db-wal',
          'ruddr.db-shm',
          'port',
        ]) {
          final made = File('$serviceDir/$name');
          if (await made.exists()) await made.delete();
        }
        final lines = File(
          '${root.path}/config/systemd/user/ruddr-server.service',
        ).readAsLinesSync();
        unit = {
          for (final line in lines)
            if (line.indexOf('=') case final at
                when at > 0 && !line.startsWith('#'))
              line.substring(0, at): line.substring(at + 1),
        };
        // Each `Environment="NAME=value"`, as systemd gives it the server.
        unitEnvironment = {
          for (final line in lines)
            if (line.startsWith('Environment='))
              ..._pairOf(jsonDecode(line.substring('Environment='.length))),
        };
      });

      test(
        'when the install ran, '
        'then the bundle\'s server, as its check, found hc and its core silent, and hc\'s own command started it.',
        () {
          expect(File('${root.path}/hc.log').readAsLinesSync(), [
            'server start',
          ]);
        },
      );

      group(
        'when the unit\'s command runs with a clean environment, each of its ports a free one,',
        () {
          late int port;
          late int readyz;
          late int exitCode;
          late String output;
          late List<String> files;
          late List<String> listeners;
          late bool hasPasswords;
          late String? portWritten;
          late String latestMigration;

          setUpAll(() async {
            [port] = await freePorts(1);
            final runtime = await Directory('${root.path}/run').create();
            await Process.run('chmod', ['700', runtime.path]);
            final command = unit['ExecStart']!;
            final executable =
                jsonDecode(command.substring(0, command.indexOf('" ') + 1))
                    as String;
            final arguments = command
                .substring(command.indexOf('" ') + 2)
                .split(' ');
            final server = await Process.start(
              executable,
              arguments,
              workingDirectory: unit['WorkingDirectory'],
              environment: {
                ...unitEnvironment,
                'HOME': '${root.path}/home',
                // The tests' wslpath first, so it finds no drive of Windows'
                // (S547; noWindows).
                'PATH': '$noWindows:/usr/local/bin:/usr/bin:/bin',
                'XDG_RUNTIME_DIR': runtime.path,
                'LANG': 'C.UTF-8',
                'HC_SOCKET': '${runtime.path}/no-core.sock',
                ...serverPortsNamed(api: port),
              },
              includeParentEnvironment: false,
            );
            var stopped = false;
            addTearDown(() async {
              if (!stopped) {
                server.kill(ProcessSignal.sigkill);
                await untilDone(server.exitCode, 'the server to end, killed');
              }
            });
            final lines = StringBuffer();
            final done = Future.wait([
              server.stdout.transform(utf8.decoder).forEach(lines.write),
              server.stderr.transform(utf8.decoder).forEach(lines.write),
            ]);
            // Its port's file, which it writes once it serves (S137), says
            // it listens.
            await until(
              () => File('$serviceDir/port').existsSync(),
              within: const Duration(seconds: 60),
              what: 'its port\'s file',
            );
            await until(
              () =>
                  proxyPortSaid('$lines') != null &&
                  wifiPortSaid('$lines') != null,
              what: 'its proxy and its Wi-Fi listener to listen',
            );
            final client = HttpClient()
              ..connectionTimeout = const Duration(seconds: 1);
            addTearDown(() => client.close(force: true));
            final request = await client.get('127.0.0.1', port, '/readyz');
            final response = await request.close();
            await response.drain<void>();
            readyz = response.statusCode;
            client.close(force: true);
            listeners = await _listeningAddresses(server.pid);
            hasPasswords = File(
              '$serviceDir/config/passwords.yaml',
            ).existsSync();
            final portFile = File('$serviceDir/port');
            portWritten = portFile.existsSync()
                ? portFile.readAsStringSync()
                : null;
            latestMigration = File('migrations/migration_registry.txt')
                .readAsLinesSync()
                .where(
                  (line) => line.trim().isNotEmpty && !line.startsWith('#'),
                )
                .last
                .trim();
            files = [
              for (final entity in Directory(serviceDir).listSync())
                entity.path.substring(serviceDir.length + 1),
            ]..sort();
            server.kill(ProcessSignal.sigterm);
            exitCode = await server.exitCode.timeout(
              const Duration(seconds: 30),
            );
            stopped = true;
            await done;
            output = '$lines';
          });

          test('then it answers /readyz on the loopback.', () {
            expect(readyz, 200);
          });

          test('then it applied the migrations at start.', () {
            expect(
              output,
              contains('Applied database migration:\n - $latestMigration'),
            );
          });

          test(
            'then it listens for the API, its proxy and its Wi-Fi listener alone, each on 127.0.0.1.',
            () {
              expect(
                listeners,
                unorderedEquals([
                  '127.0.0.1:$port',
                  '127.0.0.1:${proxyPortSaid(output)}',
                  '127.0.0.1:${wifiPortSaid(output)}',
                ]),
              );
            },
          );

          test('then it starts without a passwords file.', () {
            expect(hasPasswords, isFalse);
            expect(readyz, 200, reason: output);
          });

          test(
            'then it wrote the port it serves on in the service\'s folder, for the agents\' CLI.',
            () {
              expect(portWritten, '$port\n');
            },
          );

          test('then it ran in production mode.', () {
            expect(output, contains('runMode: production'));
          });

          test('then its database is in the service\'s folder.', () {
            expect(
              files,
              containsAll([
                'bundle',
                'ruddr.db',
                'config',
                'hooks',
                'migrations',
              ]),
            );
          });

          test(
            'then SIGTERM stops it cleanly, so Restart=on-failure leaves it stopped.',
            () {
              expect(exitCode, 0, reason: output);
            },
          );

          test(
            'then it says its PowerShell loop can\'t run, as WSL names no folder for Windows\' drive C: (S547).',
            () {
              expect(
                output,
                contains(
                  'machine: the PowerShell loop can\'t run: WSL names no '
                  'folder for Windows\' drive C:, so Windows\' figures '
                  'can\'t be read.',
                ),
              );
            },
            skip: ThisMachine.vmOf(MachineOs.linux) == 'WSL'
                ? false
                : 'not in WSL',
          );

          test('then it writes no loop for PowerShell in its folder.', () {
            expect(files, isNot(contains('machine.ps1')));
          });
        },
      );

      group(
        'when the unit\'s command runs signed in to an account that holds Anywhere, its Wi-Fi listener on a free port, naming no iroh library, Ruddr\'s cloud at a port nothing listens on (S479),',
        () {
          late List<int> carried;
          late String output;
          late String keyId;

          setUpAll(() async {
            carried = await File(
              '$serviceDir/bundle/bin/libirohdart_ffi.so',
            ).readAsBytes();
            final account = Directory('$serviceDir/account');
            addTearDown(() async {
              if (await account.exists()) await account.delete(recursive: true);
            });
            await writeFiles(serviceDir, signedInWithAnywhere());
            final runtime = await Directory('${root.path}/run').create();
            await Process.run('chmod', ['700', runtime.path]);
            final command = unit['ExecStart']!;
            final executable =
                jsonDecode(command.substring(0, command.indexOf('" ') + 1))
                    as String;
            final arguments = command
                .substring(command.indexOf('" ') + 2)
                .split(' ');
            final server = await Process.start(
              executable,
              arguments,
              workingDirectory: unit['WorkingDirectory'],
              environment: {
                ...unitEnvironment,
                ...await anywhereEnvironment()
                  ..remove(AnywhereEndpoint.libraryVariable),
                'HOME': '${root.path}/home',
                // The tests' wslpath first, so it finds no drive of Windows'
                // (S547; noWindows).
                'PATH': '$noWindows:/usr/local/bin:/usr/bin:/bin',
                'XDG_RUNTIME_DIR': runtime.path,
                'LANG': 'C.UTF-8',
                'HC_SOCKET': '${runtime.path}/no-core.sock',
                ...serverPortsNamed(),
              },
              includeParentEnvironment: false,
            );
            var stopped = false;
            addTearDown(() async {
              if (!stopped) {
                server.kill(ProcessSignal.sigkill);
                await server.exitCode.timeout(const Duration(seconds: 30));
              }
            });
            final lines = StringBuffer();
            final done = Future.wait([
              server.stdout.transform(utf8.decoder).forEach(lines.write),
              server.stderr.transform(utf8.decoder).forEach(lines.write),
            ]);
            await until(
              () => '$lines'.contains('anywhere: $anywhereBound'),
              within: const Duration(seconds: 60),
              what: 'its Anywhere endpoint to bind',
            );
            server.kill(ProcessSignal.sigterm);
            await server.exitCode.timeout(const Duration(seconds: 30));
            stopped = true;
            await done.timeout(const Duration(seconds: 30));
            output = '$lines';
            final secret = await File(
              '$serviceDir/${EndpointKey.folderName}/${EndpointKey.fileName}',
            ).readAsBytes();
            final public = await (await Ed25519().newKeyPairFromSeed(
              secret,
            )).extractPublicKey();
            keyId = endpointIdOf(public.bytes);
          });

          test(
            'then the bundle carries iroh\'s library beside its server, as this machine built it.',
            () {
              expect(carried, File(irohLibrary()).readAsBytesSync());
            },
          );

          test(
            'then its server binds Anywhere\'s endpoint as its key\'s EndpointId, with the library beside it.',
            () {
              expect(
                output,
                contains(
                  'anywhere: your phones reach this server through Anywhere '
                  'as $keyId, directly at ',
                ),
              );
            },
          );
        },
      );
    },
  );
}

/// A unit's `NAME=value`, as a map of its one entry.
Map<String, String> _pairOf(Object? pair) {
  final text = pair as String;
  final at = text.indexOf('=');
  return {text.substring(0, at): text.substring(at + 1)};
}

/// Inspect only sockets owned by the child server, including IPv6 listeners.
Future<List<String>> _listeningAddresses(int pid) async {
  final inodes = <String>{};
  await for (final entry in Directory(
    '/proc/$pid/fd',
  ).list(followLinks: false)) {
    if (entry is! Link) continue;
    try {
      final target = await entry.target();
      final match = RegExp(r'^socket:\[(\d+)\]$').firstMatch(target);
      if (match != null) inodes.add(match[1]!);
    } on FileSystemException {
      // A connection can close between listing the fd and reading its link.
    }
  }

  final listeners = <String>[];
  for (final protocol in ['tcp', 'tcp6']) {
    final lines = await File('/proc/$pid/net/$protocol').readAsLines();
    for (final line in lines.skip(1)) {
      final fields = line.trim().split(RegExp(r'\s+'));
      if (fields[3] != '0A' || !inodes.contains(fields[9])) continue;
      final local = fields[1].split(':');
      final hex = local[0];
      final bytes = <int>[];
      for (var word = 0; word < hex.length; word += 8) {
        for (var byte = 6; byte >= 0; byte -= 2) {
          bytes.add(
            int.parse(hex.substring(word + byte, word + byte + 2), radix: 16),
          );
        }
      }
      final address = InternetAddress.fromRawAddress(Uint8List.fromList(bytes));
      listeners.add('${address.address}:${int.parse(local[1], radix: 16)}');
    }
  }
  return listeners;
}
