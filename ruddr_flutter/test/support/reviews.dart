import 'dart:math' as math;

import 'package:clock/clock.dart' show Clock;
import 'package:ruddr_client/counts.dart' show withThousands;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/code_grammar.dart' show CodeGrammar;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewLineKind;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayLine;
import 'package:ruddr_flutter/src/shell/page_blocks.dart'
    show PageLook, ReviewBlockRow;
import 'package:ruddr_flutter/src/shell/page_card.dart' show PageCardView;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show CardFoot, CommitWaits, NoteCard, PageBar, ReviewThreadCards;
import 'package:ruddr_flutter/src/shell/path_tree.dart' show PathTreeRow;
import 'package:ruddr_flutter/src/shell/margin.dart'
    show CardHead, MarginThreadCard;
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeWrapButton;
import 'package:ruddr_flutter/src/shell/code_layout.dart'
    show CodeLayout, CodeRowBox;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_history.dart' show ReviewHistory;
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/shell/review_state.dart' show ReviewKey;
import 'package:ruddr_flutter/src/shell/review_tests.dart' show ReviewTestsView;
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;
import 'package:ruddr_flutter/src/shell/decision_thread.dart'
    show WaitingToSend;
import 'package:ruddr_flutter/src/shell/decision_view.dart' show ChoiceMark;
import 'package:ruddr_flutter/src/shell/info_run.dart' show FileName;
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show Fonts;
import 'package:ruddr_flutter/src/widgets/fold.dart' show Fold;
import 'package:ruddr_flutter/src/widgets/buttons.dart'
    show Button, IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/checks_ring.dart' show ChecksRing;
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabFaced, Tabs;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/middle_cut.dart';
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import 'app.dart' show showChat;
import 'captures.dart';
import 'code_cursor.dart' show keptScopes;
import 'motion.dart' show drawnOpacityOf, motionLimit;
import 'descendant.dart';
import 'pages.dart';
import 'review_fixtures.dart';

// A review in the side panel, as its tests show it (A101).

/// Starts the grammars' own thread, on which a long text's colours are
/// read, outside any test's clock: the thread answers in the zone it
/// started in, so one a test's fake clock started answers no later test of
/// its file. A file whose tests let the app read a long change's colours
/// on it starts it first, in `setUpAll`.
Future<void> startCodeThread() => CodeGrammar.shared.readSoon(
  '// The grammars\' own thread starts.\n' * 1000,
  'dart',
);

/// Has the colours the grammars keep of what they read take [bytes] at most
/// ([CodeGrammar.mostKept]), until the test ends.
void roomForColours(int bytes) {
  final had = CodeGrammar.shared.mostKept;
  addTearDown(() => CodeGrammar.shared.mostKept = had);
  CodeGrammar.shared.mostKept = bytes;
}

var _codeThreadAsked = 0;

/// Waits, in the machine's time, until the grammars' own thread has
/// answered all it was asked before now: it answers what nobody waits for in
/// the order it's asked, so such a read asked of it now comes back after
/// theirs. Their answers land in the test's clock as it next pumps.
Future<void> codeThreadAnswered(WidgetTester tester) => tester.runAsync(
  () => CodeGrammar.shared.readAllSoon([
    (
      '// The grammars\' own thread is asked ${++_codeThreadAsked}.\n' * 1000,
      'dart',
    ),
  ]),
);

/// Starts the app as a desktop drawing on [backend], [size] big, with
/// Design pages open, as a page's tests do; in [frame], a desktop's window,
/// whose lines beside the panel take a drag, when given; telling the time by
/// [clock], else a page's tests'.
Future<void> startWithReview(
  WidgetTester tester,
  FakeBackend backend, {
  WindowFrame? frame,
  Size size = desktopDrawing,
  Clock? clock,
  List<Override> overrides = const [],
}) => startWithPage(
  tester,
  backend,
  FakePageWeb(),
  frame: frame,
  size: size,
  clock: clock,
  overrides: overrides,
);

/// Opens the review in the side panel, docked, and waits out what it moves.
Future<void> openReviewDocked(WidgetTester tester) =>
    openPageIn(tester, id: ReviewPage.id);

/// Opens the review given the window, as Expand does, and waits out what it
/// moves.
Future<void> openReviewExpanded(WidgetTester tester) =>
    openPageExpanded(tester, id: ReviewPage.id);

/// Presses the key named [name] over the review's list, and waits out what that
/// moves.
Future<void> pressReviewKey(WidgetTester tester, String name) async {
  // Its tab, whose middle may lie between its icon and its count.
  await tester.tap(
    find
        .ancestor(of: reviewKey(name), matching: find.byType(GestureDetector))
        .first,
  );
  await letPageSettle(tester);
}

/// Opens the review given the window, then the file [name] in its list's Files, as
/// a PR's opens on its Conversation, its list on Threads (github-prs/p3 A;
/// review-list/p1 A), and waits out what that moves.
Future<void> openReviewOnFile(WidgetTester tester, String name) async {
  await openReviewExpanded(tester);
  await pressReviewKey(tester, 'Files');
  await tester.tap(inReviewList(find.text(name)).first);
  await letPageSettle(tester);
}

/// Opens the review in the side panel, docked, then the file [name] in its
/// list's Files, which its button shows in the code's place, and waits out what
/// that moves.
Future<void> openReviewDockedOnFile(WidgetTester tester, String name) async {
  await openReviewDocked(tester);
  await showReviewList(tester);
  await pressReviewKey(tester, 'Files');
  await tester.tap(inReviewList(find.text(name)).first);
  await letPageSettle(tester);
}

/// The review's pane.
Finder get theReview => find.byType(ReviewPane);

/// Clicks the list's button of a review docked beside its chat, whose list
/// stands folded, and waits out what that moves.
Future<void> showReviewList(WidgetTester tester) async {
  await tester.tap(listButton);
  await letPageSettle(tester);
}

/// The list's button at the review's head's left, which shows the list or
/// folds it (A156; round 4's rule 18).
Finder get listButton => inReview(
  find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost &&
        widget.label == 'The list: Files, Threads and Commits',
  ),
);

/// What [finder] finds in the review's pane.
Finder inReview(Finder finder) => descendant(of: theReview, matching: finder);

/// Your words [words] in a thread of the review, where they can wait for Send
/// notes or Ask an agent.
Finder reviewThreadWords(String words) => inReview(
  find.descendant(
    of: find.byType(WaitingToSend),
    matching: find.textContaining(words),
  ),
);

/// The review's list, and what [finder] finds in it.
Finder get reviewList => inReview(find.byType(ReviewList));
Finder inReviewList(Finder finder) =>
    descendant(of: reviewList, matching: finder);

/// The key named [name] over the review's list, an icon whose name is its tip
/// (design page 155).
Finder reviewKey(String name) => inReviewList(
  find.byWidgetPredicate((widget) => widget is TabFaced && widget.name == name),
);

/// What each key over the review's list reads, from the first: its name, then its
/// mark, ○ for the ring of its checks, and how many it holds, as `Checks ✕ 1`.
List<String> reviewKeysRead(WidgetTester tester) =>
    keysReadIn(tester, reviewList);

