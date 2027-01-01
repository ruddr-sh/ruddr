import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/code_lines.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart' show CodeWrapButton;
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart'
    show SuggestedChange, SuggestedLine;
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph;
import 'package:ruddr_flutter/src/widgets/side_roll.dart' show EdgeFades;
import 'package:ruddr_flutter/src/widgets/wide_block.dart';

import 'app.dart' show mouseIn;
import 'motion.dart';
import 'pull_review_fixtures.dart';
import 'review_fixtures.dart';

// What's wider than its room (A773; scroll.md, *What's wider than its room*;
// design page 152), as each place's tests read it.

/// The command that runs two parts' tests, wider than any thread.
const wideCommand =
    'flutter test test/search/field_windows_test.dart '
    'test/search/field_android_test.dart '
    '--dart-define=CAPTURES_DIR=build/captures --concurrency=2';

/// Another, as wide, and one no wider than a phone.
const wideFormat =
    'dart format lib/src/search/field_windows.dart '
    'lib/src/search/field_android.dart '
    'test/search/field_windows_test.dart test/search/field_android_test.dart';
const shortCommand = 'git status';

/// Where the parts lie, a tree drawn with letters, its second line wider than
/// any thread.
const wideTree =
    'lib/src/search\n'
    '├── field_windows.dart     the copy of 0.6.0, with its hint and its clear '
    'button drawn by us, as Windows draws them in its own fields\n'
    '└── field_android.dart     the copy of 1.1.3';

/// The two parts and what changed in each, a table wider than any thread.
const partsTable =
    '| Part | Copy of | What we changed |\n'
    '|---|---|---|\n'
    '| search_field_windows | 0.6.0 | the field keeps its hint while you type, '
    'its clear button stands at its end, and the hint fades as the first '
    'letter comes in |\n'
    '| search_field_android | 1.1.3 | it builds with the newer build tools, '
    'the results list keeps its place as a filter changes, and a long press on '
    'a result opens its menu where your finger is |';

/// A path of 150 letters, which no table's cell can wrap, and a table with it in
/// one.
final longPath = 'search_${'field_' * 24}';
final pathTable = '| Part | Where |\n|---|---|\n| Windows | $longPath |';

/// What a search goes through, a diagram wider than any panel, as its Mermaid block.
const wideDiagram =
    '```mermaid\n'
    'flowchart LR\n'
    '  typed[What you type] --> waits[A short wait] --> server[The server] '
    '--> index[The index of names] --> ranks[The closest first] '
    '--> list[The list of results] --> opens[The one you open]\n'
    '```';

/// [code] in a block of its own.
String fenced(String code) => '```\n$code\n```';

/// Design page 152's message: the table, the command and the tree, each after
/// its line.
final partsWords =
    'Two parts are copied in, each under its own name:\n\n'
    '$partsTable\n\n'
    'Their tests run together:\n\n'
    '```bash\n$wideCommand\n```\n\n'
    'And this is where they lie:\n\n'
    '${fenced(wideTree)}';

/// Search's agent's answer reading [text], at 14:06.
AgentMessage answerOf(String text, {String id = 'wide'}) => AgentMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 6),
  messageId: id,
  text: text,
);

/// The words of a comment Design pages' agent drafted on the picker's lines 42
/// to 43: a suggestion that adds a comment to the first of them.
const suggestedReturn =
    '    if (model == state) return; '
    '// a second pick of the same model writes nothing, and wakes no other '
    'window';
const suggestedWords =
    'Suggestion: The list closes on the first pick, and a second one still '
    'comes from the keyboard.\n\n'
    '```suggestion\n$suggestedReturn\n    state = model;\n```\n\n'
    'The same holds for the effort.';

/// PR #212's review, your note on the picker's lines 42 to 43, and the comment
/// its agent drafted there, [words].
FakeBackend commentDrafted(String words) => PullReview.backend(
  github: PullReview.githubOf(threads: const []),
  thread: [
    ReviewPage.note,
    PageEntry(
      kind: PageEntryKind.draft,
      at: DateTime(2026, 11, 23, 11, 4),
      id: 'n10',
      note: ReviewPage.note.id,
      words: words,
    ),
  ],
);

/// Shows [child] alone in a room [width] wide, in the light theme, as the app
/// draws it.
Future<void> showInRoom(
  WidgetTester tester,
  Widget child, {
  required double width,
}) => tester.pumpWidget(
  ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light,
      home: Material(
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  ),
);

/// [code] as a block of it stands anywhere, in the test's own type.
Widget blockOf(String code) => CodeBlock(
  lines: [for (final line in code.split('\n')) TextSpan(text: line)],
  type: (
    style: const TextStyle(fontFamily: 'JetBrains Mono', fontSize: 12),
    strut: null,
  ),
  ground: const Color(0xFFFFFFFF),
);

/// The block of code whose first words are [code]'s, in [within] if given.
Finder codeBlock(String code, {Finder? within}) {
  final block = find.byWidgetPredicate(
    (widget) =>
        widget is CodeBlock &&
        widget.lines
            .map((line) => line.toPlainText())
            .join('\n')
            .startsWith(code),
  );
  return within == null ? block : find.descendant(of: within, matching: block);
}

/// What draws [words] in [within].
Finder wordsUnder(Finder within, String words) => find.descendant(
  of: within,
  matching: find.textContaining(words, findRichText: true),
);

/// The block or the table that holds [inside], with its bar's lane.
Finder wideAround(Finder inside) =>
    find.ancestor(of: inside, matching: find.byType(WideBlock)).first;

