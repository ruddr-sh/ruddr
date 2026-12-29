import 'dart:async';
import 'dart:io' show File;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mac_window.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';
import 'package:ruddr_flutter/src/shell/window_system.dart';

import '../shell/window_frame_test.dart'
    show reportWindow, screenChannel, windowChannel;

/// One of the system's screens, by its [name]: where it stands among them, as
/// the system counts, and its scale, with a taskbar 48 of the app's own pixels
/// tall along its top.
class SystemScreen {
  const SystemScreen(this.name, this.bounds, {this.scale = 1});

  final String name;
  final Rect bounds;
  final double scale;

  Rect get work => Rect.fromLTRB(
    bounds.left,
    bounds.top + 48 * scale,
    bounds.right,
    bounds.bottom,
  );

  /// The room a window has on it, as Windows' runner says: past its left, its
  /// right and its bottom, for the edge Windows draws nothing of.
  Rect get room => Rect.fromLTRB(
    work.left - 8 * scale,
    work.top,
    work.right + 8 * scale,
    work.bottom + 8 * scale,
  );

  /// What Windows' window keeps of it; nothing anywhere else.
  ScreenMark? get mark => _onWindows
      ? ScreenMark(name, corner: bounds.topLeft, scale: scale)
      : null;
}

/// Whether the test's desktop is Windows, which counts in real pixels, and
/// whose screens each have a scale of their own.
bool get _onWindows => defaultTargetPlatform == TargetPlatform.windows;

/// The desktop's window as the system has it, as window_manager, or Windows'
/// runner, is told.
class SystemWindow {
  SystemWindow({
    this.screens = const [
      SystemScreen('main', Rect.fromLTWH(0, 0, 1920, 1080)),
    ],
    this.lowersAsItShows = 0,
  });

  /// Its screens, the main one first.
  final List<SystemScreen> screens;

  /// How much lower the system puts it as it shows it.
  final double lowersAsItShows;

  /// Where it stands, as the system counts: where the runner makes it, until
  /// Ruddr places it.
  Rect bounds = const Rect.fromLTWH(0, 0, 800, 600);

  /// Where it restores to, while it's maximized.
  Rect? restores;

  bool fullScreen = false;

  /// Whether it's hidden: as the runner makes it, until Ruddr shows it.
  bool hidden = true;

  /// Whether Ruddr said it goes on once this closes (ClosedWindow).
  bool goesOn = false;

  /// Whether Ruddr ended as it closed.
  bool ended = false;

  /// Whether you opened Ruddr before it was drawn, started closed.
  bool openedEarly = false;

  /// Whether it opens maximized, once a Ruddr started closed shows it.
  bool _opensMaximized = false;

  bool get maximized => restores != null;

  /// The screen it stands on: the one that holds the most of it.
  SystemScreen get screen => screens.reduce(
    (most, each) => _partOn(each) > _partOn(most) ? each : most,
  );

  double _partOn(SystemScreen screen) {
    final on = bounds.intersect(screen.bounds);
    return on.width <= 0 || on.height <= 0 ? 0 : on.width * on.height;
  }

  /// Maximizes it on the screen it stands on.
  void maximize() {
    restores ??= bounds;
    bounds = screen.work;
  }

  /// Restores it where it stood.
  void restore() {
    bounds = restores ?? bounds;
    restores = null;
  }

  /// Answers window_manager as this window, screen_retriever as its screens,
  /// a Mac's lights reaching where they do, and Windows' own runner, until
  /// the test ends.
  void answers(WidgetTester tester) {
    _tester = tester;
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(ClosedWindow.channel, _answerClosed)
      ..setMockMethodCallHandler(windowChannel, _answer)
      ..setMockMethodCallHandler(screenChannel, _answerScreens)
      ..setMockMethodCallHandler(WindowsWindow.channel, _answerRunner)
      ..setMockMethodCallHandler(MacWindow.channel, (_) async => 72.0);
    addTearDown(
      () => messenger
        ..setMockMethodCallHandler(ClosedWindow.channel, null)
        ..setMockMethodCallHandler(windowChannel, null)
        ..setMockMethodCallHandler(screenChannel, null)
        ..setMockMethodCallHandler(WindowsWindow.channel, null)
        ..setMockMethodCallHandler(MacWindow.channel, null),
    );
  }

  late WidgetTester _tester;

  /// Whether it's minimized, or was as it closed.
  bool minimized = false;