/// What each key in [list], a review's list, reads, as [reviewKeysRead] does.
List<String> keysReadIn(WidgetTester tester, Finder list) => [
  for (final element in descendant(
    of: list,
    matching: find.byType(TabFaced),
  ).evaluate())
    _keyRead(element),
];

/// The ink of how many the key named [name] over the review's list holds.
Color? keyCountInk(WidgetTester tester, String name) => tester
    .widget<Text>(descendant(of: reviewKey(name), matching: find.byType(Text)))
    .style
    ?.color;

String _keyRead(Element key) => [
  (key.widget as TabFaced).name,
  for (final part
      in find
          .descendant(
            of: itself(key),
            matching: find.byWidgetPredicate(
              (widget) => widget is Text || widget is ChecksRing,
            ),
          )
          .evaluate())
    switch (part.widget) {
      Text(:final data?) => data,
      _ => '○',
    },
].join(' ');

/// The key the review's list is on, by its name.
String reviewKeyChosen(WidgetTester tester) => tester
    .widget<Tabs<ReviewKey>>(inReviewList(find.byType(Tabs<ReviewKey>)))
    .chosen
    .label;

/// The rows of the review's list that are lit, by what screen readers hear of
/// each: the one open at the right, alone (review-list/p1 A).
List<String> reviewRowsLit(WidgetTester tester) => [
  for (final element in inReviewList(
    find.byWidgetPredicate(
      (widget) => switch (widget) {
        ListButton(:final selected) => selected ?? false,
        PathTreeRow(:final selected) => selected,
        _ => false,
      },
    ),
  ).evaluate())
    switch (element.widget) {
      ListButton(:final label) => label ?? '',
      final widget => (widget as PathTreeRow).label,
    },
];

/// The text reading [words], as [find.text] finds it, a mark drawn among
/// them aside: a thread's row's file's mark (A276; review.md, *File
/// icons*), before its name.
Finder findWords(String words) => find.byWidgetPredicate(
  (widget) =>
      widget is Text &&
      (widget.data ??
              widget.textSpan?.toPlainText(includePlaceholders: false)) ==
          words,
);

/// The review's code, and what [finder] finds in it: its own, not the code
/// view History opens a commit's file in under its row (A296), nor the one
/// the Tests view opens a test's lines in (A364).
Finder get reviewCode => inReview(
  find.byElementPredicate(
    (element) =>
        element.widget is ReviewCode &&
        element.findAncestorWidgetOfExactType<ReviewHistory>() == null &&
        element.findAncestorWidgetOfExactType<ReviewTestsView>() == null,
  ),
);

/// A thread alone in the review's code's place, its file no longer in the
/// review or on the review itself (review.md, *Round 5*'s *Threads*), and
/// what [finder] finds in it.
Finder get threadAlone => inReview(find.bySemanticsLabel('The thread'));
Finder inThreadAlone(Finder finder) =>
    descendant(of: threadAlone, matching: finder);

/// The Threads key in the review's list, whatever it counts (A151).
Finder get threadsKey => reviewKey('Threads');
Finder inReviewCode(Finder finder) =>
    descendant(of: reviewCode, matching: finder);

/// The card of the thread your note [note] starts, open in the review's
/// code, wherever it stands; and whether you're in its thread, as its ring
/// says (review-threads/p1 A: every thread not resolved stands open, the
/// one you're in in its ring).
Finder noteCardOf(String note) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is NoteCard && widget.thread.note?.id == note,
  ),
);
bool inThreadOf(WidgetTester tester, String note) =>
    tester.widget<NoteCard>(noteCardOf(note)).focused;

/// Puts you in the thread of [card], standing open in the review
/// (review-threads/p1 A), by a click on its head's words, and waits out what
/// that moves. In it already, as after you wrote in its box, that click would
/// take you out of it, so there's none. Of a thread's two cards, the first one's
/// head is the thread's (thread-apart/p1 A).
Future<void> openWhole(WidgetTester tester, Finder card) async {
  final threads = find.byType(MarginThreadCard);
  final thread = [
    ...descendant(of: card, matching: threads, matchRoot: true).evaluate(),
    ...find.ancestor(of: card, matching: threads).evaluate(),
  ].first;
  if ((thread.widget as MarginThreadCard).focused) return;
  final cards = find.ancestor(
    of: card,
    matching: find.byType(ReviewThreadCards),
  );
  final head = descendant(
    of: cards.evaluate().isEmpty ? card : cards,
    matching: find.byType(CardHead),
  );
  await tester.tap(descendant(of: head, matching: find.byType(RichText)).first);
  await letPageSettle(tester);
}

/// The review's code's view, where its rows show.
Finder get reviewCodeView => _viewOf(reviewCode);

/// The view of the code [code] finds, the review's or Files', where its
/// rows show.
Finder _viewOf(Finder code) => descendant(
  of: code,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  ),
).first;

/// The scroll of the review's code, down its lines.
ScrollPosition codeScrollOf(WidgetTester tester) =>
    tester.state<ScrollableState>(reviewCodeView).position;

/// The scroll of the code [code] finds, down its lines.
ScrollPosition codeScrollIn(WidgetTester tester, Finder code) =>
    tester.state<ScrollableState>(_viewOf(code)).position;

/// The layout of the code [code] finds, where its rows stand and how tall.
CodeLayout codeLayoutIn(WidgetTester tester, Finder code) => tester
    .widget<CodeRowBox>(
      descendant(
        of: code,
        matching: find.byType(CodeRowBox, skipOffstage: false),
        skipOffstage: false,
      ).first,
    )
    .layout;

/// How many of the lines of the code [code] finds its view holds, with the
/// room Flutter's lists build ahead of it above and under it: as many as
/// that room spans, and one more for the line cut at each of its ends.
int codeLinesHeld(WidgetTester tester, Finder code) =>
    ((tester.getSize(code).height +
                2 * RenderAbstractViewport.defaultCacheExtent) /
            codeLineHeight)
        .ceil() +
    1;

/// How many lines the view of the code [code] finds holds, and two more,
/// one cut at either end: as many rows as a run of them moves at once as it
/// opens or folds (A163; A296).
int codeViewLines(WidgetTester tester, Finder code) =>
    (codeScrollIn(tester, code).viewportDimension / codeLineHeight).ceil() + 2;

/// How many lines the views within [codeViewsBeyond] of the view of the
/// code [code] finds hold, each side, a line cut at either end: as many as
/// it measures around its view at once (A164).
int codeWindowLines(WidgetTester tester, Finder code) =>
    (1 + 2 * codeViewsBeyond) *
        (codeScrollIn(tester, code).viewportDimension / codeLineHeight).ceil() +
    2;

/// How many of its rows the review's code has built, whether they show or
/// not, and how many of its lines its view and the list's cache past it at
/// either end hold.
({int built, int holds}) codeRowsBuilt(WidgetTester tester) => (
  built: descendant(
    of: reviewCode,
    matching: find.byType(CodeRowBox, skipOffstage: false),
    skipOffstage: false,
  ).evaluate().length,
  holds:
      ((codeScrollOf(tester).viewportDimension +
                  2 * RenderAbstractViewport.defaultCacheExtent) /
              codeLineHeight)
          .ceil(),
);

