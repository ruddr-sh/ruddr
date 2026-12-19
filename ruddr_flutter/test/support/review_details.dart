import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/flash.dart';

import 'descendant.dart';
import 'pages.dart';
import 'review_fixtures.dart';
import 'reviews.dart';

// The review's details as page 4 drew them (A136), as their tests read them:
// a changed line's changed words, the flash on a change gone to, and the
// definition's actions and lists.

/// Each run of [span]'s text on a ground of its own, in order: the words a
/// changed line changes.
List<String> wordsOn(InlineSpan span) {
  final runs = <String>[];
  var last = false;
  void walk(InlineSpan each, Color? around) {
    if (each is! TextSpan) return;
    final ground = each.style?.backgroundColor ?? around;
    if (each.text case final text? when text.isNotEmpty) {
      if (ground != null && last) {
        runs.last += text;
      } else if (ground != null) {
        runs.add(text);
      }
      last = ground != null;
    }
    for (final child in each.children ?? const <InlineSpan>[]) {
      walk(child, ground);
    }
  }

  walk(span, null);
  return runs;
}

/// The words the desktop's line reading [text] shows changed.
List<String> wordsMarkedOn(WidgetTester tester, String text) =>
    wordsOn(lineRowOf(tester, text).span);

/// The words the phone's line reading [text], past its spaces, shows
/// changed.
List<String> phoneWordsMarkedOn(WidgetTester tester, String text) =>
    wordsOn(tester.widget<ReviewPhoneLine>(phoneLine(text)).span);

/// How strong the flash over the code's one line reading [text] stands
/// now, from 0, none, to its colour's own; null while the code doesn't
/// show the line. A line it shows twice fails.
double? flashOn(WidgetTester tester, String text) =>
    _flashOver(tester, codeLine(text));

/// The same over the phone's one line reading [text], past its spaces.
double? phoneFlashOn(WidgetTester tester, String text) =>
    _flashOver(tester, phoneLine(text));

double? _flashOver(WidgetTester tester, Finder line) {
  if (line.evaluate().isEmpty) return null;
  tester.element(line);
  final flash = find.ancestor(of: line, matching: find.byType(FlashFade));
  if (flash.evaluate().isEmpty) return 0;
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: flash,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground,
          ),
        )
        .first,
  );
  return (box.decoration as BoxDecoration).color?.a ?? 0;
}

/// How strong the mark at the edge of the code's one line reading [text]
/// stands now ([EdgeFlash]), from 0, none, to the accent's own; null while
/// the code doesn't show the line.
double? edgeMarkOn(WidgetTester tester, String text) =>
    edgeMarkOver(tester, codeLine(text));

/// The same at the edge of the code's one row [row] finds, as a reviewed
/// deletion's.
double? edgeMarkOver(WidgetTester tester, Finder row) {
  if (row.evaluate().isEmpty) return null;
  final mark = find.ancestor(of: row, matching: find.byType(EdgeFlash));
  if (mark.evaluate().isEmpty) return 0;
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: mark,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.position == DecorationPosition.foreground,
          ),
        )
        .first,
  );
  final border = (box.decoration as BoxDecoration).border as Border?;
  return border?.left.color.a ?? 0;
}

/// How strong the flash over the code's line reading [text] stands at
/// each of [frames] frames, [step] apart, as they pass ([flashOn]): null
/// for a frame that doesn't show the line.
Future<List<double?>> flashesAsFramesPass(
  WidgetTester tester,
  String text, {
  required int frames,
  required Duration step,
}) async {
  final flashes = <double?>[];
  for (var frame = 0; frame < frames; frame++) {
    await tester.pump(step);
    flashes.add(flashOn(tester, text));
  }
  return flashes;
}

/// How strong the flash over each of the code's lines reading [texts]
/// stands at each of [frames] frames, [step] apart, as they pass, one list
/// a line, in [texts]' order ([flashesAsFramesPass]).
Future<List<List<double?>>> linesFlashAsFramesPass(
  WidgetTester tester,
  List<String> texts, {
  required int frames,
  required Duration step,
}) async {
  final flashes = [for (final _ in texts) <double?>[]];
  for (var frame = 0; frame < frames; frame++) {
    await tester.pump(step);
    for (final (at, text) in texts.indexed) {
      flashes[at].add(flashOn(tester, text));
    }
  }
  return flashes;
}

/// Whether [flashes] flash once and settle: the line shown from the first
/// that shows the flash on, each no stronger than the one before it.
bool flashesOnce(List<double?> flashes) {
  final first = flashes.indexWhere((flash) => flash != null && flash > 0);
  if (first < 0) return false;
  for (var at = first + 1; at < flashes.length; at++) {
    final flash = flashes[at];
    if (flash == null || flash > flashes[at - 1]!) return false;
  }
  return true;
}

/// What [finder] finds in the definition's peek.
Finder inPeek(Finder finder) => descendant(of: theDefinition, matching: finder);

/// The peek's action reading [label].
Finder peekAction(String label) =>
    inPeek(find.ancestor(of: find.text(label), matching: find.byType(Button)));

/// The peek's head: what it shows, and of what, as its words read.
String peekHeadOf(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: inPeek(find.byType(Row)).first,
      matching: find.byType(Text),
    ),
  ))
    ?text.data,
].join(' ');

/// The places the peek lists, each where it is and its line.
List<String> peekUsesOf(WidgetTester tester) => [
  for (final use in tester.widgetList<ReviewPeekUse>(
    inPeek(find.byType(ReviewPeekUse)),
  ))
    '${use.label}${use.changed ? ' changed' : ''} ${use.text}',
];

/// Clicks [word] in the peek's line numbered [number], and waits out what
/// it moves.
Future<void> clickPeekWord(WidgetTester tester, int number, String word) async {
  await tapPeekWord(tester, number, word);
  await letPageSettle(tester);
}

/// Clicks [word] in the peek's line numbered [number].
Future<void> tapPeekWord(WidgetTester tester, int number, String word) async {
  final line = inPeek(
    find.byWidgetPredicate(
      (widget) => widget is ReviewPeekLine && widget.number == number,
    ),
  );
  final paragraph = tester.renderObject<RenderParagraph>(
    find.descendant(of: line, matching: find.byType(RichText)).last,
  );
  final start = paragraph.text.toPlainText().indexOf(word);
  final box = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      )
      .first
      .toRect();
  await tester.tapAt(paragraph.localToGlobal(box.center));
}

/// Where the review's code lives on this fixture's machine (S184), as a
/// chat's folder in WSL's Ubuntu.
const reviewFolder = '/home/you/code/kestrel';

/// The picker's review as [ReviewPage.reviewOf] makes it, of [files]
/// when given, read in [reviewFolder] through WSL's Ubuntu.
Review reviewOnDisk({ReviewState? state, List<ReviewFile>? files}) {
  final review = ReviewPage.reviewOf(state: state, files: files);
  return Review(
    page: review.page,
    branch: review.branch,
    baseBranch: review.baseBranch,
    base: review.base,
    head: review.head,
    files: review.files,
    commits: review.commits,
    state: review.state,
    path: reviewFolder,
    wslDistro: 'Ubuntu',
  );
}
