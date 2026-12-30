import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show NewThreadBox, ThreadWhole;
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show PostReplyButton;
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show CardFoot;
import 'package:ruddr_flutter/src/widgets/popover.dart' show SheetPanel;

import '../phone/page_screen_test.dart'
    show firstRulePressed, n1OnPhone, n4OnPhone;
import '../phone/review_github_comment_test.dart' show openSheetOn;
import '../phone/review_github_threads_test.dart' show sheetGitHubThread;
import '../phone/review_note_card_test.dart' show inSheetNote;
import '../phone/review_phone_test.dart' show phoneThreads;
import '../phone/review_pull_test.dart' show postAtFoot;
import '../phone/sheet_pulls_down_test.dart' show longThreadBackend, showN4;
import '../phone/sideways_test.dart' show setKeyboard;
import '../shell/page_margin_test.dart' show twoNotesBackend, webWith;
import '../shell/page_threads_one_view_test.dart' show openOverFile, two;
import '../shell/review_notes_test.dart' show line44;
import 'app.dart';
import 'calls.dart' show containerOf;
import 'issue_threads.dart' show backendOn;
import 'issues.dart' show HarborIssues, inStartSheet, showIssueTab;
import 'keys.dart' show findTip;
import 'motion.dart';
import 'page_fixtures.dart';
import 'pages.dart';
import 'phone.dart';
import 'phone_decision.dart';
import 'phone_decision_fixtures.dart';
import 'phone_issues.dart';
import 'pull_asks.dart';
import 'pull_requests.dart';
import 'pull_review_fixtures.dart';
import 'pull_reviews.dart' show inPostSheet, postOnSheet;
import 'review_fixtures.dart';
import 'reviews.dart';
import 'same_threads.dart' show anySheet;
import 'thread_cards.dart' show askDesignPages, fieldOf, talkCardIn;
import 'thread_fixtures.dart';
import 'threads.dart' show cardOf, iconNamed, tapThenSettle;

/// A box you write in on the phone: its field, and by name what stays whole
/// in sight with it.
typedef PhoneBox = ({Finder field, Map<String, Finder> beside});

/// Ten lines, more than most boxes show at once.
const tenLines =
    'Draft line 1.\nDraft line 2.\nDraft line 3.\nDraft line 4.\n'
    'Draft line 5.\nDraft line 6.\nDraft line 7.\nDraft line 8.\n'
    'Draft line 9.\nDraft line 10.';

/// Writes [words] in [box] on a phone [size] large, its status bar
/// [statusBar] px tall over the top, over a keyboard [keyboard] px tall.
Future<void> writeOverKeyboard(
  WidgetTester tester,
  PhoneBox box, {
  required Size size,
  required double keyboard,
  double statusBar = 0,
  String words = tenLines,
}) async {
  setWindowSize(tester, size);
  tester.view.viewPadding = FakeViewPadding(top: statusBar);
  await tester.showKeyboard(box.field);
  setKeyboard(tester, keyboard);
  await restByFrames(tester);
  await tester.enterText(box.field, words);
  await restByFrames(tester);
}

/// Writes [tenLines] in [box] as [writeOverKeyboard] does, and then puts the
/// keyboard down. Returns what of the box and
/// what stays with it wasn't whole in sight, and when; of its own ground
/// round its lines, only where [ground] says so.
Future<List<String>> writeTen(
  WidgetTester tester,
  PhoneBox box, {
  required Size size,
  required double keyboard,
  double statusBar = 0,
  bool ground = true,
}) async {
  await writeOverKeyboard(
    tester,
    box,
    size: size,
    keyboard: keyboard,
    statusBar: statusBar,
  );
  final over = _gone(tester, box, foot: size.height - keyboard);
  setKeyboard(tester, 0);
  await restByFrames(tester);
  final down = _gone(tester, box, foot: size.height);
  return [
    for (final name in over)
      if (ground || name != _boxWhole) '$name over the keyboard',
    for (final name in down) '$name with the keyboard down',
  ];
}