/// Each frame from now, as a click or a tap was just sent, until what it
/// moves has ended: how far down the window [row]'s top stands, and whether
/// [held], what the click opens or folds away, shows.
Future<List<({double top, bool held})>> framesAsItMoves(
  WidgetTester tester,
  Finder row, {
  required Finder held,
}) async {
  final step = Motion.full.short ~/ 10;
  ({double top, bool held}) read() =>
      (top: tester.getRect(row).top, held: held.evaluate().isNotEmpty);
  await tester.pump();
  final frames = [read()];
  for (var passed = Duration.zero; passed <= motionLimit; passed += step) {
    await tester.pump(step);
    frames.add(read());
  }
  await letPageSettle(tester);
  return frames..add(read());
}

/// Matches the frames [framesAsItMoves] gives of a row that stands at
/// [stood] on each of them, while what it holds folds away: showing on the
/// first, or, [atOnce], gone by then, and gone on the last.
Matcher foldsUnderARowAt(double stood, {bool atOnce = false}) =>
    _framesOfARowAt(stood, first: !atOnce, last: false);

/// As [foldsUnderARowAt], while what it holds opens: showing on the last,
/// and, [atOnce], on the first.
Matcher opensUnderARowAt(double stood, {bool atOnce = false}) =>
    _framesOfARowAt(stood, first: atOnce ? true : null, last: true);

Matcher _framesOfARowAt(double stood, {bool? first, required bool last}) =>
    isA<List<({double top, bool held})>>()
        .having(
          (frames) => [for (final frame in frames) frame.top],
          "the row's top on each frame",
          everyElement(moreOrLessEquals(stood)),
        )
        .having(
          (frames) => frames.first.held,
          'what it holds showing on the first frame',
          first ?? anything,
        )
        .having(
          (frames) => frames.last.held,
          'what it holds showing at rest',
          last,
        );

/// How much of the review's code's view its rows stand in drawing nothing
/// there: neither a line's words, a ground that shows, a fold, a reviewed
/// change's row, a file's head nor its end once known, as a row standing
/// for lines it draws no ground of would. A line's ground is read as it's painted now, its
/// colour's opacity ([RenderCodeLine.groundShown]).
double codeBlankIn(WidgetTester tester) {
  final view = tester.getRect(reviewCodeView);
  var blank = 0.0;
  for (final row in descendant(
    of: reviewCode,
    matching: find.byType(CodeRowBox, skipOffstage: false),
    skipOffstage: false,
  ).evaluate()) {
    final box = row.renderObject! as RenderBox;
    final shown = (box.localToGlobal(Offset.zero) & box.size).intersect(view);
    if (shown.height <= 0 || shown.width <= 0) continue;
    // The row's own elements, out of sight too, walked from the row rather
    // than found again in the whole tree (A325's map, change 2; L410).
    final inRow = collectAllElementsFrom(row, skipOffstage: false).toList();
    final drawsRow = inRow.any(
      (element) => switch (element.widget) {
        ReviewRemovedRow() || ReviewFoldRow() || ReviewHeadRow() => true,
        // A file's end, known, is its room with no words in it
        // (review-eof/p1 A), not a row yet to draw.
        ReviewFileEndRow(:final end) => end.known,
        _ => false,
      },
    );
    final drawsLine = inRow
        .where((element) => element.widget is LinePaint)
        .any(
          (paint) =>
              (paint.widget as LinePaint).texts > 0 ||
              ((paint.renderObject! as RenderCodeLine).groundShown?.a ?? 0) > 0,
        );
    if (!drawsRow && !drawsLine) blank += shown.height;
  }
  return blank;
}

/// What the review's code shows at its worst in the frames of what moves it
/// now: the most rows it built in any of them ([codeRowsBuilt]), and the
/// most of its view its rows stood in drawing nothing ([codeBlankIn]); this
/// frame's, then each as a frame of the screen's passes, until motion.md's
/// limit has.
Future<({int built, double blank})> codeAsItMoves(WidgetTester tester) async {
  final step = Motion.full.short ~/ 10;
  await tester.pump();
  var built = codeRowsBuilt(tester).built;
  var blank = codeBlankIn(tester);
  for (var passed = Duration.zero; passed <= motionLimit; passed += step) {
    await tester.pump(step);
    built = math.max(built, codeRowsBuilt(tester).built);
    blank = math.max(blank, codeBlankIn(tester));
  }
  return (built: built, blank: blank);
}

/// Scrolls the code [code] finds down a view at a time, [views] times,
/// each laid out as it comes; the most lines one of them measured (A164).
Future<int> codeMeasuredByViews(
  WidgetTester tester,
  Finder code,
  int views,
) async {
  var most = 0;
  for (var view = 0; view < views; view++) {
    final scroll = codeScrollIn(tester, code);
    final before = codeLayoutIn(tester, code).linesMeasured;
    scroll.jumpTo(
      math.min(
        scroll.pixels + scroll.viewportDimension,
        scroll.maxScrollExtent,
      ),
    );
    await tester.pump();
    most = math.max(most, codeLayoutIn(tester, code).linesMeasured - before);
  }
  return most;
}

/// Takes the review's code to its foot, its list learning its height as it
/// builds what it comes to, and waits out what that moves.
Future<void> takeCodeToFoot(WidgetTester tester) =>
    takeCodeInToFoot(tester, reviewCode);

/// Takes the code [code] finds to its foot, as [takeCodeToFoot] does: its
/// end at its view's foot, short of the room past it ([codeFootIn]).
Future<void> takeCodeInToFoot(WidgetTester tester, Finder code) async {
  final scroll = codeScrollIn(tester, code);
  for (var jumps = 0; jumps < 10; jumps++) {
    final foot = codeFootIn(tester, code);
    if ((scroll.pixels - foot).abs() < .01) break;
    scroll.jumpTo(foot);
    await tester.pump();
  }
  await letPageSettle(tester);
}

/// Scrolls the code [code] finds down to its foot a screen at a time, so that
/// each of its lines is built on the way, and waits out what that moves.
Future<void> readCodeInToFoot(WidgetTester tester, Finder code) async {
  final scroll = codeScrollIn(tester, code);
  while (codeFootIn(tester, code) - scroll.pixels > .01) {
    scroll.jumpTo(
      math.min(
        scroll.pixels + scroll.viewportDimension,
        codeFootIn(tester, code),
      ),
    );
    await tester.pump();
  }
  await letPageSettle(tester);
}

/// How far down the code [code] finds stands with its end at its view's
/// foot, the room under its last row there: as far as it scrolls, short of
/// the room past its end ([CodeRoomPast]), which it can scroll into as VS
/// Code's code does, as tall as that stands; all of it where its rows stand
/// among others', with no such room, as History's.
double codeFootIn(WidgetTester tester, Finder code) {
  final scroll = codeScrollIn(tester, code);
  final room = descendant(
    of: descendant(
      of: code,
      matching: find.byType(CodeRoomPast, skipOffstage: false),
      skipOffstage: false,
    ),
    matching: find.byType(SizedBox, skipOffstage: false),
    skipOffstage: false,
  );
  if (room.evaluate().isEmpty) return scroll.maxScrollExtent;
  return scroll.maxScrollExtent - tester.getSize(room).height;
}

