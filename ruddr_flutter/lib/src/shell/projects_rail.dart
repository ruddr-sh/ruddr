import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_list.dart';
import 'needs_you.dart';
import 'rail_state.dart';

// The rail's Projects view (the shell page, project): the open project's
// views, then its chats, and every project at the rail's foot.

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

/// Projects: the open project's views, its chats by activity, then every
/// project at the foot, each part set off by a line. Under the views, the
/// projects take half the room at most, scrolling when they need more, and
/// the chats keep the rest.
class ProjectsView extends ConsumerWidget {
  const ProjectsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final project = ref.watch(openProjectProvider);
    final page = ref.watch(railProvider.select((rail) => rail.page));
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final divider = PixelLine(margin: sizes.divider, color: palette.line);
    const gap = SizedBox(height: 2);
    // The page draws no scrollbar, for calm.
    final calm = ScrollConfiguration.of(context).copyWith(scrollbars: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (project != null) ...[
          ProjectViews(project: project, page: page),
          gap,
          divider,
          gap,
        ],
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ScrollConfiguration(
                    behavior: calm,
                    child: SingleChildScrollView(
                      child: project == null
                          ? const SizedBox.shrink()
                          : ChatList(
                              chats: [
                                for (final chat in chats)
                                  if (chat.projectId == project.id) chat,
                              ],
                              project: project.id,
                              selecting: page == null,
                            ),
                    ),
                  ),
                ),
                gap,
                divider,
                gap,
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: room.maxHeight / 2),
                  child: ScrollConfiguration(
                    behavior: calm,
                    child: const SingleChildScrollView(child: ProjectList()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The open project's views (app.css's `.pmenu`): Overview, Decisions with
/// how many of them wait on you (the decisions page's view state, How it
/// behaves 1), then Notes with how many it has, each with its icon. The one
/// the chat area shows is selected, and the selection glides to the one you
/// open.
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
            if (decision.project == project.id &&
                decision.state == DecisionState.waiting)
              decision,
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
            label: 'Overview',
            selected: page == ProjectPage.overview,
            onTap: () => views.openPage(ProjectPage.overview),
          ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.decisions),
            glyph: Glyphs.decide,
            label: 'Decisions',
            count: waiting,
            selected: page == ProjectPage.decisions,
            onTap: () => views.openPage(ProjectPage.decisions),
          ),
          ProjectViewRow(
            key: const ValueKey(ProjectPage.notes),
            glyph: Glyphs.note,
            label: 'Notes',
            count: project.notes,
            selected: page == ProjectPage.notes,
            onTap: () => views.openPage(ProjectPage.notes),
          ),
        ],
      ),
    );
  }
}

/// A selected row's ground in the rail's Projects view: the rail's raised
/// hover (app.css's `.prow.sel` and `.prj.sel`).
class _RailSelection extends StatelessWidget {
  const _RailSelection();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.of(context).hoverRaised,
      borderRadius: BorderRadius.circular(Radii.control),
    ),
  );
}

/// One of a project's views (app.css's `.prow`): its icon, its name, and how
/// many it holds at its end, none when it holds nothing. Hovered, or
/// selected, it is drawn in ink on the raised hover.
class ProjectViewRow extends HookWidget {
  const ProjectViewRow({
    super.key,
    required this.glyph,
    required this.label,
    this.count = 0,
    required this.selected,
    required this.onTap,
  });

  final GlyphData glyph;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        value: count > 0 ? '$count' : null,
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: hovered.value || selected,
              builder: (context, t, _) => Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                // The selection's ground is drawn under it; a hovered row
                // takes its own.
                decoration: BoxDecoration(
                  color: selected
                      ? null
                      : palette.hoverRaised.withValues(
                          alpha: palette.hoverRaised.a * t,
                        ),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: Row(
                  children: [
                    // Its icon darkens only while it is selected.
                    StateFade(
                      on: selected,
                      builder: (context, darker, _) => Glyph(
                        glyph,
                        size: 14,
                        color: Color.lerp(palette.ink3, palette.ink2, darker),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.m,
                          color: Color.lerp(palette.ink2, palette.ink, t),
                        ),
                      ),
                    ),
                    if (count > 0)
                      Text(
                        '$count',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: palette.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Every project at the rail's foot (app.css's `.plist`), in the order they
/// were made, which never changes, each with its colour, and a dot when one
/// of its agents needs you (the shell page, project, note 4). It folds to
/// the open project, and a tap on that row brings back the rest, and folds
/// them away again: those that leave fold away in place, and those that
/// come open in at their place, while the open one glides to its own.
/// Folded, the open row counts the folded projects that need you, beside
/// its dot; unfolded, each dot is on its own project, so no dot moves.
/// Another project's row opens it, on its Overview.
class ProjectList extends ConsumerWidget {
  const ProjectList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final open = ref.watch(openProjectProvider);
    final folded = ref.watch(projectsFoldedProvider);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final decisions = ref.watch(decisionsProvider).value ?? const <Decision>[];
    final needing = {
      for (final project in projects)
        if (needsYouIn(project.id, chats, decisions)) project.id,
    };
    final count = needing.where((id) => id != open?.id).length;
    return Semantics(
      container: true,
      label: 'Projects',
      child: GlideColumn(
        gap: 1,
        selected: open == null ? null : ValueKey(open.id),
        selection: const _RailSelection(),
        children: [
          for (final project in projects)
            if (!folded || project.id == open?.id)
              ProjectRow(
                key: ValueKey(project.id),
                project: project,
                open: project.id == open?.id,
                folded: folded,
                needsYou: needing.contains(project.id),
                foldedNeeding: project.id == open?.id && folded ? count : 0,
                onTap: project.id == open?.id
                    ? ref.read(projectsFoldedProvider.notifier).toggle
                    : () => ref
                          .read(railProvider.notifier)
                          .openProject(project.id),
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
class ProjectRow extends HookWidget {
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
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final dot = needsYou || foldedNeeding > 0;
    // What its dot and its count say.
    final needs = [
      if (needsYou) 'Needs you',
      if (foldedNeeding == 1) '1 folded project needs you',
      if (foldedNeeding > 1) '$foldedNeeding folded projects need you',
    ].join(', ');
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: open,
        expanded: open ? !folded : null,
        label: project.name,
        value: needs.isEmpty ? null : needs,
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: hovered.value || open,
              builder: (context, t, _) => Container(
                height: 30,
                padding: const EdgeInsets.only(left: 12, right: 8),
                // The open one's ground is the selection's, drawn under it.
                decoration: BoxDecoration(
                  color: open
                      ? null
                      : palette.hoverRaised.withValues(
                          alpha: palette.hoverRaised.a * t,
                        ),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: AvatarPalettes.dotOf(project.palette),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        project.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.m,
                          fontWeight: open ? FontWeight.w500 : null,
                          color: Color.lerp(palette.ink2, palette.ink, t),
                        ),
                      ),
                    ),
                    if (foldedNeeding > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        '$foldedNeeding',
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: FontSizes.s,
                          fontWeight: FontWeight.w500,
                          height: 1,
                          color: palette.ink3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                    if (dot) ...[
                      // Beside the count, the dot stays in its column.
                      SizedBox(width: foldedNeeding > 0 ? 18 : 12),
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
          ),
        ),
      ),
    );
  }
}
