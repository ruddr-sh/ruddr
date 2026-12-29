import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/code_path.dart' show FileMark;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListButton;
import 'package:ruddr_flutter/src/shell/path_tree.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeAside, ReviewCode, ReviewLineRow, ReviewPhoneCode, ReviewPhoneLine;
import 'package:ruddr_flutter/src/shell/review_history.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/facts_flow.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;
import 'package:ruddr_flutter/src/widgets/share_bar.dart';

import 'captures.dart' show desktopDrawing;
import 'pages.dart' show letPageSettle;
import 'descendant.dart';
import 'path_trees.dart';
import 'reviews.dart';

// The review's list as page 4 drew it (A135), as its tests read it on
// either device.

/// What the review's progress reads, and how much of its bar its fill
/// covers as laid out now, in whole percent, rounded.
({String words, int filled}) progressShown(WidgetTester tester) {
  final progress = inReviewList(find.byType(ReviewProgress));
  final words = tester.widget<Text>(
    find.descendant(of: progress, matching: find.byType(Text)),
  );
  final bar = find.descendant(of: progress, matching: find.byType(ShareBar));
  final fill = find.descendant(
    of: find.descendant(of: bar, matching: find.byType(FractionallySizedBox)),
    matching: find.byType(DecoratedBox),
  );
  return (
    words: words.data ?? words.textSpan!.toPlainText(),
    filled: (tester.getSize(fill).width / tester.getSize(bar).width * 100)
        .round(),
  );
}

/// Every text of [row]'s, in its order, but the empty ones and a file's
/// folder, which its width cuts, as [reviewListed] reads them.
List<String> _textsIn(WidgetTester tester, Finder row, {Type? but}) => [
  for (final element
      in find.descendant(of: row, matching: find.byType(Text)).evaluate())
    if (!isCutAway(element) && !_isIn(element, but))
      if (switch (element.widget as Text) {
            final text =>
              text.data ??
                  text.textSpan!.toPlainText(includePlaceholders: false),
          }
          case final words when words.trim().isNotEmpty)
        words,
];

/// Whether [element] stands in a widget of type [type].
bool _isIn(Element element, Type? type) {
  var found = false;
  if (type == null) return found;
  element.visitAncestorElements((each) {
    found = each.widget.runtimeType == type;
    return !found;
  });
  return found;
}

/// Every text of the list's row that reads [name], in its order: a
/// commit's or a unit's, or a file's, a tree's row ([PathTreeRow]).
List<String> listRowOf(WidgetTester tester, String name) => _textsIn(
  tester,
  find
      .ancestor(
        of: inReviewList(find.text(name)),
        matching: find.byWidgetPredicate(
          (widget) => widget is ListButton || widget is PathTreeRow,
        ),
      )
      .first,
);

/// Each row of the review's list that stands as a tree's (A149), in its
/// order: its first text, a step in for each step its words stand in from
/// the first row's, by the tree's own steps ([TreeSizes.step]), as
/// `  picker.dart`. A file's words start at its mark ([FileMark]; A276),
/// as a folder's start at its name.
List<String> treeShown(WidgetTester tester) {
  final rows = inReviewList(find.byType(PathTreeRow));
  final shown = [
    for (var at = 0; at < rows.evaluate().length; at++)
      (
        name: find
            .descendant(of: rows.at(at), matching: find.byType(Text))
            .evaluate()
            .first,
        start:
            find
                .descendant(of: rows.at(at), matching: find.byType(FileMark))
                .evaluate()
                .firstOrNull ??
            find
                .descendant(of: rows.at(at), matching: find.byType(Text))
                .evaluate()
                .first,
      ),
  ];
  if (shown.isEmpty) return const [];
  double leftOf(Element element) =>
      (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dx;
  final top = leftOf(shown.first.start);
  return [
    for (final (:name, :start) in shown)
      '${'  ' * ((leftOf(start) - top) / TreeSizes.step).round()}'
          '${switch (name.widget as Text) {
            final text => text.data ?? text.textSpan!.toPlainText(),
          }}',
  ];
}