/// Every text of the review's list, in its order: what's left and its lines, its
/// keys, each as [reviewKeysRead] reads it, then each group's heading and count,
/// each row's name and count; not a file's folder, which its width cuts.
List<String> reviewListed(WidgetTester tester) => [
  for (final element in inReviewList(
    find.byWidgetPredicate((widget) => widget is Text || widget is TabFaced),
  ).evaluate())
    if (element.widget is TabFaced)
      _keyRead(element)
    else if (!isCutAway(element) &&
        element.findAncestorWidgetOfExactType<TabFaced>() == null)
      switch (element.widget as Text) {
        final text =>
          text.data ?? text.textSpan!.toPlainText(includePlaceholders: false),
      },
];

/// What the review's list says of the threads under [heading], and of those
/// after them: the heading, how many stand there, then each one's texts.
List<String> listedUnder(WidgetTester tester, String heading) =>
    reviewListed(tester).skipWhile((each) => each != heading).toList();

/// Whether [text] is cut to its width as a file's folder is, any
/// [MiddleCut]'s but a [FileName]'s name, which the lists read whole.
bool isCutAway(Element text) {
  final cut = text.findAncestorWidgetOfExactType<MiddleCut>();
  return cut != null &&
      text.findAncestorWidgetOfExactType<FileName>()?.name != cut.text;
}

/// Every text of [finder]'s, joined by spaces, but the empty ones, the + a
/// line under the pointer shows in its gutter ([NotePlus]), which is the
/// pointer's, and the divider its change folds into, which stands over the
/// line as a row of its own ([ReviewRemovedRow]).
String _textsOf(WidgetTester tester, Finder finder) {
  final plus = descendant(
    of: descendant(
      of: finder,
      matching: find.byWidgetPredicate(
        (widget) => widget is NotePlus || widget is ReviewRemovedRow,
      ),
    ),
    matching: find.byType(Text),
  ).evaluate().toSet();
  return [
    for (final element in descendant(
      of: finder,
      matching: find.byType(Text),
    ).evaluate())
      if (!plus.contains(element))
        switch (element.widget) {
          final Text text =>
            text.data ?? text.textSpan!.toPlainText(includePlaceholders: false),
          _ => '',
        },
  ].where((text) => text.trim().isNotEmpty).join(' ');
}

/// Each row of the code, in its order: a line as its gutter's number, its
/// sign and its text read, then what stands at its end, as show diff; a
/// fold as how many lines it folds, a reviewed change that only removes
/// lines as how many it removes, a file's head as its path and how many
/// changes show; a block of a Markdown file's page as its sign and its words,
/// those that went of them in `[-…-]` and those that came in `{+…+}`
/// ([wordsAsMarked]).
List<String> codeShown(WidgetTester tester) => codeShownIn(tester, reviewCode);

/// What [codeShown] reads, in the code [code] finds.
List<String> codeShownIn(WidgetTester tester, Finder code) {
  final rows = descendant(
    of: code,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is ReviewLineRow ||
          widget is ReviewPhoneLine ||
          widget is ReviewBlockRow ||
          widget is ReviewFoldRow ||
          widget is ReviewRemovedRow ||
          widget is ReviewHeadRow,
    ),
  );
  return [for (final row in rows.evaluate()) _rowTextsOf(tester, itself(row))];
}

/// Every text of the row [row] finds, joined by spaces, but the empty
/// ones: a line's number and sign as its one piece draws them
/// ([RenderCodeLine]), then its text.
String _rowTextsOf(WidgetTester tester, Finder row) {
  // A fold, as how many lines it folds and the line that opens the scope
  // it hides, or the phone's, the symbol after it, its buttons aside; what
  // it says as its lines are read, as said.
  if (tester.widget(row)
      case ReviewFoldRow(fold: final CodeFold fold, :final symbol, :final scope)
      when descendant(
        of: row,
        matching: find.byType(OnItsWayLine),
      ).evaluate().isEmpty) {
    final lines = fold.hides ?? fold.lines;
    return [
      '${withThousands(lines)} ${lines == 1 ? 'line' : 'lines'}',
      ?(scope?.trim() ?? symbol),
    ].join(' ');
  }
  final drawn = descendant(of: row, matching: find.byType(LinePaint));
  if (drawn.evaluate().isEmpty) return _textsOf(tester, row);
  final line = tester.renderObject<RenderCodeLine>(drawn);
  return [
    line.numberShown,
    line.signShown,
    if (tester.widget(row) is ReviewBlockRow)
      _blockTextsOf(tester, row)
    else
      _textsOf(tester, row),
  ].where((text) => text.trim().isNotEmpty).join(' ');
}

/// Every text of the page's block [row] finds, joined by spaces, its words as
/// their grounds mark them ([wordsAsMarked]).
String _blockTextsOf(WidgetTester tester, Finder row) {
  final palette = Palette.of(tester.element(row));
  return [
    for (final text in tester.widgetList<RichText>(
      descendant(of: row, matching: find.byType(RichText)),
    ))
      _groundedIn(text.text, {
        PageLook.wentGround(palette): '-',
        PageLook.cameGround(palette): '+',
      }).map(wordsAsMarked).join(),
  ].where((text) => text.trim().isNotEmpty).join(' ');
}

/// [span]'s runs of words, each with the mark its ground has among [marks],
/// none for any other.
List<(String, String)> _groundedIn(InlineSpan span, Map<Color, String> marks) {
  final runs = <(String, String)>[];
  void walk(InlineSpan each, Color? around) {
    if (each is! TextSpan) return;
    final ground = each.style?.backgroundColor ?? around;
    if (each.text case final text? when text.isNotEmpty) {
      final mark = marks[ground] ?? '';
      if (runs.lastOrNull case (final last, final words) when last == mark) {
        runs.last = (mark, '$words$text');
      } else {
        runs.add((mark, text));
      }
    }
    for (final child in each.children ?? const <InlineSpan>[]) {
      walk(child, ground);
    }
  }

  walk(span, null);
  return runs;
}

/// A run of a page's words as its test reads it: in `[-…-]` where its mark says
/// that it went, in `{+…+}` where it came.
String wordsAsMarked((String, String) run) => switch (run) {
  ('-', final words) => '[-$words-]',
  ('+', final words) => '{+$words+}',
  (_, final words) => words,
};

/// The room of the end of the file at [path] under its last line, its
/// words none (review-eof/p1 A).
Finder codeFileEnd(String path) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewFileEndRow && widget.end.file.path == path,
  ),
);

/// The head of the file at [path] in the review's code.
Finder fileHeadAt(String path) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewHeadRow && widget.head.file.path == path,
  ),
);

/// The line row of the code reading [text], in one row or wrapped into
/// several (A134).
Finder codeLine(String text) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewLineRow && widget.row.line.text == text,
  ),
);

/// Where what [finder] finds stands in the code [code] finds, from its top
/// left, in the code's own pixels: the window's zoom left out, as the
/// drawings measure them.
Rect rectInCode(WidgetTester tester, Finder code, Finder finder) {
  final box = tester.renderObject<RenderBox>(code);
  final at = tester.getRect(finder);
  return Rect.fromPoints(
    box.globalToLocal(at.topLeft),
    box.globalToLocal(at.bottomRight),
  );
}

