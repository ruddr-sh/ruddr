import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart'
    show Color, ColoredBox, Offset, Rect, RichText, TextDecoration, TextSpan;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/word_edits.dart' show diffOf;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/files.dart' show fileLinesOf;
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_blocks.dart'
    show PageBody, ReviewBlockRow;
import 'package:ruddr_flutter/src/shell/page_edit.dart' show PageMode;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show CodeBlock, LinePaint, NotePlus, ReviewLineRow;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;
import 'package:ruddr_flutter/src/widgets/marked_words.dart'
    show MarkedWords, RenderMarkedWords;

import 'descendant.dart';
import 'files_fixtures.dart' show CodeFiles;
import 'images.dart' show imageOf;
import 'pages.dart' show letPageSettle;
import 'pixels.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';
import 'reviews.dart';
import 'selection.dart' show clickAt, wordsLinesIn, wordsRectIn;

// A review's Markdown files as their tests give them (A705): their text at the
// base and at the head, and the changes git finds between the two; and what
// their pages show.

/// kestrel's docs/backups.md, as design page 143 draws its change: how often it
/// keeps a copy and how one is restored, and when one is sent again, folded
/// between.
abstract final class BackupsPage {
  static const path = 'docs/backups.md';

  static const was = '''
# Backups

Kestrel keeps a copy of your data every night. Copies stay on the server that made them, so a lost server takes them with it.

## Restore a copy

To restore a copy, stop the server, put the copy in place of the database, and start the server again. Everything written since the copy was made is lost.

1. Stop the server.
2. Copy the backup over `kestrel.db`.
3. Start the server.

```sh
kestrel stop
cp backups/2026-11-05.db kestrel.db
kestrel start
```

Devices that were offline send what they wrote once they reach the server again.

## Keep copies elsewhere

Set a folder to send each copy to.
It can be a mounted drive or a bucket.

A copy that couldn't be sent is tried again with the next one, and Kestrel says so on its status page.
''';

  static const now = '''
# Backups

Kestrel keeps a copy of your data every hour. Copies stay on the server that made them, so a lost server takes them with it.

## Restore a copy

Run `kestrel restore` and pick a copy. The server stops by itself, takes the copy and starts again. What was written since then is kept beside it, so you can still bring a note back.

```sh
kestrel restore 2026-11-05
```

> **A restore signs every device out.** Each one signs in again with its own code.

Devices that were offline send what they wrote once they reach the server again.

## Keep copies elsewhere

Set a folder to send each copy to.
It can be a mounted drive or a bucket.

A copy that couldn't be sent is tried again within the hour, and Kestrel says so on its status page.
''';
}

/// The file at [path] as a review has it, reading [was] at its base and [now] at
/// its head, none at an end it isn't at, renamed [from] another path where it
/// was: the changes git finds between the two, each with the [around] lines
/// about it, `<id>1` and on.
ReviewFile markdownFile({
  String path = BackupsPage.path,
  String? from,
  required String? was,
  required String? now,
  String id = 'm',
  int around = 3,
}) => ReviewFile(
  path: path,
  from: from,
  status: was == null
      ? ReviewFileStatus.added
      : now == null
      ? ReviewFileStatus.removed
      : from != null
      ? ReviewFileStatus.renamed
      : ReviewFileStatus.changed,
  changes: _changesOf(
    was == null ? const [] : fileLinesOf(was),
    now == null ? const [] : fileLinesOf(now),
    id: id,
    around: around,
  ),
);

