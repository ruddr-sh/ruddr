import 'package:flutter/services.dart';

import 'frames.dart';

// Ruddr (A815): the keys a page has go back to the app. See FORK.md.

/// The keys a view's page has, as the app takes them back while the view is
/// still awake.
abstract final class WebViewKeys {
  /// Has Flutter's view take the keys from the view [view] names, as its
  /// controller's `getViewId()` gives it, where its page has them: nothing for a
  /// view not made yet.
  static Future<void> leave(Object? view) async {
    final texture = WebViewFrames.internalTextureOf(view);
    if (texture == null) return;
    await MethodChannel(
      'com.pichillilorenzo/custom_platform_view_$texture',
    ).invokeMethod<void>('leaveKeys');
  }
}