/// The rows of the line of code [line] finds, the desktop's or the
/// phone's, in order, as it wraps, in [code]'s own pixels ([rectInCode]):
/// each one's text, the room its row gives it, and where its last
/// character ends.
List<({String text, Rect room, double end})> codeRowsIn(
  WidgetTester tester,
  Finder code,
  Finder line,
) {
  final rows = descendant(
    of: descendant(of: line, matching: find.byType(LinePaint)),
    matching: find.byType(RichText),
  );
  return [
    for (final row in rows.evaluate()) _codeRowOf(tester, code, itself(row)),
  ];
}

({String text, Rect room, double end}) _codeRowOf(
  WidgetTester tester,
  Finder code,
  Finder row,
) {
  final paragraph = tester.renderObject<RenderParagraph>(row);
  final text = paragraph.text.toPlainText();
  final right = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: text.length),
      )
      .fold(0.0, (end, each) => math.max(end, each.right));
  return (
    text: text,
    room: rectInCode(tester, code, row),
    end: tester
        .renderObject<RenderBox>(code)
        .globalToLocal(paragraph.localToGlobal(Offset(right, 0)))
        .dx,
  );
}

/// The line row of the code at line [number] of [path], at its head: the
/// review's, or the one [code] finds, as History's.
Finder codeLineAt(String path, int number, {Finder? code}) => descendant(
  of: code ?? reviewCode,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is ReviewLineRow &&
        widget.row.file.path == path &&
        widget.row.line.newLine == number,
  ),
);

/// The + in the gutter of the code's line reading [text], as it stands
/// under the pointer (A358), and every + the code shows.
Finder notePlusOn(String text) =>
    descendant(of: codeLine(text), matching: find.byType(NotePlus));
Finder get notePluses => inReviewCode(find.byType(NotePlus));

/// How far the code's one + stands grown now, from 1 at rest to
/// [NotePlus.raised] under the pointer.
double notePlusScale(WidgetTester tester) => tester
    .widget<ScaleTransition>(
      descendant(of: notePluses, matching: find.byType(ScaleTransition)),
    )
    .scale
    .value;

/// The text of a line of code reading [text]: its one paragraph, or, as
/// the line wraps into rows (A134), its first row's; on the phone, whose
/// lines stand past their spaces, [text] read past them too.
Finder lineTextReading(String text) => find.byElementPredicate((element) {
  final widget = element.widget;
  if (widget is! RichText) return false;
  if (widget.text.toPlainText(includePlaceholders: false) == text) return true;
  Element? line;
  element.visitAncestorElements((ancestor) {
    if (ancestor.widget is! ReviewLineRow &&
        ancestor.widget is! ReviewPhoneLine) {
      return true;
    }
    line = ancestor;
    return false;
  });
  final row = line;
  final reads = switch (row?.widget) {
    ReviewLineRow(:final row) => row.line.text == text,
    ReviewPhoneLine(:final row) =>
      row.line.text == text || row.line.text.trimLeft() == text,
    _ => false,
  };
  if (row == null || !reads) return false;
  // Its first row's paragraph, the first under its line.
  Element? first;
  void visit(Element each) {
    if (first != null) return;
    if (each.widget is RichText) {
      first = each;
      return;
    }
    each.visitChildElements(visit);
  }

  row.visitChildElements(visit);
  return identical(first, element);
});

/// How the line reading [text] is drawn: whether its change is marked,
/// whether it's the change in front of you, and whether its gutter is
/// ringed.
ReviewLineRow lineRowOf(WidgetTester tester, String text) =>
    tester.widget<ReviewLineRow>(codeLine(text));

/// What the line reading [text] in the review's code draws in its theme's
/// accent, as a canvas records it, to its screen's 8 bits: whether its
/// change's box has its edge in the accent, how opaque the accent's halo
/// around the box is, from 0 for none to 1, and whether a bar of the
/// accent runs down the line's start.
({bool edge, double halo, bool bar}) accentOn(
  WidgetTester tester,
  String text,
) {
  final line = descendant(of: codeLine(text), matching: find.byType(LinePaint));
  final height = tester.renderObject<RenderBox>(line).size.height;
  final drawn = _accentDrawnBy(tester, line);
  final (:edge, :halo) = _ringOf(drawn);
  return (
    edge: edge,
    halo: halo,
    bar: drawn.any(
      (paint) =>
          paint.call.memberName == #drawRect &&
          paint.alpha == 0xFF &&
          (paint.call.positionalArguments.first as Rect).left == 0 &&
          (paint.call.positionalArguments.first as Rect).height == height,
    ),
  );
}

/// What [row], a row of the review's code its change's box stands on, as a
/// folded file's divider or a reviewed change's removed lines folded
/// into one, draws in its theme's accent, as [accentOn] reads a line's:
/// whether the box's edge is in the accent, and how opaque the accent's
/// halo around it is, from 0 for none to 1.
({bool edge, double halo}) boxRingOn(WidgetTester tester, Finder row) =>
    _ringOf(_accentDrawnBy(tester, row));

/// The paints in its theme's accent, to its screen's 8 bits, that what
/// [finder] finds draws, as a canvas records them, each with the call that
/// drew it and its alpha.
List<({Invocation call, int alpha})> _accentDrawnBy(
  WidgetTester tester,
  Finder finder,
) {
  final accent = Palette.of(tester.element(finder)).accent;
  final canvas = TestRecordingCanvas();
  final context = TestRecordingPaintingContext(canvas);
  tester.renderObject<RenderBox>(finder).paint(context, Offset.zero);
  context.dispose();
  return [
    for (final call in canvas.invocations)
      for (final argument in call.invocation.positionalArguments)
        if (argument is Paint &&
            argument.color.toARGB32() & 0xFFFFFF ==
                accent.toARGB32() & 0xFFFFFF)
          (call: call.invocation, alpha: argument.color.toARGB32() >>> 24),
  ];
}

/// Whether [drawn], a row's accent paints, edge a box in the accent, and how
/// opaque the accent's halo around it is.
({bool edge, double halo}) _ringOf(List<({Invocation call, int alpha})> drawn) {
  final halo = [
    for (final paint in drawn)
      if (paint.alpha > 0 && paint.alpha < 0xFF) paint.alpha,
  ];
  return (
    edge: drawn.any(
      (paint) => paint.call.memberName != #drawRect && paint.alpha == 0xFF,
    ),
    halo: halo.isEmpty ? 0 : halo.reduce(math.max) / 0xFF,
  );
}

/// The numbers of the lines whose gutter is ringed, in their order.
List<int?> ringedLines(WidgetTester tester) => [
  for (final row in tester.widgetList<ReviewLineRow>(
    inReviewCode(find.byType(ReviewLineRow)),
  ))
    if (row.ringed != null) row.row.line.number,
];

/// What the code's lines say of their same change (S201; [CodeSameChange]),
/// in their order: each line's text, and what it says, as
/// `same change ×2`.
List<(String, String)> sameChangesSaid(WidgetTester tester) => [
  for (final element in inReviewCode(
    find.textContaining('same change ×'),
  ).evaluate())
    (
      element.findAncestorWidgetOfExactType<ReviewLineRow>()!.row.line.text,
      (element.widget as Text).data!,
    ),
];

