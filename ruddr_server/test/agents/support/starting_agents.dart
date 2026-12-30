import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';

/// The agents of a server that starts over [chats]' data, which has read none
/// of its chats until its load ([AgentService.load]), and never asks hc.
/// Closed after the test or group that made it.
AgentService startingAgents(ChatWorld chats) {
  final agents = AgentService(
    gateway: HcGateway(
      socketPath: chats.core.socketPath,
      filter: ServerHc.filter,
      requiredFeatures: ServerHc.requiredFeatures,
    ),
    hooksDirectory: '/srv/ruddr/hooks',
    withSession: chats.withSession,
  );
  addTearDown(agents.close);
  return agents;
}
