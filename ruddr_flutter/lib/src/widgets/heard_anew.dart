import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// Has everything on the screen say anew what it is as a screen reader
/// starts, for as long as what calls it stands: the app's root (A629).
///
/// Flutter keeps what a render object says of itself from the moment it's
/// attached. While no reader listens it takes in no change of it
/// ([RenderObject.markNeedsSemanticsUpdate]), and it lets nothing go as one
/// starts, so each name would be heard as it was when it first showed. It
/// still does so in 3.50.4.
void useHeardAnew() => useEffect(() {
  final binding = WidgetsBinding.instance;
  void started() {
    if (!binding.semanticsEnabled) return;
    for (final view in binding.renderViews) {
      view.clearSemantics();
    }
  }

  binding.addSemanticsEnabledListener(started);
  return () => binding.removeSemanticsEnabledListener(started);
}, const []);