List<ReviewChange> _changesOf(
  List<String> was,
  List<String> now, {
  required String id,
  required int around,
}) {
  final (:deleted, :inserted) = diffOf(was, now)!;
  final gone = deleted.toSet();
  final came = inserted.toSet();
  final lines = <ReviewLine>[];
  for (var old = 0, fresh = 0; old < was.length || fresh < now.length;) {
    final kind = gone.contains(old)
        ? ReviewLineKind.removed
        : came.contains(fresh)
        ? ReviewLineKind.added
        : ReviewLineKind.context;
    final adds = kind == ReviewLineKind.added;
    lines.add(
      ReviewLine(
        kind: kind,
        oldLine: adds ? null : old + 1,
        newLine: kind == ReviewLineKind.removed ? null : fresh + 1,
        text: adds ? now[fresh] : was[old],
        commit: adds ? ReviewPage.second : null,
      ),
    );
    if (!adds) old++;
    if (kind != ReviewLineKind.removed) fresh++;
  }
  final changes = <ReviewChange>[];
  for (var at = 0; at < lines.length;) {
    final first = lines.indexWhere(
      (line) => line.kind != ReviewLineKind.context,
      at,
    );
    if (first < 0) break;
    // To where more lines stand as they did than two changes have around them.
    var last = first;
    for (var next = first + 1; next < lines.length; next++) {
      if (next - last > 2 * around + 1) break;
      if (lines[next].kind != ReviewLineKind.context) last = next;
    }
    final hunk = lines.sublist(
      math.max(at, first - around),
      math.min(lines.length, last + around + 1),
    );
    int startOf(int? Function(ReviewLine) number) =>
        hunk.map(number).nonNulls.firstOrNull ?? 0;
    int countOf(int? Function(ReviewLine) number) =>
        hunk.map(number).nonNulls.length;
    changes.add(
      ReviewChange(
        id: '$id${changes.length + 1}',
        oldStart: startOf((line) => line.oldLine),
        oldCount: countOf((line) => line.oldLine),
        newStart: startOf((line) => line.newLine),
        newCount: countOf((line) => line.newLine),
        commits: const [ReviewPage.second],
        lines: hunk,
      ),
    );
    at = last + 1;
  }
  return changes;
}

/// A Markdown file of a review by its text at each end ([markdownFile]).
typedef MarkdownText = ({String path, String? from, String? was, String? now});

/// A review of kestrel's [files], the changes [marked] names marked, on a server
/// that gives a file's text at both its ends once the file shows: [first], then
/// [others], the changes of each named by [ids], `m`, `n`, `o` and on; your
/// notes on it, [notes]; and, with threads [onGitHub], none or more, a pull
/// request's. With the [folder] its branch is checked out in, its files at its
/// head stand there, where Find looks, and those it doesn't change, [beside], by
/// their paths. In History its one commit wrote [written], and no other.
FakeBackend markdownReview(
  MarkdownText first, {
  List<MarkdownText> others = const [],
  Set<String> marked = const {},
  List<PageEntry> notes = const [],
  List<ReviewGitHubThread>? onGitHub,
  String? folder,
  Map<String, String> beside = const {},
  Map<String, WrittenText> written = const {},
}) {
  final texts = [first, ...others];
  final files = [
    for (final (at, (:path, :from, :was, :now)) in texts.indexed)
      markdownFile(
        path: path,
        from: from,
        was: was,
        now: now,
        id: String.fromCharCode('m'.codeUnitAt(0) + at),
      ),
  ];
  final review = _reviewOf(files, marked: marked, folder: folder);
  final commits = review.commits;
  return ReviewPage.backend(
    view: ReviewPage.viewOf(notes),
    review: onGitHub == null
        ? review
        : ReviewPage.reviewOf(
            source: ReviewSource.pr,
            url: PullReview.url,
            title: 'Say how backups work',
            github: PullReview.githubOf(threads: onGitHub),
            files: files,
            commits: commits,
            state: review.state,
          ),
    files: {
      for (final (:path, :from, :was, :now) in texts) ...{
        if (was != null)
          (ReviewPage.id, from ?? path, CodeSide.base): fileLinesOf(was),
        if (now != null) (ReviewPage.id, path, CodeSide.head): fileLinesOf(now),
      },
    },
    worktreeFiles: [
      if (folder != null)
        for (final (:path, from: _, was: _, :now) in texts)
          if (now != null)
            CodeFiles.inLanguage('markdown', path, now, worktree: folder),
      if (folder != null)
        for (final MapEntry(key: path, value: text) in beside.entries)
          CodeFiles.inLanguage('markdown', path, text, worktree: folder),
    ],
    commitDiffs: [if (written.isNotEmpty) _secondWriting(written)],
    commitTexts: _textsOfSecond(written),
  )..sendsTexts = true;
}

