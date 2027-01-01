import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/project.dart';
import '../model/unposted.dart' show UnpostedKind;
import '../shell/chat_pages.dart';
import '../shell/collaborators_list.dart' show CollaboratorsButton;
import '../shell/project_colour.dart';
import '../shell/project_decisions.dart';
import '../shell/project_menu.dart';
import '../shell/project_issues.dart'
    show IssuesBarFind, IssuesWithPullButton, ProjectIssuesList;
import '../shell/project_prs.dart';
import '../shell/project_rename.dart';
import '../shell/project_terminals.dart';
import '../shell/project_view.dart';
import '../shell/files_view.dart';
import '../shell/rail_state.dart';
import '../shell/unposted_state.dart' show unpostedShownProvider;
import '../shell/repository_door.dart';
import 'page_screen.dart';

/// One of the open project's views on the phone, as a screen over Home,
/// from its row in Projects (the shell page's phone, note 2): a list's
/// screen ([ListScreen]), with ← and the view's name over the project's,
/// and the desktop header's action in its app bar, Decisions' and Notes'
/// Find, Notes' +, or Pages' Find and style button; then the desktop's
/// view, Code's with its switch and Find over its work, or over its Files
/// (A118), a file opening on its own screen over it, or Terminals' tree
/// (A258); or its issues under their tabs, or its PRs' lanes under their
/// switch, its repository after the project's name, on its PRs a door to
/// your fork and its source as the desktop's ([ProjectRepository]; A471),
/// and the Collaborators list in the app bar, the issues' Find before it as
/// its glass, then their filter ([_IssuesFilter]; github.md, *Pull requests on the phone*, *Issues on the
/// phone*; A472, A473). ← brings Projects
/// back. The Overview's is the project's own: its name under Overview
/// renames it ([ProjectName]), Renaming… after it while it does, Reopen
/// stands before ⋮ in one you archived ([ReopenProject]), and ⋮
/// holds the project's menu ([ProjectMenuButton]; navigation.md, *Doors,
/// menus and keys*, the phone), with no +: a new chat comes from Home's +
/// in Chats (navigation.md, *One + per page*).
class ProjectScreen extends StatelessWidget {
  const ProjectScreen({super.key, required this.project, required this.page});

  final Project project;
  final ProjectPage page;

  @override
  Widget build(BuildContext context) => ListScreen(
    title: page.label,
    detail: page == ProjectPage.issues || page == ProjectPage.pullRequests
        ? ProjectRepository.wordsOf(project)
        : project.name,
    detailed: switch (page) {
      ProjectPage.overview => (style) => _OverviewName(
        project: project,
        style: style,
      ),
      // The repository it reads, a door to your fork and its source once
      // its folder holds both, which opens the two in a sheet (page 116;
      // A471).
      ProjectPage.issues || ProjectPage.pullRequests =>
        (style) => ProjectRepository(project: project, style: style),
      ProjectPage.decisions ||
      ProjectPage.pages ||
      ProjectPage.notes ||
      ProjectPage.code ||
      ProjectPage.terminals => null,
    },
    // The Overview's dot, which opens its colour, a touch picking (A94).
    leading: page == ProjectPage.overview
        ? ProjectColourDot(project: project)
        : null,
    find: switch (page) {
      ProjectPage.overview => OverviewFind(project: project),
      ProjectPage.decisions => DecisionsFind(project: project),
      ProjectPage.pages => PagesFind(project: project.id),
      ProjectPage.notes => NotesFind(project: project),
      ProjectPage.issues => IssuesBarFind(project: project.id),
      ProjectPage.pullRequests ||
      ProjectPage.code ||
      ProjectPage.terminals => null,
    },
    findAsGlass: page == ProjectPage.issues,
    actions: switch (page) {
      ProjectPage.overview => [
        ReopenProject(project: project),
        ProjectMenuButton(project: project.id, appBar: true),
      ],
      ProjectPage.pages => const [PagesStyleButton()],
      ProjectPage.notes => [NewNoteButton(project: project)],
      ProjectPage.issues => [
        _IssuesFilter(project: project.id),
        CollaboratorsButton(project: project.id, appBar: true),
      ],
      ProjectPage.pullRequests => [
        CollaboratorsButton(project: project.id, appBar: true),
      ],
      ProjectPage.decisions ||
      ProjectPage.code ||
      ProjectPage.terminals => const [],
    },
    child: switch (page) {
      ProjectPage.overview => ProjectOverview(project: project),
      ProjectPage.decisions => ProjectDecisions(project: project),
      ProjectPage.pages => ChatPagesList.ofProject(project: project.id),
      ProjectPage.notes => ProjectNotes(project: project),
      ProjectPage.issues => ProjectIssuesList(
        project: project,
        switchOver: true,
      ),
      ProjectPage.pullRequests => ProjectPullRequests(
        project: project,
        switchOver: true,
      ),
      ProjectPage.code => ProjectCode(project: project),
      ProjectPage.terminals => ProjectTerminals(project: project),
    },
  );
}

/// The filter of project [project]'s Issues beside Find's glass
/// ([IssuesWithPullButton]), none under Unposted, which lists your replies.
class _IssuesFilter extends ConsumerWidget {
  const _IssuesFilter({required this.project});

  final ProjectId project;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(unpostedShownProvider((project, UnpostedKind.reply)))
      ? const SizedBox.shrink()
      : IssuesWithPullButton(project: project, appBar: true);
}

/// The project's name under its Overview's title, which renames it, then
/// Renaming… while it does.
class _OverviewName extends ConsumerWidget {
  const _OverviewName({required this.project, required this.style});

  final Project project;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ProjectName(project: project, style: style);
    if (ref.watch(projectRenamingProvider(project.id)) == null) return name;
    return Row(
      spacing: 6,
      children: [
        Flexible(child: name),
        Flexible(
          child: RenamingWords(project: project.id, style: style),
        ),
      ],
    );
  }
}
