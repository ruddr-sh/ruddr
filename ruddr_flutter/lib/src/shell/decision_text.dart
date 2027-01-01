import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:markdown/markdown.dart' as md;

import '../model/decision.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/table_columns.dart' show SharedColumnWidth;
import '../widgets/whole_pixels.dart';
import '../widgets/wide_block.dart';
import 'code_lines.dart';
import 'message_text.dart';
import 'named_files.dart' show SaidIn;

/// A part of a decision's Markdown as its panel draws it (decisions.md,
/// *Embeds*): Markdown as bubbles render it, a table, or a code reference.
@immutable
sealed class DecisionPart {
  const DecisionPart();
}

/// Markdown, drawn as the agent's words are on the page, a mermaid block
/// among it as its diagram (decisions.md, *Embeds*; A346).
final class MarkdownPart extends DecisionPart {
  const MarkdownPart(this.text);

  final String text;

  @override
  bool operator ==(Object other) => other is MarkdownPart && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

/// A Markdown table: its heading's cells and its rows', each its Markdown as
/// the table reads it, an escaped pipe standing in it as a pipe.
final class TablePart extends DecisionPart {
  const TablePart({required this.head, required this.rows});

  final List<String> head;
  final List<List<String>> rows;

  @override
  bool operator ==(Object other) =>
      other is TablePart &&
      listEquals(other.head, head) &&
      other.rows.length == rows.length &&
      [
        for (var at = 0; at < rows.length; at++)
          listEquals(other.rows[at], rows[at]),
      ].every((same) => same);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(head),
    Object.hashAll(rows.map(Object.hashAll)),
  );
}

/// A code reference, `[[path:lines]]` on a line of its own: the file and
/// its lines, which the panel shows as the server read them.
final class CodeReferencePart extends DecisionPart {
  const CodeReferencePart(this.reference);

  /// As the agent wrote it, as `PROTOTYPES.md:113-116`.
  final String reference;

  /// As the panel shows it, its lines' range with a dash between them:
  /// `PROTOTYPES.md:113–116`.
  String get label => referenceLabel(reference);

  @override
  bool operator ==(Object other) =>
      other is CodeReferencePart && other.reference == reference;

  @override
  int get hashCode => reference.hashCode;
}

/// [reference], a code reference, as the panel shows it: with a dash
/// between its lines' first and last.
String referenceLabel(String reference) => reference.replaceAllMapped(
  RegExp(r'(\d)-(\d)'),
  (match) => '${match[1]}–${match[2]}',
);

/// [text], a decision's Markdown, in the parts its panel draws, in its
/// order: a table, or a code reference on a line of its own, apart; a code
/// reference within a line, as code there. A fenced block keeps whatever
/// it holds.
List<DecisionPart> decisionPartsOf(String text) {
  final parts = <DecisionPart>[];
  final lines = text.split('\n');
  final held = <String>[];
  void flush() {
    final markdown = held.join('\n').trim();
    held.clear();
    if (markdown.isNotEmpty) parts.add(MarkdownPart(markdown));
  }

  String? fence;
  for (var at = 0; at < lines.length; at++) {
    final line = lines[at];
    if (fence != null) {
      held.add(line);
      if (line.trimLeft().startsWith(fence)) fence = null;
      continue;
    }
    if (_fence.firstMatch(line) case final opening?) {
      fence = opening[1];
      held.add(line);
      continue;
    }
    if (_reference.firstMatch(line) case final reference?) {
      flush();
      parts.add(CodeReferencePart(reference[1]!.trim()));
      continue;
    }
    if (line.contains('|') &&
        at + 1 < lines.length &&
        _delimiter.hasMatch(lines[at + 1])) {
      if (_tableAt(lines, at) case (final table, final taken)) {
        flush();
        parts.add(table);
        at += taken - 1;
        continue;
      }
    }
    held.add(
      line.replaceAllMapped(
        _inlineReference,
        (match) =>
            match[2] == null ? match[0]! : '`${referenceLabel(match[1]!)}`',
      ),
    );
  }
  flush();
  return parts;
}

final _fence = RegExp(r'^\s{0,3}(`{3,}|~{3,})');
final _reference = RegExp(r'^\s*\[\[([^\]\n]+)\]\]\s*$');

/// A code reference within a line, or, with no second group, brackets that
/// open one and never close it, taken whole: none starts inside them
/// either, so a long run of them is read once, not once from each.
final _inlineReference = RegExp(r'\[\[([^\]\n]+)(\]\])?');

/// A table's delimiter row. Each run of spaces in it is read one way alone,
/// so that a long one with no row after it is read once.
final _delimiter = RegExp(
  r'^\s*(?:\|\s*)?:?-+:?\s*(?:\|\s*:?-+:?\s*)*(?:\|\s*)?$',
);

