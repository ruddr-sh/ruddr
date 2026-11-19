import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

/// How high the beam of [avatar] stands above where a still one rests.
double riseOf(WidgetTester tester, Finder avatar) {
  final rise = tester.widget<Transform>(
    find.descendant(
      of: avatar,
      matching: find.byType(Transform, skipOffstage: false),
      skipOffstage: false,
    ),
  );
  return -rise.transform.getTranslation().y;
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
