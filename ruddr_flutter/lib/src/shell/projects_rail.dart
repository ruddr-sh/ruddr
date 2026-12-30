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
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/head_ground.dart';
import '../widgets/key_stops.dart' show KeyList;
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart' show KeptInSight;
import '../widgets/width_builder.dart';
import 'chat_doors.dart' show DoorIcon, DoorIconLook;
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

/// The open project's views, as icons side by side over its chats (page 106's
/// `.ricons`; github-issues/p2 A; navigation.md, *Doors, menus and keys*):
/// - Overview;
/// - Decisions, with how many of them wait on you, Not blocking ones among
///   them, as a chat's door counts its own (the decisions page's view state,
///   How it behaves 1);
/// - Pages, with how many of its pages wait on you (L121);
/// - Notes, which counts none, as nothing in it waits on you;
/// - for a project on GitHub, Issues, which counts none, as what needs you
///   calls through the inbox (A400; github.md, *Nothing here calls you*), and
///   PRs, none either, as its lanes are read as it opens (A381);
/// - Code, with how many rows of its work wait on you (A115);
/// - Terminals, with a dot while one of its terminals printed since you last
///   looked at it, as a chat's door's (A258; terminal.md, p8 A).
///
/// They share one row, each as wide as its share of it; in a rail under
/// [oneRowFrom] wide they stand in two, the first half on top. The one the
/// chat area shows is selected, and the selection glides to the one you open.
/// On the phone, at touch size, each opens as a screen over Home.
class ProjectViews extends ConsumerWidget {
  const ProjectViews({super.key, required this.project, required this.page});

  final Project project;

  /// The view the chat area shows; null while it shows a chat.
  final ProjectPage? page;

  /// How wide the rail is at the least for all of them to stand in one row.
  static const oneRowFrom = 260.0;

  /// What the rail keeps of its width beside them: 8 at each side, and its
  /// line.
  static const _railKeeps = 17.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.read(railProvider.notifier);
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final waiting = ref.watch(
      decisionsProvider.select(
        (decisions) => [
          for (final decision in decisions.value ?? const <Decision>[])
            if (decision.project == project.id && decision.onYou) decision,
        ].length,
      ),
    );
    final shown = {
      for (final view in ProjectPage.values)
        if (view.isIn(project))
          view: ProjectViewRow(
            glyph: switch (view) {
              ProjectPage.overview => Glyphs.grid,
              ProjectPage.decisions => Glyphs.decide,
              ProjectPage.pages => Glyphs.pages,
              ProjectPage.notes => Glyphs.sticky,
              ProjectPage.issues => Glyphs.issue,
              ProjectPage.pullRequests => Glyphs.pullRequest,
              ProjectPage.code => Glyphs.code,
              ProjectPage.terminals => Glyphs.terminal,
            },
            label: view.label,
            count: switch (view) {
              ProjectPage.decisions => waiting,
              ProjectPage.pages => ref.watch(
                projectPagesWaitingProvider(project.id),
              ),
              ProjectPage.code => ref.watch(
                projectWorkWaitingProvider(project.id),
              ),
              _ => 0,
            },
            dot: view == ProjectPage.terminals
                ? ref.watch(projectTerminalsUnseenProvider(project.id))
                : null,
            selected: page == view,
            onTap: () => views.openPage(view),
          ),
    };
    return Semantics(
      container: true,
      label: "The project's views",
      child: HeadGround(
        // Their counts are ringed in what they stand on.
        color: sizes.rowsOnPage ? palette.page : palette.surface,
        child: Padding(
          padding: sizes.viewsPadding,
          child: WidthBuilder(
            builder: (context, width) => GlideColumn(
              selected: switch (page) {
                final page? => ValueKey(page),
                null => null,
              },
              selection: const _RailSelection(),
              children: [
                for (final MapEntry(key: view, value: row) in shown.entries)
                  GlideTile(
                    key: ValueKey(view),
                    columns: phone || width + _railKeeps >= oneRowFrom
                        ? shown.length
                        : (shown.length / 2).ceil(),
                    across: sizes.rowsGap,
                    down: sizes.rowsGap,
                    child: row,
                  ),
              ],
            ),
          ),
        ),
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

/// One of a project's views, as its icon (page 106's `.ricons .ib`): its name
/// is its tip, on a rest on the desktop and on a long press on the phone, and
/// what screen readers hear. How many of what it holds wait on you stands on
/// its icon's corner, as on a chat's doors ([DoorIcon]), none while none does;
/// or, with a [dot], the dot that says a terminal printed while hidden, there
/// while it's true. Its ground, a list row's ([rowGround]), rises under the
/// pointer, and its ink deepens while it is selected, as a door's do, at the
/// form factor's size. It is as wide as the room it's given.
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
    final dot = this.dot;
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
      tip: label,
      tipOnPhone: true,
      opaque: true,
      builder: (context, look, _) => Container(
        height: sizes.menuRow,
        // The selection's ground is drawn under it; a hovered one takes its
        // own.
        decoration: ControlDecoration(
          color: selected
              ? null
              : ground.withValues(alpha: ground.a * look.lit),
        ),
        child: Center(
          child: DoorIcon(
            look: FormFactor.of(context) == FormFactor.phone
                ? DoorIconLook.phone
                : DoorIconLook.desktop,
            glyph: glyph,
            ink: Color.lerp(palette.ink2, palette.ink, look.on)!,
            waiting: dot == true ? 1 : count,
            dot: dot != null,
          ),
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
    Widget rows(List<Project> projects) => KeyList.whole(
      child: GlideColumn(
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
      ),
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
      // A row, whose menu is said of it from outside.
      apart: false,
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
