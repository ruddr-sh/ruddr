import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A Mac's window as the app's own runner dresses it
/// (`macos/Runner/WindowHead.swift`; platform.md, *A Mac's window*): with
/// macOS's own lights where macOS puts them in a window with a unified
/// toolbar, over the head at the window's top left.
class MacWindow {
  MacWindow._();

  /// The window's channel into its runner: `lights`, which asks how far they
  /// reach, and which the runner tells as macOS takes them away and brings
  /// them back; and `doubleClick`.
  static const channel = MethodChannel('ruddr/window');

  /// The window once the runner has said how far its lights reach.
  static Future<MacWindow> start() async {
    final window = MacWindow._();
    channel.setMethodCallHandler(window._heard);
    window._lights.value = await channel.invokeMethod<double>('lights') ?? 0;
    return window;
  }

  final _lights = ValueNotifier(0.0);

  /// How far from the window's left edge the lights reach, in the window's
  /// own pixels, as AppKit placed them; 0 in full screen, where macOS keeps
  /// them with its menu bar.
  ValueListenable<double> get lights => _lights;

  /// Has AppKit do what a double click on a title bar does on this Mac, as
  /// its Desktop & Dock settings say: Fill, Zoom, Minimize or nothing.
  Future<void> doubleClick() => channel.invokeMethod<void>('doubleClick');

  Future<void> _heard(MethodCall call) async {
    if (call.method == 'lights') _lights.value = call.arguments as double;
  }
}
