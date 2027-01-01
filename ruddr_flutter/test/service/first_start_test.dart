@Tags(['service'])
@Timeout(Duration(minutes: 10))
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/token_keep.dart';
import 'package:ruddr_flutter/src/model/change.dart' show ServerChanges;
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/shell/carried_server.dart';
import 'package:ruddr_flutter/src/shell/here_keys.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';

import '../../../ruddr_client/test/support/server_ports.dart';
import '../support/carried_build.dart';
import '../support/iroh.dart' show until;
import '../support/local_servers.dart';
import '../support/wsl.dart' show ServerNotUpYet;

// The Linux app's first start (S282; platform.md, *The app sets up its own
// server at its first start*), from this checkout to a server that answers:
// the server staged by tool/stage_server.sh, carried by the Release build
// as tool/carry_server.cmake installs it, read by the app's start, and set
// up by its startup through LinuxServerSetup, which runs the install.sh it
// carries, in a scratch home whose settings.yaml names free ports:
// `flutter test --tags service --run-skipped`. The app's own backend, started
// beside it with no token kept, pairs itself with that server once it
// answers, by the key the server wrote in the scratch home's data folder
// (S956), as a first start does, and asks it what it runs.
//
// The install, and the server it starts, run as you in a mount namespace of
// their own where Windows' drive, /mnt/c, is an empty folder, so the
// installed server, in production, finds no Windows to back up into and
// starts no Windows program; with a scratch environment, never this one's.
// systemd is a stand-in that runs the unit's command as systemd would and
// stops it by its pid. hc is missing, so nothing starts a core. It never
// reaches the owner's systemd, folders, backups, hc or ports 8740 to 8744
// (AGENTS.md).

