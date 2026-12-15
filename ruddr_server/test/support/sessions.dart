import 'package:ruddr_server/src/agents/agent_service.dart' show AgentService;
import 'package:ruddr_server/src/pairing/pairing.dart' show Pairing;

import '../integration/test_tools/serverpod_test_tools.dart';

/// [sessionBuilder]'s calls as your paired app makes them (S446; SPEC §15):
/// every call to the server takes a token, and Serverpod's dispatch checks
/// it before the method runs. Its token is a paired app's, app 1's, its
/// scope the owner's ([Pairing.owner]).
TestSessionBuilder asOwner(TestSessionBuilder sessionBuilder) =>
    sessionBuilder.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('1', {
        Pairing.owner,
      }),
    );

/// [sessionBuilder]'s calls as an agent's `ruddr` makes them (S446): its
/// own token as each call's bearer, its scope an agent's
/// ([AgentService.agentScope]). Each of an agent's calls checks the token
/// it passes as well, as it did before.
TestSessionBuilder asAgent(TestSessionBuilder sessionBuilder) =>
    sessionBuilder.copyWith(
      authentication: AuthenticationOverride.authenticationInfo('chat:1', {
        AgentService.agentScope,
      }),
    );
