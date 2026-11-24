import 'package:flutter/widgets.dart';

// How often a view builds while something moves in it (A133): what the
// review's speed page measured as frames spent building, counted through
// Flutter's own hook for each widget it builds.

/// How many times a widget of type [T] built while [during] ran: each
/// build of one, its first or a later one, as Flutter's debug hook for
/// every widget built tells it.
Future<int> buildsOf<T extends Widget>(Future<void> Function() during) async {
  var builds = 0;
  final was = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    if (element.widget is T) builds++;
    was?.call(element, builtOnce);
  };
  try {
    await during();
  } finally {
    debugOnRebuildDirtyWidget = was;
  }
  return builds;
}
