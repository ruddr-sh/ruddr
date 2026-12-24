import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import 'motion.dart';

/// How high the beam of [avatar], or its ball, is drawn above where a still
/// one rests, in the fade it rises in, the last of the avatar's.
double riseOf(WidgetTester tester, Finder avatar) {
  final fade = find
      .descendant(
        of: avatar,
        matching: find.byType(AnimatedOpacity, skipOffstage: false),
        skipOffstage: false,
      )
      .last;
  final face = find
      .descendant(
        of: fade,
        matching: find.byType(DecoratedBox, skipOffstage: false),
        skipOffstage: false,
      )
      .first;
  return -tester
      .renderObject(face)
      .getTransformTo(tester.renderObject(fade))
      .getTranslation()
      .y;
}

/// The ink ring around [avatar], which a working one wears while it stands
/// still.
Finder inkRingOn(WidgetTester tester, Finder avatar) {
  final ink = Palette.of(tester.element(avatar)).ink3;
  return find.descendant(
    of: avatar,
    matching: find.byWidgetPredicate(
      (widget) => switch (widget) {
        DecoratedBox(decoration: BoxDecoration(boxShadow: [final ring, ...])) =>
          ring.color == ink,
        _ => false,
      },
    ),
  );
}

/// The faces at work in what [list] finds, the window away, each wearing its
/// ring: how many it draws, and the seeds of those whose ring an edge cuts,
/// at its sides, over it with [top], as where the list starts, or under it
/// with [foot], as where it ends. A row on its way under a scroll's edge is
/// cut there, whatever its room, so [top] and [foot] are for a list that
/// stands at that end.
({Set<String> worn, Set<String> cut}) ringsIn(
  WidgetTester tester,
  Finder list, {
  required bool top,
  required bool foot,
}) {
  final worn = <String>{};
  final cut = <String>{};
  final faces = find.descendant(
    of: list,
    matching: find.byWidgetPredicate(
      (widget) => widget is Avatar && widget.working && !widget.quiet,
    ),
  );
  for (final element in faces.evaluate()) {
    final face = find.byElementPredicate((each) => each == element);
    final box = tester.renderObject<RenderBox>(face);
    final ring = MatrixUtils.transformRect(
      box.getTransformTo(null),
      (Offset.zero & box.size).inflate(Avatar.reach),
    );
    final shows = uncutOf(tester, face);
    bool past(double by) => by > precisionErrorTolerance;
    final seed = (element.widget as Avatar).seed;
    if (inkRingOn(tester, face).evaluate().isNotEmpty) worn.add(seed);
    if (past(shows.left - ring.left) ||
        past(ring.right - shows.right) ||
        (top && past(shows.top - ring.top)) ||
        (foot && past(ring.bottom - shows.bottom))) {
      cut.add(seed);
    }
  }
  return (worn: worn, cut: cut);
}

/// Scrolls [list], a [Scrollable], from its top to its end, a view at a
/// time, the window away: whether it scrolls at all, and what [ringsIn]
/// finds on the way, how many faces at work it drew and the seeds of those
/// whose ring it cut, over its first row and under its last too.
Future<({bool scrolls, int worn, Set<String> cut})> ringsThrough(
  WidgetTester tester,
  Finder list,
) async {
  final position = tester.state<ScrollableState>(list).position;
  final worn = <String>{};
  final cut = <String>{};
  final top = position.minScrollExtent;
  var scrolls = false;
  for (var to = top; ; to += position.viewportDimension) {
    final end = to >= position.maxScrollExtent;
    scrolls |= !end;
    position.jumpTo(end ? position.maxScrollExtent : to);
    await tester.pump();
    final rings = ringsIn(tester, list, top: to == top, foot: end);
    worn.addAll(rings.worn);
    cut.addAll(rings.cut);
    if (end) return (scrolls: scrolls, worn: worn.length, cut: cut);
  }
}
