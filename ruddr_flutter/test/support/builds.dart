import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';

// How often a view builds while something moves in it (A133): what the
// review's speed page measured as frames spent building, counted through
// Flutter's own hook for each widget it builds.

/// How many times a widget of type [T] built while [during] ran: each
/// build of one, its first or a later one, as Flutter's debug hook for
/// every widget built tells it.
Future<int> buildsOf<T extends Widget>(Future<void> Function() during) async =>
    (await builtOf<T>(during)).length;

/// Each widget of type [T] that built while [during] ran, as it stood as it
/// built, once a build (A181).
Future<List<T>> builtOf<T extends Widget>(
  Future<void> Function() during,
) async {
  final built = <T>[];
  final was = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    if (element.widget case final T widget) built.add(widget);
    was?.call(element, builtOnce);
  };
  try {
    await during();
  } finally {
    debugOnRebuildDirtyWidget = was;
  }
  return built;
}

/// How many times a widget built while [during] ran that is a [T] or
/// stands under one, out of sight too (A181).
Future<int> buildsUnder<T extends Widget>(
  Future<void> Function() during,
) async {
  var builds = 0;
  final was = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    var under = element.widget is T;
    if (!under) {
      element.visitAncestorElements(
        (ancestor) => !(under = ancestor.widget is T),
      );
    }
    if (under) builds++;
    was?.call(element, builtOnce);
  };
  try {
    await during();
  } finally {
    debugOnRebuildDirtyWidget = was;
  }
  return builds;
}

/// What the framework did under the one widget [finder] finds, itself
/// included, while [during] ran (A181): how many of its elements built,
/// how many elements it made anew there, and how many of its render
/// objects it laid out and painted, as Flutter's debug hooks for each tell
/// it. Out of sight counts too: a finder that skips nothing finds what's
/// kept there. What [finder] finds after counts as well, so that one made
/// anew in its place counts all it holds as made; one that finds nothing
/// after fails. A layout counts by the object laid out, never by its name
/// alone, which another object can share (L346).
typedef Work = ({int built, int made, int laidOut, int painted});

Future<Work> workUnder(Finder finder, Future<void> Function() during) async {
  final root = finder.evaluate().single;
  bool under(Element element) {
    if (element == root) return true;
    var found = false;
    element.visitAncestorElements((ancestor) {
      found = ancestor == root;
      return !found;
    });
    return found;
  }

  Set<Element> elements(Element root) {
    final all = <Element>{};
    void visit(Element element) {
      all.add(element);
      element.visitChildren(visit);
    }

    if (root.mounted) visit(root);
    return all;
  }

  final before = elements(root);
  final objects = {
    for (final element in before)
      if (element is RenderObjectElement) element.renderObject,
  };
  // Flutter names an object by its type and five hex digits of its hash,
  // so in a window of hundreds one beside the widget can share a name with
  // one under it: a layout's name says which of these it could be, and the
  // layout under way which one it is.
  final named = <String, List<RenderObject>>{};
  for (final object in objects) {
    (named[describeIdentity(object)] ??= []).add(object);
  }
  bool watched(String name, {required bool onItsOwn}) {
    final active = RenderObject.debugActiveLayout;
    return named[name]?.any(
          (object) => onItsOwn
              // A relayout boundary laying out on its own is the layout
              // under way as it says so.
              ? object == active
              // Any other is laid out by the layout under way, its parent
              // or, for one an overlay places, the box standing in for it.
              // ignore: invalid_use_of_protected_member
              : object.debugLayoutParent == active,
        ) ??
        false;
  }

  var built = 0;
  var laidOut = 0;
  var painted = 0;
  final wasBuild = debugOnRebuildDirtyWidget;
  final wasPaint = debugOnProfilePaint;
  final wasPrint = debugPrint;
  final wasLayouts = debugPrintLayouts;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    if (under(element)) built++;
    wasBuild?.call(element, builtOnce);
  };
  debugOnProfilePaint = (object) {
    if (objects.contains(object)) painted++;
    wasPaint?.call(object);
  };
  // Each layout says what it lays out, as `debugPrintLayouts` has it.
  debugPrintLayouts = true;
  debugPrint = (message, {wrapWidth}) {
    final laying = RegExp(r'^Laying out \(([^)]*)\) (\w+#[0-9a-f]{5})');
    if (laying.firstMatch(message ?? '') case final match?) {
      final onItsOwn = match.group(1) == 'without resize';
      if (watched(match.group(2)!, onItsOwn: onItsOwn)) laidOut++;
      return;
    }
    wasPrint(message, wrapWidth: wrapWidth);
  };
  try {
    await during();
  } finally {
    debugOnRebuildDirtyWidget = wasBuild;
    debugOnProfilePaint = wasPaint;
    debugPrint = wasPrint;
    debugPrintLayouts = wasLayouts;
  }
  final after = finder.evaluate();
  if (after.isEmpty) {
    throw TestFailure('$finder finds nothing after the action.');
  }
  final made = elements(after.single).difference(before).length;
  return (built: built, made: made, laidOut: laidOut, painted: painted);
}

/// How many times a widget of type [T] built again while [during] ran: a
/// build of one that had built before, but none's first (A178). It tells
/// them apart by the element, since Flutter marks an element built only
/// while it prints its builds.
Future<int> rebuildsOf<T extends Widget>(Future<void> Function() during) async {
  final built = <Element>{};
  void mounted(Element element) {
    if (element.widget is T) built.add(element);
    element.visitChildren(mounted);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(mounted);
  var builds = 0;
  final was = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    if (element.widget is T && !built.add(element)) builds++;
    was?.call(element, builtOnce);
  };
  try {
    await during();
  } finally {
    debugOnRebuildDirtyWidget = was;
  }
  return builds;
}

/// How many times a render object of type [T] painted while [during] ran,
/// as Flutter's paint profiling tells each one it paints (A178).
Future<int> paintsOf<T extends RenderObject>(
  Future<void> Function() during,
) async {
  var paints = 0;
  final was = debugOnProfilePaint;
  final profiling = debugProfilePaintsEnabled;
  debugProfilePaintsEnabled = true;
  debugOnProfilePaint = (object) {
    if (object is T) paints++;
    was?.call(object);
  };
  try {
    await during();
  } finally {
    debugOnProfilePaint = was;
    debugProfilePaintsEnabled = profiling;
  }
  return paints;
}
