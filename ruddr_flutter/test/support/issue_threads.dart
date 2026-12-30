import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart'
    show EditableText, MatrixUtils, Offset, Rect, Size;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart'
    show IssueComment, IssueGlance, IssueReply;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueReplyCard;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueBar;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, NewNoteCard, PageMargin, ThreadsToggle;
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsLabel;

import 'package:ruddr_flutter/src/widgets/marked_words.dart';

import 'app.dart' show ctrlEnter, drawingClock;
import 'ask_fields.dart' show askFieldIn;
import 'begun.dart' show heldIn;
import 'cut_off.dart' show CutOff;
import 'fixtures.dart';
import 'issues.dart';
import 'motion.dart';
import 'pull_asks.dart' show HarborAsk;
import 'pull_requests.dart' show buttonIn, inIssue, issueGlance;
import 'selection.dart';

// Your threads on an issue opened (A429): harbor's #6150 opened in the
// Issues' place, quayside's comment's words noted, and its box.

/// harbor's #6150, as the Issues list and its glance have it.
final number = HarborIssues.localDatabase.number;

/// quayside's comment on #6150, whose words a note is on.
const comment = 'The socket path is too long on Windows.';
const commentPath = 'comment-61501';

/// [HarborIssues.backend], #6150 worked on by [chat] when given.
FakeBackend backendOn({ChatId? chat}) {
  final backend = HarborIssues.backend();
  if (chat != null) {
    backend.tellIssue(
      MadeUp.harbor.id,
      HarborIssues.localDatabaseGlance.answeredBy(chat),
    );
  }
  return backend;
}

/// [HarborIssues.backend], quayside's comment on #6150 saying [body], and
/// #6150 worked on by [chat].
FakeBackend backendSaying(String body, {required ChatId chat}) =>
    HarborIssues.backend()
      ..tellIssue(MadeUp.harbor.id, issueSaying(body, chat: chat));

/// quayside edits their comment on #6150, which says [body] from then on.
Future<void> editComment(
  WidgetTester tester,
  FakeBackend backend,
  String body,
) async {
  backend.tellIssue(MadeUp.harbor.id, issueSaying(body));
  await settle(tester);
}

/// #6150, quayside's comment on it saying [body], and worked on by [chat] when
/// given.
IssueGlance issueSaying(String body, {ChatId? chat}) {
  final issue = HarborIssues.localDatabaseGlance;
  return IssueGlance(
    number: issue.number,
    title: issue.title,
    url: issue.url,
    post: issue.post,
    comments: [
      IssueComment(
        id: issue.comments.single.id,
        login: issue.comments.single.login,
        at: issue.comments.single.at,
        body: body,
      ),
    ],
    login: issue.login,
    chat: chat,
  );
}

/// harbor's issues on a server whose connection can go ([CutOff]).
CutOff cutOffHarbor() => CutOff(
  chats: [...MadeUp.chats, HarborAsk.releaseNotes],
  projects: [MadeUp.atlas, MadeUp.harborOnGitHub, MadeUp.tide],
  projectIssues: {MadeUp.harbor.id: HarborIssues.all},
  issueLooks: {MadeUp.harbor.id: HarborIssues.looks},
  issues: {(MadeUp.harbor.id, number): HarborIssues.localDatabaseGlance},
  clock: drawingClock(HarborIssues.drawnAt),
);

/// Starts on harbor's Issues, with [overrides], in a window of size
/// [window], a desktop drawing's for null, and opens #6150 in the list's
/// place.
Future<void> openLocalDatabase(
  WidgetTester tester,
  FakeBackend backend, {
  List<Override> overrides = const [],
  Size? window,
}) async {
  await startOnIssues(tester, backend, overrides: overrides, window: window);
  await showIssueTab(tester, IssueTab.community);
  await tester.tap(issueRow(number));
  await settle(tester);
}

/// quayside's comment's words in the issue opened.
Finder get commentText => inIssue(find.text(comment, findRichText: true));

/// harbor's issues, your reply to #6150 waiting for Post, saying [words].
FakeBackend backendReplied(String words) => HarborIssues.backend()
  ..tellIssue(
    MadeUp.harbor.id,
    HarborIssues.localDatabaseGlance.replied(
      IssueReply(words: words, at: HarborIssues.drawnAt),
    ),
  );

/// The words of your reply to the issue opened, on its card, each it waits by;
/// none while none waits.
List<String> repliesWaiting(WidgetTester tester) => [
  for (final card in tester.widgetList<IssueReplyCard>(
    inIssue(find.byType(IssueReplyCard)),
  ))
    card.reply.words,
];

/// Clicks, or taps, ✎ on your reply to the issue opened.
Future<void> editReply(WidgetTester tester) async {
  await tester.tap(buttonIn(inIssue(find.byType(IssueReplyCard)), 'Edit'));
  await settle(tester);
}

/// Your note's card on [words] in the issue's margin.
Finder noteCardOn(String words) => find.descendant(
  of: find.byType(PageMargin),
  matching: find.bySemanticsLabel(RegExp('^Your note on $words')),
);

/// Where [of] stands across the issue's bar, its centre's.
double acrossBar(WidgetTester tester, Finder of) => tester
    .getCenter(find.descendant(of: find.byType(IssueBar), matching: of))
    .dx;

/// [finder] within the issue's margin.
Finder inMargin(Finder finder) =>
    find.descendant(of: find.byType(PageMargin), matching: finder);

