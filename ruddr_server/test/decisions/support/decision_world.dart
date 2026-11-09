import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../../chats/support/chat_world.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import '../../projects/support/folders.dart';
import '../../team/support/team_support.dart';

/// The decisions as `run` wires them, on a chat world whose chats join
/// projects, with a data directory of their own. Stopped after the test or
/// group that started it.
final class DecisionWorld {
  DecisionWorld._(this.chats, this.directory, this._sessionBuilder);

  /// Starts the services; the decisions write their rows through
  /// [decisionSessions] when given, as a test that stops the server
  /// mid-write does.
  static Future<DecisionWorld> start(
    TestSessionBuilder sessionBuilder, {
    WithSession? decisionSessions,
  }) async {
    final chats = await ChatWorld.start(
      sessionBuilder,
      projects: ProjectService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        environment: scratchGit,
      ),
    );
    final directory = await Directory.systemTemp.createTemp('data.');
    addTearDown(() => directory.delete(recursive: true));
    final world = DecisionWorld._(chats, directory.path, sessionBuilder);
    world.decisions = await world._decisionsOn(
      decisionSessions ?? <T>(action) => action(sessionBuilder.build()),
    );
    return world;
  }

  final ChatWorld chats;

  /// The server's data directory.
  final String directory;

  /// The decisions now: the latest [restart]'s.
  late DecisionService decisions;

  final TestSessionBuilder _sessionBuilder;

  Future<DecisionService> _decisionsOn(WithSession withSession) async {
    final decisions = DecisionService(
      directory: directory,
      withSession: withSession,
      team: chats.team,
    );
    await decisions.start();
    addTearDown(decisions.close);
    return decisions;
  }

  /// Stops the decisions and starts them again on the same rows and data
  /// directory, as a restart of the server does.
  Future<void> restart() async {
    await decisions.close();
    decisions = await _decisionsOn(
      <T>(action) => action(_sessionBuilder.build()),
    );
  }

  /// A coordinator in a folder named [name] of its own, outside git, so
  /// its chat is in a project of that folder's.
  Future<Teammate> coordinatorOf(String name) async =>
      coordinatorIn(chats, cwd: await scratchFolder(name));

  /// [caller]'s project.
  int projectOf(Teammate caller) =>
      chats.agents.chat(caller.chatId)!.projectId!;

  /// The folder of [caller]'s project's decision [topic]/[code].
  String folderOf(Teammate caller, String topic, String code) =>
      '$directory/decisions/${projectOf(caller)}/$topic/$code';

  /// [caller]'s project's decision rows, in the order they were opened.
  Future<List<Decision>> rowsOf(Teammate caller) => Decision.db.find(
    _sessionBuilder.build(),
    where: (t) => t.projectId.equals(projectOf(caller)),
    orderBy: (t) => t.id,
  );
}
