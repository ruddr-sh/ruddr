import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, NoteCard;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ReviewTalkItem, YourReviewCard;

import 'descendant.dart';
import 'keys.dart' show pressKey;
import 'pages.dart' show letPageSettle;
import 'pull_review_fixtures.dart';
import 'pull_reviews.dart';

// Your comment on a pull request, from the box at its Conversation's foot
// (A784; design page 153): PR #212 of acme/rocket-sled, fxschwartz's, and you,
// tvaldez's colleague, as you-there on GitHub.

/// PR #212's review, you signed in as [login] on GitHub, with [thread] as its
/// page's thread, and Post review's card listing nothing of yours, its verdicts
/// yours to choose.
FakeBackend answering({
  String login = 'you-there',
  List<PageEntry> thread = const [],
}) => PullReview.backend(
  github: PullReview.githubOf(login: login),
  thread: thread,
  sheet: PullReview.sheetOf(
    login: login,
    comments: const [],
    replies: const [],
    summary: '',
  ),
);

/// The box, and its field.
Finder get pullBox => inConversation(find.byType(IssueBox));
Finder get pullField =>
    descendant(of: pullBox, matching: find.byType(EditableText));

/// What the box shows: the side it writes on, and its words.
({ReviewBox? on, String words}) pullBoxShows(WidgetTester tester) => (
  on: tester
      .widget<BoxSwitch>(
        descendant(of: pullBox, matching: find.byType(BoxSwitch)),
      )
      .chosen,
  words: tester.widget<EditableText>(pullField).controller.text,
);

/// Whether the box has the keys, and how many of Cancel and Post reply stand
/// in it: none of either in its line.
({bool keys, int buttons}) pullBoxOpen(WidgetTester tester) => (
  keys: tester.widget<EditableText>(pullField).focusNode.hasFocus,
  buttons: [
    for (final label in [IssueBox.cancelLabel, PostReplyButton.label])
      ...descendant(of: pullBox, matching: find.text(label)).evaluate(),
  ].length,
);

/// Turns the box to [side], Note or Comment.
Future<void> turnPullBoxTo(WidgetTester tester, String side) async {
  await tester.tap(descendant(of: pullBox, matching: find.text(side)));
  await letPageSettle(tester);
}

/// Writes [words] in the box, and waits for its buttons to open in.
Future<void> writeInPullBox(WidgetTester tester, String words) async {
  await tester.enterText(pullField, words);
  await letPageSettle(tester);
}

/// Clicks [button] in the box.
Future<void> clickInPullBox(WidgetTester tester, String button) async {
  await tester.tap(descendant(of: pullBox, matching: find.text(button)));
  await letPageSettle(tester);
}

/// Writes [words] in the box and presses Enter, which keeps them as your
/// comment there, for Post.
Future<void> keepInPullBox(WidgetTester tester, String words) async {
  await writeInPullBox(tester, words);
  await pressKey(tester, LogicalKeyboardKey.enter);
  await letPageSettle(tester);
}

/// Your comments that wait for Post in the Conversation.
List<String> commentsWaiting(WidgetTester tester) => [
  for (final card in tester.widgetList<IssueReplyCard>(
    inConversation(find.byType(IssueReplyCard)),
  ))
    card.reply.words,
];

/// The card of note [id] in the Conversation.
Finder noteInTalk(String id) => inConversation(
  find.byWidgetPredicate(
    (widget) => widget is NoteCard && widget.thread.note?.id == id,
  ),
);

/// How many of your review's cards stand in the Conversation.
int yourReviews() =>
    inConversation(find.byType(YourReviewCard)).evaluate().length;

/// Who said the last thing in the Conversation, and what.
(String?, String?) lastSaid(WidgetTester tester) {
  final last = tester
      .widgetList<ReviewTalkItem>(inConversation(find.byType(ReviewTalkItem)))
      .last
      .item
      .talk;
  return (last.who, last.body);
}
