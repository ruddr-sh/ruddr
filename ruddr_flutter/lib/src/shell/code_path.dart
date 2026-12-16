import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../model/review.dart' show CodeSymbol, siblingsOf;
import '../model/seti.dart' show SetiIcon, languageMarkOf, setiIconOf;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/popover.dart';
import '../widgets/side_roll.dart';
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
/// [onSymbol]. Wider than its room, it rolls under the wheel, standing at
/// its end as a file opens ([SideRoll]), the bar's counts and buttons
/// staying put beside it. In a team's review, its first folder, a unit's,
/// narrows the review to that unit on a click, [onUnit], in place of its
/// menu, while it's given (A297).
class CodePathBar extends StatelessWidget {
  const CodePathBar({
    super.key,
    required this.path,
    required this.tree,
    required this.onFile,
    this.symbols = const [],
    this.declared = const [],
    this.onSymbol,
    this.onUnit,
  });

  final String path;
  final FilesTree tree;
  final ValueChanged<String> onFile;
  final List<CodeSymbol> symbols;
  final List<CodeSymbol> declared;
  final ValueChanged<CodeSymbol>? onSymbol;
  final VoidCallback? onUnit;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final parts = path.split('/');
    final folders = parts.sublist(0, parts.length - 1);
    Widget chevron() => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _chevronSide),
      child: Glyph(
        Glyphs.chevronRight,
        size: _chevronSize,
        color: palette.ink4,
      ),
    );
    String folderAt(int at) => parts.take(at).join('/');
    // Each segment at its own width; where they're wider than the room, the
    // wheel rolls them, and each file's stands at its end as it opens, so
    // that the file and its symbols show and a fade marks the folders cut
    // at its start (A272; review.md, *Round 5*, *The path*; round 4's
    // `.cpath`, which gives up its width first).
    return Semantics(
      label: 'The path',
      container: true,
      child: SideRoll(
        key: ValueKey(path),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (at, name) in folders.indexed) ...[
              if (at > 0) chevron(),
              _Segment(
                label: name,
                onTap: at == 0 ? onUnit : null,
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
            _fileSegment(path: path, tree: tree, onFile: onFile),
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

/// A chevron's glyph between the bar's segments, and the room at its sides.
const _chevronSize = 11.0;
const _chevronSide = 1.0;

/// How wide [path] stands whole in a [CodePathBar] in [context]'s type,
/// its folders and its file, with no symbols after them: as wide as a room
/// must be for none of it to be cut.
double codePathWidthIn(BuildContext context, String path) {
  final parts = path.split('/');
  var width = codePathFileWidthIn(context, path);
  for (final folder in parts.take(parts.length - 1)) {
    width +=
        _chevronSize +
        2 * _chevronSide +
        _Segment.widthIn(context, folder, look: _SegmentLook.folder);
  }
  return width;
}

/// How wide [path]'s file stands whole, its mark and its name, in the bar
/// or alone ([CodePathFile]), in [context]'s type.
double codePathFileWidthIn(BuildContext context, String path) =>
    _Segment.widthIn(context, path.split('/').last, look: _SegmentLook.file);

/// The bar's file segment, [path]'s name after its mark, Seti's
/// (review.md, *File icons*), opening what its folder holds in [tree]; cut
/// at its end where its room is narrower than it, as [CodePathFile] gives
/// it.
Widget _fileSegment({
  required String path,
  required FilesTree tree,
  required ValueChanged<String> onFile,
  bool cut = false,
}) {
  final parts = path.split('/');
  return _Segment(
    label: parts.last,
    look: _SegmentLook.file,
    cut: cut,
    mark: FileMark(path: path),
    menu: (close) => _EntriesMenu(
      folder: parts.take(parts.length - 1).join('/'),
      file: path,
      tree: tree,
      onFile: (path) {
        close();
        onFile(path);
      },
    ),
  );
}

/// The bar's file alone, as a head shows it once its folders have given
/// way: its mark and name, as the bar's own file segment, the name cut at
/// its end where its room is narrower still, as `threads.m…`, and never at
/// its start, as a narrow page bar cuts a page's title (pages.md, *A page's
/// bar names it once*; page-bar/p1 A). A click opens what its folder
/// holds, as the bar's file does.
class CodePathFile extends StatelessWidget {
  const CodePathFile({
    super.key,
    required this.path,
    required this.tree,
    required this.onFile,
  });

  final String path;
  final FilesTree tree;
  final ValueChanged<String> onFile;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'The path',
    container: true,
    child: _fileSegment(path: path, tree: tree, onFile: onFile, cut: true),
  );
}

enum _SegmentLook { folder, file, symbol, symbolOn }

/// A segment of the bar (`.seg`): its words, a symbol's after its [mark],
/// on the hover's ground while the pointer rests on it, opening [menu]
/// under it on a click, or, given [onTap], telling it; its words cut at
/// their end where it's [cut] and its room is narrower than they are.
class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.menu,
    this.look = _SegmentLook.folder,
    this.mark,
    this.cut = false,
    this.onTap,
  });

  final String label;
  final Widget Function(VoidCallback close) menu;
  final _SegmentLook look;
  final Widget? mark;
  final bool cut;
  final VoidCallback? onTap;

  /// The room at its sides, on the hover's ground.
  static const _sides = 5.0;

  /// The room between its mark and its words.
  static const _markGap = 6.0;

  /// How wide a [look] segment of [label] stands whole in [context]'s
  /// type, a file's with its mark.
  static double widthIn(
    BuildContext context,
    String label, {
    required _SegmentLook look,
  }) =>
      2 * _sides +
      (look == _SegmentLook.file ? FileMark.side + _markGap : 0) +
      lineWidthOf(context, label, style: _styleOf(look, Palette.of(context)));

  /// Its words' style, as its [look] has them.
  static TextStyle _styleOf(_SegmentLook look, Palette palette) =>
      switch (look) {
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

  @override
  Widget build(BuildContext context) {
    final style = _styleOf(look, Palette.of(context));
    Widget anchor(VoidCallback onTap) => _Hovered(
      label: label,
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _markGap,
        children: [
          ?mark,
          if (cut)
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            )
          else
            Text(label, maxLines: 1, softWrap: false, style: style),
        ],
      ),
    );
    if (onTap case final onTap?) return anchor(onTap);
    return Popover(
      anchor: (context, toggle) => anchor(toggle),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: _Segment._sides,
                  ),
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
            // A file's mark, Seti's; a folder's glyph.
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