/// Writes [tenLines] in [box] on a phone upright over its keyboard, then
/// turns the phone on its side and back with the keyboard up, and on its
/// side again as the keyboard goes and comes back. Returns what of the box
/// and what stays with it wasn't whole in sight, and when.
Future<List<String>> turnAsYouWrite(WidgetTester tester, PhoneBox box) async {
  const upright = phoneDrawing;
  const sideways = phoneSideways;
  const tall = 300.0;
  const low = 200.0;
  await writeOverKeyboard(tester, box, size: upright, keyboard: tall);
  setWindowSize(tester, sideways);
  setKeyboard(tester, low);
  await restByFrames(tester);
  final turned = _gone(tester, box, foot: sideways.height - low);
  setWindowSize(tester, upright);
  setKeyboard(tester, tall);
  await restByFrames(tester);
  final back = _gone(tester, box, foot: upright.height - tall);
  setWindowSize(tester, sideways);
  setKeyboard(tester, 0);
  await restByFrames(tester);
  final down = _gone(tester, box, foot: sideways.height);
  // It comes up over several frames, as the phone draws it.
  for (var up = 0.0; up < low; up += low / 15) {
    setKeyboard(tester, up);
    await tester.pump(_frame);
  }
  setKeyboard(tester, low);
  await restByFrames(tester);
  final up = _gone(tester, box, foot: sideways.height - low);
  return [
    for (final name in turned) '$name turned on its side',
    for (final name in back) '$name turned back',
    for (final name in down) '$name on its side with the keyboard down',
    for (final name in up) '$name as the keyboard came back',
  ];
}

/// Lets what the keyboard and your words move come to rest, frame by frame
/// as the screen draws it: a sheet or a bar that gives way, then the box,
/// which takes the room it left. As a screen does, it draws a frame only
/// where the app asked for one: at rest, time alone passes.
Future<void> restByFrames(WidgetTester tester) async {
  for (var passed = Duration.zero; passed < motionLimit * 3; passed += _frame) {
    await tester.binding.delayed(_frame);
    if (tester.binding.hasScheduledFrame) await tester.pump();
  }
}

const _frame = Duration(milliseconds: 16);

/// What [_gone] calls the whole box, its ground and all.
const _boxWhole = 'The box';

/// What of [box] isn't whole in sight over the screen's [foot]: cut by the
/// screen or by a scroll it's in, or under something else.
List<String> _gone(WidgetTester tester, PhoneBox box, {required double foot}) {
  final whole = find.ancestor(of: box.field, matching: find.byType(MessageBox));
  return [
    for (final MapEntry(key: name, value: finder) in {
      _boxWhole: whole,
      ...box.beside,
    }.entries)
      if (!_whole(tester, finder, foot: foot)) name,
    if (!_lineInSight(tester, box.field, foot: foot)) 'The line you write',
  ];
}

/// Whether the line with [field]'s caret stands whole in it and in sight
/// over the screen's [foot], as its text is laid out, to half a pixel: a
/// field scrolls to its caret, which is drawn on whole pixels.
bool _lineInSight(WidgetTester tester, Finder field, {required double foot}) {
  final editable = tester.state<EditableTextState>(field).renderEditable;
  final line = _caretLine(tester, field);
  final half = .5 * _scaleOf(editable);
  return _holds(tester.getRect(field), line, within: half) &&
      _holds(_sightOf(tester, field, foot: foot), line, within: half);
}

/// The line [field]'s caret is on, as the screen draws it.
Rect _caretLine(WidgetTester tester, Finder field) {
  final editable = tester.state<EditableTextState>(field).renderEditable;
  final foot = editable
      .getEndpointsForSelection(editable.selection!)
      .last
      .point;
  return Rect.fromPoints(
    editable.localToGlobal(foot - Offset(0, editable.preferredLineHeight)),
    editable.localToGlobal(foot),
  );
}

bool _whole(WidgetTester tester, Finder finder, {required double foot}) =>
    _holds(_sightOf(tester, finder, foot: foot), tester.getRect(finder)) &&
    finder.hitTestable().evaluate().isNotEmpty;

