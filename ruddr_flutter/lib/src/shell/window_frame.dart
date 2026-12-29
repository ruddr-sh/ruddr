import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

import 'mac_window.dart';
import 'side_widths.dart';
import 'window_place.dart';
import 'window_system.dart';

/// The desktop window around the app: what its title bar asks of it.
abstract interface class WindowFrame {
  /// Moves the window with the pointer that pressed the title bar.
  void startDragging();

  void minimize();

  /// Maximizes the window, or restores it once maximized.
  Future<void> toggleMaximized();

  /// What a double click on an empty part of a head does: maximizes the
  /// window, or restores it; on a Mac, what its setting says.
  Future<void> doubleClickHead();

  /// How far from the window's left edge the system's own buttons reach, a
  /// Mac's three lights, in the window's own pixels, as macOS brings them
  /// and, in full screen, takes them away: 0 then. Null on Windows and
  /// Linux, where the app draws the window's buttons.
  ValueListenable<double>? get lights;

  /// Whether the window is maximized, as it changes, which Maximize's tip
  /// tells.
  ValueListenable<bool> get maximized;

  /// Whether the window has the keyboard's focus, as it changes: in front,
  /// for the calls, while the PC is in use (calls.md, *A42's answers*).
  ValueListenable<bool> get focused;

  /// Brings the window in front, restored when it was minimized, as a
  /// notification's Open does.
  Future<void> bringForward();

  /// Closes the window, as ✕ does: Ruddr goes on where it [goesOn], and ends
  /// where it doesn't.
  void close();

  /// Ends Ruddr, its window open or [closed].
  void quit();

  /// Whether Ruddr goes on once its window is closed (platform.md, *With its
  /// window closed*).
  set goesOn(bool goesOn);

  /// Whether its window is closed and Ruddr goes on, as it changes: never on
  /// a Mac, whose Dock keeps it.
  ValueListenable<bool> get closed;

  /// Whether it's [closed] at this moment, read from the system as it's asked.
  Future<bool> closedNow();

  /// The widths the rail and the side panel were left at, as the window
  /// opened: kept between starts on this machine, and the drawn ones until
  /// a drag sets them (shell.md, *One side panel*).
  SideWidths get sideWidths;

  /// Keeps [widths] for the window's next start.
  void keepSideWidths(SideWidths widths);

  /// Whether it keeps where the window stands and the widths it's given,
  /// for the next start: always, but while the demo shows in the window,
  /// which keeps nothing of it (A402; phone.md, *A demo*).
  abstract bool keeps;
}

/// The window frame, which `main` sets on a desktop. A phone has none, so the
/// app draws no title bar there.
final windowFrameProvider = Provider<WindowFrame?>((ref) => null);

