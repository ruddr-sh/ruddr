import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import 'motion.dart' show settle;

// A long list, as its tests read what it builds (A161, L236): only the rows
// on its screen and a little past it.

/// How many of what [rows] finds, offstage too, the list [scroll] has
/// built, and whether each of them stands on the list's screen or within
/// its cache past it, give or take a row.
({int built, bool nearScreen}) builtNear(
  WidgetTester tester, {
  required Finder scroll,
  required Finder rows,
}) {
  final near = tester
      .getRect(scroll)
      .inflate(RenderAbstractViewport.defaultCacheExtent);
  final built = rows.evaluate();
  return (
    built: built.length,
    nearScreen: built.every((row) {
      final box = row.renderObject! as RenderBox;
      final drawn = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      // The list builds whole the row its cache's edge falls in, and the
      // one it first comes to past it.
      return near.inflate(drawn.height).overlaps(drawn);
    }),
  );
}

/// How many of what [rows] finds the list [scroll] has built, and how many
/// of them stand out of sight, wholly past the list's screen (A601).
({int built, int outOfSight}) builtInSight(
  WidgetTester tester, {
  required Finder scroll,
  required Finder rows,
}) {
  final screen = tester.getRect(scroll);
  final built = rows.evaluate();
  return (
    built: built.length,
    outOfSight: built.where((row) {
      final box = row.renderObject! as RenderBox;
      final drawn = MatrixUtils.transformRect(
        box.getTransformTo(null),
        Offset.zero & box.size,
      );
      return !screen.overlaps(drawn);
    }).length,
  );
}

/// How tall the long list in [list] stands, all its rows together, as far
/// as it has laid them out ([GlideList]).
double listExtentIn(WidgetTester tester, Finder list) => tester
    .renderObject<RenderSliver>(
      find.descendant(of: list, matching: find.byType(GlideList)),
    )
    .geometry!
    .scrollExtent;

/// Where the first scroll in [list] stands.
ScrollPosition positionIn(WidgetTester tester, Finder list) => tester
    .state<ScrollableState>(
      find.descendant(of: list, matching: find.byType(Scrollable)).first,
    )
    .position;

/// Takes the first scroll in [list] down a screen at a time to its foot,
/// its list learning its height as it builds what it comes to, and gives
/// what [read] reads after each step.
Future<List<T>> eachScreenDown<T>(
  WidgetTester tester,
  Finder list,
  T Function() read,
) async {
  final position = positionIn(tester, list);
  final reads = <T>[];
  for (
    var steps = 0;
    steps < 200 && position.pixels < position.maxScrollExtent;
    steps++
  ) {
    position.jumpTo(
      (position.pixels + position.viewportDimension).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
    await tester.pump();
    reads.add(read());
  }
  return reads;
}

/// Takes the first scroll in [list] to its foot, its list learning its
/// height as it builds what it comes to, and waits out what that moves.
Future<void> takeListToFoot(WidgetTester tester, Finder list) async {
  final position = positionIn(tester, list);
  for (
    var jumps = 0;
    jumps < 20 && position.pixels < position.maxScrollExtent;
    jumps++
  ) {
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
  }
  await settle(tester);
}