/// Each row of the review's tree, in its order, as its first text and the
/// lines of the folders over it it draws, the outermost first
/// ([linesDrawnIn]): `picker.dart runs closes`.
List<String> treeLinesShown(WidgetTester tester) {
  final rows = inReviewList(find.byType(PathTreeRow));
  return [
    for (var at = 0; at < rows.evaluate().length; at++)
      [
        _textsIn(tester, rows.at(at)).first,
        ...linesDrawnIn(tester, rows.at(at)),
      ].join(' '),
  ];
}

/// The review's tree's row reading [name], the first of its rows that
/// does.
Finder treeRowOf(String name) => find
    .ancestor(
      of: inReviewList(find.text(name)),
      matching: find.byType(PathTreeRow),
    )
    .first;

/// What the mark of the review's file row reading [name] shows
/// ([ReviewFileMark]), what it draws whole: `green check`, the check in the
/// positive's colour, `dot`, a dot in the accent's, or, its dot grown under
/// the pointer, `check in its accent ring` (A363); anything else as it
/// is.
String markShown(WidgetTester tester, String name) => checkShownIn(
  tester,
  find.descendant(of: treeRowOf(name), matching: find.byType(ReviewFileMark)),
);

/// History in the code's place, and what [finder] finds in it.
Finder get reviewHistory => inReview(find.byType(ReviewHistory));
Finder inHistory(Finder finder) =>
    descendant(of: reviewHistory, matching: finder);

/// Each row of History's line in [within], in its order, that stands on
/// it with a mark (A154), or holds the commits a force push replaced under
/// your review's flag: its mark's kind, as `left`, `done`, `push` or
/// `flag`, or `replaced`, then each of its texts but the empty ones, as
/// `[left, fix, Keep the picked model once, c2c2c2c, …, 2]`.
List<List<String>> _lineIn(WidgetTester tester, Finder within) {
  final rows = find.descendant(
    of: within,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is HistoryRow &&
          (widget.mark is HistoryMark || widget.child is ReplacedCommits),
    ),
  );
  return [
    for (var at = 0; at < rows.evaluate().length; at++)
      [
        switch (tester.widget<HistoryRow>(rows.at(at)).mark) {
          final HistoryMark mark => mark.kind.name,
          _ => 'replaced',
        },
        ..._textsIn(tester, rows.at(at), but: FactsFlow),
        // The open one's facts, on the lines they take.
        ..._factLinesIn(tester, rows.at(at)),
      ],
  ];
}

/// History's line in the code's place, as [_lineIn] reads it.
List<List<String>> historyShown(WidgetTester tester) =>
    _lineIn(tester, reviewHistory);

/// History's line in the review's list, under its Commits key, as
/// [_lineIn] reads it.
List<List<String>> historyListShown(WidgetTester tester) =>
    _lineIn(tester, reviewList);

/// The facts of the open commit in History, a string for each line they
/// take, as drawn: who landed it, its unit and round, when, its sha, and its
/// files with what they add and take.
List<String> commitFactLines(WidgetTester tester) =>
    _factLinesIn(tester, historyHead);

/// The facts [row] wraps, a string for each line they take, as drawn; none
/// in a row that wraps none.
List<String> _factLinesIn(WidgetTester tester, Finder row) {
  final flows = find.descendant(of: row, matching: find.byType(FactsFlow));
  if (flows.evaluate().isEmpty) return const [];
  final flow = tester.renderObject<RenderFactsFlow>(flows);
  final lines = <String>[];
  double? middle;
  for (final fact in flow.shown.cast<RenderParagraph>()) {
    final at = fact.localToGlobal(fact.size.centerLeft(Offset.zero)).dy;
    final words = fact.text.toPlainText();
    // Facts of one line are centred on it.
    if (middle != null && (at - middle).abs() < 1) {
      lines.last += words;
    } else {
      lines.add(words);
    }
    middle = at;
  }
  return lines;
}