/// The window as window_manager drives it, with the system's title bar
/// hidden so the app draws its own, but for a Mac's lights, which stay
/// macOS's ([MacWindow]). It opens where it was left, kept in
/// [PlaceFile] as it moves, resizes, maximizes and restores, whatever moved
/// or resized it, inside its screen's work area ([placeOf]), and with the
/// rail and the side panel as wide as they were left, kept in
/// [SideWidthsFile]. On Windows and on Linux, Ruddr goes on once it's closed,
/// where it [goesOn].
class DesktopFrame
    with WindowListener, WidgetsBindingObserver
    implements WindowFrame {
  DesktopFrame._(
    this._system,
    this._places,
    this._place,
    this._widths,
    this.sideWidths,
    this._mac,
    this._window,
  ) : _maximized = ValueNotifier(_place.maximized);

  /// The screens, and the window's place on them.
  final WindowSystem _system;

  /// A Mac's window, on a Mac alone.
  final MacWindow? _mac;

  /// What closing the window does, anywhere but on a Mac.
  final ClosedWindow? _window;

  @override
  ValueListenable<double>? get lights => _mac?.lights;

  final PlaceFile? _places;

  @override
  bool keeps = true;

  /// Where the window was asked to open, then where it stands, as last kept.
  WindowPlace _place;

  /// Where the system last had the window: first as it came to rest once
  /// shown, and null until then. That isn't always where it was asked to
  /// open, as a system can put it lower to clear its bar, so only a window
  /// that has left it since was moved, and is kept anew. Under a maximized
  /// window, it's where that one restores to, as Windows tells; elsewhere,
  /// where it last stood, or was asked to restore to.
  WindowPlace? _stands;

  /// Whether the window has shown: until then it's being put in place, or
  /// waits closed where the last one was ([startClosed]), and keeps nothing.
  bool _shown = false;

  final SideWidthsFile? _widths;

  @override
  final SideWidths sideWidths;

  /// Hides the system's title bar, its buttons too but on a Mac, puts the
  /// window where it opens, kept in [places], and reads the rail's and the
  /// panel's widths kept in [widths], before the app's first frame. The
  /// window stays hidden until [show].
  static Future<DesktopFrame> start({
    PlaceFile? places,
    SideWidthsFile? widths,
  }) async {
    await windowManager.ensureInitialized();
    final onMac = defaultTargetPlatform == TargetPlatform.macOS;
    await windowManager.waitUntilReadyToShow(
      WindowOptions(
        titleBarStyle: TitleBarStyle.hidden,
        windowButtonVisibility: onMac,
      ),
    );
    final mac = onMac ? await MacWindow.start() : null;
    final system = WindowSystem.here();
    final place = await _open(system, places);
    final frame = DesktopFrame._(
      system,
      places,
      place ?? _unplaced,
      widths,
      await _keptWidths(widths),
      mac,
      ClosedWindow.here(),
    );
    windowManager.addListener(frame);
    frame._window?.hear(frame._turned);
    WidgetsBinding.instance.addObserver(frame);
    return frame;
  }

  /// Stops hearing the window, as a test's ends: the app's own frame lasts
  /// as long as the app.
  void dispose() {
    _resting?.cancel();
    windowManager.removeListener(this);
    _window?.hear(null);
    WidgetsBinding.instance.removeObserver(this);
  }

  /// The widths kept in [widths], or the drawn ones while none can be read.
  static Future<SideWidths> _keptWidths(SideWidthsFile? widths) async {
    try {
      return await widths?.read() ?? const SideWidths();
    } catch (error, stack) {
      _report(error, stack, "while reading the rail's and the panel's widths");
      return const SideWidths();
    }
  }

  /// What a window that couldn't be placed keeps until it moves: nothing
  /// it would open with.
  static const _unplaced = WindowPlace(Rect.zero);

  /// Puts the window where it opens, inside its screen's work area, and
  /// returns where; null when the screens can't be read, as the runner
  /// placed it then.
  static Future<WindowPlace?> _open(
    WindowSystem system,
    PlaceFile? places,
  ) async {
    try {
      final kept = await places?.read();
      final (:all, :primary) = await system.screens();
      final place = placeOf(kept, screens: all, primary: primary);
      await system.put(place.bounds);
      return place;
    } catch (error, stack) {
      _report(error, stack, 'while placing the window');
      return null;
    }
  }

  /// Shows the window, maximized when it was left so: the runner leaves it
  /// hidden for the app to show once its first frame is drawn, where it
  /// opens.
  Future<void> show() async {
    if (_place.maximized) await windowManager.maximize();
    await windowManager.show();
    // Windows shows a window the first time as what started the app asks,
    // as a shortcut's Run does, whatever the app asked.
    if (_place.maximized && !await windowManager.isMaximized()) {
      await windowManager.maximize();
    }
    _shown = true;
    _keepAtRest();
    _focused.value = await windowManager.isFocused();
  }

  /// Leaves the window closed, as the Ruddr this one takes the place of was,
  /// once its first frame is drawn; or shows it, where you opened it meanwhile.
  Future<void> startClosed() async {
    final opened = await _window?.drawn(maximized: _place.maximized) ?? true;
    if (opened) return show();
    _closed.value = true;
  }

  final _closed = ValueNotifier(false);

  @override
  ValueListenable<bool> get closed => _closed;

  @override
  Future<bool> closedNow() async {
    try {
      return await _window?.closed() ?? false;
    } catch (error, stack) {
      _report(error, stack, 'while asking whether the window is closed');
      return false;
    }
  }

  /// Whatever hides it or shows it again, as the runner tells it: ✕, the next
  /// start of Ruddr, which asks the runner, or [bringForward].
  void _turned(bool closed) {
    if (!_shown && !_closed.value) return;
    if (closed) {
      if (_resting?.isActive ?? false) _keep();
      _resting?.cancel();
      _focused.value = false;
      _closed.value = true;
    } else {
      _closed.value = false;
      if (_shown) return;
      _shown = true;
      _keepAtRest();
    }
  }

  var _quits = false;

  @override
  set goesOn(bool goesOn) {
    if (!_quits) unawaited(_goesOn(goesOn));
  }

  Future<void> _goesOn(bool goesOn) async {
    try {
      await _window?.goesOn(goesOn);
    } catch (error, stack) {
      _report(error, stack, 'while saying whether Ruddr goes on closed');
    }
  }

  @override
  void quit() {
    if (_quits) return;
    _quits = true;
    unawaited(_goesOn(false).then((_) => windowManager.close()));
  }

  @override
  void onWindowMoved() => _keep();

  @override
  void onWindowResized() => _keep();

  // Those two tell the end of your drag, on Windows and on a Mac alone. The
  // window's view tells every size it takes, on every system, whoever gave
  // it, a window tool, the system's own tiling or a drag (A540); and Linux
  // tells each step of a move.
  @override
  void didChangeMetrics() => _keepAtRest();

  @override
  void onWindowMove() => _keepAtRest();

  @override
  void onWindowLeaveFullScreen() => _keepAtRest();

  /// Keeps the place once the window has stood still for [_rest].
  void _keepAtRest() {
    if (_places == null || !keeps || _closed.value) return;
    _resting?.cancel();
    _resting = Timer(_rest, _keep);
  }

  Timer? _resting;

  /// How long after its last step a window that moves or changes its size
  /// is taken to have stopped.
  static const _rest = Duration(milliseconds: 300);

  // One moved with no word of it, as Windows' keys put it on another screen
  // at the same size, or quit as it moved, is kept as the app ends.
  @override
  Future<AppExitResponse> didRequestAppExit() async {
    _resting?.cancel();
    _keep();
    await _keeping;
    return AppExitResponse.exit;
  }

  // A maximized window that was minimized and comes back maximizes again,
  // and one that wasn't restores: maximized changes with these two alone.
  @override
  void onWindowMaximize() {
    _maximized.value = true;
    _keep();
  }

  @override
  void onWindowUnmaximize() {
    _maximized.value = false;
    _keep();
  }

  @override
  void onWindowRestore() => _keep();

  @override
  void onWindowFocus() => _focused.value = true;

  @override
  void onWindowBlur() => _focused.value = false;

  /// Whether the window has the focus: until it reports a change, as
  /// window_manager reads it once it shows.
  final _focused = ValueNotifier(false);

  @override
  ValueListenable<bool> get focused => _focused;

  // Windows gives the foreground to the app a notification's click
  // activates; without that, the window's button flashes in the taskbar.
  @override
  Future<void> bringForward() async {
    try {
      if (_closed.value) return await _window!.open();
      if (await windowManager.isMinimized()) await windowManager.restore();
      await windowManager.show();
      await windowManager.focus();
    } catch (error, stack) {
      _report(error, stack, 'while bringing the window forward');
    }
  }

  /// The place being kept. The next one waits for it, so each reads the
  /// window as the last one left it, and the file holds the last.
  Future<void> _keeping = Future.value();

  /// Keeps where the window stands now, unless it is minimized or in full
  /// screen, which it comes back from as it stood, or the demo shows in it
  /// ([keeps]): while it is maximized, the bounds it restores to
  /// ([_stands]). One that still stands where it opened keeps the place it was
  /// left at, such as on another screen that is away.
  void _keep() {
    final places = _places;
    if (places == null || !keeps || !_shown) return;
    _keeping = _keeping.then((_) async {
      try {
        if (await windowManager.isMinimized() ||
            await windowManager.isFullScreen()) {
          return;
        }
        final maximized = await windowManager.isMaximized();
        final stood = _stands;
        final stands =
            await _system.stands(maximized: maximized) ?? stood ?? _place;
        _stands = stands;
        final moved = stood != null && !stands.standsAs(stood);
        final place = (moved ? stands : _place).as(maximized: maximized);
        if (place == _place) return;
        _place = place;
        await places.write(place);
      } catch (error, stack) {
        _report(error, stack, "while keeping the window's place");
      }
    });
  }

  /// The widths being kept. The next waits for them, so the file holds the
  /// last.
  Future<void> _keepingWidths = Future.value();

  @override
  void keepSideWidths(SideWidths widths) {
    final file = _widths;
    if (file == null || !keeps) return;
    _keepingWidths = _keepingWidths.then((_) async {
      try {
        await file.write(widths);
      } catch (error, stack) {
        _report(
          error,
          stack,
          "while keeping the rail's and the panel's widths",
        );
      }
    });
  }

  static void _report(Object error, StackTrace stack, String doing) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription(doing),
      ),
    );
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
  Future<void> doubleClickHead() => switch (_mac) {
    final mac? => mac.doubleClick(),
    null => toggleMaximized(),
  };

  /// Whether it opened maximized, then as window_manager reports it
  /// maximizing and restoring.
  final ValueNotifier<bool> _maximized;

  @override
  ValueListenable<bool> get maximized => _maximized;

  @override
  void close() => windowManager.close();
}