/// The table that GitHub's Markdown reads in [lines] from [at], as bubbles
/// read Markdown, and how many lines it takes: its heading's, its
/// delimiter row's and a line for each row. Null where it reads none there.
/// Each cell is its Markdown as the table reads it, before the words in it,
/// which the table draws as a message's line reads a cell (A69): a pipe
/// escaped in a cell stands in it, and a row with fewer cells than the
/// heading is filled out.
(TablePart, int)? _tableAt(List<String> lines, int at) {
  var end = at;
  while (end < lines.length && lines[end].trim().isNotEmpty) {
    end++;
  }
  // Markdown's blocks alone, its words left unread: each cell holds its
  // Markdown as the table split its row, whose words [MessageLine] reads
  // as the whole document's reading would next.
  final table = md.BlockParser(
    [for (final line in lines.sublist(at, end)) md.Line(line)],
    md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ),
  ).parseLines().firstOrNull;
  if (table is! md.Element || table.tag != 'table') return null;
  List<List<String>> rowsIn(String part) => [
    for (final each in table.children ?? const <md.Node>[])
      if (each is md.Element && each.tag == part)
        for (final row in each.children ?? const <md.Node>[])
          [
            for (final cell
                in (row as md.Element).children ?? const <md.Node>[])
              cell.textContent,
          ],
  ];

  final head = rowsIn('thead').firstOrNull;
  if (head == null) return null;
  final rows = rowsIn('tbody');
  return (TablePart(head: head, rows: rows), 2 + rows.length);
}

/// [text], a decision's Markdown, in the words its panel shows, with no
/// marks ([DecisionText]): its Markdown's as its bubble reads them, its
/// tables' cells', and each code reference's as the panel names it, with
/// the lines [code] has of it under its name; what a Find looks in for the
/// words you see (A295).
String decisionWordsOf(String text, {List<DecisionCode> code = const []}) => [
  for (final part in decisionPartsOf(text))
    switch (part) {
      MarkdownPart(:final text) => messageWordsOf(text),
      TablePart(:final head, :final rows) => [
        for (final row in [head, ...rows])
          [
            for (final cell in row) messageWordsOf(cell, inline: true),
          ].join(' '),
      ].join('\n'),
      final CodeReferencePart reference => [
        reference.label,
        ...?code
            .where((lines) => lines.reference == reference.reference)
            .firstOrNull
            ?.lines,
      ].join('\n'),
    },
].join('\n');

/// A decision's Markdown, its context's or an option's, as its panel draws
/// it, in the type [DefaultTextStyle] gives (decisions.md, *Embeds*): as
/// the agent's words are drawn on the page, but for its tables, drawn in
/// the panel's own style, and its code references, with the lines [code]
/// has of them. Words [said] in a chat link the files they name
/// ([MessageText.said]).
///
/// GitHub's words ([SaidOnGitHub]), an issue's or a pull request's, name no code
/// of a chat's, and are one message, whose tags reach across its parts (L772):
/// their tables alone are drawn in the panel's style.
class DecisionText extends StatelessWidget {
  const DecisionText(this.text, {super.key, this.code = const [], this.said});

  final String text;

  /// The chat whose decision it is, and when it wrote it; null for words of
  /// GitHub's.
  final SaidIn? said;

  /// The lines the server read of its code references.
  final List<DecisionCode> code;

  /// The room between its parts (the decisions page's `.embeds`).
  static const gap = 10.0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: gap,
    children: [
      if (SaidOnGitHub.around(context))
        MessageText(text, onPage: true, table: DecisionTable.drawn)
      else
        for (final part in decisionPartsOf(text))
          switch (part) {
            MarkdownPart(:final text) => MessageText(
              text,
              onPage: true,
              said: said,
            ),
            final TablePart table => DecisionTable(table),
            final CodeReferencePart reference => CodeReference(
              reference,
              code: code
                  .where((lines) => lines.reference == reference.reference)
                  .firstOrNull,
            ),
          },
    ],
  );
}

/// A table in a decision (the decisions page's `.etbl`): as wide as its
/// words, its columns sharing the panel's room by a message's table's rule
/// where they need more ([SharedColumnWidth]), its heading muted and small,
/// a line over each row, and the first column's words in ink, each cell's
/// as its bubble reads them (A69). It scrolls sideways only past its longest
/// words ([WideBlock]).
class DecisionTable extends StatelessWidget {
  const DecisionTable(TablePart this.table, {super.key})
    : head = const [],
      rows = const [];

  /// One of [head] and [rows], its cells drawn as GitHub's words are
  /// ([MessageText.table]).
  const DecisionTable.drawn(this.head, this.rows, {super.key}) : table = null;

