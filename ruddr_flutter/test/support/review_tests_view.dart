import 'dart:math' as math;
import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show ReviewLine, ReviewLineKind;
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeRowBox;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_tests.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;

import 'descendant.dart';
import 'pages.dart';
import 'reviews.dart';

// The review's Tests view, as its tests read it (A364).

/// The Tests view in the review's code's place, and what [finder] finds
/// in it.
Finder get testsView => inReview(find.byType(ReviewTestsView));
Finder inTests(Finder finder) => descendant(of: testsView, matching: finder);

/// The Tests view's code, the desktop's or the phone's, its rows and the
/// lines open under them.
Finder get testsCode => inTests(
  find.byWidgetPredicate(
    (widget) => widget is ReviewCode || widget is ReviewPhoneCode,
  ),
);

/// The line of the Tests view's code reading [text], open under a row, the
/// desktop's or the phone's.
Finder testsLine(String text) => descendant(
  of: testsCode,
  matching: find.byWidgetPredicate(
    (widget) => switch (widget) {
      ReviewLineRow(:final row) ||
      ReviewPhoneLine(:final row) => row.line.text == text,
      _ => false,
    },
  ),
);

/// What stands open in the Tests view's code, down it: each line as its diff
/// has it, `+`, `-` or a space before its text, and what a row says where a
/// group's tests stood in it (L769).
List<String> testsCodeShown(WidgetTester tester) {
  final rows = [
    ...descendant(
      of: testsCode,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is ReviewLineRow ||
            widget is ReviewPhoneLine ||
            widget is ReviewStoodRow,
      ),
    ).evaluate().map(itself),
  ]..sort((a, b) => tester.getRect(a).top.compareTo(tester.getRect(b).top));
  String lineOf(ReviewLine line) => switch (line.kind) {
    ReviewLineKind.added => '+${line.text}',
    ReviewLineKind.removed => '-${line.text}',
    ReviewLineKind.context => ' ${line.text}',
  };
  return [
    for (final row in rows)
      switch (tester.widget(row)) {
        ReviewLineRow(:final row) ||
        ReviewPhoneLine(:final row) => lineOf(row.line),
        _ =>
          tester
              .widget<RichText>(
                descendant(of: row, matching: find.byType(RichText)),
              )
              .text
              .toPlainText(),
      },
  ];
}

/// The rows of the Tests view's line reading [text], in order, as it
/// wraps, in the code's own pixels ([codeRowsIn]).
List<({String text, Rect room, double end})> testsLineRows(
  WidgetTester tester,
  String text,
) => codeRowsIn(tester, testsCode, testsLine(text));

/// Where what [finder] finds stands in the Tests view's code, in its own
/// pixels ([rectInCode]).
Rect inTestsCode(WidgetTester tester, Finder finder) =>
    rectInCode(tester, testsCode, finder);

/// Where each line open in the Tests view's code stands in it
/// ([inTestsCode]), in order.
List<Rect> testsLines(WidgetTester tester) {
  final lines = descendant(
    of: testsCode,
    matching: find.byWidgetPredicate(
      (widget) => widget is ReviewLineRow || widget is ReviewPhoneLine,
    ),
  );
  return [
    for (final line in lines.evaluate()) inTestsCode(tester, itself(line)),
  ];
}

/// How wide the Tests view's code stands, in its own pixels.
double testsCodeWidth(WidgetTester tester) =>
    tester.renderObject<RenderBox>(testsCode).size.width;

/// The Tests row of the review's list, first in its Files (review-list/p1 A).
Finder get testsListRow => inReviewList(find.text('Tests'));

/// Whether the list's Tests row stands selected.
bool testsListRowSelected(WidgetTester tester) =>
    tester
        .widget<ListButton>(
          find.ancestor(of: testsListRow, matching: find.byType(ListButton)),
        )
        .selected ??
    false;

/// Starts the app on [backend], opens the review given the window, and
/// clicks the list's Tests row, which shows the Tests view in the code's
/// place, waiting out what each moves.
Future<void> openTestsExpanded(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(testsListRow);
  await letPageSettle(tester);
}

/// Opens the review on the phone on [backend], and taps its list's Tests
/// row, which shows the Tests view in the code's place there, waiting out
/// what each moves.
Future<void> openTestsOnPhone(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await tester.tap(testsListRow);
  await letPageSettle(tester);
}

/// What the code itself is heard as, around all its rows.
const _codeItself = "The review's code";

/// Whether [element] is one of the Tests view's rows: what its code holds
/// that a reader hears by its words, but within another row or a line.
bool _isRow(Element element) {
  final widget = element.widget;
  if (widget is! Semantics ||
      (widget.properties.label ?? '').isEmpty ||
      widget.properties.label == _codeItself) {
    return false;
  }
  var outer = true;
  element.visitAncestorElements((up) {
    switch (up.widget) {
      // The phone's line under a row, which says what the row says.
      case CodeRowBox(id: (_, ('says', _))):
        outer = false;
        return false;
      case ReviewCode() || ReviewPhoneCode():
        return false;
      case ReviewLineRow() || ReviewPhoneLine():
        outer = false;
        return false;
      case Semantics(:final properties)
          when (properties.label ?? '').isNotEmpty &&
              properties.label != _codeItself:
        outer = false;
        return false;
    }
    return true;
  });
  return outer;
}

