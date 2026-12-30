import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import 'delete_sheet.dart';
import 'project_acts.dart';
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
/// first, as a chat's Rename opens the chat, and closes it. Under a line,
/// the two rows a chat's menu ends with (agents.md, *A project you're done
/// with*; design page 133): Archive, and Delete… in red, which asks first
/// ([onDelete]). An archived project's holds Reopen and Delete…, as an
/// archived chat's does. On the phone's sheet, the project's name and its
/// folder title it. It reads the project itself, as the phone's sheet comes
/// a frame after the control that opened it, and shows it as it last was
/// once it's gone.
class ProjectMenuPanel extends HookConsumerWidget {
  const ProjectMenuPanel({
    super.key,
    required this.project,
    required this.close,
    required this.onDelete,
  });

  final ProjectId project;
  final VoidCallback close;

  /// Opens Delete's question.
  final VoidCallback onDelete;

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
    // What Delete's question counts, asked for as the menu opens, so that
    // it's in it as it asks ([projectDeletion]).
    ref.listen(projectDeletionProvider(id), (_, _) {});
    final rail = ref.read(railProvider.notifier);
    final actions = ref.read(projectActionsProvider);
    VoidCallback then(VoidCallback does) => () {
      close();
      does();
    };
    final title = SheetTitle(
      title: Text(project.name),
      under: TextSpan(text: homeShortened(project.folder)),
    );
    final delete = MenuItem(
      glyph: Glyphs.trash,
      label: 'Delete…',
      negative: true,
      onTap: then(onDelete),
    );
    if (project.archived) {
      return MenuPanel(
        sheetTitle: title,
        children: [
          MenuItem(
            glyph: Glyphs.archive,
            label: 'Reopen',
            onTap: then(() => actions.reopen(id)),
          ),
          const MenuDivider(),
          delete,
        ],
      );
    }
    return MenuPanel(
      sheetTitle: title,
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
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.archive,
          label: 'Archive',
          onTap: then(() => actions.archive(id)),
        ),
        delete,
      ],
    );
  }
}

/// What Delete asks of project [id] ([DeleteSheet]; design page 133, *A
/// project you're done with*): what Ruddr forgets with it, counted, and that
/// its folder stays, with where it is when it has no chats, or that its
/// sessions stay their agents' where it has some; null once it's gone. It
/// asks at once: while the server hasn't told its counts, without them, in
/// the room they'd take, its Delete off until they say what goes.
Deletion? projectDeletion(WidgetRef ref, ProjectId id) {
  final project = ref.watch(
    projectsProvider.select(
      (projects) => projects.value?.where((each) => each.id == id).firstOrNull,
    ),
  );
  if (project == null) return null;
  final told = ref.watch(projectDeletionProvider(id));
  // Its agents' by their descriptors' names, in the registry's order
  // (A147): "Claude's", "Claude's and Codex's".
  final kinds = ref.watch(
    chatsProvider.select(
      (chats) => _Kinds([
        for (final chat in chats.value ?? const <Chat>[])
          if (chat.projectId == id) chat.kind,
      ]),
    ),
  );
  final whose = (ref.watch(agentsProvider).value ?? Agents.none).namesOf(
    kinds.kinds,
    suffix: "'s",
  );
  final counted = told.value;
  final chats = counted?.chats ?? kinds.kinds.length;
  return (
    title: 'Delete ${project.name}?',
    forgets: counted == null
        ? _forgetsAll(chats: chats > 0)
        : forgottenWith(counted),
    stays: chats == 0
        ? 'Its folder stays as it is, with its files: '
              '${homeShortened(project.folder)}.'
        : 'Its folder stays as it is, with its files. Its sessions stay '
              '$whose, where they ran, and Bring in can find them again.',
    room: counted == null ? forgottenWith(_most) : null,
    waits: counted == null,
  );
}

/// More than a project holds, for the room its counts keep.
const _most = ProjectDeletion(
  chats: 888,
  decisions: 8888,
  pages: 8888,
  notes: 8888,
);

/// What goes with a project, while its counts aren't told.
String _forgetsAll({required bool chats}) => chats
    ? 'Ruddr forgets the project: its chats with their teams, its decisions, '
          'pages and notes, its name and its colour.'
    : 'Ruddr forgets the project: its name, its colour, its pages, decisions '
          'and notes. It has no chats.';

/// What goes with a project, [counted], as the page words it: what it has
/// none of left out.
String forgottenWith(ProjectDeletion counted) {
  final ProjectDeletion(:chats, :decisions, :pages, :notes) = counted;
  if (chats == 0) return _forgetsAll(chats: false);
  final kept = [
    if (decisions > 0) countLabel(decisions, 'decision'),
    if (pages > 0) countLabel(pages, 'page'),
    if (notes > 0) countLabel(notes, 'note'),
  ];
  return 'Ruddr forgets the project: '
      'its ${chats == 1 ? 'chat with its team' : '$chats chats with their teams'}, '
      '${switch (kept) {
        [] => '',
        [final one] => 'its $one, ',
        [...final all, final last] => 'its ${all.join(', ')} and $last, ',
      }}'
      'its name and its colour.';
}

/// The kinds of a project's agents, the same while they're the same ones.
@immutable
class _Kinds {
  const _Kinds(this.kinds);

  final List<AgentKind> kinds;

  @override
  bool operator ==(Object other) =>
      other is _Kinds && listEquals(other.kinds, kinds);

  @override
  int get hashCode => Object.hashAll(kinds);
}

/// A project's menu ([ProjectMenuPanel]), with the question its Delete…
/// asks: under [anchor], or over it from a row at the rail's foot, its end
/// on the anchor's, as ⋯ on its row and the phone's ⋮ open it; or with none,
/// where it stands, opening as [openOn] changes, as a right-click on its row
/// asks for it ([RightClickMenu]). It tells [onOpen] while it or its question
/// shows.
class ProjectMenu extends HookWidget {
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
    final deleting = useState(0);
    final menu = useRef(false);
    final asks = useRef(false);
    void told() => onOpen?.call(menu.value || asks.value);
    final anchor = this.anchor;
    // Its question, built once Delete… is chosen, as a chat's (A318).
    final parts = [
      Popover(
        toEnd: anchor != null,
        openOn: openOn,
        onOpen: (open) {
          menu.value = open;
          told();
        },
        anchor: anchor ?? (context, toggle) => const SizedBox.shrink(),
        panel: (context, close) => ProjectMenuPanel(
          project: project,
          close: close,
          onDelete: () => deleting.value++,
        ),
      ),
      AskedFor(
        asked: deleting.value,
        builder: (context, asked) => DeleteSheetPopover(
          asksOf: (ref) => projectDeletion(ref, project),
          onDelete: (ref) => ref.read(projectActionsProvider).delete(project),
          asked: asked,
          onOpen: (open) {
            asks.value = open;
            told();
          },
        ),
      ),
    ];
    return anchor != null
        ? Row(mainAxisSize: MainAxisSize.min, children: parts)
        : Stack(clipBehavior: Clip.none, children: parts);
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
