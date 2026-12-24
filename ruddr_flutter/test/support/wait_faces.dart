import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, WaitFace;
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;

// Ruddr's face where what a view reads will stand (loading.md), as tests
// find it and read it.

/// Ruddr's face in [view], while it waits, couldn't read or holds nothing.
Finder ruddrFaceIn(Finder view) => find.descendant(
  of: view,
  matching: find.byWidgetPredicate(
    (widget) => widget is Avatar && widget.seed == WaitFace.ruddrSeed,
  ),
);

/// The words under Ruddr's face in [view], in their order; none with no face
/// there.
List<String> faceRead(WidgetTester tester, Finder view) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.descendant(of: view, matching: find.byType(OnItsWayFace)),
      matching: find.byType(Text),
    ),
  ))
    ?text.data,
];

/// Whether Ruddr's face in [view] works, rather than resting.
bool faceWorks(WidgetTester tester, Finder view) =>
    tester.widget<Avatar>(ruddrFaceIn(view)).working;
