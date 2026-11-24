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

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// The screen view's calls on a scratch core of the test's own, Claude
/// played from its kit's recorded terminal at its own dialog, which reads
/// raw keys (S183; test/contract): `dart test -P hc`.
void main() {
  final claude = Player(Kit.named('claude'));
  const dialog = 'terminal/dialog.jsonl';

  /// What Claude's own dialog asks, and its first choice, as it draws them.
  const question = 'Do you want to proceed?';
  const yes = '1. Yes';

  withServerpod(
    'The screen view on a scratch core',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given a Claude agent on a scratch core, played from its recorded terminal, at its own dialog once its hook gave up,',
        () {
          late ScratchCore core;
          late AgentService agents;
          late AgentView agent;

          setUp(() async {
            core = await ScratchCore.start();
            addTearDown(core.stop);
            await claude.onPath(
              core,
              'claude',
              dialog,
              exports: {'RUDDR_APPROVAL_TIMEOUT': '1'},
            );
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
            await until(
              () => agents.agents[agent.id]?.status?.state == AgentState.idle,
            );
            await agents.send(agent.id, claude.pasted(dialog).single);
            await _screenShows(agents, agent.id, question);
          });

          test(
            'when the app reads its screen, '
            'then it gets the choice as text.',
            () async {
              final view = await agents.screen(agent.id);

              expect(view.text, allOf(contains(question), contains(yes)));
            },
          );

          test(
            'when you press Y, a space, Esc, Enter, Up and Ctrl+C, '
            'then the agent read those bytes in order.',
            () async {
              // As Claude's terminal asks keys of hc (the kitty keyboard
              // protocol's, disambiguated): Y with its shift, a space, Esc,
              // Enter, Up, then Ctrl+C.
              const read =
                  '1b5b3132313a38393b3275'
                  '20'
                  '1b5b323775'
                  '0d'
                  '1b5b41'
                  '1b5b39393b3575';
              final from = Player.readsIn(core.home);
              for (final key in ['Y', ' ', 'esc', 'enter', 'up', 'ctrl+c']) {
                await agents.keys(agent.id, key);
              }
              await until(
                () =>
                    _hex(Player.typedIn(core.home, from: from)).length >=
                    read.length,
              );

              expect(_hex(Player.typedIn(core.home, from: from)), read);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Waits until [agentId]'s screen shows [text], for up to 30 s.
Future<void> _screenShows(
  AgentService agents,
  String agentId,
  String text,
) async {
  final deadline = DateTime.now().add(const Duration(seconds: 30));
  while (!(await agents.screen(agentId)).text.contains(text)) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('the screen never showed $text');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}

/// [bytes], as text a byte a character, in hex.
String _hex(String bytes) => [
  for (final byte in bytes.codeUnits) byte.toRadixString(16).padLeft(2, '0'),
].join();
