@Tags(['hc'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// The screen view's calls on a scratch core of the test's own, with a fake
/// Claude that shows a choice and reads raw keys: `dart test -P hc`.
void main() {
  withServerpod(
    'The screen view on a scratch core',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given a Claude agent on a scratch core whose screen shows a choice and reads raw keys,',
        () {
          late ScratchCore core;
          late AgentService agents;
          late AgentView agent;
          const choice = 'Pick one:\n  1. Yes\n  2. No';

          setUp(() async {
            core = await ScratchCore.start();
            addTearDown(core.stop);
            await _installFakeClaude(core, screen: choice, bytesToRead: 8);
            agents = AgentService(
              gateway: HcGateway(
                socketPath: core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
                minBackoff: const Duration(milliseconds: 50),
                maxBackoff: const Duration(milliseconds: 500),
              ),
              hooksDirectory: '${Directory.current.path}/hooks',
              withSession: <T>(action) => action(sessionBuilder.build()),
            );
            await agents.start();
            addTearDown(agents.close);
            await until(() => agents.gateway.connected);
            agent = await agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: core.home),
            );
            await _waitFor(
              () => agents.agents[agent.id]?.status?.state == AgentState.idle,
            );
          });

          test(
            'when the app reads its screen, '
            'then it gets the choice as text.',
            () async {
              // The choice may still be on its way to hc's screen.
              final deadline = DateTime.now().add(const Duration(seconds: 30));
              var view = await agents.screen(agent.id);
              while (!view.text.contains(choice) &&
                  DateTime.now().isBefore(deadline)) {
                await Future<void>.delayed(const Duration(milliseconds: 50));
                view = await agents.screen(agent.id);
              }

              expect(view.text, contains(choice));
            },
          );

          test(
            'when you press Y, a space, Esc, Enter, Up and Ctrl+C, '
            'then the agent read those bytes in order.',
            () async {
              for (final key in ['Y', ' ', 'esc', 'enter', 'up', 'ctrl+c']) {
                await agents.keys(agent.id, key);
              }
              final file = File('${core.home}/keys.hex');
              await _waitFor(
                () => file.existsSync() && file.readAsStringSync().isNotEmpty,
              );
              final read = file.readAsStringSync().trim();

              expect(read, '59201b0d1b5b4103');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Waits until [condition] holds, for up to 30 s.
Future<void> _waitFor(bool Function() condition) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!condition()) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('the condition never held');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

/// A stand-in for `claude` on [core]'s login shell's PATH: it reports
/// `idle`, shows [screen], then reads [bytesToRead] raw bytes and keeps them
/// as hex in `$HOME/keys.hex`.
Future<void> _installFakeClaude(
  ScratchCore core, {
  required String screen,
  required int bytesToRead,
}) async {
  final bin = await Directory('${core.home}/bin').create();
  await File('${core.home}/screen.txt').writeAsString(
    '${screen.replaceAll('\n', '\r\n')}\r\n',
  );
  await File('${core.home}/.profile').writeAsString(
    'PATH="\$HOME/bin:${File(core.hcBinary).parent.path}:\$PATH"\n',
  );
  final claude = File('${bin.path}/claude');
  await claude.writeAsString(
    r'''
#!/bin/sh
stty raw -echo
printf '\033]7501;state=idle\007'
cat "$HOME/screen.txt"
dd bs=1 count=@BYTES@ 2>/dev/null | od -An -tx1 | tr -d ' \n' > "$HOME/keys.hex"
stty sane
sleep 300
'''
        .replaceAll('@BYTES@', '$bytesToRead'),
  );
  await Process.run('chmod', ['+x', claude.path]);
}
