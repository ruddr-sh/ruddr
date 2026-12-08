import 'package:flutter/services.dart';

import 'frames.dart';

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

// Ruddr (L371): a wheel's turn handed to a view from beside it. See FORK.md.

/// A wheel turned beside a view, over what the app draws by the page, as
/// the page's threads' margin: the view's WebView2 is handed the turn
/// itself, so that it scrolls and eases it as it does the page's own wheel,
/// as far and over the same time, never a glide of the app's that looks
/// like it.
abstract final class WebViewWheel {
  /// Windows' lines a notch, once asked.
  static Future<int>? _lines;

  /// Turns the wheel in the view [view] names, as its controller's
  /// `getViewId()` gives it, by [scrollDelta], as Flutter's Windows embedder
  /// made it of a notch in a window at [ratio] pixels a point, at [at], a
  /// place of the view's in its points, where the pointer isn't: no move
  /// goes to the page. False for a view not made yet.
  static Future<bool> turn(
    Object? view,
    Offset scrollDelta, {
    required Offset at,
    required double ratio,
  }) async {
    final texture = WebViewFrames.internalTextureOf(view);
    if (texture == null) return false;
    final channel = MethodChannel(
      'com.pichillilorenzo/custom_platform_view_$texture',
    );
    final lines = await (_lines ??= channel
        .invokeMethod<int>('getWheelScrollLines')
        .then((lines) => lines ?? 3));
    final units = wheelUnits(scrollDelta, ratio: ratio, lines: lines);
    final whole = Offset(units.dx.roundToDouble(), units.dy.roundToDouble());
    if (whole == Offset.zero) return true;
    await channel.invokeMethod<void>(
      'setScrollDeltaAt',
      [whole.dx, whole.dy, at.dx, at.dy],
    );
    return true;
  }
}