  /// Hides it or shows it, which Ruddr's own runner tells however it comes to
  /// that. window_manager tells it too, but where Windows shows a closed one
  /// maximized, or [restores] it from minimized: Windows sends it nothing to
  /// go by then.
  void _hides(bool hide, {bool restores = false}) {
    if (hidden == hide) return;
    hidden = hide;
    if (!restores) unawaited(reportWindow(_tester, hide ? 'hide' : 'show'));
    unawaited(
      _tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        ClosedWindow.channel.name,
        ClosedWindow.channel.codec.encodeMethodCall(MethodCall('closed', hide)),
        (_) {},
      ),
    );
  }

  /// You close it from the taskbar.
  void closeFromTaskbar() => _closes();

  /// Windows' and Linux's runner hides one Ruddr goes on without.
  void _closes() => goesOn && !hidden ? _hides(true) : ended = true;

  /// The app's own runner, on Windows and on Linux.
  Future<Object?> _answerClosed(MethodCall call) async {
    switch (call.method) {
      case 'goesOn':
        goesOn = call.arguments as bool;
      case 'drawn':
        if (openedEarly) return true;
        _opensMaximized = call.arguments as bool;
        return false;
      case 'closed':
        return hidden;
      case 'open':
        final restores = _onWindows && (_opensMaximized || minimized);
        if (_opensMaximized) maximize();
        _opensMaximized = false;
        minimized = false;
        _hides(false, restores: restores);
    }
    return null;
  }

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      // window_manager counts Windows' places by the scale of the screen the
      // window is on, so there they go by the runner alone (A548).
      case 'setBounds' || 'getBounds' when _onWindows:
        throw StateError('${call.method} through window_manager, on Windows');
      case 'setBounds':
        final asked = (call.arguments as Map).cast<String, Object?>();
        bounds = Rect.fromLTWH(
          asked['x']! as double,
          asked['y']! as double,
          asked['width']! as double,
          asked['height']! as double,
        );
        return null;
      case 'getBounds':
        return {
          'x': bounds.left,
          'y': bounds.top,
          'width': bounds.width,
          'height': bounds.height,
        };
      case 'show':
        bounds = bounds.translate(0, lowersAsItShows);
        _hides(false);
        return true;
      case 'close':
        _closes();
        return true;
      case 'isMinimized':
        return minimized;
      case 'maximize':
        maximize();
        return true;
      case 'isMaximized':
        return maximized;
      case 'isFullScreen':
        return fullScreen;
      default:
        return false;
    }
  }

  /// screen_retriever, on a Mac and on Linux.
  Future<Object?> _answerScreens(MethodCall call) async {
    Map<String, Object> of(SystemScreen screen) => {
      'id': screen.name,
      'name': screen.name,
      'size': {'width': screen.bounds.width, 'height': screen.bounds.height},
      'visiblePosition': {'dx': screen.work.left, 'dy': screen.work.top},
      'visibleSize': {'width': screen.work.width, 'height': screen.work.height},
      'scaleFactor': screen.scale,
    };
    return switch (call.method) {
      'getAllDisplays' => {
        'displays': [for (final screen in screens) of(screen)],
      },
      'getPrimaryDisplay' => of(screens.first),
      _ => null,
    };
  }

  /// Windows' runner, which counts in Windows' own pixels.
  Future<Object?> _answerRunner(MethodCall call) async {
    List<int> edges(Rect rect) => [
      for (final edge in [rect.left, rect.top, rect.right, rect.bottom])
        edge.toInt(),
    ];
    Map<String, Object> of(SystemScreen screen) => {
      'id': screen.name,
      'x': screen.bounds.left.toInt(),
      'y': screen.bounds.top.toInt(),
      'scale': screen.scale,
    };
    switch (call.method) {
      case 'screens':
        return [
          for (final screen in screens)
            {
              ...of(screen),
              'room': edges(screen.room),
              'primary': screen == screens.first,
            },
        ];
      case 'put':
        final [left, top, right, bottom] = (call.arguments as List).cast<int>();
        bounds = Rect.fromLTRB(
          left.toDouble(),
          top.toDouble(),
          right.toDouble(),
          bottom.toDouble(),
        );
        return null;
      case 'stands':
        return {'place': edges(restores ?? bounds), 'screen': of(screen)};
      default:
        return null;
    }
  }
}

/// A place file that holds [kept], then each place written, in order.
class KeptPlaces extends PlaceFile {
  KeptPlaces(this.kept) : super(File('window.json'));

  final WindowPlace? kept;
  final written = <WindowPlace>[];

  @override
  Future<WindowPlace?> read() async => written.lastOrNull ?? kept;

  @override
  Future<void> write(WindowPlace place) async => written.add(place);
}

/// Opens Ruddr's window, which the system has as [window], where [places]
/// has it left, and lets it rest.
Future<DesktopFrame> openWindow(
  WidgetTester tester,
  SystemWindow window,
  KeptPlaces places,
) async {
  window.answers(tester);
  addTearDown(tester.view.reset);
  final frame = await DesktopFrame.start(places: places);
  addTearDown(frame.dispose);
  await tester.pumpWidget(const SizedBox());
  await frame.show();
  await tester.pump(const Duration(seconds: 1));
  return frame;
}
