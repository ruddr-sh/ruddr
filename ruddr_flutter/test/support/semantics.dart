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
  for (final node
      in find.semantics
          .byPredicate(
            (node) => node.label.isNotEmpty && !node.flagsCollection.isHidden,
          )
          .evaluate())
    node.label,
];

/// A visible screen contributes its own words, and covered screens contribute none.
Matcher readsScreen(Object label, {List<Object> hiding = const []}) => allOf([
  containsOnce(label),
  for (final other in hiding) isNot(contains(other)),
]);
