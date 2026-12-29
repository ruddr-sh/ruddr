import 'package:flutter/foundation.dart' show CachingIterable;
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

/// What finds [element], while it's in the tree: for a helper that has it in
/// hand and asks where it stands or what is under it, where a finder by
/// `each == element` walks the whole window to come back to it (A581).
Finder itself(Element element) => _Itself(element);

class _Itself extends Finder {
  _Itself(this.element);

  final Element element;

  @override
  String get description => describeMatch(Plurality.many);

  @override
  String describeMatch(Plurality plurality) => 'the element $element';

  @override
  Iterable<Element> get allCandidates => [if (element.mounted) element];

  @override
  Iterable<Element> findInCandidates(Iterable<Element> candidates) =>
      candidates;
}

/// flutter_test's `find.descendant`, looking no further than it has to, and
/// what it finds kept. flutter_test's asks [matching]'s results again for
/// each element under [of], and they are a lazy walk of the whole tree, so a
/// helper that nests one in another, as `inPage(inSheet(…))`, walks the tree
/// once for each element under each part: phone/page_notes took 52.3 s where
/// it takes 15.9 s this way (A325). It means the same: the elements under
/// [of], and [of]'s own with [matchRoot], in the same order, that [matching]
/// finds.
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

  // Lazy, as flutter_test's, and kept once found, as its own are: a rect
  // reads a result six times, and walked the window for each (A581).
  @override
  Iterable<Element> findInCandidates(Iterable<Element> candidates) =>
      CachingIterable(_matchedIn(candidates).iterator);

  /// Those of [candidates] that [matching] finds: each asked alone where it
  /// finds an element by that element alone, as `find.byType` does, rather
  /// than found in the whole window first (A581); else all it finds there,
  /// once a lookup.
  Iterable<Element> _matchedIn(Iterable<Element> candidates) sync* {
    if (matching case final MatchFinder matching) {
      final onstage = <Element>{};
      yield* candidates.where(
        (element) =>
            matching.matches(element) &&
            (!matching.skipOffstage || _isOnstage(element, onstage)),
      );
      return;
    }
    final matched = matching.evaluate().toSet();
    yield* candidates.where(matched.contains);
  }
}

/// Whether a walk of the tree from its root that leaves out what's offstage
/// comes to [element]. [known] holds those one came to already, and takes
/// those over [element].
bool _isOnstage(Element element, Set<Element> known) {
  final over = <Element>[];
  var at = element;
  while (!known.contains(at)) {
    over.add(at);
    Element? parent;
    at.visitAncestorElements((ancestor) {
      parent = ancestor;
      return false;
    });
    // The tree's root, over which there is none.
    if (parent == null) break;
    var shown = false;
    parent!.debugVisitOnstageChildren((child) => shown |= child == at);
    if (!shown) return false;
    at = parent!;
  }
  known.addAll(over);
  return true;
}
