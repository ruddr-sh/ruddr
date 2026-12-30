import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../widgets/fold.dart';
import '../widgets/popover.dart';
import 'folder_path.dart';

/// A menu of the projects to choose one from: a new chat's project chip's,
/// a new note's, and a note's Move to another project (S501). Every
/// project, in the order of the list at the rail's foot, but those you
/// archived, unless one is [chosen], and the one it
/// [leaves] out, as a note's own, the [chosen] one checked; then, where a chat can start in
/// none ([onNoProject]), as a new chat's can, No project, checked while
/// it's [noProject] (agents.md, *Chats with no project*); then, where a
/// folder can make one ([onTyped]), Another folder…, a path you type, `~`
/// for your home, the folders there completing it, for one no project holds
/// yet, which the server makes one of. It reads the projects itself.
class ProjectChoiceMenu extends ConsumerStatefulWidget {
  const ProjectChoiceMenu({
    super.key,
    required this.chosen,
    this.leaves,
    required this.onChosen,
    this.noProject = false,
    this.onNoProject,
    this.onTyped,
  });

  final ProjectId? chosen;

  /// The project it leaves out, as a note's own, which it moves from.
  final ProjectId? leaves;

  /// Takes the project chosen.
  final ValueChanged<Project> onChosen;

  /// Whether No project is the one chosen.
  final bool noProject;

  /// Takes No project, chosen; null where a chat can't start in none, as a
  /// note's menu.
  final VoidCallback? onNoProject;

  /// Takes the folder whose path you typed; null where only a project the
  /// server has can be chosen, as a note's.
  final ValueChanged<String>? onTyped;

  @override
  ConsumerState<ProjectChoiceMenu> createState() => _ProjectChoiceMenuState();
}

class _ProjectChoiceMenuState extends ConsumerState<ProjectChoiceMenu> {
  var _typing = false;

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final onTyped = widget.onTyped;
    final onNoProject = widget.onNoProject;
    return MenuPanel(
      // As wide as a path needs, so that Another folder… gives way to its
      // field in place.
      width: onTyped == null ? null : 300,
      children: [
        for (final project in projects)
          if (project.id != widget.leaves &&
              (!project.archived || project.id == widget.chosen))
            MenuItem(
              label: project.name,
              chosen: project.id == widget.chosen,
              onTap: () => widget.onChosen(project),
            ),
        if ((onNoProject ?? onTyped) != null && projects.isNotEmpty)
          const MenuDivider(),
        // Under the projects, above Another folder… (design page 64, pin
        // 1).
        if (onNoProject != null)
          MenuItem(
            label: 'No project',
            chosen: widget.noProject,
            onTap: onNoProject,
          ),
        if (onTyped != null) ...[
          Fold(
            child: _typing
                ? null
                : MenuItem(
                    label: 'Another folder…',
                    onTap: () => setState(() => _typing = true),
                  ),
          ),
          Fold(
            child: _typing
                ? _AnotherFolder(
                    onChosen: onTyped,
                    onEscape: () => setState(() => _typing = false),
                  )
                : null,
          ),
        ],
      ],
    );
  }
}

/// The folder whose path you type, in Another folder…'s place: New project's
/// own field, with the folders that complete it ([FolderPathField]; L732). A
/// chat starts only in a folder that's there, so it offers none to be made.
/// Enter, or a press on one of its rows, takes the folder; Escape gives Another
/// folder… back.
class _AnotherFolder extends ConsumerStatefulWidget {
  const _AnotherFolder({required this.onChosen, required this.onEscape});

  final ValueChanged<String> onChosen;
  final VoidCallback onEscape;

  @override
  ConsumerState<_AnotherFolder> createState() => _AnotherFolderState();
}

class _AnotherFolderState extends ConsumerState<_AnotherFolder> {
  var _path = const FolderPath(makes: false);

  late final _reads = FolderPathReads(
    backend: () => ref.read(backendProvider),
    path: () => mounted ? _path : null,
    takes: (path) => setState(() => _path = path),
  );

  @override
  void dispose() {
    _reads.drop();
    super.dispose();
  }

  void _take(FolderRow? row) {
    if (row != null) widget.onChosen(row.folder);
  }

  @override
  Widget build(BuildContext context) => Padding(
    // Off the item over it, as wide as the menu's items.
    padding: const EdgeInsets.only(top: 4),
    child: FolderPathField(
      path: _path,
      corner: MenuPanel.cornerOf(sheet: Popover.inSheet(context)),
      onType: _reads.type,
      onMove: (by) => setState(() => _path = _path.movedBy(by)),
      onTab: () {
        if (_path.completed case final path?) _reads.type(path);
      },
      onEnter: () => _take(_path.entered),
      onChosen: (at) => _take(_path.rowAt(at)),
      onEscape: widget.onEscape,
    ),
  );
}