void main() {
  group(
    "Given the Linux app's Release build, carrying the server staged from this checkout, a scratch home whose data folder's settings.yaml names a free port, no service, and no server found as its window started,",
    skip: _withoutNamespaces(),
    () {
      late String root;
      late int port;
      late CarriedServer carried;
      late LinuxServerSetup setup;

      setUpAll(() async {
        root = (await Directory.systemTemp.createTemp('first-start.')).path;
        addTearDown(() => Directory(root).delete(recursive: true));
        addTearDown(() => _stopServer(root));
        reachLoopback();
        port = (await freePorts(1)).single;
        await File('$root/data/ruddr/settings.yaml').create(recursive: true);
        File(
          '$root/data/ruddr/settings.yaml',
        ).writeAsStringSync(serverPortSettings(api: port));
        final staged = await Process.run(
          'tool/stage_server.sh',
          const [],
          environment: {'STAGE_DIR': '$root/app/server'},
        );
        if (staged.exitCode != 0) {
          throw StateError('staging failed: ${staged.stdout}${staged.stderr}');
        }
        await installBuild(
          app: '$root/app',
          bundle: '$root/bundle',
          config: 'Release',
        );
        carried =
            await carriedServerOf('$root/bundle/ruddr', TargetPlatform.linux) ??
            (throw StateError('the build carries no server'));
        await _runnable('$root/bin/systemctl', _systemctl(root));
        await _runnable('$root/bin/loginctl', _loginctl);
        await _runnable('$root/bin/sh', _shell(root));
        await Directory('$root/empty').create();
        await Directory('$root/run').create();
        await Process.run('chmod', ['700', '$root/run']);
        setup = LinuxServerSetup(
          carried.folder!,
          shell: '$root/bin/sh',
          systemctl: '$root/bin/systemctl',
        );
      });

      group("when the app's window starts, as its first start does,", () {
        late Startup ended;
        late String systemctl;
        late AppPairing stands;
        late ServerChanges changes;
        late bool installed;
        late String head;
        late int number;

        setUpAll(() async {
          final container = ProviderContainer(
            overrides: [
              backendProvider.overrideWithValue(ServerNotUpYet()),
              serverFoundAtStartProvider.overrideWithValue(false),
              carriedServerProvider.overrideWithValue(carried),
              serverSetupProvider.overrideWithValue(setup),
            ],
          );
          addTearDown(container.dispose);
          final app = ServerBackend.at(Uri.parse('http://localhost:$port/'));
          addTearDown(app.end);
          await app.startPairing(
            keep: MemoryTokens(),
            platform: TargetPlatform.linux,
            phone: false,
            hereKeys: hereKeysHere({'XDG_DATA_HOME': '$root/data'}),
          );
          final setUp = Completer<Startup>();
          container.listen<Startup>(startupProvider, (_, state) {
            final done =
                state is StartupSetupFailed ||
                (state is StartupOnItsWay && state.step == StartStep.server);
            if (done && !setUp.isCompleted) setUp.complete(state);
          }, fireImmediately: true);
          ended = await setUp.future.timeout(const Duration(minutes: 3));
          if (ended case StartupSetupFailed(:final why)) {
            throw StateError('the set-up failed: $why');
          }
          systemctl = File('$root/state/systemctl.log').readAsStringSync();
          try {
            await _listening('$root/data/ruddr');
          } on TimeoutException {
            throw StateError(
              'no server on $port: '
              '${File('$root/state/server.log').readAsStringSync()}',
            );
          }
          await until(
            () => app.pairing.value != AppPairing.unknown,
            what: 'the server to say where the app stands',
          );
          stands = app.pairing.value;
          // None of its calls goes out till it's paired (S446).
          changes = await app.serverChanges().timeout(
            const Duration(minutes: 1),
            onTimeout: () => throw StateError(
              'the server gave none of its changes in a minute: '
              'the app stands ${app.pairing.value.name}',
            ),
          );
          installed = await setup.installed();
          head = '${(await Process.run('git', ['rev-parse', 'HEAD'])).stdout}'
              .trim();
          number =
              int.parse(
                '${(await Process.run('git', ['rev-list', '--count', 'HEAD'])).stdout}'
                    .trim(),
              ) +
              int.parse(File('../tool/build_offset').readAsStringSync().trim());
        });

        test(
          'then the start set the server up, and waits for it to start, as Starting the server… says.',
          () {
            expect(
              ended,
              isA<StartupOnItsWay>().having(
                (state) => state.step,
                'step',
                StartStep.server,
              ),
            );
          },
        );

        test('then the app stands paired with that server.', () {
          expect(stands, AppPairing.paired);
        });

        test(
          "then the server answers on the port settings.yaml names, with the build the app carries, this checkout's, and its number.",
          () {
            expect(
              [
                changes.build,
                changes.buildNumber,
                carried.build,
                carried.buildNumber,
              ],
              [head, number, head, number],
            );
          },
        );

        test(
          'then systemd was asked for the unit, told of it, enabled it and started it, once.',
          () {
            expect(
              systemctl,
              [
                '--user cat ruddr-server.service',
                '--user daemon-reload',
                '--user enable ruddr-server.service',
                '--user restart ruddr-server.service',
                '',
              ].join('\n'),
            );
          },
        );

        test(
          "then systemd has the server's unit, so the next start sets up none.",
          () {
            expect(installed, isTrue);
          },
        );
      });
    },
  );
}

/// Who runs the tests, whom the install runs as in its namespace too.
final String _uid = '${Process.runSync('id', ['-u']).stdout}'.trim();
final String _gid = '${Process.runSync('id', ['-g']).stdout}'.trim();

/// Why the group can't run: this machine gives a process no mount
/// namespace of its own, to hide Windows' drive from the install in, with
/// its own user in it; null when it does.
String? _withoutNamespaces() {
  try {
    final probe = Process.runSync('unshare', [
      '-rm',
      'unshare',
      '-U',
      '--map-user=$_uid',
      '--map-group=$_gid',
      'true',
    ]);
    return probe.exitCode == 0 ? null : 'no mount namespace of its own here';
  } on ProcessException {
    return 'no unshare here';
  }
}

/// Writes [text] at [path], its folder made, and makes it runnable.
Future<void> _runnable(String path, String text) async {
  await File(path).parent.create(recursive: true);
  await File(path).writeAsString(text);
  await Process.run('chmod', ['755', path]);
}