Review _reviewOf(
  List<ReviewFile> files, {
  Set<String> marked = const {},
  String? folder,
  String head = ReviewPage.second,
}) => reviewInFolders(
  page: ReviewPage.id,
  marked: marked,
  folders: [
    ReviewFolder(
      key: '',
      name: 'kestrel',
      branch: 'backups',
      base: ReviewPage.base,
      head: head,
      path: folder,
    ),
  ],
  path: folder,
  files: files,
  commits: [
    ReviewCommit(
      sha: ReviewPage.second,
      key: ReviewPage.second,
      subject: 'docs: Say how backups work',
      author: 'implementer',
      at: DateTime.utc(2026, 11, 25, 9),
      changes: const [],
    ),
  ],
);

/// kestrel's review of [text] ([markdownReview]) once a commit after it, [head],
/// changed other files alone.
Review markdownReviewAt(String head, MarkdownText text) => _reviewOf([
  markdownFile(path: text.path, from: text.from, was: text.was, now: text.now),
], head: head);

/// The picture docs/[address] as the repository has it, by its [blob], with its
/// [bytes]; without them, one of 5 MB, more than the server gives.
ReviewPicture pictureAt(String address, String blob, Uint8List? bytes) => (
  path: 'docs/$address',
  blob: blob,
  type: 'image/png',
  size: bytes?.length ?? 5 << 20,
  bytes: bytes,
);

/// kestrel's review of docs/backups.md, whose picture of the server room was
/// another's, over a paragraph that stands: both drawn as a camera takes them.
FakeBackend photographedReview() =>
    markdownReview((
        path: BackupsPage.path,
        from: null,
        was:
            '# Backups\n\n![The server room](img/old.png)\n\nCopies stay here.\n',
        now:
            '# Backups\n\n![The server room](img/new.png)\n\nCopies stay here.\n',
      ))
      ..reviewPicturesGiven[('img/old.png', ReviewPage.base)] = pictureAt(
        'img/old.png',
        'old',
        _photograph(320, 200),
      )
      ..reviewPicturesGiven[('img/new.png', ReviewPage.second)] = pictureAt(
        'img/new.png',
        'new',
        _photograph(480, 200),
      );

Uint8List _photograph(int width, int height) => (Pixels(
  width,
  height,
)..photograph(Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()))).png;

/// Where the page draws the picture of [bytes], in the window.
Rect pictureOnPage(WidgetTester tester, Uint8List bytes) => tester.getRect(
  imageOf(bytes, within: inReview(find.byType(ReviewBlockRow))),
);

/// How many times the page draws the picture of [bytes].
int picturesOnPage(Uint8List bytes) => imageOf(
  bytes,
  within: inReview(find.byType(ReviewBlockRow)),
).evaluate().length;

/// Scrolls the review's code down half a view at a time, until the block reading
/// [words] stands in sight, and waits out what that moves.
Future<void> scrollToBlock(WidgetTester tester, String words) async {
  final scroll = codeScrollOf(tester);
  while (pageBlock(words).hitTestable().evaluate().isEmpty &&
      scroll.pixels < scroll.maxScrollExtent) {
    scroll.jumpTo(
      math.min(
        scroll.pixels + scroll.viewportDimension / 2,
        scroll.maxScrollExtent,
      ),
    );
    await tester.pump();
  }
  await letPageSettle(tester);
}

/// A Markdown file as a commit wrote it: as it read before, none for a new one,
/// and since.
typedef WrittenText = ({String? was, String now});

/// The review's second commit's own diff, which wrote [files], by their paths.
ReviewCommitDiff _secondWriting(Map<String, WrittenText> files) =>
    ReviewCommitDiff(
      key: ReviewPage.second,
      sha: ReviewPage.second,
      parent: ReviewPage.first,
      files: [
        for (final MapEntry(key: path, value: (:was, :now)) in files.entries)
          ReviewFile(
            path: path,
            status: was == null
                ? ReviewFileStatus.added
                : ReviewFileStatus.changed,
            oldBlob: was == null ? null : 'old:$path',
            newBlob: 'new:$path',
            changes: markdownFile(path: path, was: was, now: now).changes,
          ),
      ],
    );

/// What git gives of [files] at the second commit and its parent.
Map<(String, String), String> _textsOfSecond(Map<String, WrittenText> files) =>
    {
      for (final MapEntry(key: path, value: (:was, :now)) in files.entries) ...{
        (ReviewPage.second, 'old:$path'): ?was,
        (ReviewPage.second, 'new:$path'): now,
      },
    };

