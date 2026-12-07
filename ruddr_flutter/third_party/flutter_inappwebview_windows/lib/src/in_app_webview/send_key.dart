import 'dart:async';

import 'package:flutter/services.dart';

import 'frames.dart';

// Ruddr (L355): Ctrl+Enter, read from WebView2's own key event. See FORK.md.

/// Ctrl+Enter in a view, as its host reads it from WebView2's own key event,
/// which no page's script can raise: the app's while the app says the view
/// takes it ([take]), the page never seeing it; the page's own otherwise.
abstract final class WebViewSendKey {
  static final _pressed = StreamController<Object?>.broadcast(sync: true);

  /// One event for each press of Ctrl+Enter in the view [view] names, as its
  /// controller's `getViewId()` gives it, while it takes the key.
  static Stream<void> of(Object? view) =>
      _pressed.stream.where((pressed) => pressed == view);

  /// Has the view [view] names take Ctrl+Enter from its page, or leave it
  /// to the page: nothing for a view not made yet.
  static Future<void> take(Object? view, bool takes) async {
    final texture = WebViewFrames.internalTextureOf(view);
    if (texture == null) return;
    await MethodChannel(
      'com.pichillilorenzo/custom_platform_view_$texture',
    ).invokeMethod<void>('setTakesSendKey', takes);
  }

  /// Ctrl+Enter was pressed in [texture]'s view, which takes it.
  static void internalPressed(int texture) =>
      _pressed.add(WebViewFrames.internalViewOf(texture));
}
