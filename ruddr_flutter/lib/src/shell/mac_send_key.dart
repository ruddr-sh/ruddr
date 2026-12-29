import 'dart:async';

import 'package:flutter/services.dart';

/// ⌘+Enter in a page's view on a Mac, as the app's own runner reads it from
/// the key itself (`macos/Runner/SendKeyMonitor.swift`; L356), which no
/// page's script can raise: the app's while the app says the view takes it
/// ([take]), the page never seeing it; the page's own otherwise. The web
/// view's plugin comes from pub and stays as it is, so the window reads the
/// key, as WebView2's host does on Windows (L355).
abstract final class MacSendKey {
  /// The app's first channel into its runner, named for its first use:
  /// `take` from the app, `pressed` from the runner, each naming its view as
  /// its controller's `getViewId()` gives it, the window's `theme`
  /// (`MacAppearance`; A374), the server's login item and the apps macOS
  /// runs (`MacApps`; A408), and whether macOS shows Ruddr's notifications
  /// (`MacNotifications`; A599).
  static const channel = MethodChannel('ruddr/send_key');

  static final _pressed = StreamController<String>.broadcast(sync: true);

  /// One event for each press of ⌘+Enter in the view [view] names, as its
  /// controller's `getViewId()` gives it, while it takes the key.
  static Stream<void> of(Object? view) {
    channel.setMethodCallHandler(_heard);
    return _pressed.stream.where((pressed) => pressed == '$view');
  }

  /// Has the view [view] names take ⌘+Enter from its page, or leave it to
  /// the page.
  static Future<void> take(Object? view, bool takes) =>
      channel.invokeMethod<void>('take', {'view': '$view', 'takes': takes});

  static Future<void> _heard(MethodCall call) async {
    if (call.method != 'pressed') return;
    final arguments = call.arguments;
    if (arguments is Map) _pressed.add('${arguments['view']}');
  }
}
