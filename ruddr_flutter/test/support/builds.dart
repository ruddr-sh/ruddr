import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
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

/// How many times the one widget [child] finds, or one that holds it under
/// its nearest [T] above, built while [during] ran (A323): what holds a
/// child in its place in a list, as a column's slot does, the child
/// included and the [T] not. One that [child] finds made anew in its place
/// fails, as one with no [T] above it does.
Future<int> buildsHolding<T extends Widget>(
  Finder child,
  Future<void> Function() during,
) async {
  final held = child.evaluate().single;
  final holding = {held};
  var reached = false;
  held.visitAncestorElements((ancestor) {
    reached = ancestor.widget is T;
    if (!reached) holding.add(ancestor);
    return !reached;
  });
  if (!reached) throw TestFailure('$child stands under no $T.');
  var builds = 0;
  final was = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    if (holding.contains(element)) builds++;
    was?.call(element, builtOnce);
  };
  try {
    await during();
  } finally {
    debugOnRebuildDirtyWidget = was;
  }
  if (child.evaluate().single != held) {
    throw TestFailure('$child was made anew.');
  }
  return builds;
}

/// How many times a widget built while [during] ran that is a [T] or
/// stands under one, out of sight too (A181): only of the [T]s that are
/// [which], when given (A521).
Future<int> buildsUnder<T extends Widget>(
  Future<void> Function() during, {
  bool Function(T widget)? which,
}) async {
  bool counts(Widget widget) => widget is T && (which?.call(widget) ?? true);
  var builds = 0;
  final was = debugOnRebuildDirtyWidget;
  debugOnRebuildDirtyWidget = (element, builtOnce) {
    var under = counts(element.widget);
    if (!under) {
      element.visitAncestorElements(
        (ancestor) => !(under = counts(ancestor.widget)),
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
/// after fails, unless it [goes] with [during], as a panel that fades out:
/// then what it found after each frame while it stood counts, the most
/// made anew in any (A280). A layout counts by the object laid out, never
/// by its name alone, which another object can share (L346). What [apart] finds under
/// it, and all it holds, counts none of its work, as a part that builds,
/// lays out and paints on its own does it apart from the rest (A244).
typedef Work = ({int built, int made, int laidOut, int painted});

Future<Work> workUnder(
  Finder finder,
  Future<void> Function() during, {
  Finder? apart,
  bool goes = false,
}) async {
  final root = finder.evaluate().single;
  final aside = {...?apart?.evaluate()};
  bool under(Element element) {
    if (element == root) return true;
    if (aside.contains(element)) return false;
    var found = false;
    element.visitAncestorElements((ancestor) {
      if (aside.contains(ancestor)) return false;
      found = ancestor == root;
      return !found;
    });
    return found;
  }

  Set<Element> elements(Element root, Set<Element> aside) {
    final all = <Element>{};
    void visit(Element element) {
      if (aside.contains(element)) return;
      all.add(element);
      element.visitChildren(visit);
    }

    if (root.mounted) visit(root);
    return all;
  }

  final before = elements(root, aside);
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
  // What it finds after each frame, for one that goes: the most made anew
  // in its place while it stood.
  var madeWhileIt = 0;
  var looking = goes;
  void look(Duration _) {
    if (!looking) return;
    for (final found in finder.evaluate()) {
      final made = elements(found, {
        ...?apart?.evaluate(),
      }).difference(before).length;
      if (made > madeWhileIt) madeWhileIt = made;
    }
    SchedulerBinding.instance.addPostFrameCallback(look);
  }

  if (goes) SchedulerBinding.instance.addPostFrameCallback(look);
  try {
    await during();
  } finally {
    looking = false;
    debugOnRebuildDirtyWidget = wasBuild;
    debugOnProfilePaint = wasPaint;
    debugPrint = wasPrint;
    debugPrintLayouts = wasLayouts;
  }
  final after = finder.evaluate();
  if (after.isEmpty && !goes) {
    throw TestFailure('$finder finds nothing after the action.');
  }
  final made = [
    madeWhileIt,
    for (final found in after)
      elements(found, {...?apart?.evaluate()}).difference(before).length,
  ].reduce((most, each) => each > most ? each : most);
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

/// The words measured while [during] ran, once for each time they were
/// (A244): those a painter was made for, and those a paragraph laid out,
/// as Flutter's debug hooks for each tell them, and those a paragraph set
/// out again as it painted them, as one whose colour changed does, which
/// no hook tells: what each paragraph draws after each frame does.
///
/// With [under], only the words of what it finds as [during] starts, so
/// that the same words elsewhere don't count: its paragraphs', laid out or
/// set out again, and the painters made as something under it lays out. A
/// painter made as nothing lays out, as a new paragraph's, belongs to no
/// place; its paragraph's own layout counts its words.
Future<List<String>> wordsMeasured(
  Future<void> Function() during, {
  Finder? under,
}) async {
  final measured = <String>[];
  final roots = switch (under) {
    final under? => {
      for (final element in under.evaluate()) element.renderObject!,
    },
    null => null,
  };
  // Whether [object]'s words count: all do with no [under].
  bool counts(RenderObject? object) {
    if (roots == null) return true;
    for (var at = object; at != null; at = at.parent) {
      if (roots.contains(at)) return true;
    }
    return false;
  }

  // Each paragraph laid out since the last frame's end, counted already.
  final laidOut = <RenderParagraph>{};
  // The paragraph a layout names, as [workUnder] finds the object laid
  // out: the layout under way when it lays out on its own, else one of
  // that layout's children. Its name alone could be another's.
  RenderParagraph? paragraphOf(String name, {required bool onItsOwn}) {
    final active = RenderObject.debugActiveLayout;
    final laid = <RenderObject>[?active];
    if (!onItsOwn) {
      laid.clear();
      active?.visitChildren(laid.add);
    }
    for (final object in laid) {
      if (object is RenderParagraph && describeIdentity(object) == name) {
        laidOut.add(object);
        return object;
      }
    }
    return null;
  }

  // The words each paragraph draws, set out, as a recording canvas
  // shows them: another set of them where its words were set out again.
  final drawn = Expando<ui.Paragraph>();
  ui.Paragraph? drawnBy(RenderParagraph paragraph) {
    final canvas = TestRecordingCanvas();
    final context = TestRecordingPaintingContext(canvas);
    paragraph.paint(context, Offset.zero);
    context.dispose();
    for (final call in canvas.invocations) {
      if (call.invocation.memberName == #drawParagraph) {
        return call.invocation.positionalArguments.first as ui.Paragraph;
      }
    }
    return null;
  }

  void look() {
    void visit(RenderObject object) {
      if (object is RenderParagraph &&
          object.hasSize &&
          !object.debugNeedsLayout) {
        final was = drawn[object];
        final now = drawnBy(object);
        if (was != null &&
            now != null &&
            !identical(was, now) &&
            !laidOut.contains(object) &&
            counts(object)) {
          measured.add(object.text.toPlainText());
        }
        drawn[object] = now;
      }
      object.visitChildren(visit);
    }

    for (final view in RendererBinding.instance.renderViews) {
      visit(view);
    }
    laidOut.clear();
  }

  var watching = true;
  void afterFrame(Duration _) {
    if (!watching) return;
    look();
    SchedulerBinding.instance.addPostFrameCallback(afterFrame);
  }

  void made(ObjectEvent event) {
    if (event case ObjectCreated(
      object: final TextPainter painter,
    ) when counts(RenderObject.debugActiveLayout)) {
      measured.add(painter.text?.toPlainText() ?? '');
    }
  }

  final laying = RegExp(
    r'^Laying out \(([^)]*)\) (RenderParagraph#[0-9a-f]{5})',
  );
  final wasPrint = debugPrint;
  final wasLayouts = debugPrintLayouts;
  FlutterMemoryAllocations.instance.addListener(made);
  debugPrintLayouts = true;
  debugPrint = (message, {wrapWidth}) {
    if (laying.firstMatch(message ?? '') case final match?) {
      final name = match.group(2)!;
      final paragraph = paragraphOf(
        name,
        onItsOwn: match.group(1) == 'without resize',
      );
      // One that can't be found can't be placed under [under].
      if (roots == null || paragraph != null && counts(paragraph)) {
        measured.add(paragraph?.text.toPlainText() ?? name);
      }
      return;
    }
    if ((message ?? '').startsWith('Laying out')) return;
    wasPrint(message, wrapWidth: wrapWidth);
  };
  look();
  SchedulerBinding.instance.addPostFrameCallback(afterFrame);
  try {
    await during();
  } finally {
    watching = false;
    FlutterMemoryAllocations.instance.removeListener(made);
    debugPrint = wasPrint;
    debugPrintLayouts = wasLayouts;
  }
  return measured;
}
