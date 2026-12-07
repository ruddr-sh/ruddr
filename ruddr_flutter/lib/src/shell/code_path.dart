import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/code_grammar.dart' show grammarOf;
import '../model/review.dart' show CodeSymbol, siblingsOf;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/unselected.dart';
import 'files_state.dart' show FilesTree;

// The path, then the symbols (A152; review.md, *Round 4*: the bar over the
// code names the file's folders, the file, then the symbols around the
// cursor, from its language server; a segment opens its siblings, and a
// symbol goes to its line): round 4's `.cv-crumbs`, the review's code and
// Files' alike.

/// The bar's segments over the code: the folders of [path], then its file,
/// then [symbols], the symbols around the cursor, outermost first, the
/// innermost in the ink. A folder's or the file's segment opens a menu of
/// what its folder holds in [tree], a folder in it opening its own in its
/// place and a file shown with [onFile]; a symbol's opens those
/// beside it in [declared], the file's own, and goes to the one picked,
/// [onSymbol].
class CodePathBar extends StatelessWidget {
  const CodePathBar({
    super.key,
    required this.path,
    required this.tree,
    required this.onFile,
    this.symbols = const [],
    this.declared = const [],
    this.onSymbol,
  });

  final String path;
  final FilesTree tree;
  final ValueChanged<String> onFile;
  final List<CodeSymbol> symbols;
  final List<CodeSymbol> declared;
  final ValueChanged<CodeSymbol>? onSymbol;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final parts = path.split('/');
    final folders = parts.sublist(0, parts.length - 1);
    Widget chevron() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Glyph(Glyphs.chevronRight, size: 11, color: palette.ink4),
    );
    String folderAt(int at) => parts.take(at).join('/');
    // Each segment at its own width; where they're wider than the room,
    // the folders are cut at the start, so that the file and its symbols
    // stay (round 4's `.cpath`, which gives up its width first).
    return Semantics(
      label: 'The path',
      container: true,
      child: UnconstrainedBox(
        alignment: Alignment.centerRight,
        constrainedAxis: Axis.vertical,
        clipBehavior: Clip.hardEdge,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (at, name) in folders.indexed) ...[
              if (at > 0) chevron(),
              _Segment(
                label: name,
                menu: (close) => _EntriesMenu(
                  folder: folderAt(at),
                  file: path,
                  tree: tree,
                  onFile: (path) {
                    close();
                    onFile(path);
                  },
                ),
              ),
            ],
            if (folders.isNotEmpty) chevron(),
            _Segment(
              label: parts.last,
              look: _SegmentLook.file,
              // Its language's mark, none for a file of no language's.
              mark: FileMark.kindOf(path) != null ? FileMark(path: path) : null,
              menu: (close) => _EntriesMenu(
                folder: folderAt(folders.length),
                file: path,
                tree: tree,
                onFile: (path) {
                  close();
                  onFile(path);
                },
              ),
            ),
            for (final (at, symbol) in symbols.indexed) ...[
              chevron(),
              _Segment(
                label: symbol.name,
                look: at == symbols.length - 1
                    ? _SegmentLook.symbolOn
                    : _SegmentLook.symbol,
                mark: SymbolMark(type: symbol.isType),
                menu: (close) => MenuPanel(
                  children: [
                    for (final each in siblingsOf(declared, symbol))
                      MenuItem(
                        label: each.name,
                        chosen: each == symbol,
                        lead: (size) => SymbolMark(type: each.isType),
                        onTap: () {
                          close();
                          onSymbol?.call(each);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _SegmentLook { folder, file, symbol, symbolOn }

/// A segment of the bar (`.seg`): its words, a symbol's after its [mark],
/// on the hover's ground while the pointer rests on it, opening [menu]
/// under it on a click.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.menu,
    this.look = _SegmentLook.folder,
    this.mark,
  });

  final String label;
  final Widget Function(VoidCallback close) menu;
  final _SegmentLook look;
  final Widget? mark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final style = switch (look) {
      _SegmentLook.folder => TextStyle(
        fontSize: FontSizes.s,
        color: palette.ink3,
      ),
      _SegmentLook.file => TextStyle(
        fontSize: FontSizes.s,
        fontWeight: FontWeight.w500,
        color: palette.ink,
      ),
      _SegmentLook.symbol => TextStyle(
        fontFamily: Fonts.code,
        fontSize: 12,
        color: palette.ink2,
      ),
      _SegmentLook.symbolOn => TextStyle(
        fontFamily: Fonts.code,
        fontSize: 12,
        color: palette.ink,
      ),
    };
    return Popover(
      anchor: (context, toggle) => _Hovered(
        label: label,
        onTap: toggle,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 6,
          children: [
            ?mark,
            Text(label, maxLines: 1, softWrap: false, style: style),
          ],
        ),
      ),
      panel: (context, close) => menu(close),
    );
  }
}

/// [child] on the hover's ground while the pointer rests on it, a click
/// telling [onTap].
class _Hovered extends HookWidget {
  const _Hovered({
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: Unselected(
            child: GestureDetector(
              onTap: onTap,
              child: StateFade(
                on: hovered.value,
                builder: (context, t, child) => Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: palette.hover.withValues(alpha: palette.hover.a * t),
                    borderRadius: BorderRadius.circular(Radii.control(24)),
                  ),
                  alignment: Alignment.centerLeft,
                  child: child,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A folder's menu: what [folder] holds in [tree], the entry on the way
/// to [file], the file the bar names, checked; a folder picked opens its
/// own in its place, and a file picked is [onFile]'s.
class _EntriesMenu extends HookWidget {
  const _EntriesMenu({
    required this.folder,
    required this.file,
    required this.tree,
    required this.onFile,
  });

  final String folder;
  final String file;
  final FilesTree tree;
  final ValueChanged<String> onFile;

  @override
  Widget build(BuildContext context) {
    final shown = useState(folder);
    return MenuPanel(
      children: [
        for (final entry in tree.under(shown.value))
          MenuItem(
            label: entry.name,
            // A file's language's mark, its room kept for one of none; a
            // folder's glyph.
            glyph: entry.folder ? Glyphs.folder : null,
            lead: entry.folder
                ? null
                : (size) => FileMark(path: entry.path, size: size),
            chosen: entry.path == file || file.startsWith('${entry.path}/'),
            onTap: () =>
                entry.folder ? shown.value = entry.path : onFile(entry.path),
          ),
      ],
    );
  }
}

/// A symbol's mark (round 4's `.sym`): a type's, a box with a bar across
/// its top, in the types' mark colour; a function's or any other's, a
/// diamond in the functions'.
class SymbolMark extends StatelessWidget {
  const SymbolMark({super.key, required this.type});

  final bool type;

  @override
  Widget build(BuildContext context) {
    final inks = Palette.of(context).codeInks;
    return CustomPaint(
      size: const Size.square(13),
      painter: _SymbolMarkPainter(
        type: type,
        colour: type ? inks.typeMark : inks.functionMark,
      ),
    );
  }
}

class _SymbolMarkPainter extends CustomPainter {
  const _SymbolMarkPainter({required this.type, required this.colour});

  final bool type;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = colour
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final box = Offset.zero & size;
    if (type) {
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            box.deflate(.75),
            const Radius.circular(Radii.typeMark),
          ),
          paint,
        )
        ..drawLine(
          Offset(box.left + 4, box.top + 4.5),
          Offset(box.right - 4, box.top + 4.5),
          paint,
        );
      return;
    }
    // A square turned on its corner, three quarters as big.
    final centre = box.center;
    final half = size.width * .78 / 2;
    final path = Path()
      ..moveTo(centre.dx, centre.dy - half)
      ..lineTo(centre.dx + half, centre.dy)
      ..lineTo(centre.dx, centre.dy + half)
      ..lineTo(centre.dx - half, centre.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SymbolMarkPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.colour != colour;
}

/// The languages a file's mark tells (round 4's `.lg`).
enum FileMarkKind { dart, yaml }

/// A file's mark before its name (A243; round 4's `.lg`): in Code's tree,
/// the path bar's file and its folders' menus, and Go to's rows. It tells the file's language by
/// the grammar its colours come from ([grammarOf]): Dart's, a diamond in
/// Dart's blue, shaded in four quarters; YAML's, a small square in its
/// orange, Serverpod's protocol files (`.spy.yaml`) being YAML; any
/// other's, none, its room kept, so that names line up. [size] square.
class FileMark extends StatelessWidget {
  const FileMark({super.key, required this.path, this.size = 12});

  final String path;
  final double size;

  /// The mark of the file at [path]; none for a file of another language,
  /// or of none.
  static FileMarkKind? kindOf(String path) => switch (grammarOf(path)) {
    'dart' => FileMarkKind.dart,
    'yaml' || 'serverpod' => FileMarkKind.yaml,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final kind = kindOf(path);
    if (kind == null) return SizedBox.square(dimension: size);
    final inks = Palette.of(context).codeInks;
    return CustomPaint(
      size: Size.square(size),
      painter: FileMarkPainter(
        kind: kind,
        colour: switch (kind) {
          FileMarkKind.dart => inks.dartMark,
          FileMarkKind.yaml => inks.yamlMark,
        },
      ),
    );
  }
}

/// Paints a [FileMark] of [kind] in [colour], as round 4's `.lg` draws it
/// in its box.
class FileMarkPainter extends CustomPainter {
  const FileMarkPainter({required this.kind, required this.colour});

  final FileMarkKind kind;
  final Color colour;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    // Its box's corners, as round 4's 3 of its 12.
    final corner = size.width * 3 / 12;
    switch (kind) {
      case FileMarkKind.yaml:
        // Four fifths of its box, its corners 2 of its 12.
        final side = size.width * .8;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: centre, width: side, height: side),
            Radius.circular(side * 2 / 12),
          ),
          Paint()..color = colour,
        );
      case FileMarkKind.dart:
        // Its box turned on its corner, at .82 of it, each quarter from its
        // middle to a side shaded as the conic gradient from 45° shades
        // it: the colour, lighter, the colour, darker.
        final side = size.width * .82;
        final half = side / 2;
        canvas
          ..save()
          ..translate(centre.dx, centre.dy)
          ..rotate(math.pi / 4)
          ..clipRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: side, height: side),
              Radius.circular(corner * .82),
            ),
          );
        final topLeft = Offset(-half, -half);
        final topRight = Offset(half, -half);
        final bottomRight = Offset(half, half);
        final bottomLeft = Offset(-half, half);
        void quarter(Offset from, Offset to, Color colour) => canvas.drawPath(
          Path()
            ..moveTo(0, 0)
            ..lineTo(from.dx, from.dy)
            ..lineTo(to.dx, to.dy)
            ..close(),
          Paint()
            ..color = colour
            ..isAntiAlias = true,
        );
        const white = Color(0xFFFFFFFF);
        const black = Color(0xFF000000);
        // The colour whole, then its lighter and its darker quarters over
        // it, so that no seam shows between its own two.
        canvas.drawPaint(Paint()..color = colour);
        quarter(bottomRight, bottomLeft, Color.lerp(colour, white, .4)!);
        quarter(topLeft, topRight, Color.lerp(colour, black, .25)!);
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(FileMarkPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.colour != colour;
}