/// How many times its size [box] is drawn, as the phone draws the app.
double _scaleOf(RenderBox box) =>
    (box.localToGlobal(const Offset(0, 1)) - box.localToGlobal(Offset.zero)).dy;

/// Whether [rect] stands between the top and the foot of [room], to
/// [within], a tenth of a pixel unless given, as a box's room holds its
/// lines.
bool _holds(Rect room, Rect rect, {double within = .1}) =>
    rect.top >= room.top - within - .01 &&
    rect.bottom <= room.bottom + within + .01;

/// What shows of the scrolls [finder] is in, between the status bar and the
/// screen's [foot].
Rect _sightOf(WidgetTester tester, Finder finder, {required double foot}) {
  var sight = Rect.fromLTRB(
    0,
    tester.view.viewPadding.top,
    tester.view.physicalSize.width,
    foot,
  );
  for (final view
      in find
          .ancestor(of: finder, matching: find.byType(Scrollable))
          .evaluate()) {
    sight = sight.intersect(tester.getRect(find.byWidget(view.widget)));
  }
  return sight;
}

Finder _in(Finder place, Finder finder) =>
    find.descendant(of: place, matching: finder);

/// The box in [place], with its Send, and with [resolves] its Resolve.
PhoneBox _sends(Finder place, {bool resolves = false}) => (
  field: _in(place, find.byType(EditableText)),
  beside: {
    'Send': _in(place, find.byType(SendButton)),
    if (resolves) 'Resolve': _in(place, findTip('Resolve')),
  },
);

Future<PhoneBox> openChatBox(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: Threaded.backend());
  await readDecisions(tester);
  openChat(tester, Threaded.chat.id);
  await settle(tester);
  return _sends(find.byType(Composer));
}

/// A new chat's box, before its first message starts its agent.
Future<PhoneBox> openNewChatBox(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: Threaded.backend());
  containerOf(tester).read(newChatProvider.notifier).open();
  await settle(tester);
  return _sends(find.byType(Composer));
}

Future<void> _openThreads(WidgetTester tester) async {
  await openChatBox(tester);
  await goThrough(tester, PanelKind.threads);
}

Future<PhoneBox> openThreadCard(WidgetTester tester) async {
  await _openThreads(tester);
  await tapThenSettle(tester, cardOf(Threaded.context));
  return _sends(cardOf(Threaded.context));
}

Future<PhoneBox> openStartThread(WidgetTester tester) async {
  await _openThreads(tester);
  final box = _in(find.byType(NewThreadBox), find.byType(MessageBox));
  return _sends(box);
}

Future<PhoneBox> openThreadScreen(WidgetTester tester) async {
  await openThreadCard(tester);
  await tapThenSettle(tester, iconNamed('Open in the panel'));
  final (:field, :beside) = _sends(find.byType(ThreadWhole));
  return (field: field, beside: {...beside, 'Resolve': findTip('Resolve')});
}

Future<PhoneBox> openDecision(WidgetTester tester) async {
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(),
    PhoneDecisionPage.p13.id,
  );
  return (
    field: decisionField,
    beside: {'Send': onDecision(find.byType(SendButton))},
  );
}

Future<PhoneBox> openOption(WidgetTester tester) async {
  await openDecision(tester);
  await swipeLeft(tester);
  return (field: decisionField, beside: {'Answer': answerButton});
}

Future<PhoneBox> openPageThread(WidgetTester tester) async {
  await showN4(tester, longThreadBackend());
  return _sends(theSheet, resolves: true);
}

Future<PhoneBox> openPageNote(WidgetTester tester) async {
  final web = webWith(n4: n4OnPhone, n1: n1OnPhone);
  await startPhoneWithPage(tester, twoNotesBackend(), web);
  await openPageIn(tester, id: PagesPage.id);
  web.shown.tell(firstRulePressed(web.shown.sizes.last));
  await letPageSettle(tester);
  return _sends(theSheet);
}

Future<PhoneBox> openFileThread(WidgetTester tester) async {
  await openOverFile(tester, two, two[0].words);
  return _sends(anySheet, resolves: true);
}

