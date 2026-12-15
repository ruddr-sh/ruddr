import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What `find.descendant` finds, in a fraction of the time where one nests
// another (A325's map, change 3; L410).

/// What `find.descendant(of: of, matching: matching, matchRoot: matchRoot,
/// skipOffstage: skipOffstage)` finds: the same elements, in the same
/// order.
Finder descendant({
  required FinderBase<Element> of,
  required FinderBase<Element> matching,
  bool matchRoot = false,
  bool skipOffstage = true,
}) => DescendantFinder(
  of,
  matching,
  matchRoot: matchRoot,
  skipOffstage: skipOffstage,
);

/// flutter_test's `find.descendant`, with what [matching] finds evaluated
/// once a lookup, as a set. flutter_test's asks [matching]'s results again
/// for each element under [of], and they are a lazy walk of the whole
/// tree, so a helper that nests one in another, as `inPage(inSheet(…))`,
/// walks the tree once for each element under each part: phone/page_notes
/// took 52.3 s where it takes 15.9 s this way (A325). It means the same: the
/// elements under [of], and [of]'s own with [matchRoot], in the same order,
/// that [matching] finds.
class DescendantFinder extends Finder {
  DescendantFinder(
    this.of,
    this.matching, {
    this.matchRoot = false,
    super.skipOffstage,
  });

  /// The parts whose elements it looks in.
  final FinderBase<Element> of;

  /// What it keeps of those elements.
  final FinderBase<Element> matching;

  /// Whether [of]'s own elements count among them.
  final bool matchRoot;

  @override
  String get description => describeMatch(Plurality.many);

  @override
  String describeMatch(Plurality plurality) =>
      '${matching.describeMatch(plurality)} descending from '
      '${of.describeMatch(plurality)}'
      '${matchRoot ? ' inclusive' : ''}';

  @override
  Iterable<Element> get allCandidates {
    final parts = of.evaluate();
    final candidates = parts
        .expand(
          (part) => collectAllElementsFrom(part, skipOffstage: skipOffstage),
        )
        .toSet()
        .toList();
    if (matchRoot) candidates.insertAll(0, parts);
    return candidates;
  }

  // Lazy, as flutter_test's: [matching] is evaluated as the result is
  // walked, once a walk.
  @override
  Iterable<Element> findInCandidates(Iterable<Element> candidates) sync* {
    final matched = matching.evaluate().toSet();
    yield* candidates.where(matched.contains);
  }
}
