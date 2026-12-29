import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'project_colour.dart' show projectColourAskProvider;
import 'project_rename.dart' show projectRenameAskProvider;
import 'project_view.dart' show homeShortened;
import 'rail_state.dart';
import 'window_keys.dart' show Keys;

// A project's menu (navigation.md, *Doors, menus and keys*, rule 2; design
// page 23, Menus, 3): one list, the menu a chat's row has, read by ⋯ on its
// row at the rail's foot, a right-click on the row, a long press on the
// phone, and the phone's Overview's ⋮.

/// A project's menu (design page 23's `.menu`, 3): Rename…, which opens its
/// name's field in its Overview's head, F2 named beside it; and Colour…,
/// its swatch a circle in the project's colour, which opens its colour
/// from its Overview's dot, no New chat among them: a new chat comes from
/// Chats' + (navigation.md, *One + per page*). Each opens its Overview
/// first, as a chat's Rename opens the chat, and closes it. On the
/// phone's sheet, the project's name and its folder title it. It reads the
/// project itself, as the phone's sheet comes a frame after the control
/// that opened it, and shows it as it last was once it's gone.
class ProjectMenuPanel extends HookConsumerWidget {
  const ProjectMenuPanel({
    super.key,
    required this.project,
    required this.close,
  });

  final ProjectId project;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref.watch(
      projectsProvider.select(
        (projects) => projects.value
            ?.where((each) => each.id == this.project)
            .firstOrNull,
      ),
    );
    final project = useAsItStood(listed, leaving: listed == null);
    if (project == null) return const MenuPanel(children: []);
    final id = project.id;
    final rail = ref.read(railProvider.notifier);
    VoidCallback then(VoidCallback does) => () {
      close();
      does();
    };
    return MenuPanel(
      sheetTitle: SheetTitle(
        title: Text(project.name),
        under: TextSpan(text: homeShortened(project.folder)),
      ),
      children: [
        MenuItem(
          glyph: Glyphs.rename,
          label: 'Rename…',
          keys: Keys.rename,
          onTap: then(() {
            rail.openProject(id);
            ref.read(projectRenameAskProvider.notifier).ask(id);
          }),
        ),
        MenuItem(
          lead: (size) => ProjectSwatch(
            colour: AvatarPalettes.dotOf(project.palette),
            size: size,
          ),
          label: 'Colour…',
          onTap: then(() {
            rail.openProject(id);
            ref.read(projectColourAskProvider.notifier).ask(id);
          }),
        ),
      ],
    );
  }
}

/// A project's menu ([ProjectMenuPanel]): under [anchor], or over it from a
/// row at the rail's foot, its end on the anchor's, as ⋯ on its row and the
/// phone's ⋮ open it; or with none, where
/// it stands, opening as [openOn] changes, as a right-click on its row asks
/// for it ([RightClickMenu]). It tells [onOpen] as it opens and closes.
class ProjectMenu extends StatelessWidget {
  const ProjectMenu({
    super.key,
    required this.project,
    this.anchor,
    this.openOn,
    this.onOpen,
  });

  final ProjectId project;
  final Widget Function(BuildContext context, VoidCallback toggle)? anchor;
  final Object? openOn;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) {
    final anchor = this.anchor;
    return Popover(
      toEnd: anchor != null,
      openOn: openOn,
      onOpen: onOpen,
      anchor: anchor ?? (context, toggle) => const SizedBox.shrink(),
      panel: (context, close) =>
          ProjectMenuPanel(project: project, close: close),
    );
  }
}

/// ⋯ on a project's row at the rail's foot as you rest on it, and ⋮ in the
/// phone's app bar over its Overview ([appBar]), which open its menu
/// ([ProjectMenu]); it tells [onOpen] as the menu opens and closes.
class ProjectMenuButton extends StatelessWidget {
  const ProjectMenuButton({
    super.key,
    required this.project,
    this.appBar = false,
    this.onOpen,
  });

  final ProjectId project;

  /// Whether it is in the phone's app bar, at the bar's buttons' size.
  final bool appBar;
  final ValueChanged<bool>? onOpen;

  @override
  Widget build(BuildContext context) => ProjectMenu(
    project: project,
    onOpen: onOpen,
    anchor: (context, toggle) => IconButtonGhost(
      glyph: Glyphs.more,
      label: 'More',
      small: !appBar,
      onPressed: toggle,
    ),
  );
}

/// A project's swatch where a menu item's glyph stands (design page 23's
/// `.menu-i .sw`): a circle of [colour], [size] across, its edge a faint
/// ring of the ink inside it.
class ProjectSwatch extends StatelessWidget {
  const ProjectSwatch({super.key, required this.colour, required this.size});

  final Color colour;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ink = Palette.of(context).ink;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: ink.withValues(alpha: ink.a * .18),
          width: 1.5,
        ),
      ),
    );
  }
}
