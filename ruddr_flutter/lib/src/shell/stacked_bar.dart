import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../model/machine.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import 'bar_panel.dart' show levelColour;
import 'machine_state.dart';

// The machine's bars (design page 24's `.sb`, `.sb.big`, `.brk` and
// `.mb`; machine.md, *One bar, four colours*): one piece for Machine's
// tiles, its big bar, its two drives' and its rows' bars.

/// [group]'s colour on the machine's bars: your work in the first kind's,
/// Ruddr in the second's, other in grey; held but unused is [held]'s
/// hatching's ink.
Color groupColour(Palette palette, MachineGroup group) => switch (group) {
  MachineGroup.work => palette.kind1,
  MachineGroup.ruddr => palette.kind2,
  MachineGroup.other => palette.ink4.withValues(alpha: .58),
  MachineGroup.held => palette.ink4.withValues(alpha: .8),
};

/// The bars' track, what's free: the ink, faint.
Color barTrack(Palette palette) => palette.ink.withValues(alpha: .07);

/// A stacked bar: its [parts] side by side from its left end, each in its
/// group's colour, held but unused hatched, with a line of [separator]
/// between two, on the track, which is what's free. A row's bar is one
/// part.
class StackedBar extends StatelessWidget {
  const StackedBar({
    super.key,
    required this.parts,
    this.height = 6,
    this.separator,
  });

  final List<BarPart> parts;

  /// How tall it is: 6 in a tile, 14 as the big bar, 4 in a row.
  final double height;

  /// How tall a thin bar stands at the most, its ends round.
  static const _thin = 6.0;

  /// The ground the lines between its parts take; the surface's without
  /// one.
  final Color? separator;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox(
      height: height,
      child: CustomPaint(
        painter: _StackedBarPainter(
          parts: parts,
          // A thin bar's ends round; the big bar's corner its height's, as
          // a bar's (look.md, *Corners*).
          radius: height > _thin ? Radii.control(height) : height / 2,
          track: barTrack(palette),
          separator: separator ?? palette.surface,
          colourOf: (group) => groupColour(palette, group),
          heldRing: palette.ink4.withValues(alpha: .35),
        ),
      ),
    );
  }
}

/// A part's little square, in a list's group or row (design page 24's
/// `.wg > i` and `.mk.dot`): its group's colour, held but unused hatched.
class GroupMark extends StatelessWidget {
  const GroupMark({super.key, required this.group, this.size = 8});

  final MachineGroup group;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _StackedBarPainter(
          parts: [BarPart(group, 1)],
          radius: Radii.partMark,
          track: const Color(0x00000000),
          separator: palette.surface,
          colourOf: (group) => groupColour(palette, group),
          heldRing: palette.ink4.withValues(alpha: .35),
        ),
      ),
    );
  }
}

/// The big bar under a tile's title (design page 24's `.bb`): its [parts],
/// 14 tall, and where a VM holds a span of it, the bracket under that span
/// with [vmSays] in it, as WSL holds 41 GB. A machine with no VM draws no
/// bracket.
class MachineBigBar extends StatelessWidget {
  const MachineBigBar({
    super.key,
    required this.parts,
    this.vmSays,
    this.vmShare,
    this.saysSize = FontSizes.xs,
  });

  final List<BarPart> parts;

  /// The share of the bar the VM holds, as its own figure says it, which
  /// the bracket spans even when no part of it was read; else what its
  /// parts in it add up to.
  final double? vmShare;