  /// The table its cells are read from; null for one given them.
  final TablePart? table;

  /// Its heading's cells; none where it has no heading.
  final List<DrawnCell> head;
  final List<List<DrawnCell>> rows;

  static List<DrawnCell> _said(List<String> cells) => [
    for (final words in cells)
      (style) => MessageLine(words, inline: true, style: style),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const figures = [FontFeature.tabularFigures()];
    final (head, rows) = switch (table) {
      final table? => (
        _said(table.head),
        [for (final row in table.rows) _said(row)],
      ),
      null => (this.head, this.rows),
    };
    final names = TextStyle(
      fontSize: FontSizes.xs,
      fontWeight: FontWeight.w500,
      height: 1.3,
      color: palette.ink3,
      fontFeatures: figures,
    );
    final cell = TextStyle(
      fontSize: 12,
      height: 1.3,
      color: palette.ink2,
      fontFeatures: figures,
    );
    final first = cell.copyWith(
      color: palette.ink,
      fontWeight: FontWeight.w500,
    );
    return WideBlock(
      child: Table(
        defaultColumnWidth: const SharedColumnWidth(),
        // A cell whose words wrap starts level with those beside it.
        defaultVerticalAlignment: TableCellVerticalAlignment.top,
        border: _RowTops(
          BorderSide(color: palette.line),
          ratio: MediaQuery.devicePixelRatioOf(context),
        ),
        children: [
          if (head.isNotEmpty)
            TableRow(
              children: [
                for (final cell in head)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                    child: cell(names),
                  ),
              ],
            ),
          for (final row in rows)
            TableRow(
              children: [
                for (var column = 0; column < row.length; column++)
                  Container(
                    constraints: BoxConstraints(
                      minHeight: TextSize.box(context, 26),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    alignment: AlignmentDirectional.centerStart,
                    child: row[column](column == 0 ? first : cell),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A table's lines between its rows, each along the top of the row under
/// it, as the decisions page draws a cell's `border-top` (`.etbl td`): on
/// whole pixels of a screen that draws [ratio] pixels a point, in the
/// line's full colour, where [TableBorder] centres them on the boundary, so
/// that each draws across two rows of pixels, paler.
@immutable
class _RowTops extends TableBorder {
  const _RowTops(this.line, {required this.ratio})
    : super(horizontalInside: line);

  final BorderSide line;

  /// The screen's pixels a point.
  final double ratio;

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    required Iterable<double> rows,
    required Iterable<double> columns,
  }) {
    final thick = lineOnWholePixels(line.width, ratio);
    // Not smoothed, so the rasterizer fills whole pixels of the screen in the
    // line's full colour wherever the table sits, as a message's table draws
    // its lines: the table's place moves with the panel's scroll.
    final paint = Paint()
      ..color = line.color
      ..isAntiAlias = false;
    for (final top in rows) {
      canvas.drawRect(
        Rect.fromLTRB(
          rect.left,
          rect.top + top,
          rect.right,
          rect.top + top + thick,
        ),
        paint,
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is _RowTops && other.line == line && other.ratio == ratio;

  @override
  int get hashCode => Object.hash(line, ratio);
}

/// A code reference in a decision (the decisions page's `.cref`): its file
/// and lines on the surface, over [code], its lines as the file had them
/// when the agent wrote them, each with its number, as a message's code is
/// drawn ([CodeBlock]). One the server couldn't read shows its file and lines
/// alone.
class CodeReference extends StatelessWidget {
  const CodeReference(this.reference, {super.key, this.code});

  final CodeReferencePart reference;
  final DecisionCode? code;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final radius = BorderRadius.circular(Radii.card);
    final mono = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: 11,
      height: 1.55,
      color: palette.ink2,
    );
    final code = this.code;
    return DecoratedBox(
      // Its line rings the lines; the head's ground covers it.
      decoration: BoxDecoration(
        borderRadius: radius,
        border: PixelBorder.allOf(context, color: palette.line),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              color: palette.surface,
              child: Row(
                spacing: 6,
                children: [
                  Glyph(Glyphs.code, size: 12, color: palette.ink3),
                  Expanded(
                    child: Text(
                      reference.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mono.copyWith(
                        fontWeight: FontWeight.w500,
                        height: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (code != null && code.lines.isNotEmpty)
              CodeBlock(
                lines: [for (final line in code.lines) TextSpan(text: line)],
                type: (style: mono, strut: null),
                ground: palette.page,
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
                fills: true,
                firstNumber: code.firstLine,
                numbers: mono.copyWith(color: palette.ink3),
              ),
          ],
        ),
      ),
    );
  }
}
