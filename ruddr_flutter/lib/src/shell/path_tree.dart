import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/files.dart' show FilesEntry;
import '../theme/palette.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart' show lineRatioOf;
import 'list_groups.dart' show ListRowGround;
import 'project_view.dart' show HangLine;

// A tree of paths as the review's first design draws it (review.md, *Files*;
// round 4's `.tr` and `.tgd`, the owner's n30 and n41): the review's files and
// Files' worktree walk it alike, and their rows stand and are lined alike; each
// list fills its rows its own way.

/// What a folder's line does on a row under it: it [runs] past the row,
/// more of the folder following; it [closes] on it with a corner, the row
/// the last the folder holds; or it closed on a row above, and is [gone].
enum TreeLine { runs, closes, gone }

/// A row of a tree as [walkTree] walks it: its [entry]; its [label], a
/// folder's joined with the folders it holds alone, as `lib/src`; and the
/// line of each folder over it, the outermost first, as many as it stands
/// deep.
typedef TreeWalked = ({FilesEntry entry, String label, List<TreeLine> lines});

/// The rows of a tree from its top: each folder's entries as [under] gives
/// them, an [open] one's rows under it, one step in; an open folder holding
/// one folder alone stands as one row with it, as `lib/src`, its rows
/// those of the last (Files' A129). Each folder's line runs while more of
/// it follows, and closes on its last row with a corner, never running to
/// the tree's end (n30, n41).
List<TreeWalked> walkTree({
  required List<FilesEntry> Function(String folder) under,
  required bool Function(String folder) open,
}) {
  final rows = <TreeWalked>[];
  // [over]: the lines of the folders over [folder]'s, the outermost first;
  // [lined], whether [folder] has a line of its own, as the top has none.
  void walk(String folder, List<TreeLine> over, {required bool lined}) {
    final entries = under(folder);
    for (final (index, entry) in entries.indexed) {
      final last = index == entries.length - 1;
      var label = entry.name;
      var inner = entry.path;
      final opened = entry.folder && open(entry.path);
      if (opened) {
        while (true) {
          final held = under(inner);
          if (held.length != 1 || !held.single.folder) break;
          label = '$label/${held.single.name}';
          inner = held.single.path;
        }
      }
      rows.add((
        entry: entry,
        label: label,
        lines: [...over, if (lined) last ? TreeLine.closes : TreeLine.runs],
      ));
      if (opened) {
        walk(inner, [
          ...over,
          if (lined) last ? TreeLine.gone : TreeLine.runs,
        ], lined: true);
      }
    }
  }

  walk('', const [], lined: false);
  return rows;
}

/// How a tree's rows stand (round 4's `.tr`): each step down the tree in
/// by [step]; a row's lead, a folder's chevron or a file's mark, [lead]
/// wide, at its depth's place, a folder's line hanging from its middle; a
/// corner [corner] wide, along to its last row's lead.
abstract final class TreeSizes {
  static const step = 14.0;
  static const lead = 13.0;
  static const corner = 7.0;

  /// Where the lead of a row [depth] deep starts, from the row's side.
  static double leadAt(int depth) => 4 + depth * step;

  /// Where the line of the folder [depth] deep stands, from the row's side:
  /// under its lead's middle.
  static double lineAt(int depth) => leadAt(depth) + 6;
}

/// A row of a tree (round 4's `.tr`), as the review's list and Files' tree
/// frame theirs: [height] tall, the [lines] of the folders over it drawn
/// through it, one a step ([TreeSizes]); then, in from its side by as many
/// steps, or by [depth]'s where it stands in a list with no lines, as a
/// found line under its file, its [lead], and what [builder] builds, given
/// whether the pointer rests on it. It stands on a list's row's ground
/// ([ListRowGround]): [ground] at rest when given, as a chosen row's, and
/// the hover's while the pointer rests on it; a tap does [onTap]. Screen
/// readers read [label], [selected] and, a folder's, whether it's
/// [expanded].
class PathTreeRow extends HookWidget {
  const PathTreeRow({
    super.key,
    this.lines = const [],
    this.depth,
    required this.height,
    required this.label,
    this.value,
    required this.onTap,
    required this.lead,
    required this.builder,
    this.selected = false,
    this.expanded,
    this.ground,
  });

  final List<TreeLine> lines;
  final int? depth;
  final double height;
  final String label;
  final String? value;
  final VoidCallback onTap;
  final Widget lead;
  final Widget Function(BuildContext context, bool hovered) builder;
  final bool selected;
  final bool? expanded;
  final Color? ground;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final depth = this.depth ?? lines.length;
    return TouchTarget.heard(
      child: Semantics(
        button: true,
        label: label,
        value: value,
        selected: selected,
        expanded: expanded,
        onTap: onTap,
        excludeSemantics: true,
        child: ListRowGround(
          padding: EdgeInsets.zero,
          ground: ground,
          onTap: onTap,
          onHover: (on) => hovered.value = on,
          child: SizedBox(
            height: height,
            child: CustomPaint(
              painter: lines.isEmpty
                  ? null
                  : TreeLinesPainter(
                      lines: lines,
                      color: palette.line2,
                      ratio: lineRatioOf(context),
                    ),
              child: Padding(
                padding: EdgeInsets.only(
                  left: TreeSizes.leadAt(depth),
                  right: 8,
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: TreeSizes.lead,
                      child: Center(child: lead),
                    ),
                    const SizedBox(width: 6),
                    Expanded(child: builder(context, hovered.value)),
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

/// The lines of the folders over a row of a tree (round 4's `.tgd`): each
/// that [TreeLine.runs] down through the row, one that [TreeLine.closes]
/// down to its middle, then along to its lead with a rounded corner, as a
/// member's row hangs from its chat's ([HangLine]); in [color], on whole
/// pixels where it has a [ratio] (lineRatioOf).
class TreeLinesPainter extends CustomPainter {
  const TreeLinesPainter({
    required this.lines,
    required this.color,
    required this.ratio,
  });

  final List<TreeLine> lines;
  final Color color;
  final double? ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final ratio = this.ratio;
    final thick = ratio == null
        ? 1.0
        : math.max(1, ratio.floorToDouble()) / ratio;
    final along = HangLine(color: color, ratio: ratio);
    final line = Paint()
      ..color = color
      ..isAntiAlias = ratio == null;
    for (final (depth, each) in lines.indexed) {
      final x = TreeSizes.lineAt(depth);
      switch (each) {
        case TreeLine.runs:
          canvas.drawRect(Rect.fromLTWH(x, 0, thick, size.height), line);
        case TreeLine.closes:
          canvas
            ..save()
            ..translate(x, 0);
          along.paint(
            canvas,
            Size(TreeSizes.corner, (size.height / 2).roundToDouble()),
          );
          canvas.restore();
        case TreeLine.gone:
      }
    }
  }

  @override
  bool shouldRepaint(TreeLinesPainter oldDelegate) =>
      !_sameLines(oldDelegate.lines, lines) ||
      oldDelegate.color != color ||
      oldDelegate.ratio != ratio;

  static bool _sameLines(List<TreeLine> a, List<TreeLine> b) {
    if (a.length != b.length) return false;
    for (var at = 0; at < a.length; at++) {
      if (a[at] != b[at]) return false;
    }
    return true;
  }
}
