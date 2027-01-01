import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

import '../model/agents.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'whole_pixels.dart';

/// One of the shell page's icons: the marks of its `<symbol>`, on the same
/// grid, of 16 units, or of [grid] for a mark drawn on another's.
@immutable
class GlyphData {
  const GlyphData(this.marks, {this.onPixels = false, this.grid = 16});

  final List<GlyphMark> marks;

  /// How many units its square is across: 16, as the page's own icons, or
  /// 24, as Simple Icons draws a vendor's mark.
  final double grid;

  /// Whether it draws on whole pixels of the screen, at any scale, as
  /// Windows draws its caption buttons' glyphs, rather than where its marks
  /// fall: its corner on one, each stroke along a row or a column of them on
  /// the whole pixels nearest it, as thick as the whole pixels it covers, one
  /// at least, a line's ends out to the pixels they reach into, and what lies
  /// between moved with them.
  final bool onPixels;

  /// [svg], a mark as an agent's descriptor carries it (A147): a square
  /// `viewBox` from 0, its grid, and each `<path>`'s `d`, filled. Read once
  /// for each; null for one it can't read, as with no path, another
  /// shape, or a path its data doesn't draw.
  static GlyphData? ofSvg(String svg) =>
      _ofSvg.containsKey(svg) ? _ofSvg[svg] : _ofSvg[svg] = _readSvg(svg);

  static final _ofSvg = <String, GlyphData?>{};

  static GlyphData? _readSvg(String svg) {
    final box = RegExp(r'viewBox="([^"]*)"').firstMatch(svg)?[1];
    final sides = [
      for (final side in (box ?? '').trim().split(RegExp(r'[\s,]+')))
        double.tryParse(side),
    ];
    if (sides case [
      0.0,
      0.0,
      final across?,
      final down?,
    ] when across > 0 && across == down) {
      final marks = [
        for (final path in RegExp(
          r'<path\b[^>]*?\sd="([^"]*)"',
        ).allMatches(svg))
          PathMark(path[1]!),
      ];
      if (marks.isEmpty) return null;
      try {
        if (marks.any((mark) => mark.path.getBounds().isEmpty)) return null;
      } on Object {
        return null;
      }
      return GlyphData(marks, grid: across);
    }
    return null;
  }
}

/// One mark of a glyph: a path, a rectangle or a circle, stroked when it has
/// a stroke width and filled otherwise.
@immutable
sealed class GlyphMark {
  const GlyphMark({
    this.stroke,
    this.cap = StrokeCap.butt,
    this.join = StrokeJoin.miter,
    this.ground = false,
    this.accent = false,
    this.cuts = false,
  });

  /// The stroke's width, or null to fill.
  final double? stroke;
  final StrokeCap cap;
  final StrokeJoin join;

  /// Whether it is painted in the ground's colour, as the r of the app's mark
  /// is, rather than in the glyph's.
  final bool ground;

  /// Whether it is painted in the accent's colour, as the dot of the app's
  /// mark is: the colour [Glyph.accent] gives, or the ground's.
  final bool accent;

  /// Whether it cuts out what the marks before it drew, whatever lies under
  /// the glyph showing through, as the ground behind the globe's + does
  /// (design page 50's `#i-webplus`).
  final bool cuts;

  Path get path;
}

/// An SVG path, from its `d` attribute.
final class PathMark extends GlyphMark {
  const PathMark(
    this.data, {
    super.stroke,
    super.cap,
    super.join,
    super.ground,
  });

  final String data;

  static final _paths = Expando<Path>();
  static final _routes = Expando<List<_Step>>();

  @override
  Path get path => _paths[this] ??= _pathOf(_steps, (point) => point);

  /// Its path's steps, to points in the glyph's own units.
  List<_Step> get _steps => _routes[this] ??= _parse(data);

  static List<_Step> _parse(String data) {
    final steps = _Steps();
    writeSvgPathDataToPath(data, steps);
    return steps.steps;
  }
}

/// An SVG `<rect>`, with its corner radius.
final class RectMark extends GlyphMark {
  const RectMark(
    this.x,
    this.y,
    this.width,
    this.height, {
    this.radius = 0,
    super.stroke,
  });

  final double x, y, width, height, radius;

  @override
  Path get path => Path()
    ..addRRect(
      RRect.fromLTRBR(x, y, x + width, y + height, Radius.circular(radius)),
    );
}

/// An SVG `<circle>`.
final class CircleMark extends GlyphMark {
  const CircleMark(
    this.cx,
    this.cy,
    this.r, {
    super.stroke,
    super.ground,
    super.accent,
    super.cuts,
  });

  final double cx, cy, r;

  @override
  Path get path =>
      Path()..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
}

/// The shell page's icons, as its `<symbol>`s draw them.
abstract final class Glyphs {
  /// The app's mark (`#i-mark`): Ruddr's r in a rounded square, its arm
  /// ending in a dot. The dot takes the colour of the r, and the accent while
  /// something waits on you (brand.md). Drawn for 16 px: the stem stands on
  /// whole pixels.
  static const mark = GlyphData([
    RectMark(1, 1, 14, 14, radius: 4),
    PathMark(
      'M5 12V8.4C5 6.3 6.3 5 8.4 5H9',
      stroke: 2,
      cap: StrokeCap.round,
      ground: true,
    ),
    CircleMark(10.6, 5, 1.85, accent: true),
  ]);

  /// `#i-min`, on the screen's pixels: one row of them at 100%, as Windows'
  /// own.
  static const minimize = GlyphData([
    PathMark('M3.5 8h9', stroke: 1.1),
  ], onPixels: true);

  /// `#i-max`, on the screen's pixels: its square on whole rows and columns
  /// of them, one pixel thick at 100%, as Windows' own.
  static const maximize = GlyphData([
    RectMark(3.5, 3.5, 9, 9, radius: 1.2, stroke: 1.1),
  ], onPixels: true);

  /// Windows' Restore down, which no page draws: two of [maximize]'s
  /// squares, smaller, the one behind showing above and right of the one in
  /// front, the two filling [maximize]'s square, on the screen's pixels as
  /// [maximize] is.
  static const restore = GlyphData([
    RectMark(3.5, 5.5, 7, 7, radius: 1.2, stroke: 1.1),
    PathMark(
      'M5.5 5.5V4.7A1.2 1.2 0 0 1 6.7 3.5H11.3A1.2 1.2 0 0 1 12.5 4.7'
      'V9.3A1.2 1.2 0 0 1 11.3 10.5H10.5',
      stroke: 1.1,
    ),
  ], onPixels: true);

  /// `#i-close`.
  static const close = GlyphData([PathMark('M4 4l8 8M12 4l-8 8', stroke: 1.1)]);