/// Threads, in the issue's bar: its button, whose words fold beside a chat,
/// where they would stand over the next one's.
Finder get threadsInHead => find.descendant(
  of: find.byType(IssueBar),
  matching: find.byType(ThreadsToggle),
);

/// Note, in the issue's bar.
Finder get noteInHead =>
    find.descendant(of: find.byType(IssueBar), matching: find.text('Note'));

/// Clicks [words] near their start with Ctrl held, and waits for what it
/// opens.
Future<void> ctrlClickIssueWords(WidgetTester tester, Finder words) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(tester.getTopLeft(words) + const Offset(20, 8));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await settle(tester);
}

/// Send notes, in the issue's bar while a note waits.
Finder get sendNotes => find.descendant(
  of: find.byType(IssueBar),
  matching: find.text('Send notes'),
);

/// The new note's card in the issue's margin.
Finder get marginCard => find.descendant(
  of: find.byType(PageMargin),
  matching: find.byType(NewNoteCard),
);

/// Its card's words.
Finder get marginField =>
    find.descendant(of: marginCard, matching: find.byType(EditableText));

/// Selects [words] in quayside's comment, or in what [text] finds, their
/// first time there, or the one after [after] others, then clicks Note on
/// these words in the bar where you let go, and waits for its card.
Future<void> noteOnWords(
  WidgetTester tester,
  String words, {
  Finder? text,
  int after = 0,
}) async {
  await dragOver(tester, text ?? commentText, words, after: after);
  await settle(tester);
  await tester.tap(inBar(noteWordsLabel));
  await settle(tester);
}

/// Writes [words] in the margin's new note's card and sends it with
/// Ctrl+Enter.
Future<void> sendInMargin(WidgetTester tester, String words) async {
  await tester.enterText(marginField, words);
  await ctrlEnter(tester);
  await settle(tester);
}

/// Where the issue opened marks words a note is on, in the window, a box
/// for each line of them.
List<Rect> marksInIssue(WidgetTester tester) => [
  for (final words in tester.renderObjectList<RenderMarkedWords>(
    inIssue(find.byType(MarkedWords)),
  ))
    if (words.shown > 0)
      for (final mark in words.marked)
        MatrixUtils.transformRect(words.getTransformTo(null), mark),
];

/// Clicks Start in the issue's bar, which opens its sheet.
Future<void> clickStartInHead(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(IssueBar),
      matching: find.text(StartIssueSheet.head),
    ),
  );
  await settle(tester);
}

/// What Start's sheet's box holds.
String askInStart(WidgetTester tester) =>
    heldIn(tester, askFieldIn(startSheet));

/// Clicks Undo in the toast that names where the issue went.
Future<void> undoStart(WidgetTester tester) async {
  await tester.tap(find.text('Undo'));
  await settle(tester);
}

/// The issue opened's box's words.
Finder get boxField => find.descendant(
  of: inIssue(find.byType(IssueBox)),
  matching: find.byType(EditableText),
);

/// Turns the issue opened's box to Note, writes [words] in it and clicks
/// Send note.
Future<void> sendNoteInBox(WidgetTester tester, String words) async {
  await turnBoxTo(tester, BoxSwitch.noteLabel);
  await writeInBox(tester, words);
  await tester.tap(inIssue(find.text(IssueBox.sendNoteLabel)));
  await settle(tester);
}

/// Writes [words] in the issue opened's box, and waits for its buttons to
/// open in under them.
Future<void> writeInBox(WidgetTester tester, String words) async {
  await tester.enterText(boxField, words);
  await settle(tester);
}

/// Turns the issue opened's box to [side], Note or Comment
/// ([BoxSwitch.noteLabel], [BoxSwitch.commentLabel]).
Future<void> turnBoxTo(WidgetTester tester, String side) async {
  await tester.tap(
    find.descendant(of: find.byType(BoxSwitch), matching: find.text(side)),
  );
  await settle(tester);
}

/// Which side the issue opened's box shows, and what it holds.
({ReviewBox? on, String words}) boxShows(WidgetTester tester) => (
  on: tester.widget<BoxSwitch>(inIssue(find.byType(BoxSwitch))).chosen,
  words: tester.widget<EditableText>(boxField).controller.text,
);

/// Opens harbor's #6150 at a glance, by Shift+click on its row.
Future<void> glanceLocalDatabase(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await startOnIssues(tester, backend);
  await showIssueTab(tester, IssueTab.community);
  await shiftClickIssueRow(tester, number);
  await settle(tester);
}

/// Turns the glance's box to Note, writes [words] in it and clicks Send
/// note.
Future<void> sendNoteInGlance(WidgetTester tester, String words) async {
  final box = find.descendant(of: issueGlance, matching: find.byType(IssueBox));
  await turnBoxTo(tester, BoxSwitch.noteLabel);
  await tester.enterText(
    find.descendant(of: box, matching: find.byType(EditableText)),
    words,
  );
  await settle(tester);
  await tester.tap(
    find.descendant(of: box, matching: find.text(IssueBox.sendNoteLabel)),
  );
  await settle(tester);
}

/// The issue's page's thread as the fake keeps it.
List<PageEntry> threadOf(FakeBackend backend) => [
  for (final (page, entry) in backend.pageNotes)
    if (page == FakeBackend.issuePageOf(number)) entry,
];
