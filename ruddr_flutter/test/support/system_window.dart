import 'dart:io' show File;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mac_window.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';

import '../shell/window_frame_test.dart' show answerScreens, windowChannel;

/// The desktop's window as the system has it, as window_manager is told.
class SystemWindow {
  SystemWindow({this.scale = 1, this.lowersAsItShows = 0});

  /// Where it stands: where the runner makes it, until Ruddr places it.
  Rect bounds = const Rect.fromLTWH(0, 0, 800, 600);

  /// Its screen's scale. Windows puts a window at whole pixels of its
  /// screen, and window_manager cuts what's over off.
  final double scale;

  /// How much lower the system puts it as it shows it.
  final double lowersAsItShows;

  bool fullScreen = false;
  bool maximized = false;

  /// Answers window_manager as this window, a Mac's lights reaching where
  /// they do, and one screen of 1920 by 1080, until the test ends.
  void answers(WidgetTester tester) {
    final messenger = tester.binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(windowChannel, _answer)
      ..setMockMethodCallHandler(MacWindow.channel, (_) async => 72.0);
    addTearDown(
      () => messenger
        ..setMockMethodCallHandler(windowChannel, null)
        ..setMockMethodCallHandler(MacWindow.channel, null),
    );
    answerScreens(tester);
  }

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'setBounds':
        final asked = call.arguments as Map;
        double at(String side) =>
            ((asked[side]! as double) * scale).truncate() / scale;
        bounds = Rect.fromLTWH(at('x'), at('y'), at('width'), at('height'));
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
        return true;
      case 'maximize':
        maximized = true;
        return true;
      case 'isMaximized':
        return maximized;
      case 'isFullScreen':
        return fullScreen;
      default:
        return false;
    }
  }
}

/// A place file that holds [kept], then each place written, in order.
class KeptPlaces extends PlaceFile {
  KeptPlaces(this.kept) : super(File('window.json'));

  final WindowPlace? kept;
  final written = <WindowPlace>[];

  @override
  Future<WindowPlace?> read() async => kept;

  @override
  Future<void> write(WindowPlace place) async => written.add(place);
}