  /// `#i-plus`: a new chat.
  static const plus = GlyphData([
    PathMark('M8 3.5v9M3.5 8h9', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-send` as design page 9 draws it: Send, an arrow up, wherever a
  /// box has it (the owner, 2026-11-12: "Let's return the send icon to the
  /// arrow up instead of the paper plane").
  static const send = GlyphData([
    PathMark(
      'M8 13V3.5M3.8 7.6L8 3.4l4.2 4.2',
      stroke: 1.8,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-check`: the choice made.
  static const check = GlyphData([
    PathMark(
      'M3.6 8.4l2.9 2.9 5.9-6.3',
      stroke: 1.8,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-copy`: Copy, a sheet over another.
  static const copy = GlyphData([
    RectMark(5.5, 5.5, 8, 8, radius: 1.6, stroke: 1.35),
    PathMark(
      'M10.5 3.6v-.2a1.4 1.4 0 0 0-1.4-1.4H3.9a1.4 1.4 0 0 0-1.4 1.4v5.2'
      'a1.4 1.4 0 0 0 1.4 1.4h.2',
      stroke: 1.35,
    ),
  ]);

  /// Delete, a can under its lid. No page draws one, so it is drawn as the
  /// set's are, on their grid, for a note's Delete (shell.md, *An item's
  /// actions are icons*).
  static const trash = GlyphData([
    PathMark('M2.6 4.4h10.8', stroke: 1.4, cap: StrokeCap.round),
    PathMark(
      'M6.2 4.4V3c0-.44.36-.8.8-.8h2c.44 0 .8.36.8.8v1.4'
      'M4.1 4.4l.7 8.5c.05.62.57 1.1 1.2 1.1h4c.63 0 1.15-.48 1.2-1.1l.7-8.5',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-stack` (design page 22): what's staged, sheets one on another.
  static const stack = GlyphData([
    PathMark(
      'M8 2.6l5.6 2.9L8 8.4 2.4 5.5z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
    PathMark(
      'M2.4 8.2L8 11.1l5.6-2.9M2.4 10.9L8 13.8l5.6-2.9',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-restore` (design page 22): Bring it back, an arrow turning back
  /// to the start of its line.
  static const bringBack = GlyphData([
    PathMark(
      'M12.5 3.5v3.2a2.3 2.3 0 0 1-2.3 2.3H4',
      stroke: 1.4,
      cap: StrokeCap.round,
    ),
    PathMark(
      'M6.6 6.4L4 9l2.6 2.6',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-box` (design page 17): Archive, a box under its lid.
  static const archive = GlyphData([
    PathMark(
      'M2.2 3.2h11.6v3H2.2zM3.2 6.2v6.6h9.6V6.2M6.5 8.8h3',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pen` (design page 17): Rename, a pen.
  static const rename = GlyphData([
    PathMark(
      'M10.6 2.6l2.8 2.8-7.6 7.6-3.3.5.5-3.3z',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-undo` (design page 151): Undo, and the same the other way round, Redo.
  static const undo = GlyphData([
    PathMark(
      'M5.8 4.3L3 7.1l2.8 2.8M3.2 7.1h6.2a3.4 3.4 0 0 1 0 6.8H7.6',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);
  static const redo = GlyphData([
    PathMark(
      'M10.2 4.3L13 7.1l-2.8 2.8M12.8 7.1H6.6a3.4 3.4 0 0 0 0 6.8h1.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-out1` and `#i-in1` (design page 151): a list's item a level out, and in.
  static const moveOut = GlyphData([
    PathMark(
      'M8 3.5h5.5M8 8h5.5M2.5 12.5h11M5.1 5L2.5 7.2l2.6 2.2',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);
  static const moveIn = GlyphData([
    PathMark(
      'M8 3.5h5.5M8 8h5.5M2.5 12.5h11M2.5 5l2.6 2.2L2.5 9.4',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-fresh` (design page 17): Start fresh, a turn back to the start.
  static const fresh = GlyphData([
    PathMark(
      'M13 8.2A5 5 0 1 1 11.4 4.4M11.8 1.9v2.8H9',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-in` (design page 17): Bring in, an arrow into a door.
  static const bringIn = GlyphData([
    PathMark(
      'M9.5 2.8h3.7v10.4H9.5M2 8h7.3M6.5 5l3 3-3 3',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-team` (design page 17): a team, two heads.
  static const team = GlyphData([
    CircleMark(6, 5.2, 2.3, stroke: 1.5),
    PathMark(
      'M1.8 13c.4-2.4 2.1-3.8 4.2-3.8s3.8 1.4 4.2 3.8',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
    CircleMark(11.4, 5.8, 1.8, stroke: 1.5),
    PathMark(
      'M11.6 9.3c1.5.1 2.5 1.2 2.8 3',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-plain` (design page 17): a plain session, a terminal's prompt.
  static const session = GlyphData([
    PathMark(
      'M2.5 3.5h11v9h-11zM4.8 6.4l1.9 1.6-1.9 1.6M8.2 10h3',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-file` (design page 17): a file, its corner folded.
  static const file = GlyphData([
    PathMark(
      'M4 1.8h5.5L12.6 5v9.2H4zM9.3 1.8V5h3.3',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-folder` (design page 17's round 2): a folder, its tab on top.
  static const folder = GlyphData([
    PathMark(
      'M2 4.5c0-.8.7-1.5 1.5-1.5h3l1.5 1.5h4.5c.8 0 1.5.7 1.5 1.5v5.5'
      'c0 .8-.7 1.5-1.5 1.5h-9C2.7 13 2 12.3 2 11.5z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-role` (design page 17): a role, a file with its lines.
  static const role = GlyphData([
    PathMark(
      'M4 1.8h5.5L12.6 5v9.2H4zM9.3 1.8V5h3.3M6.2 8.2h4.2M6.2 10.8h4.2',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-lock` (design page 28): what stays as it is, as a running chat's
  /// agent.
  static const lock = GlyphData([
    RectMark(3.5, 7, 9, 6.5, radius: 1.5, stroke: 1.3),
    PathMark('M5.5 7V5.2a2.5 2.5 0 0 1 5 0V7', stroke: 1.3),
  ]);

  /// `#i-agent` (design page 98's Ask an agent): a four-pointed spark, in
  /// outline.
  static const agent = GlyphData([
    PathMark(
      'M8 1.8l1.5 4.1 4.2 1.6-4.2 1.6L8 13.2 6.5 9.1 2.3 7.5l4.2-1.6z',
      stroke: 1.2,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevd`: what opens downward.
  static const chevronDown = GlyphData([
    PathMark(
      'M4 6l4 4 4-4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#w-up`: a step up, as to the one before of what a Find found.
  static const chevronUp = GlyphData([
    PathMark(
      'M4 10l4-4 4 4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevdd`: a jump down, as to the thread's latest, where one chevron
  /// would read as a step.
  static const chevronsDown = GlyphData([
    PathMark(
      'M4 3.5l4 4 4-4M4 7.5l4 4 4-4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevuu`: a jump up, as back to your previous message.
  static const chevronsUp = GlyphData([
    PathMark(
      'M4 8.5l4-4 4 4M4 12.5l4-4 4 4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chevr`: what opens.
  static const chevronRight = GlyphData([
    PathMark(
      'M6 4l4 4-4 4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-in`: a message's way in, from another agent.
  static const messageIn = GlyphData([
    PathMark(
      'M13 8H3.5M7.5 4L3.5 8l4 4',
      stroke: 2.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-out`: a message's way out, to another agent.
  static const messageOut = GlyphData([
    PathMark(
      'M3 8h9.5M8.5 4l4 4-4 4',
      stroke: 2.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-branch`: a branch, as a worktree has one.
  static const branch = GlyphData([
    CircleMark(5, 3.6, 1.6, stroke: 1.3),
    CircleMark(5, 12.4, 1.6, stroke: 1.3),
    CircleMark(11, 5.6, 1.6, stroke: 1.3),
    PathMark('M5 5.2v5.6M11 7.2c0 2.6-6 1.4-6 3.6', stroke: 1.3),
  ]);

  /// `#i-back`: back to where it came from.
  static const back = GlyphData([
    PathMark(
      'M10 3.5L5.5 8l4.5 4.5',
      stroke: 1.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-fwd`: forward to where Back left.
  static const forward = GlyphData([
    PathMark(
      'M6 3.5L10.5 8 6 12.5',
      stroke: 1.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-left`: back on a live page's site (design page 19).
  static const left = GlyphData([
    PathMark(
      'M12.5 8h-9M7 4.5L3.5 8 7 11.5',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-right`: forward on a live page's site (design page 19).
  static const right = GlyphData([
    PathMark(
      'M3.5 8h9M9 4.5L12.5 8 9 11.5',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pinf`: a live page you pinned, to stay awake (design page 19).
  static const pinned = GlyphData([
    PathMark('M6 2.5h4l-.6 4 2.1 2.2H4.5L6.6 6.5z'),
    PathMark(
      'M6 2.5h4l-.6 4 2.1 2.2H4.5L6.6 6.5z',
      stroke: 1.2,
      join: StrokeJoin.round,
    ),
    PathMark('M8 8.7V13.5', stroke: 1.3, cap: StrokeCap.round),
  ]);

  /// `#i-addr`: a live page's address (design page 19).
  static const address = GlyphData([
    PathMark(
      'M6.8 9.2a2.8 2.8 0 0 0 4 0l2-2a2.8 2.8 0 0 0-4-4l-.9.9M9.2 6.8a2.8 '
      '2.8 0 0 0-4 0l-2 2a2.8 2.8 0 0 0 4 4l.9-.9',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-reload`: loads a page again.
  static const reload = GlyphData([
    PathMark(
      'M12.6 8.2a4.6 4.6 0 1 1-1.5-3.6M12.4 2.8v2.6H9.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-spin`: another face, on a new chat's avatar (design page 40, the
  /// polish page's 6; A177).
  static const spin = GlyphData([
    PathMark(
      'M12.6 7.2A4.7 4.7 0 1 0 11.4 11.3M12.8 3.6v3.6H9.2',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-term`: a terminal.
  static const terminal = GlyphData([
    RectMark(2, 3, 12, 10, radius: 1.6, stroke: 1.3),
    PathMark(
      'M4.8 6.4l2 1.6-2 1.6M8.6 10h2.8',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-compact`: context squeezed toward its middle.
  static const compact = GlyphData([
    PathMark(
      'M8 1.8v4.4M5.6 3.9L8 6.2l2.4-2.3M8 14.2V9.8M5.6 12.1L8 9.8l2.4 2.3M3 8h10',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pause`: Pause, and a pause's line.
  /// `#i-tune` (design page 12): two sliders, the line a pick leaves in its
  /// chat.
  static const tune = GlyphData([
    PathMark(
      'M2.5 5h6M11.5 5h2M2.5 11h2M7.5 11h6',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
    CircleMark(10, 5, 1.6, stroke: 1.3),
    CircleMark(6, 11, 1.6, stroke: 1.3),
  ]);

  /// `#i-filter` (design page 157): three lines, each shorter than the one over
  /// it, what keeps some of a list's rows.
  static const filter = GlyphData([
    PathMark('M3 4.5h10M5 8h6M7 11.5h2', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-swap` (design page 32): two arrows, one each way, the line a chat
  /// leaves as it goes on with another subscription.
  static const swap = GlyphData([
    PathMark(
      'M3 5.5h9.5M10 3l2.5 2.5L10 8M13 10.5H3.5M6 8l-2.5 2.5L6 13',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-lim` (the limits page): a usage limit's line, which subscription
  /// ran out, which window, and when it resets.
  static const limit = GlyphData([
    PathMark(
      'M8 2.5v11M3.2 5.2l9.6 5.6M3.2 10.8l9.6-5.6',
      stroke: 1.5,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-pin` (the limits page): a chat's pin to its subscription, on its
  /// card and on the line that says it, a pushpin leaning in; not a note's
  /// [pin].
  static const pinTo = GlyphData([
    PathMark(
      'M9.6 2.6l3.8 3.8-1.6.6-2.3 2.3.2 2.6-1.1 1.1-2.4-2.4L3 13.8l-.8-.8 '
      '3.2-3.2L3 7.4l1.1-1.1 2.6.2L9 4.2z',
      stroke: 1.2,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-clock` (the limits page): what a usage limit's hold waits for, and
  /// when it goes on.
  static const clock = GlyphData([
    CircleMark(8, 8, 5.6, stroke: 1.3),
    PathMark('M8 5v3.2l2.2 1.4', stroke: 1.3, cap: StrokeCap.round),
  ]);

  /// `#i-goon` (the limits page): Ruddr's resume, "Continue where you
  /// stopped.", the first line of the work it starts.
  static const goOn = GlyphData([
    PathMark('M5.5 3.8l6.5 4.2-6.5 4.2z', stroke: 1.3, join: StrokeJoin.round),
  ]);

  static const pause = GlyphData([
    PathMark('M5.5 3.5v9M10.5 3.5v9', stroke: 1.8, cap: StrokeCap.round),
  ]);

  /// `#i-stop`: the live line's Stop, a rounded square, filled (A56).
  static const stop = GlyphData([RectMark(4.5, 4.5, 7, 7, radius: 1.5)]);

  /// Resume, and a resume's line: a play triangle, in the line `#i-pause`
  /// and `#i-alert` are drawn in, which the page has no symbol for.
  static const resume = GlyphData([
    PathMark('M5.75 3.5v9l7-4.5z', stroke: 1.6, join: StrokeJoin.round),
  ]);

  /// `#i-play` (design page 100's `.dm-band`): the demo's band, a play
  /// triangle in outline.
  static const play = GlyphData([
    PathMark('M5 3.6v8.8L12.2 8z', stroke: 1.4, join: StrokeJoin.round),
  ]);

  /// `#i-alert`.
  static const alert = GlyphData([
    PathMark('M8 2.6l5.8 10.2H2.2z', stroke: 1.4, join: StrokeJoin.round),
    PathMark('M8 6.6v3M8 11.3v.1', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-info`: an i in a circle, as one of GitHub's alerts that is a note
  /// (A714).
  static const info = GlyphData([
    CircleMark(8, 8, 6, stroke: 1.2),
    PathMark('M8 7.4v3.4M8 5.1v.2', stroke: 1.3, cap: StrokeCap.round),
  ]);

  /// `#i-idea`: a bulb, as an alert that is a tip.
  static const idea = GlyphData([
    PathMark(
      'M5.6 10.4A4.3 4.3 0 1 1 10.4 10.4c-.6.5-.9 1.1-.9 1.8H6.5'
      'c0-.7-.3-1.3-.9-1.8z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark('M6.6 14h2.8', stroke: 1.35, cap: StrokeCap.round),
  ]);

  /// [feedback]'s bubble with [alert]'s mark in it, as an alert that is
  /// important.
  static const important = GlyphData([
    PathMark(
      'M3 3.2h10a1 1 0 0 1 1 1v6.2a1 1 0 0 1-1 1H8.2L5 13.6v-2.2H3a1 1 0 0 '
      '1-1-1V4.2a1 1 0 0 1 1-1z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark('M8 5.2v2.4M8 9.4v.1', stroke: 1.35, cap: StrokeCap.round),
  ]);

  /// [alert]'s mark in a stop sign's eight sides, as an alert that is a
  /// caution.
  static const caution = GlyphData([
    PathMark(
      'M5.6 2.2h4.8l3.4 3.4v4.8l-3.4 3.4H5.6l-3.4-3.4V5.6z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark('M8 5v3.4M8 10.9v.1', stroke: 1.45, cap: StrokeCap.round),
  ]);

  /// `#i-scan` (design page 84): a square's four corners, as Scan the code
  /// on the phone's Pair with your PC (A315).
  static const scan = GlyphData([
    PathMark(
      'M2.5 5.5v-2a1 1 0 0 1 1-1h2M10.5 2.5h2a1 1 0 0 1 1 1v2'
      'M13.5 10.5v2a1 1 0 0 1-1 1h-2M5.5 13.5h-2a1 1 0 0 1-1-1v-2',
      stroke: 1.45,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-off` (design page 26): a cloud struck through, as the server out
  /// of reach.
  static const offline = GlyphData([
    PathMark(
      'M5.2 12.5H4.4a2.9 2.9 0 0 1-.6-5.7 4.2 4.2 0 0 1 6.9-2.3'
      'M12.4 7.3a2.6 2.6 0 0 1-.4 5.2H8.4',
      stroke: 1.4,
      cap: StrokeCap.round,
    ),
    PathMark('M3 2.8l10.2 10.4', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-nonet` (design page 43): a signal's arcs struck through, as a
  /// lost connection's line leads with it (S244).
  static const lostConnection = GlyphData([
    PathMark(
      'M1.8 6.4a9 9 0 0 1 12.4 0M4 8.8a5.8 5.8 0 0 1 8 0'
      'M6.2 11.1a2.6 2.6 0 0 1 3.6 0',
      stroke: 1.5,
      cap: StrokeCap.round,
    ),
    CircleMark(8, 13.2, 1),
    PathMark('M2.5 2.5l11 11', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-grid`: a project's Overview.
  static const grid = GlyphData([
    RectMark(2.5, 2.5, 4.4, 4.4, radius: 1.2, stroke: 1.35),
    RectMark(9.1, 2.5, 4.4, 4.4, radius: 1.2, stroke: 1.35),
    RectMark(2.5, 9.1, 4.4, 4.4, radius: 1.2, stroke: 1.35),
    RectMark(9.1, 9.1, 4.4, 4.4, radius: 1.2, stroke: 1.35),
  ]);

  /// `#i-list` (design page 15's): three lines, a list of pages as a list,
  /// the style button's icon (pages.md, *Three styles, one button*); the
  /// gallery's is [grid].
  static const list = GlyphData([
    PathMark('M3 4.2h10M3 8h10M3 11.8h10', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-rows` (design page 15's): two pictures, each before its line, a
  /// list of pages with pictures on its rows.
  static const rows = GlyphData([
    RectMark(2, 2.8, 4.6, 4, radius: 1, stroke: 1.25),
    RectMark(2, 9.2, 4.6, 4, radius: 1, stroke: 1.25),
    PathMark('M9 4.8h5M9 11.2h5', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-decide`: a project's Decisions.
  static const decide = GlyphData([
    PathMark(
      'M8 2.3L13.7 8 8 13.7 2.3 8z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    CircleMark(8, 8, 1.3),
  ]);

  /// Design page 8's `#m-next`: a feature's marker, a ring, up next; with
  /// [featureCore] inside, under way.
  static const feature = GlyphData([CircleMark(8, 8, 6.25, stroke: 1.5)]);

  /// Design page 8's `#m-on`'s dot, inside [feature]'s ring.
  static const featureCore = GlyphData([CircleMark(8, 8, 3.75)]);

  /// Design page 8's `#m-done`: a feature done, its ring checked.
  static const featureDone = GlyphData([
    CircleMark(8, 8, 6.25, stroke: 1.5),
    PathMark(
      'M5.2 8.3l1.9 1.9 3.7-4',
      stroke: 1.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// Design page 47's `#i-ring`: the land being checked, ringed in Next
  /// (state.md, *Today and Next*).
  static const ring = GlyphData([CircleMark(8, 8, 5, stroke: 1.7)]);

  /// Design page 47's `#i-land`: To land's head, an arrow down onto a line.
  static const land = GlyphData([
    PathMark(
      'M8 2.5v8M4.5 7.5L8 11l3.5-3.5M3 13.5h10',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// Design page 8's `#m-xnext`: a fix's marker, a diamond, up next; with
  /// [fixCore] inside, under way.
  static const fix = GlyphData([
    PathMark(
      'M8 1.3L14.7 8L8 14.7L1.3 8Z',
      stroke: 1.5,
      join: StrokeJoin.round,
    ),
  ]);

  /// Design page 8's `#m-xon`'s dot, inside [fix]'s diamond.
  static const fixCore = GlyphData([PathMark('M8 4.9L11.1 8L8 11.1L4.9 8Z')]);

  /// Design page 8's `#m-xdone`: a fix done, its diamond checked.
  static const fixDone = GlyphData([
    PathMark(
      'M8 1.3L14.7 8L8 14.7L1.3 8Z',
      stroke: 1.5,
      join: StrokeJoin.round,
    ),
    PathMark(
      'M5.6 8.2l1.7 1.7 3.2-3.5',
      stroke: 1.6,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// Design page 8's `#i-tag`: a release, in the routine's pills.
  /// Design page 8's `#i-flag`: a release, as a mark on the coordinator's
  /// lane in Today.
  static const flag = GlyphData([
    PathMark(
      'M4 14V2.6M4 3.2h7.6L9.8 6l1.8 2.8H4',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  static const tag = GlyphData([
    PathMark(
      'M2.5 2.5h5.2l5.8 5.8-5.2 5.2-5.8-5.8z',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
    CircleMark(5.4, 5.4, 1, stroke: 1.5),
  ]);

  /// Design page 8's `#i-dev`: what's installed where, in the routine's
  /// pills.
  static const device = GlyphData([
    PathMark(
      'M1.8 3.2h8.6v6.4H1.8zM4.4 12.6h3.4M6.1 9.6v3M11.6 5.6h2.8v7.6h-2.8z',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// Design page 84's `#i-phone`: a phone, as Pair a phone in the R's
  /// menu.
  static const phone = GlyphData([
    RectMark(4.2, 1.8, 7.6, 12.4, radius: 1.8, stroke: 1.35),
    PathMark('M7 12h2', stroke: 1.35, cap: StrokeCap.round),
  ]);

  /// Design page 84's `#i-shield`: a shield ticked, as what asks Windows to
  /// let your phone reach Ruddr (A310).
  static const shield = GlyphData([
    PathMark(
      'M8 1.8l5 1.9v3.9c0 3.2-2.2 5.6-5 6.6-2.8-1-5-3.4-5-6.6V3.7z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark(
      'M5.8 8l1.6 1.6 2.9-3',
      stroke: 1.35,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// Design page 8's `#i-ci`: how CI stands, in the routine's pills.
  static const ci = GlyphData([
    CircleMark(8, 8, 6, stroke: 1.5),
    PathMark(
      'M5.5 8.2l1.7 1.7 3.3-3.5',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-search`: Find.
  static const search = GlyphData([
    CircleMark(7, 7, 4.2, stroke: 1.5),
    PathMark('M10.2 10.2l3.3 3.3', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-note`.
  static const note = GlyphData([
    PathMark('M4 2.5h5.5L12 5v8.5H4z', stroke: 1.4, join: StrokeJoin.round),
    PathMark('M6 8h4M6 10.5h4', stroke: 1.2, cap: StrokeCap.round),
  ]);

  /// Page 106's `#i-sticky`: a sticky note, its corner lifted, as a project's
  /// Notes, apart from Pages' sheet (navigation.md, *Doors, menus and keys*).
  static const sticky = GlyphData([
    PathMark(
      'M3 3.6a.8.8 0 0 1 .8-.8h8.4a.8.8 0 0 1 .8.8v5.7l-3.7 3.9H3.8a.8.8 0 0 '
      '1-.8-.8z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark('M13 9.3H9.3v3.9', stroke: 1.35, join: StrokeJoin.round),
  ]);

  /// The asks page's `#i-eye`: an option's state on the page beside it.
  static const eye = GlyphData([
    PathMark(
      'M1.8 8s2.3-4.2 6.2-4.2S14.2 8 14.2 8s-2.3 4.2-6.2 4.2S1.8 8 1.8 8z',
      stroke: 1.3,
    ),
    CircleMark(8, 8, 1.9, stroke: 1.3),
  ]);

  /// Page 93's `#g-suggest`: a note's card's suggestion, a change to its
  /// lines, a plus over a line (review.md, *Round 6*'s *A note's card*).
  static const suggest = GlyphData([
    PathMark('M8 2.5v6M5 5.5h6M5 12.5h6', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// The providers page's `#i-eyeoff`: [eye], crossed, as a model's figure
  /// hidden from the status bar.
  static const eyeOff = GlyphData([
    PathMark(
      'M1.8 8s2.3-4.2 6.2-4.2S14.2 8 14.2 8s-2.3 4.2-6.2 4.2S1.8 8 1.8 8z',
      stroke: 1.3,
    ),
    CircleMark(8, 8, 1.9, stroke: 1.3),
    PathMark('M2.6 13.4L13.4 2.6', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-webplus` (design page 50): a new site, the globe with a + at its
  /// foot, cut out of it.
  static const webPlus = GlyphData([
    CircleMark(7, 8, 5, stroke: 1.25),
    PathMark(
      'M2 8h10M7 3c-1.6 1.4-1.6 8.6 0 10M7 3c1.6 1.4 1.6 8.6 0 10',
      stroke: 1.1,
    ),
    CircleMark(12.4, 12.4, 3.1, cuts: true),
    PathMark('M12.4 10.6v3.6M10.6 12.4h3.6', stroke: 1.3, cap: StrokeCap.round),
  ]);

  /// `#i-tab` (design page 50): opens a Glance as a tab, a window with its
  /// tab at its top left.
  static const tab = GlyphData([
    RectMark(2.5, 3.5, 11, 9, radius: 1.6, stroke: 1.3),
    PathMark('M2.5 6.5h5V3.5', stroke: 1.3),
  ]);

  /// `#i-web`.
  static const web = GlyphData([
    CircleMark(8, 8, 5.8, stroke: 1.4),
    PathMark(
      'M2.4 8h11.2M8 2.2c-2.2 2.4-2.2 9.2 0 11.6M8 2.2c2.2 2.4 2.2 9.2 0 11.6',
      stroke: 1.2,
    ),
  ]);

  /// `#i-ext` (design page 79): what opens in your browser, as Sign in on
  /// ruddr.sh, an arrow out of a box.
  static const external = GlyphData([
    PathMark(
      'M9 3h4v4M13 3L7.5 8.5M11.5 9.5v3a1 1 0 0 1-1 1h-7a1 1 0 0 1-1-1v-7'
      'a1 1 0 0 1 1-1h3',
      stroke: 1.35,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-exit` (design page 79): Sign out, an arrow out of a door.
  static const exit = GlyphData([
    PathMark(
      'M9.5 3.5H4a1 1 0 0 0-1 1v7a1 1 0 0 0 1 1h5.5M7 8h6.5M11.2 5.6L13.6 8'
      'l-2.4 2.4',
      stroke: 1.35,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-x`: closes a panel.
  static const x = GlyphData([
    PathMark('M4.5 4.5l7 7M11.5 4.5l-7 7', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-clip`: attaches an image, a paper clip.
  static const clip = GlyphData([
    PathMark(
      'M10.6 5.4l-4.7 4.7a1.3 1.3 0 0 0 1.8 1.8l5-5a2.8 2.8 0 0 0-4-4l-5 5'
      'a4.2 4.2 0 0 0 6 6l4-4',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-goal`: a goal, the box's ◎ (design page 96): two rings round a
  /// dot.
  static const goal = GlyphData([
    CircleMark(8, 8, 5.7, stroke: 1.4),
    CircleMark(8, 8, 2.7, stroke: 1.4),
    CircleMark(8, 8, 0.9),
  ]);

  /// `#i-loop`: a loop (design page 96): two arcs, each with its arrow's
  /// head.
  static const loop = GlyphData([
    PathMark(
      'M2.9 7.4a5.1 5.1 0 0 1 8.7-3.3M13.1 8.6a5.1 5.1 0 0 1-8.7 3.3',
      stroke: 1.4,
      cap: StrokeCap.round,
    ),
    PathMark(
      'M11.9 1.6v2.8H9.1M4.1 14.4v-2.8h2.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// An image, where it stands in your words (A66): a frame, a hill and the
  /// sun.
  static const image = GlyphData([
    RectMark(2.5, 3, 11, 10, radius: 1.8, stroke: 1.3),
    PathMark(
      'M3 11.6l3.2-3.2 2.4 2.4 1.6-1.6 2.9 2.9',
      stroke: 1.2,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
    CircleMark(10.3, 6.3, 1.1),
  ]);

  /// `#i-pop`: opens a page in your browser.
  static const pop = GlyphData([
    PathMark(
      'M9.2 2.8h4v4M13.2 2.8L7.6 8.4M11.2 9.6v3.6H2.8V4.8h3.6',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#g-tests` (design page 94): a review's Tests, a flask.
  static const tests = GlyphData([
    PathMark(
      'M6 2.2h4M6.7 2.2v4.4L3.4 12.6a1 1 0 0 0 .9 1.5h7.4a1 1 0 0 0 .9-1.5'
      'L9.3 6.6V2.2M4.8 10h6.4',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#g-ext` (design page 94): what opens a test's file at its call, an
  /// arrow up and out.
  static const outward = GlyphData([
    PathMark(
      'M6.5 3.5h6v6M12.5 3.5L4 12',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#g-up`: what opens upward, as a fold's next lines over the change
  /// under it (round 5's `.cf.x`).
  static const arrowUp = GlyphData([
    PathMark(
      'M8 12.5V4M4.5 7.5L8 4l3.5 3.5',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#g-down`: what opens downward, as a fold's next lines under the
  /// change over it.
  static const arrowDown = GlyphData([
    PathMark(
      'M8 3.5V12M4.5 8.5L8 12l3.5-3.5',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#g-unfold`: what opens all of a fold's lines at once.
  static const unfold = GlyphData([
    PathMark(
      'M3 3.5h10M3 12.5h10M8 5.5v5M6 7.5l2-2 2 2M6 8.5l2 2 2-2',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#g-gone`: a file crossed out, one no longer in the review, over a
  /// thread whose lines stand as written (round 5's `.tplace .gone`).
  static const gone = GlyphData([
    PathMark(
      'M4 2.5h5L12.5 6v7.5H4zM9 2.5V6h3.5M6.2 9.2l3.6 3.6M9.8 9.2l-3.6 3.6',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-expand`: gives a panel the whole window.
  static const expand = GlyphData([
    PathMark(
      'M9.6 2.8h3.6v3.6M13.2 2.8L9.4 6.6M6.4 13.2H2.8V9.6M2.8 13.2l3.8-3.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-panel` (design page 23's): the side panel, a window with its panel
  /// at its right: Open in the panel (navigation.md, *Doors, menus and
  /// keys*, rule 6), [expand] keeping the panel's Expand.
  static const panel = GlyphData([
    RectMark(2.5, 3, 11, 10, radius: 2, stroke: 1.3),
    PathMark('M9.5 3.2v9.6', stroke: 1.3),
  ]);

  /// `#i-collapse`: docks a panel given the whole window again.
  static const collapse = GlyphData([
    PathMark(
      'M13.2 2.8L9.6 6.4M9.6 3.4v3h3M2.8 13.2l3.6-3.6M6.4 12.6v-3h-3',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-star` (the stars page): a star for Ruddr on GitHub, drawn in ink,
  /// as gold is for what needs you (stars.md).
  static const star = GlyphData([
    PathMark(
      'M8 2.1l1.8 3.7 4 .6-2.9 2.8.7 4L8 11.3l-3.6 1.9.7-4L2.2 6.4l4-.6z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-start`: what an agent goes on with.
  static const start = GlyphData([
    PathMark('M5.2 3.6l6.6 4.4-6.6 4.4z', stroke: 1.4, join: StrokeJoin.round),
  ]);

  /// `#i-sun`: the light theme.
  static const sun = GlyphData([
    CircleMark(8, 8, 2.7, stroke: 1.4),
    PathMark(
      'M8 1.8v1.5M8 12.7v1.5M1.8 8h1.5M12.7 8h1.5M3.6 3.6l1.1 1.1'
      'M11.3 11.3l1.1 1.1M12.4 3.6l-1.1 1.1M4.7 11.3l-1.1 1.1',
      stroke: 1.4,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-moon`: the dark theme.
  static const moon = GlyphData([
    PathMark(
      'M13 9.7A5.3 5.3 0 0 1 6.3 3a5.3 5.3 0 1 0 6.7 6.7z',
      stroke: 1.4,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-plug`: a battery, as the computer runs on its own (design page 139).
  static const battery = GlyphData([
    RectMark(2, 5, 10.5, 6, radius: 1.4, stroke: 1.3),
    PathMark('M14.3 7v2', stroke: 1.4, cap: StrokeCap.round),
    RectMark(3.7, 6.7, 3, 2.6, radius: .5),
  ]);

  /// `#i-code`: a reference to a file's lines.
  static const code = GlyphData([
    PathMark(
      'M5.6 4.4L2 8l3.6 3.6M10.4 4.4L14 8l-3.6 3.6',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// A line going on under itself, as an editor's word wrap draws it
  /// (review-speed/p4 n3): the code's Wrap.
  static const wrap = GlyphData([
    PathMark(
      'M2 4h12M2 8h10a2 2 0 0 1 0 4H9.4M10.8 10.6L9.4 12l1.4 1.4M2 12h4.6',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-commit`: a commit.
  static const commit = GlyphData([
    CircleMark(8, 8, 2.5, stroke: 1.4),
    PathMark('M1.6 8h3.9M10.5 8h3.9', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-review` (round 2 of design page 4): a sheet with its corner cut
  /// and a check on it, as a chat's Review.
  static const review = GlyphData([
    PathMark('M3.2 2.6h6.6l3 3v7.8H3.2z', stroke: 1.35, join: StrokeJoin.round),
    PathMark(
      'M5.6 8.6l1.6 1.6 3.2-3.4',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pr` (round 4 of design page 4): a pull request, its branch going
  /// back into its base, as a GitHub thread's head and its folded line.
  static const pullRequest = GlyphData([
    CircleMark(4.5, 3.7, 1.6, stroke: 1.3),
    CircleMark(4.5, 12.3, 1.6, stroke: 1.3),
    CircleMark(11.5, 12.3, 1.6, stroke: 1.3),
    PathMark(
      'M4.5 5.3v5.4M11.5 10.7V6.4a1.9 1.9 0 0 0-1.9-1.9H7.4M8.9 3l-1.5 1.5'
      'L8.9 6',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-draft` (design page 156): a draft pull request, its branch broken.
  static const pullDraft = GlyphData([
    CircleMark(4.5, 3.7, 1.6, stroke: 1.3),
    CircleMark(4.5, 12.3, 1.6, stroke: 1.3),
    CircleMark(11.5, 12.3, 1.6, stroke: 1.3),
    PathMark(
      'M4.5 5.3v5.4M11.5 3v1M11.5 6v1M11.5 9v1',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-shut` (design page 156): a pull request closed, a cross where its
  /// branch goes back.
  static const pullClosed = GlyphData([
    CircleMark(4.5, 3.7, 1.6, stroke: 1.3),
    CircleMark(4.5, 12.3, 1.6, stroke: 1.3),
    CircleMark(11.5, 12.3, 1.6, stroke: 1.3),
    PathMark(
      'M4.5 5.3v5.4M11.5 10.7V7.5M9.9 2.6l3.2 3.2M13.1 2.6L9.9 5.8',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-merge` (design page 156): a pull request merged, its branch in its
  /// base.
  static const pullMerged = GlyphData([
    CircleMark(4.5, 3.7, 1.6, stroke: 1.3),
    CircleMark(4.5, 12.3, 1.6, stroke: 1.3),
    CircleMark(11.5, 8.7, 1.6, stroke: 1.3),
    PathMark(
      'M4.5 5.3v5.4M4.7 5.3c.6 2.2 2.4 3.4 5.2 3.4',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-asks` (design page 156): a person and a +, whom a review is asked
  /// of.
  static const askReview = GlyphData([
    CircleMark(6.3, 5.3, 2.4, stroke: 1.3),
    PathMark(
      'M2 13c.4-2.5 2-3.9 4.3-3.9 1.1 0 2 .3 2.7.9M12 9v5M9.5 11.5h5',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-quote` (round 2 of design page 4): two quotation marks, a GitHub
  /// comment's Ask about it.
  static const quote = GlyphData([
    PathMark(
      'M3 12.5V9.2C3 6.6 4.2 5 6.4 4.4M3 9.2h3.2v3.3H3zM9.4 12.5V9.2'
      'c0-2.6 1.2-4.2 3.4-4.8M9.4 9.2h3.2v3.3H9.4z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-edit` (round 4 of design page 4): a pencil, a draft's Edit.
  static const edit = GlyphData([
    PathMark(
      'M10.4 2.8l2.8 2.8-7.1 7.1H3.3V9.9z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-thread` (design page 9's): a bubble of words, its corners round,
  /// as a page's Threads and a thread in its list.
  static const thread = GlyphData([
    PathMark(
      'M3 3.5h10a1 1 0 0 1 1 1v6a1 1 0 0 1-1 1H7.5L4.5 14v-2.5H3'
      'a1 1 0 0 1-1-1v-6a1 1 0 0 1 1-1z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-plus` as design page 9 draws it, its arms a little longer than
  /// the new chat's: a page's Note.
  static const notePlus = GlyphData([
    PathMark('M8 3v10M3 8h10', stroke: 1.5, cap: StrokeCap.round),
  ]);

  /// `#i-pages` (design page 9's): a sheet with its corner folded and two
  /// lines, as a chat's Pages.
  static const pages = GlyphData([
    PathMark(
      'M5 2.5h5.5L13 5v7.5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1v-9a1 1 0 0 1 1-1z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
    PathMark(
      'M10.5 2.5V5H13M6.5 8h4M6.5 10.5h3',
      stroke: 1.2,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-people` as design page 98 draws it: two heads and shoulders, as
  /// the PRs view's Collaborators list and a member's move between the
  /// lanes.
  static const people = GlyphData([
    CircleMark(6, 5.6, 2.2, stroke: 1.3),
    PathMark(
      'M2.4 13c.3-2.2 1.8-3.5 3.6-3.5s3.3 1.3 3.6 3.5',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
    CircleMark(11.2, 6.1, 1.8, stroke: 1.3),
    PathMark(
      'M10.9 9.6c1.5 0 2.6 1.1 2.9 2.9',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-more` (the chat page's phone): three dots, one over the other, as
  /// an app bar's ⋮.
  static const more = GlyphData([
    CircleMark(8, 3.5, 1.3),
    CircleMark(8, 8, 1.3),
    CircleMark(8, 12.5, 1.3),
  ]);

  /// `#i-more` as design page 40 draws it: three dots side by side, as
  /// ⋯ after an agent's card's models (page 28's `.tabs .mo`).
  static const moreAcross = GlyphData([
    CircleMark(3.8, 8, 1.2),
    CircleMark(8, 8, 1.2),
    CircleMark(12.2, 8, 1.2),
  ]);

  /// `#i-new` (design page 13): a four-pointed star, for a change that is
  /// new.
  static const added = GlyphData([
    PathMark('M8 1.8l1.5 4.1 4.2 1.6-4.2 1.6L8 13.2 6.5 9.1 2.3 7.5l4.2-1.6z'),
  ]);

  /// `#i-fix` (design page 13): a wrench, for a change that fixes.
  static const fixed = GlyphData([
    PathMark(
      'M10.9 2.6a3.2 3.2 0 0 0-3.6 4.3l-4.4 4.4a1.3 1.3 0 0 0 1.8 1.8l4.4-4.4'
      'a3.2 3.2 0 0 0 4.3-3.6l-2 2-1.9-.6-.6-1.9z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-fast` (design page 13): a bolt, for a change that makes it faster.
  static const faster = GlyphData([
    PathMark(
      'M9.2 1.8L3.8 9h3.6l-.8 5.2L12.2 7H8.6z',
      stroke: 1.3,
      join: StrokeJoin.round,
    ),
  ]);

  /// Layers stacked, one over the next: a page's notes going together,
  /// held until Send notes (S81), as its notes' switch shows it.
  static const together = GlyphData([
    PathMark(
      'M8 1.9l5.8 3.1L8 8.1 2.2 5zM2.2 8.1L8 11.2l5.8-3.1M2.2 11.1L8 14.2'
      'l5.8-3.1',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-chg` (design page 13): two arrows, each way, for any other change.
  static const changed = GlyphData([
    PathMark(
      'M3 6.2h8.6M9.4 3.6L12 6.2 9.4 8.8M13 10.4H4.4M6.6 7.8L4 10.4 6.6 13',
      stroke: 1.3,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-msg`: words of yours on their way, as a note's line in a chat.
  static const message = GlyphData([
    PathMark(
      'M2.5 8h9M8.2 4.6L11.6 8l-3.4 3.4',
      stroke: 1.5,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-hist`: a version, as a patch made one.
  static const history = GlyphData([
    PathMark(
      'M3.1 8.2a4.9 4.9 0 1 0 1.5-3.7M3 2.6v2.8h2.8',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
    PathMark(
      'M8 5.3v2.9l2 1.3',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-pin`: what a note is pinned to.
  static const pin = GlyphData([
    PathMark(
      'M5.8 2.4h4.4l-.7 4.1 2.3 2.4H4.2l2.3-2.4zM8 8.9v4.7',
      stroke: 1.4,
      cap: StrokeCap.round,
      join: StrokeJoin.round,
    ),
  ]);

  /// `#i-state`: where things stand, a list of three lines (the quiet
  /// page).
  static const state = GlyphData([
    CircleMark(3, 4.5, 1.2),
    CircleMark(3, 8, 1.2),
    CircleMark(3, 11.5, 1.2),
    PathMark('M6 4.5h7.5M6 8h7.5M6 11.5h5', stroke: 1.4, cap: StrokeCap.round),
  ]);

  /// `#i-issue`: an issue on GitHub, a ring with its dot, as Post as an
  /// issue's button and sheet show it (design page 25).
  static const issue = GlyphData([
    CircleMark(8, 8, 5.6, stroke: 1.35),
    CircleMark(8, 8, 1.5),
  ]);

  /// `#i-key` as design page 32 draws it: a token, as Add a subscription's
  /// field holds one.
  static const key = GlyphData([
    CircleMark(5.5, 10.5, 3, stroke: 1.3),
    PathMark(
      'M7.7 8.3L13 3m-2.2 2.2l1.6 1.6M9.4 6.6l1.3 1.3',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-keys` as design page 97 draws it: a keyboard, its keys a row of
  /// dots over a space bar, as Keys in the R's menu leads.
  static const keys = GlyphData([
    RectMark(1.8, 4, 12.4, 8.4, radius: 1.6, stroke: 1.3),
    PathMark(
      'M4.4 6.6h.01M6.8 6.6h.01M9.2 6.6h.01M11.6 6.6h.01M5.4 9.8h5.2',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-fb` as design page 77 draws it: a speech bubble with two lines in
  /// it, as Send feedback in the R's menu leads.
  static const feedback = GlyphData([
    PathMark(
      'M3 3.2h10a1 1 0 0 1 1 1v6.2a1 1 0 0 1-1 1H8.2L5 13.6v-2.2H3a1 1 0 0 '
      '1-1-1V4.2a1 1 0 0 1 1-1z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark('M5 6.4h6M5 8.6h3.8', stroke: 1.25, cap: StrokeCap.round),
  ]);

  /// `#i-user`: you, as your notes in a decision's thread are led.
  static const user = GlyphData([
    CircleMark(8, 5.6, 2.8),
    PathMark('M2.8 14a5.2 5.2 0 0 1 10.4 0z'),
  ]);

  /// `#i-cpu`: the machine's CPU, a chip and its pins.
  static const cpu = GlyphData([
    RectMark(4, 4, 8, 8, radius: 1.6, stroke: 1.35),
    RectMark(6.6, 6.6, 2.8, 2.8, radius: .5),
    PathMark(
      'M6.4 1.8V4M9.6 1.8V4M6.4 12v2.2M9.6 12v2.2M1.8 6.4H4M1.8 9.6H4'
      'M12 6.4h2.2M12 9.6h2.2',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-ram`: the machine's RAM, a memory stick.
  static const ram = GlyphData([
    RectMark(1.8, 4.4, 12.4, 6.6, radius: 1.2, stroke: 1.35),
    PathMark(
      'M4.6 6.8v2M7 6.8v2M9.4 6.8v2M11.6 6.8v2M4.2 11v1.8M8 11v1.8'
      'M11.8 11v1.8',
      stroke: 1.3,
      cap: StrokeCap.round,
    ),
  ]);

  /// `#i-disk`: the machine's disk, a drive seen from its front, with its
  /// two lights.
  static const disk = GlyphData([
    PathMark(
      'M4.5 3.2h7l2.7 5.6v3.6a1.3 1.3 0 0 1-1.3 1.3H3.1a1.3 1.3 0 0 1-1.3-1.3'
      'V8.8z',
      stroke: 1.35,
      join: StrokeJoin.round,
    ),
    PathMark('M1.8 8.8h12.4', stroke: 1.3),
    CircleMark(4.7, 11.2, .85),
    CircleMark(7, 11.2, .85),
  ]);

  /// `#i-claude`: Claude's own mark, filled, as Simple Icons 13.21.0 draws
  /// Anthropic's Claude (CC0), wherever a vendor shows.
  static const claude = GlyphData(grid: 24, [
    PathMark(
      'm4.7144 15.9555 4.7174-2.6471.079-.2307-.079-.1275h-.2307'
      'l-.7893-.0486-2.6956-.0729-2.3375-.0971-2.2646-.1214-.5707-.1215-.5343-.7042.0546-.3522.4797-.3218.686.0608 1.5179.1032 2.2767.1578 1.6514.0972 2.4468.255'
      'h.3886l.0546-.1579-.1336-.0971-.1032-.0972L6.973 9.8356'
      'l-2.55-1.6879-1.3356-.9714-.7225-.4918-.3643-.4614-.1578-1.0078.6557-.7225.8803.0607.2246.0607.8925.686 1.9064 1.4754 2.4893 1.8336.3643.3035.1457-.1032.0182-.0728-.164-.2733-1.3539-2.4467-1.445-2.4893-.6435-1.032-.17-.6194'
      'c-.0607-.255-.1032-.4674-.1032-.7285L6.287.1335 6.6997 0'
      'l.9957.1336.419.3642.6192 1.4147 1.0018 2.2282 1.5543 3.0296.4553.8985.2429.8318.091.255'
      'h.1579v-.1457'
      'l.1275-1.706.2368-2.0947.2307-2.6957.0789-.7589.3764-.9107.7468-.4918.5828.2793.4797.686-.0668.4433-.2853 1.8517-.5586 2.9021-.3643 1.9429'
      'h.2125'
      'l.2429-.2429.9835-1.3053 1.6514-2.0643.7286-.8196.85-.9046.5464-.4311'
      'h1.0321'
      'l.759 1.1293-.34 1.1657-1.0625 1.3478-.8804 1.1414-1.2628 1.7-.7893 1.36.0729.1093.1882-.0183 2.8535-.607 1.5421-.2794 1.8396-.3157.8318.3886.091.3946-.3278.8075-1.967.4857-2.3072.4614-3.4364.8136-.0425.0304.0486.0607 1.5482.1457.6618.0364'
      'h1.621'
      'l3.0175.2247.7892.522.4736.6376-.079.4857-1.2142.6193-1.6393-.3886-3.825-.9107-1.3113-.3279'
      'h-.1822v.1093'
      'l1.0929 1.0686 2.0035 1.8092 2.5075 2.3314.1275.5768-.3218.4554-.34-.0486-2.2039-1.6575-.85-.7468-1.9246-1.621'
      'h-.1275v.17'
      'l.4432.6496 2.3436 3.5214.1214 1.0807-.17.3521-.6071.2125-.6679-.1214-1.3721-1.9246'
      'L14.38 17.959'
      'l-1.1414-1.9428-.1397.079-.674 7.2552-.3156.3703-.7286.2793-.6071-.4614-.3218-.7468.3218-1.4753.3886-1.9246.3157-1.53.2853-1.9004.17-.6314-.0121-.0425-.1397.0182-1.4328 1.9672-2.1796 2.9446-1.7243 1.8456-.4128.164-.7164-.3704.0667-.6618.4008-.5889 2.386-3.0357 1.4389-1.882.929-1.0868-.0062-.1579'
      'h-.0546'
      'l-6.3385 4.1164-1.1293.1457-.4857-.4554.0608-.7467.2307-.2429 1.9064-1.3114'
      'Z',
    ),
  ]);

  /// `#i-codex`: OpenAI's own mark, filled, as Simple Icons 13.21.0 draws
  /// it (CC0), wherever a vendor shows.
  static const codex = GlyphData(grid: 24, [
    PathMark(
      'M22.2819 9.8211'
      'a5.9847 5.9847 0 0 0-.5157-4.9108 6.0462 6.0462 0 0 0-6.5098-2.9'
      'A6.0651 6.0651 0 0 0 4.9807 4.1818'
      'a5.9847 5.9847 0 0 0-3.9977 2.9 6.0462 6.0462 0 0 0 .7427 7.0966 5.98 5.98 0 0 0 .511 4.9107 6.051 6.051 0 0 0 6.5146 2.9001'
      'A5.9847 5.9847 0 0 0 13.2599 24'
      'a6.0557 6.0557 0 0 0 5.7718-4.2058 5.9894 5.9894 0 0 0 3.9977-2.9001 6.0557 6.0557 0 0 0-.7475-7.0729'
      'zm-9.022 12.6081a4.4755 4.4755 0 0 1-2.8764-1.0408'
      'l.1419-.0804 4.7783-2.7582a.7948.7948 0 0 0 .3927-.6813v-6.7369'
      'l2.02 1.1686a.071.071 0 0 1 .038.052v5.5826'
      'a4.504 4.504 0 0 1-4.4945 4.4944zm-9.6607-4.1254'
      'a4.4708 4.4708 0 0 1-.5346-3.0137l.142.0852 4.783 2.7582'
      'a.7712.7712 0 0 0 .7806 0l5.8428-3.3685v2.3324'
      'a.0804.0804 0 0 1-.0332.0615L9.74 19.9502'
      'a4.4992 4.4992 0 0 1-6.1408-1.6464zM2.3408 7.8956'
      'a4.485 4.485 0 0 1 2.3655-1.9728V11.6a.7664.7664 0 0 0 .3879.6765'
      'l5.8144 3.3543-2.0201 1.1685a.0757.0757 0 0 1-.071 0l-4.8303-2.7865'
      'A4.504 4.504 0 0 1 2.3408 7.872zm16.5963 3.8558'
      'L13.1038 8.364 15.1192 7.2a.0757.0757 0 0 1 .071 0l4.8303 2.7913'
      'a4.4944 4.4944 0 0 1-.6765 8.1042v-5.6772a.79.79 0 0 0-.407-.667z'
      'm2.0107-3.0231l-.142-.0852-4.7735-2.7818a.7759.7759 0 0 0-.7854 0'
      'L9.409 9.2297V6.8974a.0662.0662 0 0 1 .0284-.0615l4.8303-2.7866'
      'a4.4992 4.4992 0 0 1 6.6802 4.66zM8.3065 12.863l-2.02-1.1638'
      'a.0804.0804 0 0 1-.038-.0567V6.0742'
      'a4.4992 4.4992 0 0 1 7.3757-3.4537l-.142.0805L8.704 5.459'
      'a.7948.7948 0 0 0-.3927.6813zm1.0976-2.3654'
      'l2.602-1.4998 2.6069 1.4998v2.9994l-2.5974 1.4997-2.6067-1.4997Z',
    ),
  ]);
}

/// [agent]'s own mark, from its descriptor's SVG (A147): one it can't read
/// draws as a terminal's, as an agent no descriptor describes does.
GlyphData agentMarkOf(AgentDescriptor agent) =>
    GlyphData.ofSvg(agent.mark) ?? Glyphs.terminal;

/// Draws [data] at [size], in [color] or, as CSS's `currentColor`, in the
/// colour of the text around it.
class Glyph extends StatelessWidget {
  const Glyph(
    this.data, {
    super.key,
    this.size = 16,
    this.color,
    this.ground,
    this.accent,
  });

  final GlyphData data;
  final double size;
  final Color? color;

  /// The colour of the marks painted in the ground's colour, or the page's
  /// when none is given, as the shell page's symbols stroke the r of the
  /// app's mark (`var(--page)`).
  final Color? ground;

  /// The colour of the marks painted in the accent's colour, or the ground's
  /// when none is given.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final color =
        this.color ??
        DefaultTextStyle.of(context).style.color ??
        Palette.of(context).ink;
    final ground =
        this.ground ??
        (data.marks.any((mark) => mark.ground || mark.accent)
            ? Palette.of(context).page
            : color);
    if (!data.onPixels) {
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _GlyphPainter(data, color, ground, accent ?? ground),
        ),
      );
    }
    final screen = View.of(context).devicePixelRatio;
    return SizedBox.square(
      dimension: size,
      child: _OnScreenPixels(
        screenRatio: screen,
        child: CustomPaint(
          painter: _GlyphPainter(
            data,
            color,
            ground,
            accent ?? ground,
            pixels: MediaQuery.maybeDevicePixelRatioOf(context) ?? screen,
          ),
        ),
      ),
    );
  }
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.data, this.color, this.ground, this.accent, {this.pixels});

  final GlyphData data;
  final Color color;
  final Color ground;
  final Color accent;

  /// The screen's pixels a point, where it draws on them, or null.
  final double? pixels;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / data.grid;
    final onPixels = switch (pixels) {
      final pixels? => _OnPixels(data, pixels * unit),
      null => null,
    };
    // A mark that cuts out the ones before it cuts them out of the glyph's
    // own layer alone.
    final cuts = data.marks.any((mark) => mark.cuts);
    if (cuts) canvas.saveLayer(Offset.zero & size, Paint());
    canvas.scale(unit);
    for (final mark in data.marks) {
      final stroke = mark.stroke;
      final paint = Paint()
        ..color = switch (mark) {
          GlyphMark(accent: true) => accent,
          GlyphMark(ground: true) => ground,
          _ => color,
        }
        ..style = stroke == null ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = onPixels?.strokeOf(mark) ?? stroke ?? 0
        ..strokeCap = mark.cap
        ..strokeJoin = mark.join;
      if (mark.cuts) paint.blendMode = BlendMode.clear;
      canvas.drawPath(onPixels?.pathOf(mark) ?? mark.path, paint);
    }
    if (cuts) canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.data != data ||
      old.color != color ||
      old.ground != ground ||
      old.accent != accent ||
      old.pixels != pixels;
}

/// Where the marks of a glyph drawn on the screen's pixels
/// ([GlyphData.onPixels]) land, on a screen of [ratio] pixels a unit, from a
/// corner on one of them.
class _OnPixels {
  _OnPixels(GlyphData data, this.ratio) : _x = _Axis(ratio), _y = _Axis(ratio) {
    for (final mark in data.marks) {
      final pixels = _pixelsOf(mark);
      if (pixels == null) continue;
      switch (mark) {
        case RectMark(:final x, :final y, :final width, :final height):
          _x
            ..stroke(x, pixels)
            ..stroke(x + width, pixels);
          _y
            ..stroke(y, pixels)
            ..stroke(y + height, pixels);
        case PathMark():
          _lines(mark._steps, pixels);
        case CircleMark():
          break;
      }
    }
  }

  /// The screen's pixels a unit.
  final double ratio;

  /// Where the glyph's columns and its rows land.
  final _Axis _x, _y;

  /// [mark]'s stroke's width: as thick as the whole pixels it covers, one at
  /// least. Null for a fill.
  double? strokeOf(GlyphMark mark) => switch (_pixelsOf(mark)) {
    final pixels? => pixels / ratio,
    null => null,
  };

  /// [mark]'s path, on the screen's pixels.
  Path pathOf(GlyphMark mark) => switch (mark) {
    RectMark(:final x, :final y, :final width, :final height, :final radius) =>
      Path()..addRRect(
        RRect.fromLTRBR(
          _x(x),
          _y(y),
          _x(x + width),
          _y(y + height),
          Radius.circular(radius),
        ),
      ),
    PathMark() => _pathOf(
      mark._steps,
      (point) => Offset(_x(point.dx), _y(point.dy)),
    ),
    CircleMark(:final cx, :final cy, :final r) =>
      Path()
        ..addOval(Rect.fromCircle(center: Offset(_x(cx), _y(cy)), radius: r)),
  };

  /// How many of the screen's pixels [mark]'s stroke covers, one at least.
  int? _pixelsOf(GlyphMark mark) => switch (mark.stroke) {
    final stroke? => math.max(1, _Axis.floor(stroke * ratio).toInt()),
    null => null,
  };

  /// Each straight line of [steps] along a row or a column, [pixels] thick,
  /// on whole pixels, and each end of an open run of them out to the pixels
  /// it reaches into.
  void _lines(List<_Step> steps, int pixels) {
    var at = Offset.zero, start = Offset.zero;
    // An open run's first and last steps, from where they start to where
    // they stop, if straight.
    (Offset, Offset)? first, last;
    var opened = false;
    void ends() {
      if (first case (final from, final to)) _end(from, to);
      if (last case (final from, final to)) _end(to, from);
      first = last = null;
      opened = false;
    }

    for (final (go, points) in steps) {
      switch (go) {
        case _Go.move:
          ends();
          at = start = points.last;
        case _Go.line:
          final to = points.last;
          if (_same(to.dx, at.dx)) _x.stroke(to.dx, pixels);
          if (_same(to.dy, at.dy)) _y.stroke(to.dy, pixels);
          if (!opened) first = (at, to);
          last = (at, to);
          opened = true;
          at = to;
        case _Go.curve:
          if (!opened) first = null;
          last = null;
          opened = true;
          at = points.last;
        case _Go.close:
          // A closed run has no ends.
          first = last = null;
          opened = false;
          at = start;
      }
    }
    ends();
  }

  /// The end at [tip] of a straight line that runs to [toward], out to the
  /// pixel it reaches into, if it runs along a row or a column.
  void _end(Offset tip, Offset toward) {
    if (_same(tip.dy, toward.dy) && !_same(tip.dx, toward.dx)) {
      _x.end(tip.dx, upper: tip.dx > toward.dx);
    } else if (_same(tip.dx, toward.dx) && !_same(tip.dy, toward.dy)) {
      _y.end(tip.dy, upper: tip.dy > toward.dy);
    }
  }

  /// Whether [a] and [b] are one place, as an SVG arc, worked out in single
  /// precision, ends a hair from where it was drawn to.
  static bool _same(double a, double b) => (a - b).abs() < 1e-4;
}

/// Where a glyph's marks land along one axis of the screen's pixels: each
/// stroke across it on the whole pixels nearest it, each end of a line out
/// to the pixel it reaches into, and what lies between them moved in
/// proportion.
class _Axis {
  _Axis(this.ratio);

  /// The screen's pixels a unit.
  final double ratio;

  /// Where each stroke's middle lands, by where it was drawn.
  final _strokes = <double, double>{};

  /// Where each line's end lands, by where it was drawn.
  final _ends = <double, double>{};

  /// Where each drawn place lands, in order: a stroke's middle where it is
  /// also a line's end.
  late final _landings = [
    for (final MapEntry(:key, :value) in {..._ends, ..._strokes}.entries)
      (key, value),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  /// A stroke [pixels] thick, its middle at [at], on the whole pixels
  /// nearest it.
  void stroke(double at, int pixels) => _strokes.putIfAbsent(
    at,
    () => (round(at * ratio - pixels / 2) + pixels / 2) / ratio,
  );

  /// A line's end at [at], out to the pixel it reaches into: the line runs
  /// below it when [upper].
  void end(double at, {required bool upper}) => _ends.putIfAbsent(
    at,
    () => (upper ? ceil(at * ratio) : floor(at * ratio)) / ratio,
  );

  /// Where [at] lands.
  double call(double at) {
    if (_landings.isEmpty) return at;
    var (from, to) = _landings.first;
    if (at <= from) return at + to - from;
    for (final (nextFrom, nextTo) in _landings.skip(1)) {
      if (at <= nextFrom) {
        return to + (at - from) * (nextTo - to) / (nextFrom - from);
      }
      (from, to) = (nextFrom, nextTo);
    }
    return at + to - from;
  }

  /// How far from a whole pixel a place still counts as on it, as the
  /// desktop's zoom and its undoing leave the screen's pixels a point a hair
  /// off a whole number.
  static const _hair = 1e-6;

  /// [pixels] to the nearest whole pixel, a half up.
  static double round(double pixels) => (pixels + .5 + _hair).floorToDouble();

  static double floor(double pixels) => (pixels + _hair).floorToDouble();

  static double ceil(double pixels) => (pixels - _hair).ceilToDouble();
}

/// What it holds, moved to the nearest whole pixel of a screen that draws
/// [screenRatio] pixels a point of the window, from where it stands, as it
/// paints.
class _OnScreenPixels extends SingleChildRenderObjectWidget {
  const _OnScreenPixels({required this.screenRatio, super.child});

  final double screenRatio;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderOnScreenPixels(screenRatio);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderOnScreenPixels renderObject,
  ) {
    renderObject.screenRatio = screenRatio;
  }
}

class _RenderOnScreenPixels extends RenderProxyBox {
  _RenderOnScreenPixels(this._screenRatio);

  double _screenRatio;
  set screenRatio(double value) {
    if (value == _screenRatio) return;
    _screenRatio = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child case final child?) {
      context.paintChild(
        child,
        offset + onScreenPixels(this, Offset.zero, _screenRatio),
      );
    }
  }
}

/// How a path goes on: to a point, along a line or a curve to its last
/// point, or back to where it started.
enum _Go { move, line, curve, close }

/// One step of a path, to points in the glyph's own units.
typedef _Step = (_Go, List<Offset>);

/// [steps] as a path, each point of them where [place] puts it.
Path _pathOf(List<_Step> steps, Offset Function(Offset point) place) {
  final path = Path();
  for (final (go, points) in steps) {
    final placed = [for (final point in points) place(point)];
    switch (go) {
      case _Go.move:
        path.moveTo(placed[0].dx, placed[0].dy);
      case _Go.line:
        path.lineTo(placed[0].dx, placed[0].dy);
      case _Go.curve:
        path.cubicTo(
          placed[0].dx,
          placed[0].dy,
          placed[1].dx,
          placed[1].dy,
          placed[2].dx,
          placed[2].dy,
        );
      case _Go.close:
        path.close();
    }
  }
  return path;
}

/// A path's steps, as an SVG path's data reads.
class _Steps implements PathProxy {
  final steps = <_Step>[];

  @override
  void moveTo(double x, double y) => steps.add((_Go.move, [Offset(x, y)]));

  @override
  void lineTo(double x, double y) => steps.add((_Go.line, [Offset(x, y)]));

  @override
  void cubicTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x3,
    double y3,
  ) => steps.add((_Go.curve, [Offset(x1, y1), Offset(x2, y2), Offset(x3, y3)]));

  @override
  void close() => steps.add((_Go.close, const []));
}

/// A mark that is a character of the code font, where an icon would stand:
/// the `$` the box's lists give a skill and the `/` they give a command
/// (mentions.dart), and a Skill call's `$` in a run's line (tool-icons/p1
/// A), the one mark for a skill wherever it shows.
class CodeMark extends StatelessWidget {
  const CodeMark(this.mark, {super.key, required this.color});

  /// A skill's mark.
  static const skill = r'$';

  /// A command's mark.
  static const command = '/';

  final String mark;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    mark,
    // As large as the icon it stands for, which no text's size grows.
    textScaler: TextScaler.noScaling,
    style: TextStyle(
      fontFamily: Fonts.code,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      height: 1,
      color: color,
    ),
  );
}
