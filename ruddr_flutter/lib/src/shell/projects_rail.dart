import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart';
import '../widgets/control.dart';
import '../widgets/count_pill.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart' show KeptInSight;
import 'chat_terminals.dart' show PrintedDot;
import 'chat_list.dart' show rowGround;
import 'chat_menu.dart' show ArchivedFoot;
import 'find_field.dart' show findsIn;
import 'needs_you.dart';
import 'project_menu.dart';
import 'project_numbers.dart';
import 'project_rename.dart' show RenamingWords, projectRenamingProvider;
import 'rail_choices.dart';
import 'rail_state.dart';

// The rail's Projects view (the shell page, project), around its one list
// of chats (rail.dart): the open project's views above its chats, and every
// project at the rail's foot.

/// Whether one of [project]'s agents needs you, as Needs you counts them
/// among [chats]: a stop or an Allow?, or, among [decisions], a decision it
/// waits for.
bool needsYouIn(
  ProjectId project,
  List<Chat> chats, [
  List<Decision> decisions = const [],
]) {
  final inProject = [
    for (final chat in chats)
      if (chat.projectId == project) chat,
  ];
  return needsOf(inProject).isNotEmpty ||
      waitsIn({for (final chat in inProject) chat.id}, decisions);
}

/// The open project's views (app.css's `.pmenu`): Overview, Decisions with
/// how many of them wait on you, Not blocking ones among them, as a chat's
/// door counts its own (the decisions page's view state, How it behaves 1),
/// Pages with how many of its pages wait on you (L121), then Notes, which
/// counts none, as nothing in it waits on you (navigation.md, *Doors, menus
/// and keys*, rule 6), then, for a project on GitHub and on the desktop
/// alone, PRs, which counts none, as its lanes are read as it opens (A381),
/// and Code with how many rows of its work wait on you (A115), then
/// Terminals with a dot while one of its terminals printed
/// since you last looked at it, as a chat's door's (A258; terminal.md,
/// p8 A), each with its icon. The one
/// the chat area shows is selected, and the selection glides to the one you
/// open. On the phone, at touch size, each opens as a screen over Home.
class ProjectViews extends ConsumerWidget {
  const ProjectViews({super.key, required this.project, required this.page});

  final Project project;

  /// The view the chat area shows; null while it shows a chat.
  final ProjectPage? page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.read(railProvider.notifier);
    final waiting = ref.watch(
      decisionsProvider.select(
        (decisions) => [
          for (final decision in decisions.value ?? const <Decision>[])
            if (decision.project == project.id && decision.onYou) decision,
        ].length,
      ),
    );
    return Semantics(
      container: true,
      label: "The project's views",
      child: GlideColumn(
        gap: 1,
        selected: switch (page) {
          final page? => ValueKey(page),
          null => null,
        },
        selection: const _RailSelection(),
        children: [
          ProjectViewRow(
            key: const ValueKey(ProjectPage.overview),
            glyph: Glyphs.grid,
            label: ProjectPage.overview.label,
            selected: page == ProjectPage.overview,
            onTap: () => views.openPage(ProjectPage.overview),
          ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.decisions),
            glyph: Glyphs.decide,
            label: ProjectPage.decisions.label,
            count: waiting,
            selected: page == ProjectPage.decisions,
            onTap: () => views.openPage(ProjectPage.decisions),
          ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.pages),
            glyph: Glyphs.pages,
            label: ProjectPage.pages.label,
            count: ref.watch(projectPagesWaitingProvider(project.id)),
            selected: page == ProjectPage.pages,
            onTap: () => views.openPage(ProjectPage.pages),
          ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.notes),
            glyph: Glyphs.note,
            label: ProjectPage.notes.label,
            selected: page == ProjectPage.notes,
            onTap: () => views.openPage(ProjectPage.notes),
          ),
          // A project on GitHub has its issues, over its PRs, with no count
          // and no dot: what needs you calls through the inbox (A400;
          // github.md, *Nothing here calls you*), on the phone too (A473).
          if (ProjectPage.issues.isIn(project))
            ProjectViewRow(
              key: const ValueKey(ProjectPage.issues),
              glyph: Glyphs.issue,
              label: ProjectPage.issues.label,
              selected: page == ProjectPage.issues,
              onTap: () => views.openPage(ProjectPage.issues),
            ),
          // A project on GitHub has its PRs (A381), on the phone too
          // (github.md, *Pull requests on the phone*; A472); none counts,
          // as its lanes are read once it opens (*Reads and refresh*).
          if (ProjectPage.pullRequests.isIn(project))
            ProjectViewRow(
              key: const ValueKey(ProjectPage.pullRequests),
              glyph: Glyphs.pullRequest,
              label: ProjectPage.pullRequests.label,
              selected: page == ProjectPage.pullRequests,
              onTap: () => views.openPage(ProjectPage.pullRequests),
            ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.code),
            glyph: Glyphs.code,
            label: ProjectPage.code.label,
            count: ref.watch(projectWorkWaitingProvider(project.id)),
            selected: page == ProjectPage.code,
            onTap: () => views.openPage(ProjectPage.code),
          ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.terminals),
            glyph: Glyphs.terminal,
            label: ProjectPage.terminals.label,
            dot: ref.watch(projectTerminalsUnseenProvider(project.id)),
            selected: page == ProjectPage.terminals,
            onTap: () => views.openPage(ProjectPage.terminals),
          ),
        ],
      ),
    );
  }
}