/// The pill at the code's foot, and what it reads, as `1 of 2`.
Finder get reviewPill => inReview(find.byType(ReviewPill));
Finder inReviewPill(Finder finder) =>
    find.descendant(of: reviewPill, matching: finder);
String pillOf(WidgetTester tester) => tester
    .widget<Text>(
      descendant(
        of: reviewPill,
        matching: find.byWidgetPredicate(
          (widget) => widget is Text && widget.textSpan != null,
        ),
      ),
    )
    .textSpan!
    .toPlainText();

/// The change's box on the line reading [text], its change's first
/// changed line, or its first added line once it's accepted (A150).
Finder boxOn(String text) => descendant(
  of: codeLine(text),
  matching: find.bySemanticsLabel(RegExp(r'^(Mark reviewed|Reviewed)$')),
);

/// What the change's box on the line reading [text] shows as it rests
/// ([boxOn]), what it draws whole: `green check`, the check in the
/// positive's colour, or `box`, the decision's empty checkbox; anything
/// else as it is.
String boxShown(WidgetTester tester, String text) =>
    checkShownIn(tester, boxOn(text));

/// What the box or mark [mark] finds shows as it rests ([ReviewCheck]):
/// `green check`, `box` or `dot`, the accent's, from what it draws whole.
String checkShownIn(WidgetTester tester, Finder mark) {
  final palette = Palette.of(tester.element(mark));
  return [
    for (final fade in tester.widgetList<Opacity>(
      descendant(of: mark, matching: find.byType(Opacity)),
    ))
      if (fade.opacity == 1)
        switch (fade.child) {
          final Glyph glyph
              when glyph.data == Glyphs.check &&
                  glyph.color == palette.positive =>
            'green check',
          SizedBox(child: ChoiceMark(picked: false)) => 'box',
          ReviewRingCheck(:final ring, grown: 1) when ring == palette.accent =>
            'check in its accent ring',
          Container(
            decoration: BoxDecoration(shape: BoxShape.circle, :final color),
          )
              when color == palette.accent =>
            'dot',
          final other => '$other',
        },
  ].join(', ');
}

/// How far the one box or mark [mark] finds stands checked now
/// ([ReviewCheck]): how opaque its green check is drawn, 0 while it draws
/// none.
double checkFillIn(WidgetTester tester, Finder mark) {
  final palette = Palette.of(tester.element(mark));
  for (final fade in tester.widgetList<Opacity>(
    descendant(of: mark, matching: find.byType(Opacity)),
  )) {
    if (fade.child case final Glyph glyph
        when glyph.data == Glyphs.check && glyph.color == palette.positive) {
      return fade.opacity;
    }
  }
  return 0;
}

/// The ground the line reading [text] is drawn on now, by its one piece
/// ([RenderCodeLine]); none for none.
Color? groundOn(WidgetTester tester, String text) => tester
    .renderObject<RenderCodeLine>(
      descendant(of: codeLine(text), matching: find.byType(LinePaint)),
    )
    .groundShown;

/// Where the ink of the code's line reading [text] starts across [painted],
/// as the window paints it ([paintWindow]): the first point along the
/// middle of its text's first row, from where that row is laid out, that
/// stands out from its ground there.
double inkStartOn(WidgetTester tester, PaintedWindow painted, String text) {
  final row = tester.getRect(
    descendant(of: codeLine(text), matching: find.byType(RichText)).first,
  );
  final y = row.center.dy;
  final ground = painted.at(Offset(row.left + .5, y));
  double apart(Color a, Color b) =>
      (a.r - b.r).abs() + (a.g - b.g).abs() + (a.b - b.b).abs();
  for (var x = row.left; x < row.right; x += .5) {
    if (apart(painted.at(Offset(x, y)), ground) > .25) return x;
  }
  return row.right;
}

/// How opaque the line reading [text] is drawn, through every fade between
/// its text and the code.
double lineOpacityOf(WidgetTester tester, String text) =>
    lineOpacityIn(tester, reviewCode, text);

/// What [lineOpacityOf] reads, in the code [code] finds.
double lineOpacityIn(WidgetTester tester, Finder code, String text) {
  var opacity = 1.0;
  tester
      .element(descendant(of: code, matching: lineTextReading(text)))
      .visitAncestorElements((ancestor) {
        final widget = ancestor.widget;
        if (widget is Opacity) opacity *= widget.opacity;
        if (widget is FadeTransition) opacity *= widget.opacity.value;
        // A line's one piece fades its text as its light goes, and whole as a
        // lens fades it.
        if (widget is LinePaint) {
          opacity *= widget.light.value * widget.wholeOpacity;
        }
        return widget is! ReviewCode;
      });
  return opacity;
}

/// The text of the code's line reading [text], on either device: its first
/// row's, as it wraps ([lineTextReading]).
Finder codeTextOf(String text) => inReview(lineTextReading(text));

/// The colour [word], its first, is drawn in, in the text [line] finds: its
/// own span's, else the nearest around it that has one.
Color? colourOf(WidgetTester tester, Finder line, String word) {
  final root = tester.widget<RichText>(line).text;
  final at = root.toPlainText().indexOf(word);
  Color? found;
  var offset = 0;
  void walk(InlineSpan span, Color? around) {
    if (found != null || span is! TextSpan) return;
    final colour = span.style?.color ?? around;
    if (span.text case final text?) {
      if (at >= offset && at < offset + text.length) {
        found = colour;
        return;
      }
      offset += text.length;
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, colour);
    }
  }

  walk(root, null);
  return found;
}

/// Each line of the code [code] finds, the desktop's or the phone's, by
/// where it stands in its file, as `22 +`, `9 −` or `25`: its number at
/// the end it's noted at, then its sign; and the colours its text is drawn
/// in, as runs of its characters in one colour each with the colour's
/// ARGB, as `test ff795e26`, in its order, joined by ` · `: its rows'
/// together as it wraps, its spaces left out, so that where it wraps
/// doesn't count, and the + a line under the pointer shows in its gutter
/// ([NotePlus]) aside (A388).
Map<String, String> inksByLineIn(WidgetTester tester, Finder code) {
  final rows = descendant(
    of: code,
    matching: find.byWidgetPredicate(
      (widget) => widget is ReviewLineRow || widget is ReviewPhoneLine,
    ),
  );
  final inked = <String, String>{};
  for (final row in rows.evaluate().map(itself)) {
    final line = switch (tester.widget(row)) {
      ReviewLineRow(:final row) || ReviewPhoneLine(:final row) => row.line,
      _ => throw StateError('no line'),
    };
    final where = switch (line.kind) {
      ReviewLineKind.added => '${line.newLine} +',
      ReviewLineKind.removed => '${line.oldLine} −',
      ReviewLineKind.context => '${line.newLine}',
    };
    final plus = descendant(
      of: descendant(of: row, matching: find.byType(NotePlus)),
      matching: find.byType(RichText),
    ).evaluate().toSet();
    final runs = <(String, String)>[];
    void walk(InlineSpan span, Color? around) {
      if (span is! TextSpan) return;
      final colour = span.style?.color ?? around;
      final ink = colour?.toARGB32().toRadixString(16) ?? 'none';
      for (final character in (span.text ?? '').split('')) {
        if (character.trim().isEmpty) continue;
        if (runs.lastOrNull case (final text, final last) when last == ink) {
          runs.last = ('$text$character', ink);
        } else {
          runs.add((character, ink));
        }
      }
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child, colour);
      }
    }

    for (final text in descendant(
      of: row,
      matching: find.byType(RichText),
    ).evaluate()) {
      if (!plus.contains(text)) walk((text.widget as RichText).text, null);
    }
    inked[where] = [for (final (text, ink) in runs) '$text $ink'].join(' · ');
  }
  return inked;
}

