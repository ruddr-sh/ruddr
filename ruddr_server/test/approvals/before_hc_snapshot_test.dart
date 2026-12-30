import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// A server knows its agents and their approvals from hc's snapshot (SPEC
/// §9.1): before the first one reaches it, as right after a restart, a call
/// on an agent or an answer is unavailable, which the app tries again,
/// never an agent it lacks or a request that's gone.
void main() {
  withServerpod(
    'Calls before hc\'s first snapshot',
    (sessionBuilder, _) {
      group(
        'Given a restarted server awaiting hc\'s first snapshot of a Claude approval,',
        () {
          late AgentView agent;
          late String request;
          late AgentService agents;
          late ApprovalService approvals;

          setUpAll(() async {
            final earlier = await ApprovalWorld.start(sessionBuilder);
            agent = await earlier.launch();
            earlier.block(agent.id, turn: 1);
            request = await earlier.ask(agent.id, what: 'printf held');
            await earlier.stop();
            earlier.core.holdSubscribeReply = true;
            agents = AgentService(
              gateway: HcGateway(
                socketPath: earlier.core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
              ),
              hooksDirectory: '/srv/ruddr/hooks',
              withSession: <T>(action) => action(sessionBuilder.build()),
            );
            addTearDown(agents.close);
            approvals = ApprovalService(agents: agents);
            addTearDown(approvals.close);
            approvals.start();
            await agents.start();
          });

          test(
            'when the app sends to the agent, '
            'then the send fails as unavailable.',
            () async {
              final sent = await _outcome(
                agents.sendToChat(agent.chatId, 'Go on.'),
              );

              expect(sent, _unavailable);
            },
          );

          test(
            'when the server reads the agent\'s screen, '
            'then the read fails as unavailable.',
            () async {
              final screen = await _outcome(agents.screen(agent.id));

              expect(screen, _unavailable);
            },
          );

          test(
            'when the app answers the request, '
            'then the answer fails as unavailable.',
            () async {
              final answer = await _outcome(
                approvals.answer(request, allow: true),
              );

              expect(answer, _unavailable);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

final _unavailable = isA<AgentException>().having(
  (e) => e.kind,
  'kind',
  AgentErrorKind.unavailable,
);

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object?> action) async {
  try {
    return (await action) ?? 'nothing';
  } on Object catch (error) {
    return error;
  }
}