/// A project's colour, the one its avatars are drawn in, as a dot
/// (app.css's `.pdot`): before its name in the projects at the rail's foot,
/// in the list's filter and over its group (design page 1, *Filter and
/// group*).
class ProjectDot extends StatelessWidget {
  const ProjectDot(this.palette, {super.key, this.size = 8});

  final ProjectPalette palette;

  /// How wide it is: the list's 8, or a chip's 7, as No project's on a new
  /// chat's project chip (design page 64's `.gd`).
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AvatarPalettes.dotOf(palette),
      shape: BoxShape.circle,
    ),
  );
}

/// A selected row's ground in the rail's Projects view: a list row's, the
/// rail's raised hover, or the page's on the phone (app.css's `.prow.sel`,
/// `.prj.sel` and `.phone .prj.sel`).
class _RailSelection extends StatelessWidget {
  const _RailSelection();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: Sizes.of(context).rowDecoration(rowGround(context)),
  );
}

/// One of a project's views (app.css's `.prow`): its icon, its name, and how
/// many of what it holds wait on you at its end, a [CountPill] on the
/// accent, as a chat's doors count them, none while none does; or, with a
/// [dot], the dot that says a terminal printed while hidden, there while
/// it's true (design page 38's `.pmenu .prow .tdot`). Hovered, or
/// selected, it is drawn in ink on a list row's ground ([rowGround]), at
/// the form factor's size.
class ProjectViewRow extends StatelessWidget {
  const ProjectViewRow({
    super.key,
    required this.glyph,
    required this.label,
    this.count = 0,
    this.dot,
    required this.selected,
    required this.onTap,
  });

  final GlyphData glyph;
  final String label;
  final int count;

