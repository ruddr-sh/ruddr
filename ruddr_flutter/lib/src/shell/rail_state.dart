import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import 'bring_in.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'phone_line.dart';
import 'rail_choices.dart';
import 'roles_view.dart';

// The rail's two views (shell.md, *A Projects view*): Chats, every chat by
// its activity, and Projects, one project's views, its chats and every
// project at its foot.

/// The rail's views.
enum RailView { chats, projects }

/// The views of a project this round backs (*Only what the app can do*),
/// which the chat area shows in place of a chat, or the phone as a screen,
/// in the rail's order.
enum ProjectPage {
  overview('Overview'),
  decisions('Decisions'),

  /// Every page of its chats (L121).
  pages('Pages'),
  notes('Notes'),

  /// Its repository's open issues, in their tabs (A400; github.md,
  /// *Issues*), for a project on GitHub.
  issues('Issues'),

  /// Its repository's open pull requests, in their lanes (A381; github.md,
  /// *PR lanes and a project's PRs*), for a project on GitHub.
  pullRequests('PRs'),

  /// The work to review in its repository (A115; review.md, *Round 3*).
  code('Code'),

  /// Every chat's terminals of yours, each under its chat (A258;
  /// terminal.md, *A chat's own terminals*, p8 A).
  terminals('Terminals');

  const ProjectPage(this.label);

  /// Whether [project] has it: its Issues and its PRs, for a project on
  /// GitHub alone.
  bool isIn(Project project) => switch (this) {
    issues || pullRequests => project.gitHub != null,
    _ => true,
  };

  /// Its name, as its icon's tip in the rail says it.
  final String label;
}

/// Which view the rail shows, the project open in Projects, and the view of
/// it the chat area shows.
@immutable
class RailState {
  const RailState({this.view = RailView.chats, this.project, this.page});

  final RailView view;

  /// The project open in Projects, kept while Chats shows, so that Projects
  /// can open it again; null until one opened.
  final ProjectId? project;

  /// The project's view the chat area shows, while the rail is in Projects;
  /// null while it shows a chat, a new one or none.
  final ProjectPage? page;

  @override
  bool operator ==(Object other) =>
      other is RailState &&
      other.view == view &&
      other.project == project &&
      other.page == page;

  @override
  int get hashCode => Object.hash(view, project, page);
}

/// The rail's view a window opens with, which `main` sets from what started
/// the app: the one the last window showed, with its project and the view of
/// it the chat area showed (A255, A490), or Chats.
final startRailProvider = Provider<RailState>((ref) => const RailState());

/// The rail's view, and the project open in it. Chats shows at launch, but
/// the view the window it replaced showed ([startRailProvider]).
final railProvider = NotifierProvider<RailViews, RailState>(RailViews.new);

class RailViews extends Notifier<RailState> {
  @override
  RailState build() => ref.read(startRailProvider);

  /// Shows Projects, if it doesn't already, on the open chat's project, else
  /// the one open there last, else the first: on its Overview, or, with no
  /// [overview], on its views and chats alone, as the phone's Projects
  /// opens (the shell page's phone, note 1).
  void showProjects({bool overview = true}) {
    if (state.view == RailView.projects) return;
    final projects = ref.read(projectsProvider).value ?? const <Project>[];
    bool listed(ProjectId? id) => projects.any((project) => project.id == id);
    final draft = ref.read(newChatProvider);
    final chat = draft?.project?.id ?? ref.read(openChatProvider)?.projectId;
    _open(
      listed(chat)
          ? chat
          : listed(state.project)
          ? state.project
          : projects.inUse.firstOrNull?.id,
      overview ? ProjectPage.overview : null,
    );
  }

  /// Opens [project] in Projects, on its Overview (the shell page, project,
  /// note 4), as its name in a chat's header does; with no [overview], on
  /// its views and chats alone, as a tap at the phone's foot does (the
  /// shell page's phone, note 3).
  void openProject(ProjectId project, {bool overview = true}) =>
      _open(project, overview ? ProjectPage.overview : null);

  /// Opens [project], picked by its name among the projects, as in their
  /// list at the rail's foot or by the rail's Find (shell.md, *The project
  /// list folds*; L713): on the page the chat area shows, its PRs from PRs,
  /// or on its Overview, where it has no such page or a chat shows. The list
  /// folds to it. With no [overview], it opens on its views and chats alone,
  /// as [openProject] does.
  void pickProject(ProjectId project, {bool overview = true}) {
    final page = ref.read(newChatProvider) == null ? state.page : null;
    final projects = ref.read(projectsProvider).value ?? const <Project>[];
    final has = projects.any(
      (each) => each.id == project && (page?.isIn(each) ?? false),
    );
    ref.read(railChoicesProvider.notifier).foldProjects();
    _open(
      project,
      !overview
          ? null
          : has
          ? page
          : ProjectPage.overview,
    );
  }

  void _open(ProjectId? project, ProjectPage? page) => ref.opening(() {
    ref.read(newChatProvider.notifier).leave();
    ref.read(bringInProvider.notifier).leave();
    ref.read(rolesViewProvider.notifier).leave();
    state = RailState(
      view: RailView.projects,
      project: project ?? state.project,
      page: page,
    );
  });

  /// Shows Chats, if it doesn't already, and in the chat area what Chats
  /// left there: the chat that was open, if any, or a new one.
  void showChats() {
    if (state.view == RailView.chats) return;
    state = RailState(project: state.project);
  }

  /// Shows the open project's [page] in the chat area. A new chat you sent
  /// nothing to goes away, as when you open another chat.
  void openPage(ProjectPage page) => _show(state.project, page);

  /// Shows [project]'s [page] in the chat area, the rail in Projects on
  /// it, as a chat's Code gives what it shows the window in the project's
  /// Code (A156); whether the window lists [project].
  bool openProjectPage(ProjectId project, ProjectPage page) {
    final projects = ref.read(projectsProvider).value ?? const <Project>[];
    if (!projects.any((each) => each.id == project)) return false;
    _show(project, page);
    return true;
  }

  void _show(ProjectId? project, ProjectPage page) => ref.opening(() {
    ref.read(newChatProvider.notifier).leave();
    ref.read(bringInProvider.notifier).leave();
    ref.read(rolesViewProvider.notifier).leave();
    state = RailState(view: RailView.projects, project: project, page: page);
  });

  /// Shows [rail] again, as the phone's Back goes back to where it stood so
  /// ([PhoneLine.back]).
  void backTo(RailState rail) => state = rail;

  /// Leaves the project's view the chat area shows, for a chat or a new
  /// one.
  void leavePage() {
    if (state.page == null) return;
    state = RailState(view: state.view, project: state.project);
  }
}

/// The project open in Projects as the server lists it: the one opened
/// there, one you archived too, or the first of those you use while none is;
/// none where you archived them all, which wait under Archived.
final openProjectProvider = Provider<Project?>((ref) {
  final id = ref.watch(railProvider.select((rail) => rail.project));
  final projects = ref.watch(projectsProvider).value ?? const <Project>[];
  return projects.where((project) => project.id == id).firstOrNull ??
      projects.inUse.firstOrNull;
});

/// The project's view the chat area shows, and its project: while the rail
/// is in Projects, on one of its views, with no new chat open.
final openPageProvider = Provider<(Project, ProjectPage)?>((ref) {
  final rail = ref.watch(railProvider);
  final project = ref.watch(openProjectProvider);
  final page = rail.page;
  if (rail.view != RailView.projects || page == null || project == null) {
    return null;
  }
  if (ref.watch(newChatProvider) != null) return null;
  return (project, page);
});
