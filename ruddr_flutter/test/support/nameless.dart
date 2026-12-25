import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What of the window can be pressed and tells a screen reader no name, a
/// line each, none while all of it does (L635): its press and what stands in
/// it say nothing, whatever its tip, which most screen readers don't read as
/// a name. Each reads as where it stands and the widgets that make it, the
/// innermost first. What a screen hides from screen readers counts for none.
///
/// The test's semantics are on, by `readsSemantics` or `ensureSemantics`.
List<String> nameless(WidgetTester tester) {
  final found = <String>[];
  final makers = _makersOf(tester);
  bool says(SemanticsNode node) {
    final data = node.getSemanticsData();
    if ('${data.label}${data.value}${data.hint}'.trim().isNotEmpty) return true;
    var said = false;
    node.visitChildren((child) => !(said = says(child)));
    return said;
  }

  void walk(SemanticsNode node, Matrix4 to) {
    if (node.isInvisible || node.getSemanticsData().flagsCollection.isHidden) {
      return;
    }
    final here = to.multiplied(node.transform ?? Matrix4.identity());
    final data = node.getSemanticsData();
    if ((data.hasAction(SemanticsAction.tap) ||
            data.hasAction(SemanticsAction.longPress)) &&
        !says(node)) {
      final at = MatrixUtils.transformRect(here, node.rect);
      found.add(
        '${at.left.round()},${at.top.round()} '
        '${at.width.round()}×${at.height.round()} ${makers[node.id] ?? ''}'
        '${data.tooltip.isEmpty ? '' : ', its tip ${data.tooltip}'}',
      );
    }
    if (node.mergeAllDescendantsIntoThisNode) return;
    node.visitChildren((child) {
      walk(child, here);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
    Matrix4.identity(),
  );
  return found;
}

/// The widgets of the app's own that make each node of the semantics tree.
Map<int, String> _makersOf(WidgetTester tester) {
  final makers = <int, String>{};
  void visit(RenderObject object) {
    final node = object.debugSemantics;
    final creator = object.debugCreator;
    if (node != null && creator is DebugCreator) {
      makers.putIfAbsent(node.id, () {
        final above = <String>[];
        creator.element.visitAncestorElements((each) {
          final name = '${each.widget.runtimeType}';
          if (each is ComponentElement && !_flutters.contains(name)) {
            above.add(name);
          }
          return above.length < 6;
        });
        return above.join(' < ');
      });
    }
    object.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return makers;
}

/// Flutter's own, which say nothing of where a node is.
const _flutters = {
  'Builder',
  'RawGestureDetector',
  'GestureDetector',
  'KeyedSubtree',
  'Container',
  'AnimatedBuilder',
  'ListenableBuilder',
  'StatefulBuilder',
};