/// The decoration [word], its first, is drawn with, in the text [line]
/// finds, as an underline: its own span's, else the nearest around it that
/// has one.
TextDecoration? decorationOf(WidgetTester tester, Finder line, String word) {
  final root = tester.widget<RichText>(line).text;
  final at = root.toPlainText().indexOf(word);
  TextDecoration? found;
  var reached = false;
  var offset = 0;
  void walk(InlineSpan span, TextDecoration? around) {
    if (reached || span is! TextSpan) return;
    final decoration = span.style?.decoration ?? around;
    if (span.text case final text?) {
      if (at >= offset && at < offset + text.length) {
        found = decoration;
        reached = true;
        return;
      }
      offset += text.length;
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, decoration);
    }
  }

  walk(root, null);
  return found;
}

/// The style [word], its first, is drawn in, in the text [line] finds:
/// its own span's over those around it.
TextStyle wordStyleOf(WidgetTester tester, Finder line, String word) {
  final root = tester.widget<RichText>(line).text;
  final at = root.toPlainText().indexOf(word);
  TextStyle? found;
  var offset = 0;
  void walk(InlineSpan span, TextStyle around) {
    if (found != null || span is! TextSpan) return;
    final style = around.merge(span.style);
    if (span.text case final text?) {
      if (at >= offset && at < offset + text.length) {
        found = style;
        return;
      }
      offset += text.length;
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, style);
    }
  }

  walk(root, const TextStyle());
  return found ?? const TextStyle();
}

/// The middle of [word], its first, in the text [line] finds, on the
/// screen.
Offset wordIn(WidgetTester tester, Finder line, String word) {
  final paragraph = tester.renderObject<RenderParagraph>(line);
  final start = paragraph.text.toPlainText().indexOf(word);
  final box = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      )
      .first
      .toRect();
  return paragraph.localToGlobal(box.center);
}

/// Clicks [word] of the code's line reading [text] with Ctrl held, and
/// waits out what it moves.
Future<void> ctrlClickWord(
  WidgetTester tester,
  String text,
  String word,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tapAt(wordIn(tester, codeTextOf(text), word));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// A mouse resting on [word] of the code's line reading [text], from
/// nowhere.
Future<TestGesture> restOnWord(
  WidgetTester tester,
  String text,
  String word,
) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(wordIn(tester, codeTextOf(text), word));
  return mouse;
}

/// The definition's peek under its line, and its lines, each its number
/// and its text, the definition's own marked `@`.
Finder get theDefinition => inReviewCode(find.byType(ReviewPeek));
List<String> definitionLines(WidgetTester tester) => [
  for (final line in tester.widgetList<ReviewPeekLine>(
    descendant(of: theDefinition, matching: find.byType(ReviewPeekLine)),
  ))
    '${line.defined ? '@' : ''}${line.number} ${line.text.trim()}',
];

/// What a name's language says of it, floating under it.
Finder get theHover => find.byType(ReviewHover);

/// The still bars [within] holds where its lines or words will come, as a
/// popup that opens at once shows them while they're on their way.
Finder barsIn(Finder within) => descendant(
  of: descendant(of: within, matching: find.byType(StillBars)),
  matching: find.byType(DecoratedBox),
);

/// How far the hover has grown in: 0 gone, 1 whole.
double hoverOpacityOf(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find.ancestor(of: theHover, matching: find.byType(FadeTransition)).first,
    )
    .opacity
    .value;

/// The bar's Since your review, with how many changes the commits since
/// touched (A154), not History's radio of that name.
Finder get sinceLens => inReview(
  descendant(
    of: find.byType(PageBar),
    matching: find.bySemanticsLabel(RegExp('^Since your review')),
  ),
);

/// The review's bar saying a commit waits, held while its card open is on
/// screen, whose click or tap lets it in (A513), its words shown or not.
Finder get commitWaits => inReview(find.text(CommitWaits.words));

// The review on the phone (A103).

/// Opens Design pages on the phone, on [backend], the phone [size] if
/// given, else the drawings', and taps the review's card's Open review, or a
/// chat's work's line, which opens the review full screen on its list, and
/// waits out what that moves.
Future<void> openReviewOnPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size? size,
  Clock? clock,
  List<Override> overrides = const [],
}) async {
  await startPhoneWithPage(
    tester,
    backend,
    FakePageWeb(),
    size: size,
    clock: clock,
    overrides: overrides,
  );
  await showChat(tester, ReviewPage.chat.id);
  final card = find.text('Open review');
  await tester.tap(
    card.evaluate().isNotEmpty
        ? card
        : descendant(
            of: find.byType(PageCardView),
            matching: find.text('Its work'),
          ),
  );
  await letPageOpen(tester);
}

/// Taps the review's row reading [name] in its list's Files on the phone, the
/// first of them, Waiting on you's before its tree's, which opens its code there,
/// and waits out what that moves.
Future<void> openOnPhone(WidgetTester tester, String name) async {
  await pressReviewKey(tester, 'Files');
  await tester.tap(inReviewList(find.text(name)).first);
  await letPageSettle(tester);
}

/// Whole file's icon toggle in the code's head, beside Wrap, on the
/// desktop and on the phone (review.md, *Round 6*'s *Between changes*).
Finder get wholeFileButton => inReview(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == wholeFileLabel,
  ),
);

/// Wrap's icon toggle in the review's code's head, on the desktop and on
/// the phone.
Finder get reviewWrap => inReview(
  find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == CodeWrapButton.label,
  ),
);

/// The row a reviewed change that only removes lines stands as in the
/// review's code, saying it's reviewed.
Finder get reviewedRemovedRow => inReviewCode(find.byType(ReviewRemovedRow));

/// The row of the review's code's head, its path bar, the room its path
/// and its buttons share: the one Whole file's toggle stands in.
Finder get codeHeadRow =>
    find.ancestor(of: wholeFileButton, matching: find.byType(Row)).first;

/// ↑ and ↓ in the code's path bar, through every change of the file in
/// view (page 93, rule 11).
Finder get previousChange => inReview(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.tip == previousChangeTip,
  ),
);
Finder get nextChange => inReview(
  find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.tip == nextChangeTip,
  ),
);

/// The one fold of the review's code that holds its line numbered [n]; of
/// the code [code] finds, with it, as the phone's ([phoneCode]).
Finder foldHolding(WidgetTester tester, int n, {Finder? code}) => descendant(
  of: code ?? reviewCode,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is ReviewFoldRow &&
        widget.fold is CodeFold &&
        (widget.fold as CodeFold).from <= n &&
        n <= (widget.fold as CodeFold).to,
  ),
);

