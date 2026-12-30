import 'dart:io';

import 'package:ruddr_client/refusal_words.dart' show sentenceOf;

import '../generated/protocol.dart';
import '../refusals.dart';
import 'project_service.dart';
import 'repositories.dart';
import 'repository_marks.dart';

/// A folder a project could point at (S837): its repository's main worktree's
/// top, or itself in none, with that repository's [gitDir]; whether it's known to
/// hold the project's own ([same]); and where it doesn't, or holds your fork of
/// it, what tells what stands there ([mark]; [RepositoryMarks.seenAt]), kept with
/// the project as it points there. [asks] is what needs your yes first, in a
/// sentence; null for a folder that needs none.
typedef ProjectPlace = ({
  String folder,
  String? gitDir,
  bool same,
  String? asks,
  String? mark,
});

extension on ProjectPlace {
  /// What a yes is to: that folder, and what stood there as it was asked.
  String? get holds => asks == null ? null : '$mark at $folder';
}

/// Where a project whose folder is gone could point (S837; small-r10/p2 A;
/// agents.md, A project whose folder is gone): at the same repository where it
/// stands now, found among the folders New project offers, or at a folder you
/// name. Ruddr offers, and never points one by itself: a second clone may stand
/// somewhere else on purpose.
///
/// A repository is the project's by what the project is known by alone
/// ([ProjectService.holds]). Any other folder takes your yes, once: you know
/// better than Ruddr. The yes is for that folder and what you saw there, and
/// makes no other the project's.
final class ProjectPlaces {
  ProjectPlaces({required this.projects, required this.folders});

  final ProjectService projects;

  /// The repositories on this machine in no project, as New project has them.
  final Future<List<ProjectFolder>> Function() folders;

  /// Where project [projectId]'s repository stands now; null for none found,
  /// and for a project known by none, which nothing tells from another folder.
  Future<String?> find(int projectId) async {
    final project = await projects.project(projectId);
    if (project.knownBy == null) return null;
    for (final ProjectFolder(:folder) in await folders()) {
      if (folder == project.folder) continue;
      if (await projects.holds(project, folder) == true) return folder;
    }
    return null;
  }

  /// How [folder], absolute or under `~`, fits project [projectId], as you name
  /// it.
  ///
  /// Throws [AgentException] `notFound` for no such project.
  Future<ProjectFit> fits(int projectId, String folder) async {
    await projects.project(projectId);
    try {
      final place = await _placeAt(projectId, folder);
      return ProjectFit(
        there: true,
        same: place.same,
        asks: place.asks,
        holds: place.holds,
      );
    } on AgentException catch (refused) {
      return ProjectFit(
        there: refused.kind != AgentErrorKind.notFound,
        same: false,
        // Only a person reads it, as the app draws it.
        refusal: refused.says ?? sentenceOf(refused.message),
      );
    }
  }

  /// The place project [projectId] points at for [folder], absolute or under
  /// `~`, with your [yes] to what it holds, as [fits] told it, where it needs
  /// one.
  ///
  /// Throws [AgentException]: `notFound` for no such project, or no folder
  /// there; `invalid` for a project whose folder is where it was, for another
  /// project's folder, and for one whose [yes] isn't to what it holds now.
  Future<ProjectPlace> placeFor(
    int projectId,
    String folder, {
    String? yes,
  }) async {
    final place = await _placeAt(projectId, folder);
    if (place.asks case final asks? when place.holds != yes) {
      throw refusal(AgentErrorKind.invalid, asks, says: asks);
    }
    return place;
  }

  Future<ProjectPlace> _placeAt(int projectId, String folder) async {
    final project = await projects.project(projectId);
    String shown(String path) => Repositories.fromHome(path, projects.home);
    final path = Repositories.withHome(
      await projects.folderHere(folder.trim()),
      projects.home,
    );
    // Its own is taken over one that only your yes made the project's, and over
    // one that nothing tells.
    if (!await projects.isGone(projectId) &&
        !(await projects.holds(project, path) == true &&
            await projects.holds(project, project.folder) != true)) {
      throw _invalid('${project.name} is still at ${shown(project.folder)}');
    }
    if (!path.startsWith('/') || !await Directory(path).exists()) {
      throw refusal(
        AgentErrorKind.notFound,
        'no folder at ${shown(path)}',
        says: 'There\'s no folder at ${shown(path)}.',
      );
    }
    final real = await Repositories.realPath(path);
    final repository = await projects.repositoryFor(real);
    final top = repository?.top ?? real;
    if (await projects.projectAt(top) case final other?
        when other.id != projectId) {
      throw _invalid('${shown(top)} is ${other.name}\'s folder');
    }
    final same = await projects.holds(project, top) == true;
    final mark = repository == null
        ? RepositoryMarks.noRepository
        : await projects.marks.seenAt(top, repository.gitDir);
    // One that never was in a repository goes to another such folder as it is.
    final takes =
        same ||
        repository == null && project.gitDir == null && project.knownBy == null;
    return (
      folder: top,
      gitDir: repository?.gitDir,
      same: same,
      asks: takes ? null : '${shown(top)} ${_said(mark, project.knownBy)}',
      // Your fork alone may name nothing of what the project is known by.
      mark: takes && !await projects.isYourFork(project, top) ? null : mark,
    );
  }

  /// What stands in a folder, by its [seen] mark, as a sentence goes on from its
  /// path, beside what its project is [knownBy].
  static String _said(String seen, String? knownBy) {
    String? onGitHub(String? mark) =>
        mark != null && mark.startsWith(RepositoryMarks.onGitHub)
        ? mark.substring(RepositoryMarks.onGitHub.length)
        : null;
    return switch ((seen, onGitHub(seen))) {
      (RepositoryMarks.noRepository, _) => 'holds no repository.',
      _ when RepositoryMarks.isEmpty(seen) =>
        'is a repository with no commit yet.',
      (_, final name?) => switch (onGitHub(knownBy)) {
        final own? => 'is $name, not $own.',
        null when knownBy != null => 'is $name, another repository.',
        null => 'is $name.',
      },
      _ when knownBy != null =>
        'is another repository, with nothing on GitHub.',
      _ => 'is a repository with nothing on GitHub.',
    };
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);
}
