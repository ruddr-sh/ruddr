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

/// What ✕ does to Windows' and Linux's window, which Ruddr goes on without
/// (platform.md, *With its window closed*). The app's runner does it, as the
/// system asks it to close the window, so that a start of Ruddr that comes
/// just then finds it closed or on its way to end, never between the two
/// (`windows/runner/closed_window.h`).
class ClosedWindow {
  const ClosedWindow();

  /// The system's, where Ruddr has a place by the clock to wait in: none on a
  /// Mac, whose red light leaves it in the Dock.
  static ClosedWindow? here() => switch (defaultTargetPlatform) {
    TargetPlatform.windows || TargetPlatform.linux => const ClosedWindow(),
    _ => null,
  };

  /// The channel into the runner: `goesOn`, `drawn`, `open` and `closed`; and
  /// from it `closed`, with whether it is ([hear]).
  static const channel = MethodChannel('ruddr/closed');

  /// Whether the window is closed now, as the system has it.
  Future<bool> closed() async =>
      await channel.invokeMethod<bool>('closed') ?? false;

  /// Has [turned] told each time the system hides the window or shows it,
  /// whoever asked, whether it's closed from then on; null for no more.
  ///
  /// window_manager's `show` can't serve: Windows sends what it goes by for
  /// neither a closed window that opens maximized, nor one that opens restored
  /// from minimized (A664).
  void hear(ValueChanged<bool>? turned) => channel.setMethodCallHandler(
    turned == null
        ? null
        : (call) async {
            if (call.method == 'closed') turned(call.arguments as bool);
          },
  );

  /// Whether closing the window from now on hides it, and Ruddr goes on; or
  /// ends Ruddr, as until the first of these.
  Future<void> goesOn(bool goesOn) =>
      channel.invokeMethod<void>('goesOn', goesOn);

  /// Tells the runner that a Ruddr started closed has drawn its first frame,
  /// and whether it opens [maximized]: whether you opened it meanwhile, so
  /// that it shows now.
  Future<bool> drawn({required bool maximized}) async =>
      await channel.invokeMethod<bool>('drawn', maximized) ?? false;

  /// Opens the closed window in front, as the next start of Ruddr has it.
  Future<void> open() => channel.invokeMethod<void>('open');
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