/// The open commit's header in History, and every text of it and of what
/// stands under it, in their order: its type and subject, then its facts, a
/// text for each line they take ([commitFactLines]); then its message's body
/// and Review its changes (A296).
Finder get historyHead => inHistory(
  find.byWidgetPredicate((widget) => widget is HistoryRow && widget.selected),
);
List<String> historyHeadShown(WidgetTester tester) => [
  ..._textsIn(tester, historyHead, but: FactsFlow),
  ...commitFactLines(tester),
  ..._textsIn(
    tester,
    inHistory(
      find.byWidgetPredicate(
        (widget) => widget is HistoryRow && widget.label.endsWith(' message'),
      ),
    ),
  ),
];

/// The code view History opens a commit's file in, under its row (A296),
/// the desktop's or the phone's, and what it shows, as [codeShown] reads
/// the review's.
Finder get historyCode => inHistory(
  find.byWidgetPredicate(
    (widget) => widget is ReviewCode || widget is ReviewPhoneCode,
  ),
);
List<String> historyCodeShown(WidgetTester tester) =>
    codeShownIn(tester, historyCode);

/// The line row of History's code reading [text], in one row or wrapped
/// into several, as [codeLine] finds the review's; the phone's too.
Finder historyLine(String text) => find.descendant(
  of: historyCode,
  matching: find.byWidgetPredicate(
    (widget) => switch (widget) {
      ReviewLineRow(:final row) ||
      ReviewPhoneLine(:final row) => row.line.text == text,
      _ => false,
    },
  ),
);

/// How tall History's file at [path] stands open under its row once its
/// code settles: its lines' box, their room over and under them in it,
/// as its code lays them out (A296).
double historyOpenAtRest(WidgetTester tester, String path) {
  final layout = codeLayoutIn(tester, historyCode);
  final rows = layout.settled;
  final row = rows.indexWhere(
    (each) => each is CodeAside && each.key == ('file', path),
  );
  final next = rows.indexWhere(
    (each) => each is CodeAside && !each.within,
    row + 1,
  );
  return layout.settledOffsetOf(next < 0 ? rows.length : next) -
      layout.settledOffsetOf(row + 1);
}

/// The chat whose face the open commit's header shows by who landed it;
/// none for no face.
ChatId? historyHeadFace(WidgetTester tester) => tester
    .widgetList<ChatAvatar>(
      find.descendant(of: historyHead, matching: find.byType(ChatAvatar)),
    )
    .singleOrNull
    ?.chat
    .id;

/// The row of the open commit's file at [path] in History, which a click
/// opens under it or folds (A296).
Finder historyFileRow(String path) => inHistory(find.bySemanticsLabel(path));

/// Each file row of the open commit in History, in its order down it, as
/// its texts read, `open` before them for the one open under its row.
List<String> historyFilesShown(WidgetTester tester) {
  final rows = inHistory(
    find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.button == true &&
          widget.properties.expanded != null &&
          widget.properties.label != null,
    ),
  );
  final down = [for (var at = 0; at < rows.evaluate().length; at++) rows.at(at)]
    ..sort((a, b) => tester.getRect(a).top.compareTo(tester.getRect(b).top));
  return [
    for (final row in down)
      [
        if (tester.widget<Semantics>(row).properties.expanded ?? false) 'open',
        ..._textsIn(tester, row),
      ].join(' '),
  ];
}

/// Starts the app on [backend] in a window of [size], opens the review given
/// the window, its list on Commits, and History in the code's place, as a
/// click on each does, and waits out what each moves.
Future<void> openHistoryExpanded(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = desktopDrawing,
}) async {
  await startWithReview(tester, backend, size: size);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
}

/// Starts the app on [backend] on the phone, opens the review, its list on
/// Commits, and History in the code's place, as a tap on each does, and
/// waits out what each moves.
Future<void> openHistoryOnPhone(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await openReviewOnPhone(tester, backend);
  await tester.tap(inReviewList(find.text('Commits')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('History')));
  await letPageSettle(tester);
}