/// How far down the window the review's code's top line stands, the line
/// under the bar: under the scopes kept over the code while any is, else
/// past the code's top room.
double underTheBar(WidgetTester tester) =>
    inReviewCode(keptScopes).evaluate().isEmpty
    ? tester.getTopLeft(reviewCodeView).dy + codeTop
    : tester.getBottomLeft(inReviewCode(keptScopes)).dy;

/// Scrolls the code [code] finds until its line reading [text] stands at
/// its top, past its top room, and waits out what that moves.
Future<void> putAtTopOf(WidgetTester tester, Finder code, String text) async {
  final layout = codeLayoutIn(tester, code);
  final at = layout.rows.indexWhere(
    (row) => row is CodeLine && row.line.text == text,
  );
  codeScrollIn(tester, code).jumpTo(layout.offsetOf(at) - layout.metrics.top);
  await letPageSettle(tester);
}

/// Scrolls the review's code until its line reading [text] stands under
/// the bar ([underTheBar]), and waits out what that moves. The code's list
/// places the rows it hasn't laid out by their estimates, which a file
/// shown whole can hold off from the layout's: it steps half a view at a
/// time toward the line until the line is built.
Future<void> putUnderTheBar(WidgetTester tester, String text) async {
  final position = codeScrollOf(tester);
  final layout = codeLayoutIn(tester, reviewCode);
  await putAtTopOf(tester, reviewCode, text);
  final target = layout.rows.indexWhere(
    (row) => row is CodeLine && row.line.text == text,
  );
  for (var step = 0; step < 60 && codeLine(text).evaluate().isEmpty; step++) {
    final built = [
      for (final row in tester.widgetList<ReviewLineRow>(
        inReviewCode(find.byType(ReviewLineRow)),
      ))
        layout.indexOf(row.row.id) ?? 0,
    ];
    // None built: the view stands in the room past the code's end, its
    // list's own heights ending short of the layout's.
    final down = built.isNotEmpty && built.reduce(math.min) < target;
    position.jumpTo(
      position.pixels + (down ? 1 : -1) * position.viewportDimension / 2,
    );
    await tester.pump();
  }
  // Under the scopes kept over it, as many as stand there.
  for (var pass = 0; pass < 2; pass++) {
    final off = underTheBar(tester) - tester.getTopLeft(codeLine(text)).dy;
    position.jumpTo(position.pixels - off);
    await tester.pump();
  }
  await letPageSettle(tester);
}

/// The ink of the glyph of the one button [button] finds, at rest.
Color? glyphInkOf(WidgetTester tester, Finder button) => tester
    .widget<Glyph>(descendant(of: button, matching: find.byType(Glyph)))
    .color;

/// The folds that stand in the review's code, the desktop's or the
/// phone's, shut or partly open.
Finder get foldsStanding => inReview(
  find.byWidgetPredicate(
    (widget) => widget is ReviewFoldRow && widget.fold is CodeFold,
  ),
);

/// What the fold [fold] finds reads as where a pointer reaches it, in
/// the code's type: the line that opens the scope it hides, or how many
/// lines it folds; none for none.
String? foldReadsAs(WidgetTester tester, Finder fold) => descendant(
  of: fold,
  matching: find.byWidgetPredicate(
    (widget) => widget is Text && widget.style?.fontFamily == Fonts.code,
  ),
).evaluate().map((element) => (element.widget as Text).data).singleOrNull;

/// The buttons of the fold [fold] finds, each as screen readers find it, by its
/// name: not its chevron, which the pointer has alone.
Finder foldButtonsIn(Finder fold) => descendant(
  of: fold,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        (widget.properties.button ?? false) &&
        widget.properties.label != null,
  ),
);

/// The chevron of the fold [fold] finds.
Finder foldChevronIn(Finder fold) => descendant(
  of: fold,
  matching: find.byWidgetPredicate(
    (widget) => widget is Glyph && widget.data == Glyphs.chevronRight,
  ),
);

/// What the folds standing in the review's code draw: each of their words,
/// their buttons' and the name after them.
Finder get foldWords =>
    descendant(of: foldsStanding, matching: find.byType(RichText));

/// How many pairs of the folds in the review's code draw their words over
/// each other in the frame that shows: rows that cross, each drawn
/// through every fade and opacity around it.
int foldsOverEachOther(WidgetTester tester) {
  final drawn = <Rect>[];
  for (final element in foldsStanding.evaluate()) {
    final fold = itself(element);
    final words = descendant(of: fold, matching: find.byType(RichText));
    if (words.evaluate().isEmpty || drawnOpacityOf(tester, fold) == 0) {
      continue;
    }
    drawn.add(tester.getRect(fold));
  }
  var pairs = 0;
  for (final (at, rect) in drawn.indexed) {
    for (final other in drawn.skip(at + 1)) {
      final cut = rect.intersect(other);
      if (cut.width > 0 && cut.height > 0) pairs++;
    }
  }
  return pairs;
}

/// The review's code on the phone, and what [finder] finds in it.
Finder get phoneCode => inReview(find.byType(ReviewPhoneCode));
Finder inPhoneCode(Finder finder) =>
    descendant(of: phoneCode, matching: finder);

/// The head of the file at [path] in the phone's code, over its lines.
Finder phoneFileHeadAt(String path) => inPhoneCode(
  find.byWidgetPredicate(
    (widget) => widget is ReviewHeadRow && widget.head.file.path == path,
  ),
);

/// The change's box on the phone's line reading [text], its change's first.
Finder phoneBoxOn(String text) => descendant(
  of: phoneLine(text),
  matching: find.bySemanticsLabel(RegExp(r'^(Mark reviewed|Reviewed)$')),
);

/// The phone's line of the code reading [text], past its spaces, and its
/// text, its first row's as it wraps ([lineTextReading]).
Finder phoneLine(String text) => inPhoneCode(
  find.ancestor(
    of: lineTextReading(text),
    matching: find.byType(ReviewPhoneLine),
  ),
);
Finder phoneText(String text) => inPhoneCode(lineTextReading(text));

/// The sheet the review's threads and a new note come up in on the phone,
/// and what [finder] finds in it.
Finder get reviewSheet => inReview(find.bySemanticsLabel("The page's sheet"));
Finder inReviewSheet(Finder finder) =>
    descendant(of: reviewSheet, matching: finder);

/// The foot of the box in [card], its tools and buttons (review.md, *Round
/// 6*'s *A note's card*), and the room it opens in by as you come into the
/// box.
Finder footIn(Finder card) =>
    descendant(of: card, matching: find.byType(CardFoot));
Finder footRoomIn(Finder card) =>
    find.ancestor(of: footIn(card), matching: find.byType(Fold)).first;

/// The last of the buttons in the foot of the box in [card], what Enter
/// gives: Add note, Start a review or Add review comment, as the
/// box stands.
Finder lastInFoot(Finder card) =>
    descendant(of: footIn(card), matching: find.byType(Button)).last;

/// Waits out a box's foot opening in as you come into it, and then the
/// card that holds it growing to take it, which follows the foot as it
/// opens, as the card glides to its height (review-r6/p3 A).
Future<void> letFootOpen(WidgetTester tester) async {
  await letPageSettle(tester);
  await letPageSettle(tester);
}
