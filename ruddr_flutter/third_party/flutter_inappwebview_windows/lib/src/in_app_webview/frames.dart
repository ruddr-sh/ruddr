import 'dart:async';

// Ruddr (L177): each frame of a page as it lands. See FORK.md.

/// The frames WebView2 hands each view, as they land, so that what the app
/// draws beside a page can move with the frame that shows the page, not
/// ahead of it.
abstract final class WebViewFrames {
  static final _shown = StreamController<Object?>.broadcast(sync: true);
  static final _views = <int, Object?>{};

  /// One event for each frame of the view [view] names, as its
  /// controller's `getViewId()` gives it, as the frame lands.
  static Stream<void> of(Object? view) =>
      _shown.stream.where((shown) => shown == view);

  /// The view whose texture is [texture] is [view] (its widget's).
  static void internalName(int texture, Object? view) => _views[texture] = view;

  /// The view of [texture] went.
  static void internalForget(int texture) => _views.remove(texture);

  /// A frame of [texture]'s view landed.
  static void internalShown(int texture) =>
      _shown.add(_views[texture] ?? texture);
}
