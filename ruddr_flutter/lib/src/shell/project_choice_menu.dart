import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/own_menu.dart';
import '../widgets/popover.dart';
import '../widgets/whole_pixels.dart';

/// A menu of the projects to choose one from: a new chat's project chip's,
/// a new note's, and a note's Move to another project (S501). Every
/// project, in the order of the list at the rail's foot, but those you
/// archived, unless one is [chosen], and the one it
/// [leaves] out, as a note's own, the [chosen] one checked; then, where a chat can start in
/// none ([onNoProject]), as a new chat's can, No project, checked while
/// it's [noProject] (agents.md, *Chats with no project*); then, where a
/// folder can make one ([onTyped]), Another folder…, a path you type, `~`
/// for your home, for a folder no project holds yet, which the server makes
/// one of. It reads the projects itself.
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
          Fold(child: _typing ? _PathField(onChosen: onTyped) : null),
        ],
      ],
    );
  }
}

/// Where you type a folder's path (app.css's `.inp`), which Enter takes.
class _PathField extends HookWidget {
  const _PathField({required this.onChosen});

  final ValueChanged<String> onChosen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // In the phone's sheet, as tall as its rows ask a thumb for (L128).
    final height = Popover.inSheet(context) ? 40.0 : 28.0;
    // Inside the menu, its corners are the menu's less how far in it
    // stands (look.md, *Corners*).
    const room = 4.0;
    final corner = MenuPanel.cornerOf(
      sheet: Popover.inSheet(context),
      further: room,
    );
    return Padding(
      padding: const EdgeInsets.all(room),
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.centerLeft,
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(corner),
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(corner),
          border: PixelBorder.allOf(context, color: palette.line),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: TextField(
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: fieldMenu,
            autofocus: true,
            onSubmitted: (path) {
              final folder = path.trim();
              if (folder.isNotEmpty) onChosen(folder);
            },
            cursorColor: palette.ink,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w400,
              letterSpacing: 0,
              height: 1.2,
              color: palette.ink,
            ),
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              floatingLabelBehavior: FloatingLabelBehavior.never,
              hintText: "A folder's path, ~ for your home",
              hintStyle: TextStyle(
                fontFamily: Fonts.ui,
                fontSize: FontSizes.s,
                color: palette.ink3,
              ),
              hintFadeDuration: Duration.zero,
            ),
          ),
        ),
      ),
    );
  }
}