  /// Whether its dot shows, for a view that has one; null for one that
  /// counts.
  final bool? dot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    // Its count at the size a chat's doors count theirs: the header's on the
    // desktop, the doors row's on the phone.
    final (
      countAcross,
      countSide,
      countSize,
    ) = FormFactor.of(context) == FormFactor.phone
        ? (18.0, 5.0, 11.5)
        : (16.0, 4.0, 10.5);
    return Control(
      onTap: onTap,
      on: selected,
      says: ControlSays.label,
      selected: selected,
      label: label,
      value: count > 0
          ? '$count'
          : dot == true
          ? 'one printed while hidden'
          : null,
      opaque: true,
      builder: (context, look, _) => Container(
        height: sizes.menuRow,
        padding: sizes.viewRowPadding,
        // The selection's ground is drawn under it; a hovered row
        // takes its own.
        decoration: sizes.rowDecoration(
          selected ? null : ground.withValues(alpha: ground.a * look.lit),
        ),
        child: Row(
          children: [
            // Its icon darkens only while it is selected.
            Glyph(
              glyph,
              size: 14,
              color: Color.lerp(palette.ink3, palette.ink2, look.on),
            ),
            SizedBox(width: sizes.viewRowSpacing),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: sizes.rowName,
                  color: Color.lerp(palette.ink2, palette.ink, look.lit),
                ),
              ),
            ),
            if (dot case final dot?)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: PrintedDot(shown: dot),
              )
            else if (count > 0)
              CountPill(
                count,
                across: countAcross,
                side: countSide,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(countAcross / 2),
                ),
                style: TextStyle(
                  fontSize: countSize,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: palette.onAccent,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Those of [projects] a Find looking for [find] finds, by their names, down
/// the list: those you use, then those under Archived.
List<Project> projectsFound(List<Project> projects, String find) => [
  for (final project in [...projects.inUse, ...projects.putAway])
    if (findsIn(find, [project.name])) project,
];

/// Every project at the rail's foot (app.css's `.plist`), in the order they
/// were made, which never changes, each with its colour, and a dot when one
/// of its agents needs you (the shell page, project, note 4). It ends at
/// its last project: a new one comes from Projects' + alone (navigation.md,
/// *One + per page*). It folds to the open project, and stays as each
/// device left it between starts ([RailChoices.folded]); a tap on that row
/// brings back the rest, and folds them away again: those that leave fold
/// away in place, and those that come open in at their place, while the
/// open one glides to its own.
/// Folded, the open row counts the folded projects that need you, beside
/// its dot; unfolded, each dot is on its own project, so no dot moves.
/// Another project's row opens it and folds the list to it, on the page the
/// chat area shows, or on its Overview ([RailViews.pickProject]; L713); on
/// the phone, where it sits at Home's foot under your thumb, on its views
/// and chats (the shell page's phone, note 3). While Home's Find looks for [find] in
/// Projects, every project whose name holds it, folded or not, and those
/// alone (L391).
///
/// Unfolded, it ends in the projects you archived (agents.md, *A project
/// you're done with*; design page 133), as the chats' list ends in its own
/// ([ArchivedFoot]): how many, which a click opens under it, the latest
/// first, and folds back up; those a Find finds show open under it, with
/// nothing to fold. None of them calls you.
class ProjectList extends HookConsumerWidget {
  const ProjectList({super.key, this.find = '', this.picked});

  /// What the rail's Find looks for in Projects, or Home's on the phone.
  final String find;

  /// While a Find looks, the project Enter opens, which is the one selected
  /// then; none on the phone.
  final ProjectId? picked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final open = ref.watch(openProjectProvider);
    final folded = ref.watch(railChoicesProvider.select((c) => c.folded));
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final decisions = ref.watch(decisionsProvider).value ?? const <Decision>[];
    final needing = {
      for (final project in projects.inUse)
        if (needsYouIn(project.id, chats, decisions)) project.id,
    };
    final count = needing.where((id) => id != open?.id).length;
    final looks = find.trim().isNotEmpty;
    final found = looks ? projectsFound(projects, find) : projects;
    // Folded, the open one alone, an archived one too; with none open, there
    // is none to fold to.
    final shown = folded && !looks && open != null ? [open] : found.inUse;
    final archived = folded && !looks && open != null
        ? const <Project>[]
        : found.putAway;
    final opened = useState(false);
    final selected = looks ? picked ?? open?.id : open?.id;
    Widget rows(List<Project> projects) => GlideColumn(
      gap: 1,
      selected: projects.any((each) => each.id == selected)
          ? ValueKey(selected)
          : null,
      selection: const _RailSelection(),
      children: [
        for (final project in projects)
          ProjectRow(
            key: ValueKey(project.id),
            project: project,
            open: project.id == open?.id,
            folded: folded,
            needsYou: needing.contains(project.id),
            foldedNeeding: project.id == open?.id && folded ? count : 0,
            onTap: project.id == open?.id
                ? ref.read(railChoicesProvider.notifier).fold
                : () => ref
                      .read(railProvider.notifier)
                      .pickProject(project.id, overview: !phone),
          ),
      ],
    );
    return Semantics(
      container: true,
      label: 'Projects',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          rows(shown),
          Fold(
            fades: true,
            child: archived.isEmpty
                ? null
                : KeptInSight(
                    kept: opened.value,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ArchivedFoot(
                          count: archived.length,
                          open: looks || opened.value,
                          onTap: looks
                              ? null
                              : () => opened.value = !opened.value,
                        ),
                        Fold(
                          child: looks || opened.value ? rows(archived) : null,
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// A project at the rail's foot (app.css's `.prj`): its colour, its name,
/// and at its end, its dot when one of its agents needs you. The open one
/// is drawn in ink, a little bolder, and folded, it counts the folded
/// projects that need you beside its dot, which it carries for them too.
/// Its menu ([ProjectMenu]) opens from ⋯, which takes its end's place as
/// you rest on it on the desktop, and from a right-click on it, under the
/// pointer, the row keeping its ground meanwhile. While it renames, it
/// shows the name it takes, then Renaming… ([RenamingWords]).
class ProjectRow extends HookConsumerWidget {
  const ProjectRow({
    super.key,
    required this.project,
    required this.open,
    required this.folded,
    required this.needsYou,
    required this.foldedNeeding,
    required this.onTap,
  });

  final Project project;

  /// Whether it is the project open in Projects.
  final bool open;

  /// Whether the list is folded to the open project.
  final bool folded;

  /// Whether one of its agents needs you.
  final bool needsYou;

  /// How many folded projects need you, which the open row counts while the
  /// list is folded.
  final int foldedNeeding;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final ground = rowGround(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    // The row keeps its ground while its menu shows, from ⋯ or a
    // right-click.
    final menuShows = useState(false);
    final renaming = ref.watch(projectRenamingProvider(project.id));
    final dot = needsYou || foldedNeeding > 0;
    // What its dot and its count say.
    final needs = [
      if (needsYou) 'Needs you',
      if (foldedNeeding == 1) '1 folded project needs you',
      if (foldedNeeding > 1) '$foldedNeeding folded projects need you',
    ].join(', ');
    final said = [
      if (needs.isNotEmpty) needs,
      if (renaming != null) 'Renaming…',
    ].join(', ');
    // ⋯ as you rest on it, on the desktop, over its end.
    final more = !phone && (hovered.value || menuShows.value);
    void showsMenu(bool shows) {
      if (context.mounted) menuShows.value = shows;
    }

    final row = TouchTarget(
      child: Semantics(
        button: true,
        selected: open,
        expanded: open ? !folded : null,
        label: renaming ?? project.name,
        value: said.isEmpty ? null : said,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: StateFade(
            on: hovered.value || menuShows.value || open,
            builder: (context, t, _) {
              final name = TextStyle(
                fontSize: sizes.rowName,
                fontWeight: open ? FontWeight.w500 : null,
                color: Color.lerp(palette.ink2, palette.ink, t),
              );
              return Container(
                height: sizes.menuRow,
                padding: sizes.projectRowPadding,
                // The open one's ground is the selection's, drawn under it.
                decoration: sizes.rowDecoration(
                  open ? null : ground.withValues(alpha: ground.a * t),
                ),
                child: Row(
                  children: [
                    ProjectDot(project.palette),
                    SizedBox(width: sizes.projectRowSpacing),
                    Expanded(
                      child: Row(
                        children: [
                          // The name it takes while it renames, then
                          // Renaming… (agents.md, *Rename*).
                          Flexible(
                            child: Text(
                              renaming ?? project.name,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: name,
                            ),
                          ),
                          if (renaming != null) ...[
                            SizedBox(width: sizes.projectRowSpacing),
                            Flexible(
                              child: RenamingWords(
                                project: project.id,
                                style: TextStyle(
                                  fontSize: FontSizes.xs,
                                  color: palette.ink3,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Its count and its dot give way to ⋯ as you rest on
                    // it, which takes their place.
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: phone ? 0 : _moreRoom,
                      ),
                      child: ShownFade(
                        shown: !more,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (foldedNeeding > 0) ...[
                              SizedBox(width: sizes.projectRowSpacing),
                              Text(
                                '$foldedNeeding',
                                style: TextStyle(
                                  fontFamily: Fonts.mono,
                                  fontSize: sizes.foldedCount,
                                  fontWeight: FontWeight.w500,
                                  height: 1,
                                  color: palette.ink3,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                            if (dot) ...[
                              // Beside the count, the dot stays in its
                              // column.
                              SizedBox(
                                width:
                                    sizes.projectRowSpacing +
                                    (foldedNeeding > 0 ? 6 : 0),
                              ),
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: palette.accent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
    // A right-click opens its menu under the pointer, as ⋯ does under
    // itself (navigation.md, *Doors, menus and keys*, rule 2).
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: RightClickMenu(
        menu: (context, _, asked) =>
            ProjectMenu(project: project.id, openOn: asked, onOpen: showsMenu),
        child: Stack(
          children: [
            row,
            if (!phone)
              Positioned(
                top: 0,
                bottom: 0,
                right: _moreInset,
                child: Center(
                  child: ShownFade(
                    shown: more,
                    child: ProjectMenuButton(
                      project: project.id,
                      onOpen: showsMenu,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// How far from the row's end ⋯ stands, and the room its count and dot
  /// keep for it, so that the name gives it room.
  static const _moreInset = 3.0;
  static const _moreRoom = 24.0 + _moreInset - 8;
}
