import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:screen_retriever/screen_retriever.dart';
import 'package:window_manager/window_manager.dart';

import 'window_place.dart';

/// The desktop's screens and the window's place on them, as the system
/// counts them ([DesktopScreen]).
abstract interface class WindowSystem {
  /// The system the app runs on.
  static WindowSystem here() => defaultTargetPlatform == TargetPlatform.windows
      ? const WindowsWindow()
      : const _PluginsWindow();

  /// Every screen, and the primary one.
  Future<({List<DesktopScreen> all, DesktopScreen primary})> screens();

  /// Stands the window at [bounds], not maximized.
  Future<void> put(Rect bounds);

  /// Where the window stands, or, while it is [maximized], where it restores
  /// to: null then for a system that doesn't tell.
  Future<WindowPlace?> stands({required bool maximized});
}

/// A Mac's and Linux's window, whose systems count in the app's own pixels
/// over all their screens, as window_manager and screen_retriever do.
class _PluginsWindow implements WindowSystem {
  const _PluginsWindow();

  @override
  Future<({List<DesktopScreen> all, DesktopScreen primary})> screens() async {
    final all = await screenRetriever.getAllDisplays();
    final primary = await screenRetriever.getPrimaryDisplay();
    return (
      all: [for (final screen in all) _screen(screen)],
      primary: _screen(primary),
    );
  }

  static DesktopScreen _screen(Display screen) => DesktopScreen(
    (screen.visiblePosition ?? Offset.zero) &
        (screen.visibleSize ?? screen.size),
  );

  @override
  Future<void> put(Rect bounds) => windowManager.setBounds(bounds);

  @override
  Future<WindowPlace?> stands({required bool maximized}) async =>
      maximized ? null : WindowPlace(await windowManager.getBounds());
}

/// Windows' window, by the app's own runner
/// (`windows/runner/window_place.cpp`), which asks Windows in its own real
/// pixels. window_manager divides them by the scale of the screen the window
/// is on as it reads a place, and multiplies them by it as it gives one, so
/// one left on a screen at another scale than the one the window is made on
/// comes back elsewhere, at another size (A548).
class WindowsWindow implements WindowSystem {
  const WindowsWindow();

  /// The channel into the runner: `screens`, `put` and `stands`.
  static const channel = MethodChannel('ruddr/place');

  @override
  Future<({List<DesktopScreen> all, DesktopScreen primary})> screens() async {
    final all = [
      for (final screen in (await channel.invokeListMethod<Map>('screens'))!)
        (
          DesktopScreen(_rect(screen['room'] as List), mark: _mark(screen)),
          primary: screen['primary'] as bool,
        ),
    ];
    return (
      all: [for (final (screen, primary: _) in all) screen],
      primary: all.firstWhere((each) => each.primary).$1,
    );
  }

  @override
  Future<void> put(Rect bounds) => channel.invokeMethod<void>('put', [
    bounds.left.round(),
    bounds.top.round(),
    bounds.right.round(),
    bounds.bottom.round(),
  ]);

  @override
  Future<WindowPlace?> stands({required bool maximized}) async {
    final stands = (await channel.invokeMapMethod<String, Object?>('stands'))!;
    return WindowPlace(
      _rect(stands['place']! as List),
      screen: _mark(stands['screen']! as Map),
      maximized: maximized,
    );
  }

  /// A rectangle from its left, top, right and bottom.
  static Rect _rect(List edges) => Rect.fromLTRB(
    (edges[0] as int).toDouble(),
    (edges[1] as int).toDouble(),
    (edges[2] as int).toDouble(),
    (edges[3] as int).toDouble(),
  );

  static ScreenMark _mark(Map screen) => ScreenMark(
    screen['id'] as String,
    corner: Offset(
      (screen['x'] as int).toDouble(),
      (screen['y'] as int).toDouble(),
    ),
    scale: screen['scale'] as double,
  );
}