  /// What the bracket says of the VM's span, and how large: 11, or 12 in
  /// the phone's sheet.
  final String? vmSays;
  final double saysSize;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 24);
    final larger = TextSize.larger(context);
    final span =
        vmShare ??
        parts
            .where((part) => part.inVm)
            .fold<double>(0, (sum, part) => sum + part.share);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StackedBar(parts: parts, height: 14),
        if (vmSays case final says? when span > 0)
          SizedBox(
            height: tall,
            child: LayoutBuilder(
              builder: (context, room) {
                final width = math.min(span, 1.0) * room.maxWidth;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: 0,
                      top: 4,
                      width: width,
                      height: 7,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: palette.ink4, width: 1.5),
                            right: BorderSide(color: palette.ink4, width: 1.5),
                            bottom: BorderSide(color: palette.ink4, width: 1.5),
                          ),
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(Radii.bracketMark),
                          ),
                        ),
                      ),
                    ),
                    // Its line starts 9 under the bracket's top, as the
                    // page's `.brk em` stands in the bracket's span: just
                    // under its line, clear of it (machine-r2 n24; L211).
                    Positioned(
                      left: 0,
                      top: 4 + 9,
                      // Longer than its bracket, as in the phone's larger
                      // text, its words start with it.
                      width: larger ? room.maxWidth : math.max(width, 1),
                      child: Text(
                        says,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.visible,
                        textAlign: larger ? TextAlign.start : TextAlign.center,
                        style: TextStyle(
                          fontSize: saysSize,
                          height: 1.2,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

/// One of the machine's two drives (design page 140's `.dv`): its bar, of
/// [parts], 14 tall as the big bar's, and over it the [drive]'s name, what stands
/// on it, [holds], how full it is, at its level, and what's free. One that isn't
/// read has its name and what stands on it alone. Its words are larger in the
/// phone's [sheet].
class DriveBar extends StatelessWidget {
  const DriveBar({
    super.key,
    required this.drive,
    required this.holds,
    required this.parts,
    this.sheet = false,
  });

  final MachineDrive drive;
  final String holds;
  final List<BarPart> parts;
  final bool sheet;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final figure = driveFigure(drive);
    final roomy = figure.level == null || figure.level == Level.ok;
    // Each word's line 16 tall, whatever its size.
    TextStyle style(double size, Color? color, {FontWeight? weight}) =>
        TextStyle(
          fontSize: size,
          height: 16 / size,
          fontWeight: weight,
          color: color,
        );
    final says = style(sheet ? 12 : FontSizes.xs, palette.ink3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        // Read aloud as one, its name first.
        MergeSemantics(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 7,
            children: [
              if (drive.name case final name?)
                Text(
                  name,
                  style: style(
                    sheet ? 13 : 12,
                    palette.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              Expanded(
                child: Text(
                  holds,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: says,
                ),
              ),
              if (figure.shown != null)
                Text(
                  figure.label,
                  style:
                      style(
                        11.5,
                        roomy
                            ? palette.ink2
                            : levelColour(palette, figure.level),
                        weight: roomy ? FontWeight.w500 : FontWeight.w600,
                      ).copyWith(
                        fontFamily: Fonts.mono,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              if (drive.free case final free? when figure.shown != null)
                Text('${wholeSizeLabel(free)} free', style: says),
            ],
          ),
        ),
        if (figure.shown != null) StackedBar(parts: parts, height: 14),
      ],
    );
  }
}

class _StackedBarPainter extends CustomPainter {
  _StackedBarPainter({
    required this.parts,
    required this.radius,
    required this.track,
    required this.separator,
    required this.colourOf,
    required this.heldRing,
  });

  final List<BarPart> parts;
  final double radius;
  final Color track;
  final Color separator;
  final Color Function(MachineGroup group) colourOf;
  final Color heldRing;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas
      ..save()
      ..clipRRect(whole)
      ..drawRect(Offset.zero & size, Paint()..color = track);
    var x = 0.0;
    for (final (index, part) in parts.indexed) {
      final width = part.share.clamp(0, 1) * size.width;
      if (width <= 0) continue;
      final rect = Rect.fromLTWH(
        x,
        0,
        math.min(width, size.width - x),
        size.height,
      );
      if (part.group == MachineGroup.held) {
        _hatch(canvas, rect, colourOf(part.group));
      } else {
        canvas.drawRect(rect, Paint()..color = colourOf(part.group));
      }
      // The line between it and the one before it, on its own left edge.
      if (index > 0) {
        canvas.drawRect(
          Rect.fromLTWH(x - 1, 0, 1, size.height),
          Paint()..color = separator,
        );
      }
      x += width;
    }
    canvas.restore();
  }

  /// Held but unused: thin lines rising to the right, 4 px apart across
  /// them, in its ink, inside a faint line (`repeating-linear-gradient(
  /// 135deg, …)`).
  void _hatch(Canvas canvas, Rect rect, Color ink) {
    canvas
      ..save()
      ..clipRect(rect);
    final lines = Paint()
      ..color = ink
      ..strokeWidth = 1.3;
    const step = 4 * math.sqrt2;
    for (
      var x = rect.left - rect.height;
      x < rect.right + rect.height;
      x += step
    ) {
      canvas.drawLine(
        Offset(x, rect.bottom),
        Offset(x + rect.height, rect.top),
        lines,
      );
    }
    canvas
      ..drawRect(
        rect.deflate(.5),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = heldRing,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_StackedBarPainter old) =>
      old.radius != radius ||
      old.track != track ||
      old.separator != separator ||
      old.heldRing != heldRing ||
      old.parts.length != parts.length ||
      [
        for (final (i, part) in parts.indexed) part != old.parts[i],
      ].any((changed) => changed) ||
      [
        for (final group in MachineGroup.values)
          colourOf(group) != old.colourOf(group),
      ].any((changed) => changed);
}
