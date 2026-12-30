import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'motion.dart';

/// Builds the semantics tree in every test of the file that calls it first
/// thing in its `main`: one whose tests, or the helpers they call, read it,
/// by `find.bySemanticsLabel`, `tester.getSemantics`, `tester.semantics` or
/// `find.semantics`. Every other file's tests build none, as building it
/// each frame costs a test about a tenth of its time (A325, item 4); a
/// test of theirs that reads it turns it on itself, with
/// `tester.ensureSemantics()`.
void readsSemantics() =>
    MotionBinding.ensureInitialized().semanticsInEveryTest = true;

/// The words exposed to a screen reader in the current frame.
List<String> screenReaderLabels() => [
  for (final node in screenReaderNodes())
    if (node.label.isNotEmpty) node.label,
];

/// The nodes a screen reader can reach, without the descendants merged into them.
Iterable<SemanticsNode> screenReaderNodes() => find.semantics
    .byPredicate(
      (node) =>
          !node.flagsCollection.isHidden &&
          !node.isInvisible &&
          !node.isMergedIntoParent,
    )
    .evaluate();

/// How a screen reader hears what [part] is a part of, as a button its
/// words are on: its name, what its tip says of it, and whether it's off.
({String name, String tip, bool off}) heardOf(
  WidgetTester tester,
  Finder part,
) {
  final data = tester.getSemantics(part).getSemanticsData();
  return (
    name: data.label,
    tip: data.tooltip,
    off: data.flagsCollection.isEnabled == Tristate.isFalse,
  );
}

/// What a screen reader hears of the one thing named [name] it reaches.
SemanticsData heardNamed(String name) => screenReaderNodes()
    .map((node) => node.getSemanticsData())
    .singleWhere((data) => data.label == name);

/// The field that has the keys, as a screen reader hears it: what it names it, what
/// it holds, and what of that is selected, or where the caret stands.
({String name, String holds, TextSelection? at}) heardField() {
  final data = screenReaderNodes()
      .map((node) => node.getSemanticsData())
      .singleWhere(
        (data) =>
            data.flagsCollection.isTextField &&
            data.flagsCollection.isFocused == Tristate.isTrue,
      );
  return (name: data.label, holds: data.value, at: data.textSelection);
}

/// What a screen reader does with the one thing named [name] it reaches, its
/// tap unless [action] says another, waiting out what that moves. One whose
/// name stands apart from what takes it fails.
Future<void> doByName(
  WidgetTester tester,
  String name, {
  SemanticsAction action = SemanticsAction.tap,
}) async {
  final node = screenReaderNodes().singleWhere((node) => node.label == name);
  if (!node.getSemanticsData().hasAction(action)) {
    throw TestFailure('$name takes no ${action.name}: $node');
  }
  node.owner!.performAction(node.id, action);
  await settle(tester);
}

/// What a screen reader hears as the menu, the panel or the dialog on top
/// opens: the first name in it, its own before that of what it holds; null
/// for one that nothing names.
String? routeHeard() {
  String? nameIn(SemanticsNode node) {
    final flags = node.flagsCollection;
    if (flags.namesRoute && node.label.isNotEmpty) return node.label;
    String? name;
    node.visitChildren((child) {
      name = nameIn(child);
      return name == null;
    });
    return name;
  }

  return nameIn(
    screenReaderNodes().where((node) => node.flagsCollection.scopesRoute).last,
  );
}

/// Each field a screen reader reaches: what it names it, and whether it
/// takes its tap.
List<({String name, bool tap})> readerFields() => [
  for (final node in screenReaderNodes())
    if (node.flagsCollection.isTextField)
      (
        name: node.label,
        tap: node.getSemanticsData().hasAction(SemanticsAction.tap),
      ),
];

/// The semantics contract for a control the reader reaches.
bool isNamedControl(SemanticsData data) {
  final flags = data.flagsCollection;
  final named = [
    data.label,
    data.hint,
    data.tooltip,
  ].any((words) => words.trim().isNotEmpty);
  if (!named) return false;
  return flags.isButton ||
      flags.isLink ||
      flags.isTextField ||
      flags.isSlider ||
      flags.isToggled != Tristate.none ||
      flags.isChecked != CheckedState.none ||
      switch (data.role) {
        SemanticsRole.tab ||
        SemanticsRole.comboBox ||
        SemanticsRole.menuItem ||
        SemanticsRole.menuItemCheckbox ||
        SemanticsRole.menuItemRadio => true,
        _ => false,
      };
}

/// A visible screen contributes its own words, and covered screens contribute none.
Matcher readsScreen(Object label, {List<Object> hiding = const []}) => allOf([
  containsOnce(label),
  for (final other in hiding) isNot(contains(other)),
]);

/// Interactive content must expose a name and a role in the reachable tree.
Iterable<SemanticsData> unnamedScreenControls(Iterable<SemanticsData> nodes) =>
    nodes.where(
      (node) =>
          (node.hasAction(SemanticsAction.tap) ||
              node.flagsCollection.isTextField) &&
          !isNamedControl(node),
    );