/// Your note n1 on [lines] of docs/backups.md, as `4` or `3-5`: at the review's
/// head, or, [gone], at its base; on [quoted] words of them alone.
PageEntry noteOnBackups(
  String lines, {
  bool gone = false,
  QuotedWords? quoted,
}) => PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 56),
  id: 'n1',
  note: 'n1',
  words: 'Say how long it is kept.',
  path: '${BackupsPage.path}:$lines',
  address: gone ? ReviewPage.base : ReviewPage.second,
  quoted: quoted,
);

/// tvaldez's thread on GitHub on [line] of docs/backups.md, at the pull request's
/// [side].
ReviewGitHubThread gitHubOnBackups(int line, {required CodeSide side}) =>
    ReviewGitHubThread(
      id: 501,
      path: BackupsPage.path,
      line: line,
      side: side,
      commit: ReviewPage.second,
      comments: [
        ReviewGitHubComment(
          id: 501,
          who: 'tvaldez',
          at: DateTime.utc(2026, 11, 22, 16),
          body: 'Is this still so?',
        ),
      ],
    );

/// The page of the file that reads [was] at its base and [now] at its head, as
/// its review's change has it.
PageChange? pageOf({
  required String? was,
  required String? now,
  bool mdx = false,
}) => PageChange.read(
  was: was,
  now: now,
  changes: pageLinesOf(markdownFile(was: was, now: now)),
  mdx: mdx,
);

/// The parts of [page] down it: `=` before one that stands as it did, `±` one
/// edited, what went of its words in `[-…-]` and what came in `{+…+}`, `−` one
/// gone and `+` one new; a table's row's cells apart by ` | `, a line a page
/// can't draw as its numbers alone.
List<String> partsOf(PageChange page) => [
  for (final part in page.parts)
    [
      switch (part.stands) {
        PageStands.same => '=',
        PageStands.edited => '±',
        PageStands.gone => '−',
        PageStands.came => '+',
      },
      if (part.block.written)
        'line ${part.block.lines.first}'
      else if (part.stands == PageStands.edited)
        part.pieces.map(_marked).join(' | ')
      else
        _wordsOf(part),
    ].join(' '),
];

/// One picture among them, whose own words changed, is `▣` after them.
String _marked(List<PagePiece> pieces) {
  final runs = <(String, String)>[];
  for (final (:word, :run, :at) in pieces) {
    final mark = switch (word) {
      PageWord.stays => '',
      PageWord.went || PageWord.addressWent => '-',
      PageWord.came || PageWord.addressCame => '+',
    };
    final isPicture =
        at == null && word == PageWord.stays && run.marks.picture != null;
    final its = isPicture ? '▣' : run.words;
    if (runs.lastOrNull case (final last, final words) when last == mark) {
      runs.last = (mark, '$words$its');
    } else {
      runs.add((mark, its));
    }
  }
  return runs.map(wordsAsMarked).join();
}

/// The one block of the review's page that reads [words], those that went and
/// those that came among them, on the desktop or the phone.
Finder pageBlock(String words) => inReview(
  find.byWidgetPredicate(
    (widget) => widget is ReviewBlockRow && _wordsOf(widget.row.part) == words,
  ),
);

/// Clicks, or taps, [words] of the review's page, a link's, and waits out what
/// that moves.
Future<void> tapOnPage(WidgetTester tester, String words) async {
  await tester.tapOnText(
    find.textRange.ofSubstring(
      words,
      descendentOf: inReview(find.byType(ReviewBlockRow)),
    ),
  );
  await letPageSettle(tester);
}

/// The words of the block reading [words], as they're drawn.
Finder textOnBlock(String words) =>
    descendant(of: pageBlock(words), matching: find.byType(RichText)).first;

