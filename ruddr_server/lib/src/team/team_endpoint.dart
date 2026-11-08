import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../transcripts/team_calls.dart';

/// The agents' CLI, `ruddr agent` and `ruddr worktree` (SPEC §20): each
/// call carries the calling agent's token, from its RUDDR_TOKEN, and acts
/// in that chat's team. Errors are [AgentException]s; a token of no live
/// chat is `unauthorized`.
class TeamEndpoint extends Endpoint {
  /// Starts a member in [role] with [task] as its first message, named
  /// [name] or after the role, in the worktree of [worktree] if given.
  /// Returns the CLI's line, its name and its chat ([startedLine]).
  Future<String> start(
    Session session,
    String token,
    String role,
    String? name,
    String? worktree,
    String task,
  ) async {
    final started = await RuddrServices.team.startMember(
      token,
      role: role,
      task: task,
      name: name,
      worktree: worktree,
    );
    return startedLine(started.name, started.chatId);
  }

  /// Types [text] into the agent of the team's [name], as from the caller.
  /// Returns the CLI's line, that name and its chat ([sentLine]).
  Future<String> send(
    Session session,
    String token,
    String name,
    String text,
  ) async => sentLine(name, await RuddrServices.team.send(token, name, text));

  /// The caller's team, and what each is doing.
  Future<List<TeamMemberView>> list(Session session, String token) =>
      RuddrServices.team.list(token);

  /// Stops the caller's member [name]; false when it had ended.
  Future<bool> stop(Session session, String token, String name) =>
      RuddrServices.team.stop(token, name);

  /// The worktree of [branch] beside the caller's repository, made when
  /// missing. Returns its path.
  Future<String> addWorktree(Session session, String token, String branch) =>
      RuddrServices.team.addWorktree(token, branch);
}
