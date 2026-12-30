import '../agents/agent_machine.dart' as m;
import '../agents/agent_service.dart';
import '../chats/chat_deletes.dart';
import '../chats/place_drafts.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../refusals.dart';
import '../rows/rule_rows.dart';
import '../serial.dart';
import 'project_service.dart';

/// Delete of a project (S837; small-r10/p2 A; agents.md, A project you're done
/// with): Ruddr forgets it, with its chats, its decisions, its pages and its
/// reviews, its notes, what you were writing in them, its name and its colour.
///
/// No file of yours is touched: its folder stays, with its worktrees and its
/// `.ruddr/`, and so does each agent's session, Claude's or Codex's, which
/// Bring in finds again. A new chat in the folder makes a project anew.
///
/// Its row leaves the projects first, marked as being deleted: its chats go
/// next, each by a chat's own Delete ([ChatDeletes]), which stops one at work,
/// then what's kept by the project's id. A stop of the server midway goes on
/// from there as it starts ([start]).
final class ProjectDeletes {
  ProjectDeletes({
    required this.projects,
    required this.agents,
    required this.chats,
    required this.decisions,
    this.drafts,
    this.rules,
    this.forgotten,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final ProjectService projects;
  final AgentService agents;

  /// A chat's own Delete.
  final ChatDeletes chats;
  final DecisionService decisions;
  final PlaceDrafts? drafts;

  /// The settled rules' rows, set as the server starts, after this.
  RuleRows? rules;

  /// Told once a project is forgotten: New project offers its folder again.
  final void Function()? forgotten;
  final void Function(String message) _log;

  /// Each project's delete, one at a time.
  final _turns = KeyedSerial<int>('project deletes');

  /// Goes on with the deletes a stop left midway. One that can't is logged,
  /// and stays for the next start.
  Future<void> start() async {
    for (final Project(:id, :step) in await projects.underWay()) {
      if (step != ProjectStep.deleting) continue;
      try {
        await _turns.run(id!, () => _forget(id));
      } on Object catch (error) {
        _log('could not go on with project $id\'s delete: $error');
      }
    }
  }

  /// What goes with project [projectId], as its question counts it.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<ProjectDeletion> deletion(int projectId) async {
    await projects.project(projectId);
    await agents.untilRead();
    final kept = await decisions.countOf(projectId);
    return ProjectDeletion(
      chats: _leadsOf(projectId).length,
      decisions: kept.decisions,
      pages: kept.pages,
      notes: projects.notesIn(projectId),
    );
  }

  /// Deletes project [projectId]. Completes once all it kept is gone.
  ///
  /// Throws [AgentException], with nothing gone: `notFound` for no such
  /// project; `running` while it's being renamed, or a chat of it is on its
  /// way.
  Future<void> delete(int projectId) => _turns.run(projectId, () async {
    final project = await projects.project(projectId);
    await agents.untilRead();
    projects.refuseRenaming(project);
    for (final chat in _chatsOf(projectId)) {
      if (agents.refusalOf(chat.id!, const m.Delete()) case final refused?) {
        throw refusal(
          AgentErrorKind.running,
          'chat ${chat.id} is ${refused.reason}',
          says:
              'One of its agents is starting. Delete ${project.name} once '
              'it\'s ready.',
        );
      }
    }
    await projects.leaves(projectId);
    await _forget(projectId);
  });

  /// Forgets what's left of project [projectId], which left the projects.
  Future<void> _forget(int projectId) async {
    await agents.untilRead();
    for (final chat in _leadsOf(projectId)) {
      await _deleteChat(chat.id!);
    }
    final (decisions: asked, pages: drawn) = await decisions.idsOf(projectId);
    await drafts?.forgetProject(projectId, decisions: asked, pages: drawn);
    await decisions.forgetProject(projectId);
    await rules?.forgetProject(projectId);
    await projects.forgetKept(projectId);
    forgotten?.call();
    _log('forgot project $projectId');
  }

  /// Deletes chat [chatId] with its team, one that began to launch meanwhile
  /// once it stands.
  Future<void> _deleteChat(int chatId) async {
    while (agents.chat(chatId) != null) {
      try {
        await chats.delete(chatId);
        return;
      } on AgentException catch (error) {
        if (error.kind == AgentErrorKind.notFound) return;
        if (error.kind != AgentErrorKind.running) rethrow;
        _log('chat $chatId goes with its project once it stands');
        // A launch that failed leaves it standing too, ended.
        await agents.untilBack(chatId).then<void>((_) {}, onError: (_) {});
      }
    }
  }

  List<Chat> _chatsOf(int projectId) => [
    for (final chat in agents.chats.values)
      if (chat.projectId == projectId) chat,
  ];

  /// Project [projectId]'s chats but the members, which go with their
  /// coordinator's.
  List<Chat> _leadsOf(int projectId) => [
    for (final chat in _chatsOf(projectId))
      if (agents.chat(chat.coordinatorChatId ?? -1) == null) chat,
  ];
}