/// Drags the mouse from the start of [from], in the block reading [block], to
/// the end of [to], in that block or in the one reading [toBlock]; or, where
/// [to] stands over it, from its end up to the start of [to]; lets go, and waits
/// out what that moves.
Future<void> dragOnPage(
  WidgetTester tester, {
  required String block,
  required String from,
  String? toBlock,
  required String to,
}) async {
  final start = wordsLinesIn(tester, textOnBlock(block), from);
  final end = wordsLinesIn(tester, textOnBlock(toBlock ?? block), to);
  final up = end.last.bottom <= start.first.top;
  const inside = Offset(1, 0);
  final mouse = await tester.startGesture(
    up ? start.last.centerRight - inside : start.first.centerLeft + inside,
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(
    up ? end.first.centerLeft + inside : end.last.centerRight - inside,
  );
  await tester.pump();
  await mouse.up();
  await letPageSettle(tester);
}

/// Clicks [words] in the block reading [block] with Ctrl held, and waits out what
/// that moves.
Future<void> ctrlClickOnPage(
  WidgetTester tester,
  String block,
  String words,
) async {
  final at = middleOnPage(tester, block, words);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await clickAt(tester, at, times: 1);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// The middle of [words] in the block reading [block], in the window.
Offset middleOnPage(WidgetTester tester, String block, String words) =>
    wordsRectIn(tester, textOnBlock(block), words).center;

/// Whether [words] of the block reading [block] stand marked, as a note open is
/// on them.
bool isMarkedOnPage(WidgetTester tester, String block, String words) {
  final at = middleOnPage(tester, block, words);
  return tester
      .renderObjectList<RenderMarkedWords>(
        descendant(of: pageBlock(block), matching: find.byType(MarkedWords)),
      )
      .any(
        (mark) =>
            mark.shown == 1 &&
            mark.marked.any((rect) => rect.contains(mark.globalToLocal(at))),
      );
}

/// Taps the block reading [words] on the phone, once, and waits until no second
/// tap would make it a double tap, and out what that moves.
Future<void> tapBlockOnPhone(WidgetTester tester, String words) async {
  await tester.tap(pageBlock(words));
  await tester.pump(kDoubleTapTimeout);
  await letPageSettle(tester);
}

/// Whether what [finder] finds stands between the blocks reading [above] and
/// [below], clear of both.
bool standsBetweenBlocks(
  WidgetTester tester,
  Finder finder, {
  required String above,
  required String below,
}) =>
    tester.getRect(pageBlock(above)).bottom <= tester.getTopLeft(finder).dy &&
    tester.getBottomLeft(finder).dy <= tester.getTopLeft(pageBlock(below)).dy;

/// Clicks the block reading [words] with Ctrl held, and waits out what that
/// moves.
Future<void> ctrlClickBlock(WidgetTester tester, String words) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(pageBlock(words));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// Where the gutter's signs stand on the block reading [words], at its first
/// line.
Offset gutterOn(WidgetTester tester, String words) =>
    tester.getTopLeft(pageBlock(words)) + const Offset(45, 10);

/// The + in the gutter of that block, as it stands under the pointer.
Finder notePlusOnBlock(String words) =>
    descendant(of: pageBlock(words), matching: find.byType(NotePlus));

/// The colour of the bar down the side of the quote that block stands in.
Color barOfBlock(WidgetTester tester, String words) => tester
    .widget<ColoredBox>(
      descendant(
        of: descendant(of: pageBlock(words), matching: find.byType(PageBody)),
        matching: find.byType(ColoredBox),
      ),
    )
    .color;

/// The words of that block drawn with a line under them, as a link is.
List<String> underlinedOnBlock(WidgetTester tester, String words) {
  final underlined = <String>[];
  for (final text in tester.widgetList<RichText>(
    descendant(of: pageBlock(words), matching: find.byType(RichText)),
  )) {
    text.text.visitChildren((span) {
      if (span case TextSpan(
        text: final words?,
        :final style,
      ) when style?.decoration?.contains(TextDecoration.underline) ?? false) {
        underlined.add(words);
      }
      return true;
    });
  }
  return underlined;
}

/// How tall that block's row stands now, as far as it has folded or opened.
double blockTallNow(WidgetTester tester, String words) {
  final layout = codeLayoutIn(tester, reviewCode);
  return layout.heightAt(
    layout.rows.indexWhere(
      (row) => row is CodeBlock && _wordsOf(row.part) == words,
    ),
  );
}

String _wordsOf(PagePart part) =>
    part.block.words.map((words) => words.text).join(' | ');

/// The box of the change on the block of the review's page that reads [words].
Finder boxOnBlock(String words) => descendant(
  of: pageBlock(words),
  matching: find.bySemanticsLabel(RegExp(r'^(Mark reviewed|Reviewed)$')),
);

/// The blocks of the review's page that carry a box, by their words, down it;
/// and those of them whose box is ringed, as the change in front of you.
List<String> blocksBoxed(WidgetTester tester) => [
  for (final block in _blocksBuilt(tester))
    if (block.row.first) _wordsOf(block.row.part),
];
List<String> blocksInFront(WidgetTester tester) => [
  for (final block in _blocksBuilt(tester))
    if (block.row.first && block.boxInFront) _wordsOf(block.row.part),
];

/// What the bar beside the change in front of you runs past on the review's
/// page, down it: each block by its words, and each line a page can't draw.
List<String> besideTheBar(WidgetTester tester) => [
  for (final element in inReview(
    find.byWidgetPredicate(
      (widget) => widget is ReviewBlockRow || widget is ReviewLineRow,
    ),
  ).evaluate())
    if (tester
            .widget<LinePaint>(
              descendant(of: itself(element), matching: find.byType(LinePaint)),
            )
            .bar !=
        null)
      switch (element.widget) {
        ReviewBlockRow(:final row) => _wordsOf(row.part),
        ReviewLineRow(:final row) => row.line.text,
        _ => throw StateError('No row of the code'),
      },
];

Iterable<ReviewBlockRow> _blocksBuilt(WidgetTester tester) =>
    tester.widgetList<ReviewBlockRow>(inReview(find.byType(ReviewBlockRow)));

/// Read and Markdown in the review's code's head, and [name] of them.
Finder get readsAs =>
    inReview(find.byWidgetPredicate((widget) => widget is Tabs<PageMode>));
Finder readsAsTab(String name) =>
    descendant(of: readsAs, matching: find.text(name));

/// The blocks of the review's page whose words reach past their row's foot, or
/// the next row's head, by a pixel or more: none on a page measured as it's
/// drawn.
List<String> blocksCut(WidgetTester tester) => [
  for (final element in inReview(find.byType(ReviewBlockRow)).evaluate())
    if (itself(element) case final row)
      for (final words in descendant(
        of: row,
        matching: find.byType(RichText),
      ).evaluate())
        if (tester.getRect(itself(words)).bottom >
            tester.getRect(row).bottom + 1)
          (words.widget as RichText).text.toPlainText(),
];

/// A Markdown file of [count] paragraphs, each of four lines in the file
/// ([wrappedLine]), the second saying how often its copy [goes].
String wrappedText(int count, {required String goes}) =>
    '${[
      for (var n = 1; n <= count; n++) [for (var line = 1; line <= 4; line++) wrappedLine(n, line, goes: goes)].join('\n'),
    ].join('\n\n')}\n';
