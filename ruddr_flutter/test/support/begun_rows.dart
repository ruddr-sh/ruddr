import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show DraftPlace;
import 'package:ruddr_flutter/src/shell/begun_notes.dart';
import 'package:ruddr_flutter/src/shell/kept_boxes.dart' show PlaceBox;
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageLine;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NewNoteCard;
import 'package:ruddr_flutter/src/shell/thread_fold.dart' show ThreadFoldLine;

import 'motion.dart' show motionLimit;
import 'pages.dart' show letPageSettle;

// The notes you've begun and left, each a row where it was begun, and the line
// over another note's box that says where the last one is (A704; design page
// 142).

/// The rows of the notes you've begun in [place].
Finder begunRowsIn(Finder place) =>
    find.descendant(of: place, matching: find.byType(BegunFold));

/// What each of them says, in their order down [place], and what stands at its
/// end.
List<String> begunIn(WidgetTester tester, Finder place) => [
  for (final row in tester.widgetList<ThreadFoldLine>(
    find.descendant(
      of: begunRowsIn(place),
      matching: find.byType(ThreadFoldLine),
    ),
  ))
    '${row.label} · ${row.children.whereType<BegunEnd>().map((_) => begunLabel).join()}',
];

/// The line over the new note's box in [place] that says where else you've
/// begun one; null for none.
String? begunElsewhereIn(WidgetTester tester, Finder place) => tester
    .widgetList<MessageLine>(
      find.descendant(
        of: find.descendant(of: place, matching: find.byType(BegunElsewhere)),
        matching: find.byType(MessageLine),
      ),
    )
    .firstOrNull
    ?.text;

/// Where the box of the new note's card that's open stands, as the server knows
/// it: each place a note begins on has its own.
DraftPlace newNotePlace(WidgetTester tester) =>
    switch (tester.widget<NewNoteCard>(find.byType(NewNoteCard)).draft) {
      PlaceBox(:final place) => place,
      final other => throw StateError('No place of its own: $other'),
    };

/// Clicks, or taps, the row of the note you'd begun in [place], and waits out
/// what that moves.
Future<void> openBegunIn(WidgetTester tester, Finder place) async {
  await tester.tap(begunRowsIn(place));
  await letBegunOpen(tester);
}

/// Lets a note's card open from its row, and waits out what that moves: its
/// row stands for a frame first, so the card's own motion starts past
/// [letPageSettle]'s.
Future<void> letBegunOpen(WidgetTester tester) async {
  await letPageSettle(tester);
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks, or taps, Bring here over the new note's box in [place], and waits
/// out what that moves.
Future<void> bringHere(WidgetTester tester, Finder place) async {
  await tester.tap(
    find.descendant(of: place, matching: find.text(BegunElsewhere.bringLabel)),
  );
  await letPageSettle(tester);
}
