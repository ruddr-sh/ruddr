import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../../agents/support/outside_homes.dart';
import '../../chats/support/chat_world.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'team_support.dart';

/// A coordinator's world for `ruddr agent found` and `ruddr agent bring`
/// (S565): scratch homes for the sessions from outside, the projects, found
/// with git, the chats, with [teamRoles] for members, and Bring in's list
/// as the team reads it.
final class FoundTeam {
  FoundTeam._(this.homes, this.outside, this.projects, this.chats);

  static Future<FoundTeam> start(TestSessionBuilder sessionBuilder) async {
    final homes = await OutsideHomes.create();
    final outside = homes.sessions;
    final projects = ProjectService(
      withSession: <T>(action) => action(sessionBuilder.build()),
      environment: scratchGit,
    );
    final chats = await ChatWorld.start(
      sessionBuilder,
      roles: await teamRoles(),
      outside: outside,
      projects: projects,
      sessionPoll: const Duration(milliseconds: 20),
    );
    return FoundTeam._(homes, outside, projects, chats);
  }

  final OutsideHomes homes;
  final OutsideSessions outside;
  final ProjectService projects;
  final ChatWorld chats;

  /// Makes Bring in's list the team reads, with Orca's CLI at [orca] when
  /// given, its worktrees read first, and returns it (mechanics only: the
  /// server makes it once, after the team).
  Future<FoundAgents> find({String? orca}) async {
    final found = FoundAgents(
      agents: chats.agents,
      outside: outside,
      projects: projects,
      orca: orca == null
          ? null
          : OrcaWorktrees(orca: orca, timeout: const Duration(minutes: 1)),
    );
    // Before the folders and the chats go: the read that runs ends.
    addTearDown(() => found.readFound().catchError((Object _) {}));
    if (orca != null) await found.readWorktrees();
    chats.team.found = found;
    return found;
  }
}
