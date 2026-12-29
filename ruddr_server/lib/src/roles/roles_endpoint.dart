import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;

/// The roles a new chat can start in, for New chat's role chip (SPEC §19),
/// and Roles and teams (S101; agents.md, Templates): roles and team
/// templates in two places, a project's own, in its repository, and yours
/// everywhere, in Ruddr's folder. A call given a project reads that
/// project's own first, its own taking the place of yours of the same name.
class RolesEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Every role, by name, read now, each model by its name as a chat's card
  /// shows it (S98; ModelLists.nameOf): yours, and with [projectId] that
  /// project's own too, the one of yours each replaces marked so.
  Future<List<AgentRole>> list(Session session, {int? projectId}) async => [
    for (final role in await RuddrServices.roles.list(
      project: await _folderOf(projectId),
    ))
      RuddrServices.models.named(role),
  ];

  /// Tells when to read [list], [role] and [teams] again (A569): at first,
  /// then each time the file of a role or a team template of yours, or with
  /// [projectId] of that project's own, was written, came or went, whoever
  /// wrote it.
  Stream<RolesEvent> watch(Session session, {int? projectId}) async* {
    yield* RuddrServices.roles
        .watch(project: await _folderOf(projectId))
        .map((_) => RolesEvent(kind: RolesEventKind.changed));
  }

  /// Role [name] of [place], its body whole, as Roles and teams edits it;
  /// [projectId] names the project for its own.
  Future<RoleTemplate> role(
    Session session,
    String name,
    TemplatePlace place, {
    int? projectId,
  }) async => _named(
    await RuddrServices.roles.template(
      name,
      place,
      project: await _folderOf(projectId),
    ),
  );

  /// Writes [template] where its role's place says, a new role or one
  /// changed; its instructions reach who runs in the role at their next
  /// launch. Returns it as its file holds it now. One read before its file
  /// changed is refused, `changed`, and nothing is written (A569).
  Future<RoleTemplate> save(
    Session session,
    RoleTemplate template, {
    int? projectId,
  }) async => _named(
    await RuddrServices.roles.write(
      template,
      project: await _folderOf(projectId),
    ),
  );

  /// Moves role [name] of project [projectId] from [from] to [to], its
  /// file with it (agents.md, A role: the chip that moves it).
  Future<RoleTemplate> move(
    Session session,
    String name,
    TemplatePlace from,
    TemplatePlace to,
    int projectId,
  ) async => _named(
    await RuddrServices.roles.move(
      name,
      from: from,
      to: to,
      project: (await _folderOf(projectId))!,
    ),
  );

  /// Every team template, by name, as [list] lists the roles, each agent's
  /// model by its name as [list] gives a role's (S109), by the list of the
  /// agent it runs on, its own or its role's; its file kept as it is.
  Future<List<TeamTemplate>> teams(Session session, {int? projectId}) async {
    final project = await _folderOf(projectId);
    return [
      for (final template in await RuddrServices.roles.teamTemplates(
        project: project,
      ))
        await _namedTeam(template, project),
    ];
  }

  /// Team template [name]: with [projectId], that project's own when it
  /// has one, else yours; each model by its name, as [teams] gives it.
  Future<TeamTemplate> team(
    Session session,
    String name, {
    int? projectId,
  }) async {
    final project = await _folderOf(projectId);
    return _namedTeam(
      await RuddrServices.roles.teamTemplate(name, project: project),
      project,
    );
  }

  /// Writes [template] where its place says, as it comes. Returns it as
  /// its file holds it now, each model by its name, as [teams] gives it.
  /// One read before its file changed is refused, as [save] refuses a role.
  Future<TeamTemplate> saveTeam(
    Session session,
    TeamTemplate template, {
    int? projectId,
  }) async {
    final project = await _folderOf(projectId);
    return _namedTeam(
      await RuddrServices.roles.writeTeam(template, project: project),
      project,
    );
  }

  /// Moves team template [name] of project [projectId] from [from] to
  /// [to], its file with it; returns it, each model by its name, as
  /// [teams] gives it.
  Future<TeamTemplate> moveTeam(
    Session session,
    String name,
    TemplatePlace from,
    TemplatePlace to,
    int projectId,
  ) async {
    final project = (await _folderOf(projectId))!;
    return _namedTeam(
      await RuddrServices.roles.moveTeam(
        name,
        from: from,
        to: to,
        project: project,
      ),
      project,
    );
  }

  /// Save as a template (S101; agents.md, A chat's menu): writes coordinator
  /// chat [coordinatorChatId]'s team as template [name] in [place], its
  /// project's own or yours: its coordinator's role and what it runs on,
  /// and each member that hasn't ended, with a role, by its name, its role
  /// and what it runs on. Returns it as its file holds it now, each model
  /// by its name, as [teams] gives it.
  Future<TeamTemplate> saveTeamFrom(
    Session session,
    int coordinatorChatId,
    String name,
    TemplatePlace place,
  ) async {
    final template = await RuddrServices.team.templateOf(
      coordinatorChatId,
      name,
    );
    final project = await _folderOf(
      RuddrServices.agents.chat(coordinatorChatId)?.projectId,
    );
    return _namedTeam(
      await RuddrServices.roles.writeTeam(
        template.copyWith(place: place),
        project: project,
      ),
      project,
    );
  }

  /// [template] with its model by its name.
  static RoleTemplate _named(RoleTemplate template) =>
      template.copyWith(role: RuddrServices.models.named(template.role));

  /// [template] as the app gets it (S109), its file kept as it is: each
  /// agent's model by its name, as [list] gives a role's, by the list of
  /// the agent it runs on, its own, else its role's in [project]'s folder
  /// ([Roles.agentOf], as New team starts it). One with no agent known, a
  /// coordinator in no role or one in a role there's none of, keeps its
  /// model as its file has it.
  static Future<TeamTemplate> _namedTeam(
    TeamTemplate template,
    String? project,
  ) async {
    Future<TeamTemplateAgent> named(TeamTemplateAgent agent) async {
      final model = agent.model;
      if (model == null) return agent;
      final AgentKind? kind;
      try {
        kind = await RuddrServices.roles.agentOf(agent, project: project);
      } on AgentException {
        return agent;
      }
      return kind == null
          ? agent
          : agent.copyWith(model: RuddrServices.models.nameOf(kind, model));
    }

    return template.copyWith(
      coordinator: await named(template.coordinator),
      members: [for (final member in template.members) await named(member)],
    );
  }

  /// Project [projectId]'s folder; null for no project.
  ///
  /// Throws [AgentException] `notFound` for a project there's none of.
  static Future<String?> _folderOf(int? projectId) async {
    if (projectId == null) return null;
    return await RuddrServices.projects.folderOf(projectId) ??
        (throw AgentException(
          kind: AgentErrorKind.notFound,
          message: 'no project $projectId',
        ));
  }
}
