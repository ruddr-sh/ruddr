import 'dart:io';

import 'package:serverpod/serverpod.dart';

import 'src/agents/agent_service.dart';
import 'src/generated/endpoints.dart';
import 'src/generated/protocol.dart';
import 'src/hc/gateway.dart';
import 'src/hc/socket_path.dart';
import 'src/loopback.dart';
import 'src/services.dart';

/// Builds the server and starts it on the loopback only, then follows hc.
///
/// hc's socket is the one the `hc` CLI would reach: `HC_SOCKET`, else the
/// session's in `XDG_RUNTIME_DIR` (SPEC §7.1). The server never starts a
/// core, and serves while none answers.
///
/// Returns the started [Serverpod], whose API port is `pod.server.port`.
Future<Serverpod> run(List<String> args) async {
  final pod = Serverpod(args, Protocol(), Endpoints());
  final gateway = HcGateway(
    socketPath: hcSocketPath(Platform.environment),
    log: (message) => stderr.writeln('hc: $message'),
  );
  final agents = CommandServices.agents = AgentService(
    gateway: gateway,
    hooksDirectory: '${pod.serverDirectory.path}/hooks',
    withSession: <T>(action) async {
      final session = await pod.createSession(enableLogging: false);
      try {
        return await action(session);
      } finally {
        await session.close();
      }
    },
    log: (message) => stderr.writeln('agents: $message'),
  );
  await onLoopbackOnly(pod.start);
  await agents.start();
  return pod;
}
