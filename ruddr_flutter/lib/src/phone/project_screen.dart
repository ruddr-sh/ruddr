import 'package:flutter/widgets.dart';

import '../model/project.dart';
import '../shell/chat_pages.dart';
import '../shell/project_colour.dart';
import '../shell/project_decisions.dart';
import '../shell/project_view.dart';
import '../shell/project_work.dart';
import '../shell/rail_state.dart';
import 'page_screen.dart';

/// One of the open project's views on the phone, as a screen over Home,
/// from its row in Projects (the shell page's phone, note 2): a list's
/// screen ([ListScreen]), with ← and the view's name over the project's,
/// and the desktop header's action in its app bar, the Overview's New chat,
/// Decisions' and Notes' Find, or Pages' Find and style button; then the
/// desktop's view, Code's with its switch and Find over its work. ←
/// brings Projects back.
class ProjectScreen extends StatelessWidget {
  const ProjectScreen({super.key, required this.project, required this.page});

  final Project project;
  final ProjectPage page;

  @override
  Widget build(BuildContext context) => ListScreen(
    title: page.label,
    detail: project.name,
    // The Overview's dot, which opens its colour, a touch picking (A94).
    leading: page == ProjectPage.overview
        ? ProjectColourDot(project: project)
        : null,
    find: switch (page) {
      ProjectPage.overview => null,
      ProjectPage.decisions => DecisionsFind(project: project),
      ProjectPage.pages => PagesFind(project: project.id),
      ProjectPage.notes => NotesFind(project: project),
      ProjectPage.code => null,
    },
    actions: switch (page) {
      ProjectPage.overview => const [OverviewNewChat()],
      ProjectPage.pages => const [PagesStyleButton()],
      ProjectPage.notes => [NewNoteButton(project: project)],
      ProjectPage.decisions || ProjectPage.code => const [],
    },
    child: switch (page) {
      ProjectPage.overview => ProjectOverview(project: project),
      ProjectPage.decisions => ProjectDecisions(project: project),
      ProjectPage.pages => ChatPagesList.ofProject(project: project.id),
      ProjectPage.notes => ProjectNotes(project: project),
      ProjectPage.code => ProjectWork(project: project),
    },
  );
}
