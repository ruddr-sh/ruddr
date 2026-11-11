import 'dart:ui';

// Ruddr (L45): what 0.6.0 got wrong about the wheel. See FORK.md.

/// WebView2's wheel units, 120 a notch, for [scrollDelta]: a scroll that
/// Flutter's Windows embedder made of a mouse wheel's turn.
///
/// The embedder gives a notch Windows' [lines] a notch times a hundred
/// thirds of a pixel, cut to whole pixels (`flutter_window.cc`,
/// `UpdateScrollOffsetMultiplier`), then [ratio] pixels a point, the
/// window's own. Undone, a notch is 120 units again, and WebView2 scrolls it
/// as far as Edge does for the same lines a notch. Down, as Flutter has it,
/// is fewer units, and right more, as Windows has them.
Offset wheelUnits(
  Offset scrollDelta, {
  required double ratio,
  required int lines,
}) {
  final pixelsANotch = (lines * 100 / 3).truncate();
  if (pixelsANotch <= 0) return Offset.zero;
  return Offset(scrollDelta.dx, -scrollDelta.dy) *
      ratio *
      120 /
      pixelsANotch.toDouble();
}
