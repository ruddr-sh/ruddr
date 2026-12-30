import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show CardFoot, GitHubThreadCard, NoteCard, OpensCard;

import 'descendant.dart';
import 'motion.dart' show eachFrame, motionLimit;
import 'pages.dart' show letPageSettle;
import 'reviews.dart' show inReviewCode, lastInFoot, letFootOpen;

// A thread of a PR's review as its two cards (A786; thread-apart/p1 A; page
// 154), in any [place] that holds the one thread, the review's code or the
// phone's sheet: GitHub's, and your talk's with the agent.

/// GitHub's card in [place], and your talk's.
Finder gitHubCardIn(Finder place) => descendant(
  of: place,
  matching: find.byType(GitHubThreadCard),
  matchRoot: true,
);
Finder talkCardIn(Finder place) =>
    descendant(of: place, matching: find.byType(NoteCard), matchRoot: true);

/// GitHub's card, in the review's code, of the thread your note [note] began or
/// is in.
Finder gitHubCardOfNote(String note) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is GitHubThreadCard && widget.thread.note?.id == note,
  ),
);

/// The field of the one box in [card], and what it holds; null for no box.
Finder fieldOf(Finder card) =>
    descendant(of: card, matching: find.byType(EditableText));
String? heldIn(WidgetTester tester, Finder card) => tester
    .widgetList<EditableText>(fieldOf(card))
    .map((field) => field.controller.text)
    .firstOrNull;

/// Presses Ask Design pages at the head of GitHub's card in [place], which
/// opens your talk's under it, and waits out what that moves.
Future<void> askDesignPages(WidgetTester tester, Finder place) =>
    _pressOn(tester, gitHubCardIn(place), OpensCard.askLabel('Design pages'));

/// Presses Comment at the head of your talk's card in [place], which opens
/// GitHub's over it, and waits out what that moves.
Future<void> commentOver(WidgetTester tester, Finder place) =>
    _pressOn(tester, talkCardIn(place), OpensCard.commentLabel);

Future<void> _pressOn(WidgetTester tester, Finder card, String label) async {
  await tester.tap(descendant(of: card, matching: find.text(label)));
  await letPageSettle(tester);
}

/// Lets what came open in its card a screen's frame at a time, as the card, and
/// the phone's sheet, follow it from each to the next: a wait that leaps leaves
/// them to follow after it, a button at their foot past their edge meanwhile.
Future<void> letCardsFollow(WidgetTester tester) async {
  await eachFrame(tester, motionLimit, () => null);
  await letPageSettle(tester);
}

/// Writes [words] in [card]'s box, and waits out its foot opening under them.
Future<void> writeIn(WidgetTester tester, Finder card, String words) async {
  await tester.enterText(fieldOf(card), words);
  await letFootOpen(tester);
}

/// Writes [words] in [card]'s box and presses the last button of its foot, Add
/// note in your talk's ([CardFoot.addNoteLabel]) and what adds to your review in
/// GitHub's, and waits out what that moves.
Future<void> sendIn(WidgetTester tester, Finder card, String words) async {
  await writeIn(tester, card, words);
  await tester.tap(lastInFoot(card));
  await letPageSettle(tester);
}
