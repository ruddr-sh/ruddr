import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show entryNumberOf;
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageLine;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show ToSendCard;
import 'package:ruddr_flutter/src/shell/rest_card.dart'
    show RestCardLines, RestCardRow;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import 'app.dart' show mouseIn;
import 'page_fixtures.dart';
import 'pages.dart' show letPageSettle;
import 'reviews.dart' show inReview;

// What Send notes lists of what it sends (A710), on both devices.

/// The list, while it shows, and what [finder] finds in it.
Finder get toSendCard => find.byType(ToSendCard);
Finder inToSend(Finder finder) =>
    find.descendant(of: toSendCard, matching: finder);

/// Send notes in a review's own bar, which its pane holds: the button whose
/// icon is its arrow up, but for a box's own ↑.
Finder get reviewSendNotes => inReview(
  find.ancestor(
    of: find.byElementPredicate(
      (element) => switch (element.widget) {
        Glyph(data: Glyphs.send) =>
          element.findAncestorWidgetOfExactType<SendButton>() == null,
        _ => false,
      },
    ),
    matching: find.byType(TouchTarget),
  ),
);

/// Rests [mouse], or one that comes for it, on [sends], Send notes or Ask an
/// agent, as long as what a hover opens waits, and waits out what that opens.
Future<void> restOnSends(
  WidgetTester tester,
  Finder sends, {
  TestGesture? mouse,
}) async {
  await (mouse ?? await mouseIn(tester)).moveTo(tester.getCenter(sends));
  await tester.pump();
  await tester.pump(Motion.hoverDelay);
  await letPageSettle(tester);
}

/// Its rows, each what a click on it opens.
Finder get toSendEach => inToSend(find.byType(RestCardRow));

/// The row of it that says [words].
Finder toSendRow(String words) => inToSend(
  find.ancestor(
    of: find.textContaining(words),
    matching: find.byType(RestCardRow),
  ),
);

/// Its rows as they read, from the top: what each is on, and its words.
List<({String on, String words})> toSendRows(WidgetTester tester) => [
  for (final row in inToSend(find.byType(RestCardLines)).evaluate())
    (
      on: ((row.widget as RestCardLines).what as Text).data!,
      words: tester
          .widget<MessageLine>(
            find.descendant(
              of: find.byWidget(row.widget),
              matching: find.byType(MessageLine),
            ),
          )
          .text,
    ),
];

/// The marks in the row that says [words], of what it carries.
List<GlyphData> marksOn(WidgetTester tester, String words) => [
  for (final glyph in tester.widgetList<Glyph>(
    find.descendant(of: toSendRow(words), matching: find.byType(Glyph)),
  ))
    glyph.data,
];

/// Which of what [threeWait] has waiting still wait on [backend]'s side, each
/// by its id.
List<String> stillWaiting(FakeBackend backend) {
  final page = backend.agentPages.firstWhere((page) => page.id == PagesPage.id);
  final p9 = backend.decisions.firstWhere(
    (decision) => decision.id == PagesPage.p9.id,
  );
  return [
    for (final note in [PagesPage.n4, PagesPage.n4More])
      if (page.waits(entryNumberOf(note.id))) note.id!,
    if (p9.unsent(entryNumberOf(PagesPage.p9Answer.id))) 'P9 · A',
  ];
}

/// What n4 on the decisions page is on, as its row says it.
final onN4 = 'On “${PagesPage.n4.text}” · From the card';

/// The decisions page going together, with three of yours waiting: your note
/// n4, your reply in it, and your answer A to P9.
FakeBackend threeWait() => PagesPage.backend(
  row: PagesPage.together,
  view: PagesPage.v1Waiting,
  questions: [PagesPage.p9],
)..tellView(PagesPage.p9.id, PagesPage.p9ViewAnswered);
