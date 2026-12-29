import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import 'captures.dart';
import 'large_team.dart';

// The dots faces wear, as they are drawn: a team's stack leaves each face's
// dot to a layer over them all (A574), so the mark its avatar was given says
// nothing of whether a dot stands on it.

/// The dots drawn in [place], in the order of the faces they stand on: each
/// by the seed of its face and its mark, as `seed3 need`. One that stands on
/// no face there is `none need`.
List<String> dotsIn(WidgetTester tester, Finder place) {
  Iterable<Element> under(Type type) =>
      find.descendant(of: place, matching: find.byType(type)).evaluate();
  Offset at(Element element) =>
      (element.renderObject! as RenderBox).localToGlobal(Offset.zero);
  final apart = under(AvatarDot).toList();
  final dots = <String>[];
  for (final face in under(Avatar)) {
    final avatar = face.widget as Avatar;
    if (!avatar.dotApart) {
      if (avatar.mark case final mark?) dots.add('${avatar.seed} ${mark.name}');
      continue;
    }
    final its = apart.where((dot) => (at(dot) - at(face)).distance < .5);
    for (final dot in its.toList()) {
      apart.remove(dot);
      dots.add('${avatar.seed} ${(dot.widget as AvatarDot).mark.name}');
    }
  }
  return [
    ...dots,
    for (final dot in apart) 'none ${(dot.widget as AvatarDot).mark.name}',
  ];
}

/// The members of a team of 32, its first 18 at work, whose fourth waits, at
/// work still, at an Allow? its coordinator is to answer, with the
/// [coordinator] in its place.
List<Chat> teamWithADot(Chat coordinator) => [
  coordinator,
  for (final chat in largeTeam(of: 32, atWork: 18, leadAtWork: true).skip(1))
    chat.id == memberAt(3) ? asking(chat, forwarded: null) : chat,
];

/// How the one dot drawn in [place], of the member at 3, is painted among the
/// faces there: whether it stands over the face of the one at 4, whether its
/// middle and what of it lies toward that face are its colour, and whether
/// the [ground] rings it on that face.
Future<({bool overNext, bool whole, bool ringed})> dotIn(
  WidgetTester tester,
  Finder place, {
  required Color ground,
}) async {
  final next = find.descendant(
    of: place,
    matching: find.byWidgetPredicate(
      (widget) => widget is Avatar && widget.seed == 'seed4',
    ),
  );
  final dot = tester.getRect(
    find.descendant(
      of: find.descendant(of: place, matching: find.byType(AvatarDot)),
      matching: find.byType(DecoratedBox),
    ),
  );
  final window = await paintWindow(tester);
  final accent = Palette.of(tester.element(place)).accent;
  final toward = Offset(dot.width / 2, 0);
  return (
    overNext: tester.getRect(next).contains(dot.center),
    whole:
        window.at(dot.center) == accent &&
        window.at(dot.center + toward * .6) == accent,
    ringed: window.at(dot.center + toward * 1.2) == ground,
  );
}