/// The thread's box in the review's sheet, with its Add note and its Resolve.
PhoneBox get _reviewReply => (
  field: inReviewSheet(find.byType(EditableText)),
  beside: {
    'Add note': inReviewSheet(find.text(CardFoot.addNoteLabel)),
    'Resolve': inReviewSheet(findTip('Resolve')),
  },
);

Future<PhoneBox> openReviewThread(WidgetTester tester) async {
  await openReviewOnPhone(
    tester,
    ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
  );
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
  await letPageSettle(tester);
  return _reviewReply;
}

Future<PhoneBox> openGitHubThread(WidgetTester tester) async {
  await openReviewOnPhone(tester, PullReview.backend());
  await openSheetOn(tester, 'Lines 42–43  picker.dart');
  return (
    field: inReviewSheet(find.byType(EditableText)),
    beside: {
      'Start a review': inReviewSheet(find.text(CardFoot.startLabel)),
      'Resolve here': inReviewSheet(findTip('Resolve here')),
    },
  );
}

/// The box of your talk in that thread, whose two cards scroll as one (A786).
Future<PhoneBox> openTalkOnGitHubThread(WidgetTester tester) async {
  await openReviewOnPhone(tester, PullReview.backend());
  await openSheetOn(tester, 'Lines 42–43  picker.dart');
  await askDesignPages(tester, sheetGitHubThread);
  final talk = talkCardIn(sheetGitHubThread);
  return (
    field: fieldOf(talk),
    beside: {
      'Add note': find.descendant(
        of: talk,
        matching: find.text(CardFoot.addNoteLabel),
      ),
    },
  );
}

Future<PhoneBox> openReviewNote(WidgetTester tester) async {
  await openReviewOnPhone(
    tester,
    PullReview.backend(github: PullReview.githubOf(threads: const [])),
  );
  await openOnPhone(tester, 'picker.dart');
  await tester.longPress(phoneText(line44.trimLeft()));
  await letPageSettle(tester);
  return (
    field: inSheetNote(find.byType(EditableText)),
    beside: {
      'Add note': inSheetNote(find.text('Add note')),
      'Cancel': inSheetNote(find.text('Cancel')),
    },
  );
}

Future<PhoneBox> openSummary(WidgetTester tester) async {
  await openReviewOnPhone(
    tester,
    PullReview.backend(
      thread: [
        ReviewPage.note,
        PullReview.summaryAsked,
        PullReview.summaryDrafted,
        PullReview.lineDrafted,
      ],
      sheet: PullReview.sheetOf(),
    ),
  );
  await tester.tap(postAtFoot);
  await letPageSettle(tester);
  return (
    field: inPostSheet(find.byType(EditableText)),
    beside: {'Post review': postOnSheet},
  );
}

Future<PhoneBox> openIssueReply(WidgetTester tester) async {
  await openLocalDatabaseOnPhone(tester, backendOn());
  await openBox(tester);
  return (
    field: _in(boxSheet, find.byType(EditableText)),
    beside: {'Post reply': _in(boxSheet, find.text(PostReplyButton.label))},
  );
}

Future<PhoneBox> openAsk(WidgetTester tester) async {
  await startOnHarborPhone(tester, HarborAsk.backend(), size: phoneDrawing);
  await pressRowLong(tester, 5602);
  await tapInRowMenu(tester, 'Ask an agent');
  final sheet = find.byType(SheetPanel);
  return (
    field: _in(sheet, find.byType(EditableText)),
    beside: {'New reviewer': _in(sheet, find.textContaining('New reviewer'))},
  );
}

/// The box of Start's sheet on #6158, from its row in harbor's issues.
Future<PhoneBox> openStartBox(WidgetTester tester) async {
  await startOnIssuesPhone(tester, HarborIssues.backend());
  await showIssueTab(tester, IssueTab.community);
  await pressIssueLong(tester, 6158);
  await tapInRowMenu(tester, StartIssueSheet.head);
  return (
    field: inStartSheet(find.byType(EditableText)),
    beside: const <String, Finder>{},
  );
}
