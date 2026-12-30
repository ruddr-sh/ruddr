import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import 'chat_acts.dart';
import 'menu_toast.dart' show menuToastProvider;
import 'time.dart' show clockProvider;

// What your acts on a project make of it and of its chats, as the server will
// once it takes them (agents.md, *A project you're done with*): each shows in
// the frame of the press, as a chat's own does (A426).

/// [project] archived [at], with each of its chats among [chats] that wasn't:
/// they go from the one instant, which is how Reopen knows them.
List<Touch<Object>> archivingProject(
  ProjectId project,
  List<Chat>? chats, {
  required DateTime at,
}) => [
  Touch<Project>(
    projectActs,
    project,
    makes: (held) => held.archivedSince(at),
    shows: (held) => held.archived,
  ),
  for (final chat in chats ?? const <Chat>[])
    if (chat.projectId == project && !chat.archived)
      chatPutAway(chat.id, at, withProject: true),
];

/// Archived [project] back, with the chats of [chats] its Archive put away,
/// and none you had archived before.
List<Touch<Object>> reopeningProject(Project project, List<Chat>? chats) => [
  bringingBack(project.id),
  for (final chat in chats ?? const <Chat>[])
    if (project.putAway(chat)) chatBack(chat.id),
];

/// Archived [project] back by itself, as one of its chats comes back.
Touch<Project> bringingBack(ProjectId project) => Touch(
  projectActs,
  project,
  makes: (held) => held.archivedSince(null),
  shows: (held) => !held.archived,
);

/// [project] deleted, with every chat of it among [chats].
List<Touch<Object>> deletingProject(ProjectId project, List<Chat>? chats) => [
  Touch<Project>.removes(projectActs, project),
  for (final chat in chats ?? const <Chat>[])
    if (chat.projectId == project) Touch<Chat>.removes(chatActs, chat.id),
];

/// What a project's menu, its Overview's head and its card ask of the server.
/// One the server refuses takes back what it set, and says why in the menu's
/// toast, in the server's words, under the project's name.
final projectActionsProvider = Provider<ProjectActions>(ProjectActions.new);

class ProjectActions {
  ProjectActions(this._ref);

  final Ref _ref;

  /// Puts [project] away with its chats.
  void archive(ProjectId project) => _act(
    project,
    archivingProject(project, _chats, at: _ref.read(clockProvider).now()),
    (backend) => backend.archiveProject(project),
    'while archiving a project',
  );

  /// Brings archived [project] back as it was.
  void reopen(ProjectId project) {
    final held = _held(project);
    if (held == null) return;
    _act(
      project,
      reopeningProject(held, _chats),
      (backend) => backend.reopenProject(project),
      'while reopening a project',
    );
  }

  /// Has Ruddr forget [project] and what it holds.
  void delete(ProjectId project) => _act(
    project,
    deletingProject(project, _chats),
    (backend) => backend.deleteProject(project),
    'while deleting a project',
  );

  List<Chat>? get _chats => _ref.read(chatsProvider).value;

  Project? _held(ProjectId project) => _ref
      .read(projectsProvider)
      .value
      ?.where((each) => each.id == project)
      .firstOrNull;

  void _act(
    ProjectId project,
    List<Touch<Object>> touches,
    Future<void> Function(Backend backend) call,
    String doing,
  ) {
    final name = _held(project)?.name;
    unawaited(
      _ref
          .read(actsProvider.notifier)
          .act<void>(touches, () => call(_ref.read(backendProvider)))
          .then(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (!_ref.mounted) return;
              if (error is Refused) {
                final toast = _ref.read(menuToastProvider.notifier);
                name == null
                    ? toast.show(error.reason)
                    : toast.show(name, line: error.reason);
              }
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stack,
                  library: 'ruddr',
                  context: ErrorDescription(doing),
                ),
              );
            },
          ),
    );
  }
}

/// What goes with a project as you delete it, counted, for its question
/// ([ProjectDeletion]): asked for as its menu opens, and again at each; one
/// that failed is asked for again while the question shows, as its Delete
/// waits for it.
final projectDeletionProvider = FutureProvider.autoDispose
    .family<ProjectDeletion, ProjectId>(
      (ref, project) => ref.watch(backendProvider).projectDeletion(project),
      retry: (_, _) => const Duration(seconds: 2),
    );
