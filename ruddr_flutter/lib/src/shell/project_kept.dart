import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/project_kept.dart';
import 'kept_follow.dart';

/// What each project's watch last told, by its id, kept in memory for the
/// window's life (S171, S173): its Pages and the fold of its others open on
/// it at once, and the server's snapshot brings what changed. Nothing goes
/// to the device's disk.
final projectsKeptProvider = Provider<Map<ProjectId, ProjectKept>>((_) => {});

/// What the server keeps of project [key] (S171, S173's
/// projects.watchArtifacts): its chats' artifacts, each naming its chat,
/// the newest first, and its pages, an archived chat's too, with their
/// questions, each as a chat's model holds it. Followed while a view that
/// draws its rows reads it, never for the rail's count of them, which the
/// server's numbers say (project_numbers.dart; A440): at once, then each
/// change, never asked again for a chat's new line or a page's note. On its
/// way until the server says, or while it can't.
final projectKeptProvider = NotifierProvider.autoDispose
    .family<ProjectKeptFollow, AsyncValue<ProjectKept>, ProjectId>(
      ProjectKeptFollow.new,
    );

/// Follows project [key]'s kept list from what it last told
/// ([projectsKeptProvider]), as a project's work is followed
/// ([KeptFollow]).
class ProjectKeptFollow extends KeptFollow<ProjectId, ProjectKept> {
  ProjectKeptFollow(super.key);

  @override
  Map<ProjectId, ProjectKept> get kept => ref.read(projectsKeptProvider);

  @override
  Stream<ProjectKept> follow() =>
      ref.watch(backendProvider).watchProjectKept(key);
}