/// Waits until the server in [dataFolder] writes its port there, which it
/// does once it listens on it; throws [TimeoutException] when it hasn't in
/// 2 minutes.
Future<void> _listening(String dataFolder) async {
  final port = '$dataFolder/port';
  final written = Directory(dataFolder).watch().firstWhere(
    (event) =>
        event.path == port ||
        (event is FileSystemMoveEvent && event.destination == port),
  );
  if (File(port).existsSync()) {
    written.ignore();
    return;
  }
  await written.timeout(const Duration(minutes: 2));
}

/// Stops the server the stand-in started, by its pid, if it runs, and
/// waits for it to end.
Future<void> _stopServer(String root) async {
  final pidFile = File('$root/state/server.pid');
  if (!pidFile.existsSync()) return;
  final pid = int.tryParse(pidFile.readAsStringSync().trim());
  if (pid == null) return;
  Process.killPid(pid, ProcessSignal.sigterm);
  final ended = await Process.run('timeout', [
    '60',
    'tail',
    '--pid=$pid',
    '-f',
    '/dev/null',
  ]);
  if (ended.exitCode != 0) Process.killPid(pid, ProcessSignal.sigkill);
}

/// The shell install.sh runs in, as the app runs it: a scratch environment
/// in [root], as you, in a mount namespace where Windows' drive is an empty
/// folder.
String _shell(String root) =>
    '''#!/bin/sh
exec env -i HOME='$root/home' PATH=/usr/local/bin:/usr/bin:/bin \\
  XDG_DATA_HOME='$root/data' XDG_CONFIG_HOME='$root/config' \\
  XDG_STATE_HOME='$root/state' XDG_CACHE_HOME='$root/cache' \\
  XDG_RUNTIME_DIR='$root/run' HC_SOCKET='$root/run/no-core.sock' \\
  SYSTEMCTL='$root/bin/systemctl' LOGINCTL='$root/bin/loginctl' \\
  unshare -rm sh -c 'mount --bind "\$1" /mnt/c && shift && exec unshare -U --map-user=$_uid --map-group=$_gid "\$@"' \\
  sh '$root/empty' sh "\$@"
''';

/// systemctl --user, for the scratch install in [root], logging each call
/// in its state/systemctl.log. `cat` prints the unit, as systemd's does,
/// and fails with none. `restart` stops the server it started, by its pid,
/// and runs the unit's command as systemd does, in its folder, in the
/// background, its pid in state/server.pid; `stop` stops it. `show`, asked
/// while the install waits for the server, is no call to log, and says
/// nothing of it; nor is `show-environment`, by which the install asks
/// whether your systemd answers before it changes anything: it does. The
/// rest change nothing.
String _systemctl(String root) =>
    '''#!/bin/sh
unit='$root/config/systemd/user/ruddr-server.service'
state='$root/state'
'''
    r'''mkdir -p "$state"
case "$2" in show | show-environment) exit 0 ;; esac
printf '%s\n' "$*" >> "$state/systemctl.log"
stop() {
  [ -f "$state/server.pid" ] || return 0
  pid=$(cat "$state/server.pid")
  kill "$pid" 2> /dev/null || :
  tail --pid="$pid" -f /dev/null
  rm -f "$state/server.pid"
}
case "$2" in
  cat) [ -f "$unit" ] && cat "$unit" ;;
  stop) stop ;;
  restart)
    stop
    exec_start=$(sed -n 's/^ExecStart=//p' "$unit")
    program=$(printf '%s' "$exec_start" | sed 's/^"\([^"]*\)".*$/\1/')
    arguments=$(printf '%s' "$exec_start" | sed 's/^"[^"]*" *//')
    folder=$(sed -n 's/^WorkingDirectory=//p' "$unit")
    (
      cd "$folder" &&
        exec "$program" $arguments > "$state/server.log" 2>&1 < /dev/null
    ) &
    printf '%s\n' "$!" > "$state/server.pid"
    ;;
esac
''';

/// loginctl for a scratch install: lingering is on already, and nothing
/// changes.
const _loginctl = '#!/bin/sh\n[ "\$1" = show-user ] && echo yes\nexit 0\n';
