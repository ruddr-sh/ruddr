@Tags(['hc'])
library;

import 'dart:async';
import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/machine/core_start.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/core_starts.dart';

/// The server's start of hc's core on macOS (S277; platform.md, What every
/// machine needs: "It starts hc as well"): hc gives its core a launchd job
/// of its own, and the server finds its socket with no runtime folder, as
/// launchd sets none. On a Mac, a scratch home, a session of its own and a
/// clean environment, its core stopped after: `dart test -P hc`, with
/// `HC_BIN` naming an hc where none is on PATH. Never your core.
void main() {
  group(
    'Given a Mac, hc\'s core silent for a scratch session in a scratch home, and the server\'s environment naming that home and no runtime or state folder,',
    () {
      late Map<String, String> environment;
      late CoreStart start;

      setUpAll(() async {
        // Short, as a socket's path is at most 103 bytes on macOS.
        final root = await Directory('/tmp').createTemp('s277.');
        environment = {
          'HOME': '${root.path}/h',
          'PATH': '/usr/bin:/bin',
          'HC_SESSION': 's277',
        };
        await Directory(environment['HOME']!).create();
        addTearDown(() async {
          await _stopCore(environment);
          await root.delete(recursive: true);
        });
        start = CoreStart(
          script: shippedStart,
          hc: ScratchCore.binary,
          shell: '/bin/zsh',
          environment: environment,
        );
      });

      group('when the shipped start is asked to start hc\'s core,', () {
        late String? socket;
        late bool answers;

        setUpAll(() async {
          await start.start();
          socket = start.socket;
          answers = await coreAnswers(socket!);
        });

        test(
          'then a core answers on the session\'s socket in the home\'s .local/state.',
          () {
            expect(
              [socket, answers],
              [
                '${environment['HOME']}/.local/state/herdr-core/s277/s277.sock',
                true,
              ],
            );
          },
        );
      });
    },
    testOn: 'mac-os',
    skip: ScratchCore.binary == null ? 'no hc here' : false,
  );
}

/// Stops the core that answers for [environment]'s session, with hc's own
/// stop, then by its pid if it still runs 10 s on; none when none answers,
/// as asking hc of a silent one starts one.
Future<void> _stopCore(Map<String, String> environment) async {
  final socket = CoreStart(
    script: shippedStart,
    hc: ScratchCore.binary,
    shell: null,
    environment: environment,
  ).socket;
  if (socket == null || !await coreAnswers(socket)) return;
  Future<String> hc(List<String> arguments) async =>
      '${(await Process.run(
        ScratchCore.binary!,
        arguments,
        environment: environment,
        includeParentEnvironment: false,
      )).stdout}';
  final pid = int.tryParse(
    RegExp(
          r'"pid":(\d+)',
        ).firstMatch(await hc(['server', 'status', '--json']))?[1] ??
        '',
  );
  await hc(['server', 'stop', '--json']);
  if (pid == null) return;
  try {
    await until(
      () => Process.runSync('/bin/kill', ['-0', '$pid']).exitCode != 0,
      within: const Duration(seconds: 10),
      what: 'the scratch core to end',
    );
  } on TimeoutException {
    Process.killPid(pid, ProcessSignal.sigkill);
  }
}
