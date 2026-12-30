@Tags(['hc'])
library;

import 'dart:io';

import 'package:hc_client/testing.dart' show ScratchCore;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../contract/support/player.dart';
import '../hc/support/server_gateway.dart';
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
              gateway: serverGateway(core.socketPath),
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
            await agents.sendToChat(agent.chatId, claude.pasted(dialog).single);
            await _screenShows(agents, agent.id, question);
          });

          test(
            'when the server reads its screen, '
            'then it gets the choice as text.',
            () async {
              final screen = await agents.screen(agent.id);

              expect(screen, allOf(contains(question), contains(yes)));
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
  while (!(await agents.screen(agentId)).contains(text)) {
    if (DateTime.now().isAfter(deadline)) {
      throw StateError('the screen never showed $text');
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