String wrappedLine(int n, int line, {String goes = 'hourly'}) =>
    'Copy $n, line $line${line == 2 ? ', goes $goes' : ''}.';

/// kestrel's review whose second commit writes docs/backups.md new, reading
/// [now] there, and each of [others] by its path, and changes those of
/// [changed], git giving their texts at the commit.
FakeBackend historyOfBackups(
  String now, {
  Map<String, String> others = const {},
  Map<String, WrittenText> changed = const {},
}) {
  final written = <String, WrittenText>{
    BackupsPage.path: (was: null, now: now),
    for (final MapEntry(key: path, value: text) in others.entries)
      path: (was: null, now: text),
    ...changed,
  };
  return ReviewPage.backend(
    commitDiffs: [_secondWriting(written)],
    commitTexts: _textsOfSecond(written),
  );
}

/// A long Markdown file of [count] paragraphs, `Copy 1 stays on server 1.` and
/// on, a blank line between each two, those numbered [stayed] saying that it
/// stayed there.
String copiesText(int count, {Set<int> stayed = const {}}) =>
    '${[for (var n = 1; n <= count; n++) stayed.contains(n) ? copyStayed(n) : copyStays(n)].join('\n\n')}\n';
String copyStays(int n) => 'Copy $n stays on server $n.';
String copyStayed(int n) => 'Copy $n stayed on server $n.';
