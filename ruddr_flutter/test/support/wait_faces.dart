import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show chatsProvider;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show FaceOf;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, WaitFace;
import 'package:ruddr_flutter/src/widgets/avatar.dart' show Avatar;

import 'calls.dart' show containerOf;

// Ruddr's face, or an agent's, where what a view reads will stand
// (loading.md), as tests find it and read it.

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

/// The faces of chats' agents in [view], where what they write will stand or
/// beside what names them ([FaceOf]).
Finder agentFacesIn(Finder view) =>
    find.descendant(of: view, matching: find.byType(FaceOf));

/// Whose agents' faces stand in [view], by their chats' names, in their
/// order.
List<String> agentsIn(WidgetTester tester, Finder view) {
  final chats = containerOf(tester).read(chatsProvider).value!;
  return [
    for (final face in tester.widgetList<FaceOf>(agentFacesIn(view)))
      chats.singleWhere((chat) => chat.id == face.chat).name,
  ];
}

/// Whether the one agent's face in [view] works, rather than resting.
bool agentFaceWorks(WidgetTester tester, Finder view) => tester
    .widget<Avatar>(
      find.descendant(of: agentFacesIn(view), matching: find.byType(Avatar)),
    )
    .working;
