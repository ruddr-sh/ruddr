import 'dart:io';

import 'package:serverpod/serverpod.dart';

import 'src/agents/agent_service.dart';
import 'src/agents/outside_sessions.dart';
import 'src/approvals/approval_service.dart';
import 'src/chats/chat_list.dart';
import 'src/chats/chat_streams.dart';
import 'src/chats/history_expiry.dart';
import 'src/former_migrations.dart';
import 'src/generated/endpoints.dart';
import 'src/generated/protocol.dart';
import 'src/hc/gateway.dart';
import 'src/hc/socket_path.dart';
import 'src/loopback.dart';
import 'src/roles/roles.dart';
import 'src/services.dart';
import 'src/team/team_service.dart';
import 'src/transcripts/transcript_service.dart';

/// Builds the server and starts it on the loopback only, then follows hc.
///
/// hc's socket is the one the `hc` CLI would reach: `HC_SOCKET`, else the
/// session's in `XDG_RUNTIME_DIR` (SPEC §7.1). The server never starts a
/// core, and serves while none answers.
///
/// Returns the started [Serverpod], whose API port is `pod.server.port`.
Future<Serverpod> run(List<String> args) async {
  final pod = Serverpod(args, Protocol(), Endpoints());
  if (adoptFormerMigrations(
    database: pod.config.database,
    serverDirectory: pod.serverDirectory,
    module: Protocol().getModuleName(),
  )) {
    stderr.writeln(
      'migrations: the database\'s record of "$formerModule", from before '
      'the rename, is now "${Protocol().getModuleName()}"',
    );
  }
  final gateway = HcGateway(
    socketPath: hcSocketPath(Platform.environment),
    log: (message) => stderr.writeln('hc: $message'),
  );
  Future<T> withSession<T>(Future<T> Function(Session) action) async {
    final session = await pod.createSession(enableLogging: false);
    try {
      return await action(session);
    } finally {
      await session.close();
    }
  }

  final environment = Platform.environment;
  final home = environment['HOME'];
  // Beside the hooks: the checkout's own, or the service's (README).
  final roles = RuddrServices.roles = Roles(
    directory: '${pod.serverDirectory.path}/roles',
    log: (message) => stderr.writeln('roles: $message'),
  );
  final agents = RuddrServices.agents = AgentService(
    gateway: gateway,
    hooksDirectory: '${pod.serverDirectory.path}/hooks',
    withSession: withSession,
    roles: roles,
    // Where the agents keep their sessions, as they find it themselves:
    // read only, to bring a session in (SPEC §8.5).
    outside: home == null
        ? null
        : OutsideSessions(
            claudeHome: environment['CLAUDE_CONFIG_DIR'] ?? '$home/.claude',
            codexHome: environment['CODEX_HOME'] ?? '$home/.codex',
          ),
    log: (message) => stderr.writeln('agents: $message'),
  );
  final team = RuddrServices.team = TeamService(agents: agents);
  final transcripts = RuddrServices.transcripts = TranscriptService(
    gateway: gateway,
    withSession: withSession,
    chatOf: agents.chat,
    senderChat: agents.chatAt,
    teamTarget: team.lineTarget,
    log: (message) => stderr.writeln('transcripts: $message'),
  );
  final approvals = RuddrServices.approvals = ApprovalService(
    agents: agents,
    log: (message) => stderr.writeln('approvals: $message'),
  );
  // Claude's own settings, read only: when it deletes a chat's history.
  final history = HistoryExpiry(
    transcripts: transcripts,
    chatOf: agents.chat,
    home: Platform.environment['HOME'],
    log: (message) => stderr.writeln('history: $message'),
  );
  RuddrServices.chats = ChatStreams(
    agents: agents,
    transcripts: transcripts,
    history: history,
  );
  final chatList = RuddrServices.chatList = ChatList(
    agents: agents,
    transcripts: transcripts,
    log: (message) => stderr.writeln('chats: $message'),
  );
  await onLoopbackOnly(pod.start);
  // Before the gateway starts, so its first snapshot counts (SPEC §9.1).
  transcripts.start();
  approvals.start();
  await agents.start();
  chatList.start();
  await history.start();
  return pod;
}