/// The scroll sideways of the block or the table that holds [inside].
ScrollPosition acrossOf(WidgetTester tester, Finder inside) => tester
    .state<ScrollableState>(
      find
          .descendant(of: wideAround(inside), matching: find.byType(Scrollable))
          .first,
    )
    .position;

/// The sides [block] fades at, as what's cut there goes on.
({bool left, bool right}) fadesOf(WidgetTester tester, Finder block) {
  final fades = tester.widget<EdgeFades>(
    find.descendant(of: block, matching: find.byType(EdgeFades)),
  );
  return (left: fades.left > 0, right: fades.right > 0);
}

/// Rests a mouse on the middle of [block], and lets what shows for it come.
Future<TestGesture> pointAt(WidgetTester tester, Finder block) async {
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(block));
  await tester.pump();
  await tester.pump(motionLimit);
  return mouse;
}

/// Clicks the glyph of [button] with [mouse], and waits out what that moves.
Future<void> clickOn(
  WidgetTester tester,
  TestGesture mouse,
  Finder button,
) async {
  final at = tester.getCenter(glyphOf(button));
  await mouse.moveTo(at);
  await tester.pump();
  await mouse.down(at);
  await mouse.up();
  await tester.pump();
  await settle(tester);
}

/// The scroll sideways inside [block].
ScrollPosition acrossIn(WidgetTester tester, Finder block) => tester
    .state<ScrollableState>(
      find.descendant(of: block, matching: find.byType(Scrollable)).first,
    )
    .position;

/// A row of code as it's drawn: its words and where they stand in the window.
typedef DrawnRow = ({String words, Rect at});

/// The rows [block]'s code is drawn in, down it, its lines' numbers left out.
List<DrawnRow> rowsIn(WidgetTester tester, Finder block) {
  final lines = find.descendant(of: block, matching: find.byType(CodeLines));
  return [
    for (final text
        in find
            .descendant(of: lines, matching: find.byType(RichText))
            .evaluate())
      if (text.renderObject case final RenderParagraph paragraph
          when int.tryParse(paragraph.text.toPlainText()) == null)
        ..._rowsOf(paragraph),
  ];
}

List<DrawnRow> _rowsOf(RenderParagraph paragraph) {
  final text = paragraph.text.toPlainText();
  final place = paragraph.getTransformTo(null);
  final rows = <DrawnRow>[];
  var from = 0;
  for (final line in text.split('\n')) {
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: from, extentOffset: from + line.length),
    );
    if (boxes.isNotEmpty) {
      rows.add((
        words: line,
        at: MatrixUtils.transformRect(
          place,
          boxes
              .map((box) => box.toRect())
              .reduce((all, each) => all.expandToInclude(each)),
        ),
      ));
    }
    from += line.length + 1;
  }
  return rows;
}

/// How many letters past [first]'s start [row] starts, both of one block.
int lettersIn(DrawnRow row, DrawnRow first) =>
    ((row.at.left - first.at.left) / (first.at.width / first.words.length))
        .round();

/// How a line stands in [block]: whether it goes on in rows, whether all of
/// them stand inside the block, and how many letters in every one after the
/// first does; null for some further in than others.
({bool goesOn, bool inside, int? after}) standsIn(
  WidgetTester tester,
  Finder block,
) {
  final rows = rowsIn(tester, block);
  final box = windowRect(tester, block);
  final after = {for (final row in rows.skip(1)) lettersIn(row, rows.first)};
  return (
    goesOn: rows.length > 1,
    inside: rows.every(
      (row) => row.at.left >= box.left && row.at.right <= box.right,
    ),
    after: after.length == 1 ? after.single : null,
  );
}

/// Where [finder]'s one box stands in the window, as big as it's drawn there.
Rect windowRect(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

/// The Wrap in [block]'s corner, and its Copy.
Finder wrapOf(Finder block) => _buttonOf(block, CodeWrapButton.label);
Finder codeCopyIn(Finder block) => _buttonOf(block, 'Copy the code');

/// The glyph of [button], whose own ground reaches past it, under the button
/// beside it.
Finder glyphOf(Finder button) =>
    find.descendant(of: button, matching: find.byType(Glyph));

Finder _buttonOf(Finder block, String label) => find.descendant(
  of: block,
  matching: find.byWidgetPredicate(
    (widget) => widget is CopyButton && widget.label == label,
  ),
);

/// The lines a suggestion in [within] draws, each with its rows' words, and
/// the words marked on it.
List<({bool added, List<String> rows, String marked})> suggestedIn(
  WidgetTester tester,
  Finder within,
) => [
  for (final line
      in find
          .descendant(
            of: find.descendant(
              of: within,
              matching: find.byType(SuggestedChange),
            ),
            matching: find.byType(SuggestedLine),
          )
          .evaluate())
    (
      added: (line.widget as SuggestedLine).added,
      rows: [for (final row in rowsIn(tester, _itself(line))) row.words.trim()],
      marked: _markedIn((line.widget as SuggestedLine).span),
    ),
];

/// The line of the suggestion in [within] that reads [text], [added] or
/// removed.
Finder suggestedLine(Finder within, String text, {bool added = true}) =>
    find.descendant(
      of: within,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SuggestedLine &&
            widget.text == text &&
            widget.added == added,
      ),
    );

Finder _itself(Element element) =>
    find.byElementPredicate((each) => identical(each, element));

/// The words of [span] that stand on a ground of their own, one after another.
String _markedIn(InlineSpan span) {
  final marked = StringBuffer();
  span.visitChildren((each) {
    if (each is TextSpan && each.style?.backgroundColor != null) {
      marked.write(each.text ?? '');
    }
    return true;
  });
  return marked.toString();
}