/// The Tests view's rows: each file's head, each group's and test's row,
/// and each fold of tests reviewed.
Finder get _testsRows =>
    descendant(of: testsCode, matching: find.byElementPredicate(_isRow));

/// The words a row of the Tests view is heard by.
String _labelOf(WidgetTester tester, Finder row) =>
    tester.widget<Semantics>(row).properties.label!;

/// The row of the Tests view that reads [words]: a test's or a group's
/// title, or a test's whole sentence in Sentences; a file's head by its
/// path; a fold of tests reviewed by what it says, as `2 tests reviewed`.
Finder testRow(String words) => descendant(
  of: testsCode,
  matching: find.byElementPredicate(
    (element) =>
        _isRow(element) &&
        (element.widget as Semantics).properties.label == words,
  ),
);

/// The mark of the Tests view's row that reads [words], or of its file's
/// head at [words], its path.
Finder markOf(String words) =>
    descendant(of: testRow(words), matching: find.byType(ReviewMarkBox));

/// What the mark of the row that reads [words] says it marks:
/// `Mark reviewed`, `Reviewed`, or `Partly reviewed` with its dash.
String markSaid(WidgetTester tester, String words) => _labelOf(
  tester,
  descendant(of: markOf(words), matching: find.byType(Semantics)).first,
);

/// The signs a row leads with: new, reworded, regrouped and removed.
const _signs = {'+', '~', '↳', '−'};

/// Each row of the Tests view, down it, as it reads: a file's head by its
/// path; any other row two spaces in for each depth it stands at, as its
/// words, or a fold's check, start further in, then its sign, then its
/// words; a fold by what it says.
List<String> testsShown(WidgetTester tester) {
  final found = [..._testsRows.evaluate().map(itself)]
    ..sort((a, b) => tester.getRect(a).top.compareTo(tester.getRect(b).top));
  bool isHead(Finder row) =>
      tester.widget<Semantics>(row).properties.headingLevel != null;
  String? signOf(Finder row) => [
    for (final text in tester.widgetList<RichText>(
      descendant(of: row, matching: find.byType(RichText)),
    ))
      text.text.toPlainText(),
  ].where(_signs.contains).firstOrNull;
  // Where what it draws past its sign starts: its words, or a fold's check.
  double startOf(Finder row) {
    final drawn = descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Glyph ||
            widget is RichText && !_signs.contains(widget.text.toPlainText()),
      ),
    );
    return [
      for (final each in drawn.evaluate()) tester.getTopLeft(itself(each)).dx,
    ].reduce(math.min);
  }

  final starts = {
    for (final row in found)
      if (!isHead(row)) startOf(row),
  }.toList()..sort();
  return [
    for (final row in found)
      if (isHead(row))
        _labelOf(tester, row)
      else
        '${'  ' * starts.indexOf(startOf(row))}'
            '${switch (signOf(row)) {
              final sign? => '$sign ',
              null => '',
            }}'
            '${_labelOf(tester, row)}',
  ];
}

/// The rows of the Tests view that stand selected, the test in front of
/// you, by their words.
List<String> testsSelected(WidgetTester tester) => [
  for (final row in _testsRows.evaluate())
    if ((row.widget as Semantics).properties.selected ?? false)
      _labelOf(tester, itself(row)),
];

/// Each row of the Tests view with a red dot, a Given or a when that sets
/// nothing up, by its words.
List<String> dotsShown(WidgetTester tester) => [
  for (final row in _testsRows.evaluate().map(itself))
    if (descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'No setup',
      ),
    ).evaluate().isNotEmpty)
      _labelOf(tester, row),
];

/// Each row of the Tests view that says its setup, a group whose own lines
/// changed, by its words and what it says, as
/// `Given a picker, setup +2 −1`.
List<String> setupsShown(WidgetTester tester) => [
  for (final row in _testsRows.evaluate().map(itself))
    for (final text in tester.widgetList<RichText>(
      descendant(of: row, matching: find.byType(RichText)),
    ))
      if (text.text.toPlainText().startsWith('setup'))
        '${_labelOf(tester, row)} ${text.text.toPlainText()}',
];

/// Where the Tests view's row that reads [words] says what it says: the row
/// itself, and on the phone the line under it that opens with its lines
/// (A416).
Finder _saysOf(String words) {
  final row =
      find
              .ancestor(of: testRow(words), matching: find.byType(CodeRowBox))
              .evaluate()
              .first
              .widget
          as CodeRowBox;
  final (_, key) = row.id as (String, Object);
  return descendant(
    of: testsCode,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is CodeRowBox &&
          (widget.id == row.id || widget.id == ('aside', ('says', key))),
    ),
  );
}

