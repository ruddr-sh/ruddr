import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

/// The desktop window around the app: what its title bar asks of it.
abstract interface class WindowFrame {
  /// Moves the window with the pointer that pressed the title bar.
  void startDragging();

  void minimize();

  /// Maximizes the window, or restores it once maximized.
  Future<void> toggleMaximized();

  void close();
}

/// The window frame, which `main` sets on a desktop. A phone has none, so the
/// app draws no title bar there.
final windowFrameProvider = Provider<WindowFrame?>((ref) => null);

/// The window as window_manager drives it, with the system's title bar
/// hidden so the app draws its own.
class DesktopFrame implements WindowFrame {
  DesktopFrame._();

  /// Hides the system's title bar before the app's first frame.
  static Future<DesktopFrame> start() async {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      const WindowOptions(
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: false,
      ),
    );
    return DesktopFrame._();
  }

  @override
  void startDragging() => windowManager.startDragging();

  @override
  void minimize() => windowManager.minimize();

  /// The toggle in flight. The next one waits for it, so each reads what the
  /// last one left: two quick toggles maximize, then restore.
  Future<void> _toggling = Future.value();

  @override
  Future<void> toggleMaximized() {
    final toggle = _toggling.then((_) async {
      if (await windowManager.isMaximized()) {
        await windowManager.unmaximize();
      } else {
        await windowManager.maximize();
      }
    });
    _toggling = toggle.then((_) {}, onError: (Object _) {});
    return toggle;
  }

  @override
  void close() => windowManager.close();
}
