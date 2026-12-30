import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../chats/pauses.dart';
import '../generated/protocol.dart';
import '../refusals.dart';
import '../serial.dart';
import '../server_clock.dart';
import 'project_service.dart';

/// A project put away, and brought back (S837; small-r10/p2 A; agents.md, A
/// project you're done with).
///
/// - **Archive** archives each of its chats not archived yet, by a chat's own
///   ([Pauses.archive]): its agents pause at their turn's end, its questions
///   leave Needs you, its routines rest.
/// - **Reopen** brings it back with the chats that Archive put away, by a
///   chat's own again ([Pauses.reopen]). One you had archived before stays so.
/// - **A chat of it at work again** by any other way, as one reopened by
///   itself, or a new one in its folder, brings the project back with that
///   chat alone: the others stay archived, each with its own Reopen.
///
/// The chats an Archive puts away take the project's own time as theirs, which
/// tells them from the others. The project's row has it before the first chat
/// moves, with what's under way, so that a stop of the server midway goes on to
/// its end as it starts ([start]).
final class ProjectArchives {
  ProjectArchives({
    required this.projects,
    required this.agents,
    required this.pauses,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final ProjectService projects;
  final AgentService agents;
  final Pauses pauses;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// Each project's archive and reopening, one at a time.
  final _turns = KeyedSerial<int>('project archives');

  StreamSubscription<AgentMovedEvent>? _moved;

  /// Follows the chats, and goes on with what a stop left midway. Completes
  /// once that's done; one that can't go on is logged, and stays for the next
  /// start.
  Future<void> start() async {
    _moved ??= agents.moved.listen(_onMoved);
    for (final Project(:id, :step) in await projects.underWay()) {
      try {
        await switch (step) {
          ProjectStep.archiving => _turns.run(id!, () => _putAway(id)),
          ProjectStep.reopening => _turns.run(id!, () => _bringBack(id)),
          ProjectStep.deleting || null => Future<void>.value(),
        };
      } on Object catch (error) {
        _log('could not go on with project $id\'s ${step?.name}: $error');
      }
    }
  }

  Future<void> close() async => _moved?.cancel();

  /// Archives project [projectId] with its chats. Completes once each has its
  /// mark, its pauses under way: true when it did, false for one archived
  /// already.
  ///
  /// Throws [AgentException], with nothing archived: `notFound` for no such
  /// project; `running` while it's being renamed, or a chat of it is on its
  /// way.
  Future<bool> archive(int projectId) => _turns.run(projectId, () async {
    await agents.untilRead();
    final project = await projects.project(projectId);
    if (project.archivedAt != null && project.step == null) return false;
    projects.refuseRenaming(project);
    for (final chatId in _inIt(projectId)) {
      if (agents.refusalOf(chatId, const m.Archive()) case final refused?
          when refused.kind != m.Refusal.shares) {
        throw refusal(
          AgentErrorKind.running,
          'chat $chatId: ${refused.reason}',
          says:
              'One of its agents is starting. Archive ${project.name} once '
              'it\'s ready.',
        );
      }
    }
    await projects.keepArchive(
      projectId,
      // One a failure left midway goes on at its own time: the chats it put
      // away already have that one, and Reopen brings them back by it.
      at:
          project.archivedAt ??
          // As a chat's row keeps it, so that the two are the same.
          DateTime.fromMillisecondsSinceEpoch(
            _now().millisecondsSinceEpoch,
            isUtc: true,
          ),
      step: ProjectStep.archiving,
    );
    await _putAway(projectId);
    return true;
  });

  /// Reopens project [projectId], with the chats its archive put away: a
  /// coordinator before its members, each back as its own Reopen has it.
  /// Completes once each is back; true when it did, false for one that isn't
  /// archived.
  ///
  /// Throws [AgentException]: `notFound` for no such project; `running` while
  /// it's being renamed.
  Future<bool> reopen(int projectId) => _turns.run(projectId, () async {
    await agents.untilRead();
    final project = await projects.project(projectId);
    if (project.archivedAt == null) return false;
    projects.refuseRenaming(project);
    await projects.keepArchive(
      projectId,
      at: project.archivedAt,
      step: ProjectStep.reopening,
    );
    await _bringBack(projectId);
    return true;
  });

  /// The chats of project [projectId] that aren't archived.
  List<int> _inIt(int projectId) => [
    for (final chat in agents.chats.values)
      if (chat.projectId == projectId && !_isAway(chat.id!)) chat.id!,
  ];

  bool _isAway(int chatId) => agents.recordOf(chatId)?.archived ?? false;

  /// Archives the chats of project [projectId], a team by its coordinator, at
  /// the time its row has.
  Future<void> _putAway(int projectId) async {
    final at = (await projects.project(projectId)).archivedAt;
    final going = _inIt(projectId).toSet();
    await Future.wait([
      for (final chatId in _leads(going)) _archive(chatId, at),
    ]);
    await projects.keepArchive(projectId, at: at);
    _log('archived project $projectId with chats ${going.join(', ')}');
    // One that started in it meanwhile brings it back with it.
    if (_inIt(projectId).isNotEmpty) await _backAlone(projectId);
  }

  /// Archives chat [chatId], [at] its project's time, one on its way once it
  /// stands; nothing for one deleted meanwhile.
  Future<void> _archive(int chatId, DateTime? at) async {
    while (agents.chat(chatId) != null) {
      try {
        await pauses.archive(chatId, at: at);
        return;
      } on AgentException catch (error) {
        if (error.kind != AgentErrorKind.running) rethrow;
        _log('chat $chatId is archived with its project once it stands');
        // A launch that failed leaves it standing too, ended.
        await agents.untilBack(chatId).then<void>((_) {}, onError: (_) {});
      }
    }
  }

  /// Brings back the chats archived at the time project [projectId]'s row has,
  /// then clears it.
  Future<void> _bringBack(int projectId) async {
    final at = (await projects.project(projectId)).archivedAt;
    final coming = {
      for (final chat in agents.chats.values)
        if (chat.projectId == projectId &&
            agents.recordOf(chat.id!)?.archivedAt == at)
          chat.id!,
    };
    await Future.wait([
      for (final chatId in _leads(coming)) pauses.reopen(chatId, only: coming),
    ]);
    await projects.keepArchive(projectId);
    _log('reopened project $projectId with chats ${coming.join(', ')}');
  }

  /// The [chats] still there whose coordinator isn't among them: it takes its
  /// team with it.
  List<int> _leads(Set<int> chats) => [
    for (final chatId in chats)
      if (agents.chat(chatId) case final chat?
          when !chats.contains(chat.coordinatorChatId))
        chatId,
  ];

  /// A chat of an archived project stands again, none of its Reopen's.
  void _onMoved(AgentMovedEvent event) {
    if (event.moved.record.archived) return;
    final projectId = agents.chat(event.chatId)?.projectId;
    if (projectId == null || !projects.isArchived(projectId)) return;
    unawaited(
      _turns
          .run(projectId, () async {
            if (_inIt(projectId).isNotEmpty) await _backAlone(projectId);
          })
          .catchError((Object error) {
            _log('could not bring project $projectId back: $error');
          }),
    );
  }

  /// Brings project [projectId] back, the chats its archive put away staying
  /// archived.
  Future<void> _backAlone(int projectId) async {
    if (!projects.isArchived(projectId)) return;
    await projects.keepArchive(projectId);
    _log('project $projectId is back with a chat of it');
  }
}