/// What the Tests view's row that reads [words] says past its sign and its
/// words, in its order: what it says under the pointer, as `1 expect`,
/// `+2 −2`, or, on the phone, on its line under them; or its setup.
List<String> saidOn(WidgetTester tester, String words) => [
  for (final text in tester.widgetList<RichText>(
    descendant(of: _saysOf(words), matching: find.byType(RichText)),
  ))
    if (text.text.toPlainText(includePlaceholders: false) case final said
        when !_signs.contains(said) && said.trim().isNotEmpty)
      said,
].skip(1).toList();

/// The words of the Tests view's row that reads [words], as its text draws
/// them, past its sign.
Finder testWordsOf(WidgetTester tester, String words) {
  final texts = descendant(of: testRow(words), matching: find.byType(RichText));
  for (var at = 0; at < texts.evaluate().length; at++) {
    final text = tester.widget<RichText>(texts.at(at)).text.toPlainText();
    if (!_signs.contains(text) && text.trim().isNotEmpty) return texts.at(at);
  }
  return find.byWidgetPredicate((_) => false);
}

/// How the words of the Tests view's row that reads [words] stand in it, in
/// the code's own pixels: the row, [row], and its words, [words]; whether
/// each of them is drawn there, none cut, [whole]; how many
/// lines they take, [lines], and the first of them, [first].
({Rect row, Rect words, Rect first, int lines, bool whole}) testWordsIn(
  WidgetTester tester,
  String words,
) {
  final text = testWordsOf(tester, words);
  final paragraph = tester.renderObject<RenderParagraph>(text);
  final row = inTestsCode(tester, testRow(words));
  final at = inTestsCode(tester, text);
  // A word at a time: the space a line wraps at hangs past its end, unseen.
  // Each box as tall as its line, whatever its words' weight.
  final drawn = [
    for (final word in RegExp(r'\S+').allMatches(paragraph.text.toPlainText()))
      ...paragraph.getBoxesForSelection(
        TextSelection(baseOffset: word.start, extentOffset: word.end),
        boxHeightStyle: BoxHeightStyle.max,
      ),
  ];
  final tops = {for (final box in drawn) box.top.round()};
  final line = at.height / tops.length;
  return (
    row: row,
    words: at,
    first: at.topLeft & Size(at.width, line),
    lines: tops.length,
    whole:
        !paragraph.didExceedMaxLines &&
        drawn.every(
          (box) =>
              box.left >= 0 &&
              box.right <= paragraph.size.width + precisionErrorTolerance,
        ) &&
        at.top >= row.top &&
        at.bottom <= row.bottom &&
        at.left >= row.left &&
        at.right <= row.right,
  );
}

/// The ↗ of the Tests view's row that reads [words], which opens its file
/// at its call.
Finder openAtOf(String words) => descendant(
  of: _saysOf(words),
  matching: find.bySemanticsLabel('Open the file at it'),
);

/// Scrolls the Tests view until the top of the row that reads [words]
/// stands [down] its code, in the code's own pixels, its lines and the room
/// past them letting it, and waits out what that moves.
Future<void> putTestRowAt(
  WidgetTester tester,
  String words, {
  required double down,
}) async {
  final scroll = codeScrollIn(tester, testsCode);
  final at = rectInCode(tester, testsCode, testRow(words)).top;
  final to = scroll.pixels + at - down;
  if (to < 0 || to > scroll.maxScrollExtent) {
    throw StateError('$words stands no $down down, at $to of its scroll');
  }
  scroll.jumpTo(to);
  await letPageSettle(tester);
}

/// How opaque the ground the Tests view's row that reads [words] stands on
/// is, the pointer's: none for a row at rest.
double testRowGround(WidgetTester tester, String words) => tester
    .widget<ColoredBox>(
      descendant(of: testRow(words), matching: find.byType(ColoredBox)).first,
    )
    .color
    .a;

/// The text of the Tests view's row that reads [words], as it draws it,
/// its sign first: each of its words with what styles it, `~old~` for
/// one struck, `+new+` for one marked new.
String testRowDrawn(WidgetTester tester, String words) {
  final out = <String>[];
  void walk(InlineSpan span, TextStyle? over) {
    if (span is! TextSpan) return;
    final style = over?.merge(span.style) ?? span.style;
    if (span.text case final text? when text.trim().isNotEmpty) {
      for (final word in text.trim().split(RegExp(r'\s+'))) {
        out.add(switch (style) {
          TextStyle(decoration: TextDecoration.lineThrough) => '~$word~',
          TextStyle(backgroundColor: _?) => '+$word+',
          _ => word,
        });
      }
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      walk(child, style);
    }
  }

  for (final text in tester.widgetList<RichText>(
    descendant(of: testRow(words), matching: find.byType(RichText)),
  )) {
    walk(text.text, null);
  }
  return out.join(' ');
}

/// The ground the code [code] finds stands on, the desktop's or the
/// phone's, under its lines and its gutter.
Color groundOf(WidgetTester tester, Finder code) =>
    switch (tester.widget(code)) {
      ReviewCode(:final ground) || ReviewPhoneCode(:final ground) => ground,
      final other => throw StateError('$other is no code view'),
    };
