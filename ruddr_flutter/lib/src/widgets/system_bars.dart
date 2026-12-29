import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../model/phone_platform.dart';
import '../theme/palette.dart';

/// The system bars over the app and its routes. The status bar is clear,
/// with its icons in contrast to what the app paints under it.
class SystemBars extends StatelessWidget {
  const SystemBars({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isPhone(defaultTargetPlatform)) return child;
    return _SystemBarRegion(
      ground: Palette.of(context).page,
      navigationIcons: _opposite(Theme.of(context).brightness),
      child: child,
    );
  }
}

Brightness _opposite(Brightness brightness) => switch (brightness) {
  Brightness.light => Brightness.dark,
  Brightness.dark => Brightness.light,
};

/// Marks a colour painted under the status bar, either a screen's ground
/// or a translucent scrim over it. Flutter's layer search follows the
/// surfaces as they move and only finds what is painted at the bar.
class StatusBarGround extends StatelessWidget {
  const StatusBarGround({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isPhone(defaultTargetPlatform)) return child;
    return AnnotatedRegion<({Color statusBarGround})>(
      value: (statusBarGround: color),
      child: child,
    );
  }
}

class _SystemBarRegion extends SingleChildRenderObjectWidget {
  const _SystemBarRegion({
    required this.ground,
    required this.navigationIcons,
    required super.child,
  });

  final Color ground;
  final Brightness navigationIcons;

  @override
  _RenderSystemBarRegion createRenderObject(BuildContext context) =>
      _RenderSystemBarRegion(ground, navigationIcons);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSystemBarRegion renderObject,
  ) => renderObject.update(ground, navigationIcons);
}

class _RenderSystemBarRegion extends RenderProxyBox {
  _RenderSystemBarRegion(this._ground, this._navigationIcons);

  Color _ground;
  Brightness _navigationIcons;

  void update(Color ground, Brightness navigationIcons) {
    if (_ground == ground && _navigationIcons == navigationIcons) return;
    _ground = ground;
    _navigationIcons = navigationIcons;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    final region = _SystemBarLayer(offset & size, _ground, _navigationIcons);
    layer = region;
    context.pushLayer(region, super.paint, offset);
  }
}

class _SystemBarLayer extends ContainerLayer {
  _SystemBarLayer(this.bounds, this.ground, this.navigationIcons);

  final Rect bounds;
  final Color ground;
  final Brightness navigationIcons;

  @override
  bool findAnnotations<S extends Object>(
    AnnotationResult<S> result,
    Offset localPosition, {
    required bool onlyFirst,
  }) {
    final absorbed = super.findAnnotations(
      result,
      localPosition,
      onlyFirst: onlyFirst,
    );
    if (S != SystemUiOverlayStyle ||
        !bounds.contains(localPosition) ||
        onlyFirst && result.entries.isNotEmpty) {
      return absorbed;
    }

    // Flutter queries the top and bottom bars separately. Only the top
    // takes its contrast from the colours painted there.
    final backdrop = localPosition.dy < bounds.center.dy
        ? _backdropAt(localPosition)
        : ground;
    final luminance = backdrop.computeLuminance() + 0.05;
    // Compare the contrast ratios against black and white.
    final brightness = luminance / 0.05 > 1.05 / luminance
        ? Brightness.light
        : Brightness.dark;
    final style = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: brightness,
      statusBarIconBrightness: _opposite(brightness),
      systemNavigationBarColor: ground,
      systemNavigationBarIconBrightness: navigationIcons,
    );
    result.add(
      AnnotationEntry<S>(
        annotation: style as S,
        localPosition: localPosition - bounds.topLeft,
      ),
    );
    return absorbed;
  }

  Color _backdropAt(Offset position) {
    var backdrop = Colors.transparent;
    final layers = findAllAnnotations<({Color statusBarGround})>(position);
    for (final layer in layers.annotations) {
      backdrop = Color.alphaBlend(backdrop, layer.statusBarGround);
      if (backdrop.a == 1) return backdrop;
    }
    return Color.alphaBlend(backdrop, ground);
  }
}

/// The page's ground under the whole screen, bars and all, and [child]
/// between the system bars and clear of the camera's cutout. Unlike a
/// SafeArea, it leaves the bars' room in what the widgets under it know of
/// the screen, for a menu's sheet, which spans the screen over it, to keep
/// its menu out from under the bars. On a desktop the bars take no room.
class BetweenBars extends StatelessWidget {
  const BetweenBars({super.key, this.ground, required this.child});

  /// The ground it lays under the bars, the page's unless given, as Scan's
  /// camera's dark (A315).
  final Color? ground;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = ground ?? Palette.of(context).page;
    return StatusBarGround(
      color: color,
      child: ColoredBox(
        color: color,
        child: Padding(padding: MediaQuery.paddingOf(context), child: child),
      ),
    );
  }
}

/// The status-bar action for a scroll view whose loaded top is different
/// from its scroll extent, such as a chat with more history above it.
class StatusBarScroll extends InheritedWidget {
  const StatusBarScroll({super.key, required this.toTop, required super.child});

  final VoidCallback toTop;

  static VoidCallback? actionOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StatusBarScroll>()?.toTop;

  @override
  bool updateShouldNotify(StatusBarScroll oldWidget) => false;
}