/// History's radios in the review's list (A154; round 4's `.rds`), in
/// their order: `on` or `off`, then each of its texts, as
/// `on All changes 3`.
List<String> historyRadiosShown(WidgetTester tester) {
  final radios = find.descendant(
    of: inReviewList(find.byType(HistoryRadios)),
    matching: find.byType(ListButton),
  );
  return [
    for (var at = 0; at < radios.evaluate().length; at++)
      [
        if (tester.widget<ListButton>(radios.at(at)).selected ?? false)
          'on'
        else
          'off',
        ..._textsIn(tester, radios.at(at)),
      ].join(' '),
  ];
}

/// Review its changes in History's open commit, its count of those left
/// after it while any is.
Finder get reviewItsChanges =>
    inHistory(find.textContaining(RegExp('^Review its changes')));

/// Makes the commit whose row in the review's list reads [words] the
/// code's lens, as a click on its row does, opening it in History (A154),
/// then a click on its Review its changes, and waits out what each moves.
/// The list stands on its Commits key.
Future<void> reviewCommitOf(WidgetTester tester, String words) async {
  await tester.tap(inReviewList(find.text(words)));
  await letPageSettle(tester);
  await tester.tap(reviewItsChanges);
  await letPageSettle(tester);
}

/// The mark of the review's file row reading [name] ([ReviewFileMark]),
/// its dot or its green check, which a click marks or takes back (A363).
Finder fileMarkOf(String name) =>
    find.descendant(of: treeRowOf(name), matching: find.byType(ReviewFileMark));

/// The end of the review's folder row reading [name] ([ReviewFolderEnd]).
Finder folderEndOf(String name) => find.descendant(
  of: treeRowOf(name),
  matching: find.byType(ReviewFolderEnd),
);

/// The check at the end of the review's folder row reading [name], its
/// ring's or, the folder marked, its green check, which a click marks or
/// takes back (A363).
Finder folderCheckOf(String name) => find
    .descendant(
      of: folderEndOf(name),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is ReviewRingCheck ||
            (widget is Glyph && widget.data == Glyphs.check),
      ),
    )
    .first;

/// What the end of the review's folder row reading [name] draws whole
/// beside its words (A363): `check in its ring`, its ring's, or `green
/// check`, the check in the positive's colour, or nothing.
String folderCheckShown(WidgetTester tester, String name) {
  final end = folderEndOf(name);
  final palette = Palette.of(tester.element(end));
  // Drawn whole, and not the check inside a ring, which its ring names.
  bool whole(Element element) {
    var opaque = true;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget case Opacity(:final opacity) when opacity < 1) {
        opaque = false;
      }
      if (ancestor.widget is ReviewRingCheck) opaque = false;
      return ancestor.widget is! ReviewFolderEnd;
    });
    return opaque;
  }

  return [
    for (final element
        in find
            .descendant(
              of: end,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is ReviewRingCheck ||
                    (widget is Glyph && widget.data == Glyphs.check),
              ),
            )
            .evaluate())
      if (whole(element))
        switch (element.widget) {
          ReviewRingCheck() => 'check in its ring',
          Glyph(:final color) when color == palette.positive => 'green check',
          final other => '$other',
        },
  ].join(', ');
}

/// Whether the name of the review's tree's row reading [name] reads
/// muted, in the fourth ink, as a marked folder's and file's do (A363).
bool nameMuted(WidgetTester tester, String name) {
  final text = inReviewList(find.text(name)).first;
  return tester.widget<Text>(text).style?.color ==
      Palette.of(tester.element(text)).ink4;
}

/// The path of each file row of the review's list selected, the file the
/// code shows, in their order.
List<String> filesSelected(WidgetTester tester) => [
  for (final row in tester.widgetList<ReviewFileRow>(
    inReviewList(find.byType(ReviewFileRow)),
  ))
    if (row.selected) row.path,
];

/// The words of the one tip [within] finds, whose control the pointer
/// rests on to show it ([Tip]), as a mark of the review's tree names what
/// a click on it does (A363).
String? tipOf(WidgetTester tester, Finder within) => tester
    .widget<Tip>(find.descendant(of: within, matching: find.byType(Tip)))
    .tip;