/// A file's mark before its name (review.md, *File icons*; review-r5/p1
/// A): Seti's, VS Code's own set, the one its map gives the file at [path]
/// ([setiIconOf]), a file it doesn't know taking its plain mark, in its ink
/// as the theme colours it, or the words' for a mark of none; or, for a
/// file of a language with a mark of its own that Seti gives no mark but
/// its plain one, that language's, as VS Code draws it ([languageMarkOf];
/// L394), Serverpod's for its model files. It takes [size] square, Seti's
/// glyph drawn past it, as round 5's `.sfi` draws it, and a language's
/// picture filling it, as VS Code fills its icon's square, so that names
/// line up.
class FileMark extends StatelessWidget {
  const FileMark({super.key, required this.path, this.size = side});

  final String path;
  final double size;

  /// The square it takes before a name in the bar, unless given its [size].
  static const side = 15.0;

  /// How large the glyph's square is drawn, of [size]: round 5's 21 in 15.
  static const reach = 21 / 15;

  @override
  Widget build(BuildContext context) {
    if (languageMarkOf(path) case final mark?) {
      return Image.asset(
        mark,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
    }
    final palette = Palette.of(context);
    final icon = setiIconOf(path);
    return CustomPaint(
      size: Size.square(size),
      painter: FileMarkPainter(
        icon: icon,
        colour: switch (icon.ink) {
          final ink? => palette.codeInks.setiOf(ink),
          null => palette.ink,
        },
        reach: size * reach,
      ),
    );
  }
}

/// Paints a [FileMark]: [icon]'s glyph in Seti's font, in [colour], in a
/// square [reach] across around its box's middle.
class FileMarkPainter extends CustomPainter {
  const FileMarkPainter({
    required this.icon,
    required this.colour,
    required this.reach,
  });

  final SetiIcon icon;
  final Color colour;
  final double reach;

  @override
  void paint(Canvas canvas, Size size) {
    // Seti's glyphs stand in the middle of their advance and of an em
    // that's all ascent, so that an em's square at the box's middle draws
    // each in the middle.
    final glyph = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.glyph),
        style: TextStyle(
          fontFamily: Fonts.seti,
          fontSize: reach,
          height: 1,
          color: colour,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    glyph.paint(
      canvas,
      size.center(Offset.zero) - Offset(glyph.width / 2, glyph.height / 2),
    );
    glyph.dispose();
  }

  @override
  bool shouldRepaint(FileMarkPainter oldDelegate) =>
      oldDelegate.icon != icon ||
      oldDelegate.colour != colour ||
      oldDelegate.reach != reach;
}
