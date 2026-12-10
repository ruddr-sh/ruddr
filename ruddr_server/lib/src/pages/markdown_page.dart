import 'dart:convert';

import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/page_kit.dart';

/// The page the server draws of [markdown], a Markdown file (S93; pages.md,
/// A Markdown file is a page), as the chat draws a message's Markdown: the
/// same parser and flavour, GitHub's (flutter_markdown_plus's), in the
/// app's text, as the chat's page shows the agent's words (shell.md,
/// Formatted messages), at a reading width, in both themes. Its first
/// heading is its `<title>`. Each line of a code block is an element of its
/// own, and what a block holds, but a link, lets a click through to it, so
/// a note's element is the line or block it's on. Each block names its
/// lines in the file ([markdownLines]; S408), which Edit opens.
String markdownPage(String markdown) {
  final nodes = _drawn(markdown);
  final title = _firstHeading(nodes)?.trim();
  return '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
${title == null || title.isEmpty ? '' : '<title>${title.replaceAll(RegExp(r'\s+'), ' ')}</title>\n'}<link rel="stylesheet" href="$_fonts">
<style>
$markdownPageStyle</style>
</head>
<body>
<main class="md">
${md.renderToHtml(nodes)}
</main>
</body>
</html>
''';
}

/// A block of a Markdown page drawn again, as the page draws it (S408;
/// docs.md, Read, Edit, Markdown): [markdown], the page's whole file with
/// your changes, drawn as [markdownPage] draws it, and of it what your
/// block's lines, [from] to [to], from 1, became: each block that starts
/// among them, in order. A list that starts among them stands whole for a
/// block that wasn't one of a list's items, as a paragraph you made a list
/// of; for an [item] you edited, and wherever it starts before them or
/// goes on past them, its items stand, as the page draws them, even the
/// one item of a list of one. So a block closed after an edit stands in
/// its place drawn in the page's own context, its links' definitions and
/// its list's spacing, and a block your edit split stands as its parts;
/// null for none there. No second drawer of Markdown: the page's own.
String? markdownBlock(
  String markdown, {
  required int from,
  required int to,
  required bool item,
}) {
  final found = <md.Element>[];
  void find(List<md.Node> nodes) {
    for (final node in nodes) {
      if (node is! md.Element) continue;
      final [first, last] = [
        for (final line in (node.attributes[markdownLines] ?? '0-0').split(
          '-',
        ))
          int.tryParse(line) ?? 0,
      ];
      final list = node.tag == 'ul' || node.tag == 'ol';
      if (first >= from && first <= to && !(list && (item || last > to))) {
        found.add(node);
      } else if (list) {
        find(node.children ?? []);
      }
    }
  }

  find(_drawn(markdown));
  if (found.isEmpty) return null;
  return [
    for (final block in found) md.renderToHtml([block]),
  ].join('\n');
}

/// The attribute a block's element names its lines in, as `12-14`: its
/// first and last line in the file, from 1 (S408; docs.md, Build notes).
/// A block is a top-level heading, paragraph, table, code block or quote,
/// and each item of a top-level list, one level down. Its lines say where
/// it sits, not what it says: a version's comparison leaves them out.
const markdownLines = 'data-lines';

/// [markdown]'s nodes as a page draws them, each code block's lines
/// apart ([_codeLines]) and each block naming its lines ([_named]).
List<md.Node> _drawn(String markdown) {
  final lines = LineSplitter.split(markdown).map(md.Line.new).toList();
  final starts = _Starts(lines);
  final document = md.Document(
    blockSyntaxes: [starts],
    extensionSet: md.ExtensionSet.gitHubFlavored,
  );
  final nodes = document.parseLineList(lines);
  _named(nodes, lines, starts.blocks());
  _codeLines(nodes);
  return nodes;
}

/// Where each block of a parse begins, as the parser of the page's top
/// level comes to it (S408): put first among the parser's syntaxes, it
/// sees each line the parser starts a block at, and parses none. A line
/// starts one when nothing waits unconsumed before it; the syntax that ran
/// last before the next start is the block's, as the parser keeps it
/// ([md.BlockParser.currentSyntax]). The parsers of what a block holds,
/// as a list's items, read lines of their own, and are passed by.
final class _Starts extends md.BlockSyntax {
  _Starts(this.lines) : _index = Map.identity() {
    for (final (index, line) in lines.indexed) {
      _index[line] = index;
    }
  }

  /// The lines the page's top level parses.
  final List<md.Line> lines;
  final Map<md.Line, int> _index;

  /// Each start, its line and the syntax that ran last before it.
  final _starts = <(int, md.BlockSyntax?)>[];

  /// The parser of the top level, once it started.
  md.BlockParser? _parser;

  @override
  RegExp get pattern => _none;

  @override
  bool canEndBlock(md.BlockParser parser) => false;

  @override
  bool canParse(md.BlockParser parser) {
    if (identical(parser.lines, lines) &&
        !parser.isDone &&
        parser.linesToConsume.length == 1) {
      _parser = parser;
      _starts.add((_index[parser.current]!, parser.currentSyntax));
    }
    return false;
  }

  @override
  md.Node? parse(md.BlockParser parser) => null;

  /// The lines of each block the top level parsed, from 0, in order: its
  /// first, and its last that isn't blank. A run of blank lines, a link's
  /// definition and a footnote's are none: no block of the page holds
  /// them where they stand.
  List<({int first, int last})> blocks() {
    final blocks = <({int first, int last})>[];
    final ends = [
      for (final (line, _) in _starts.skip(1)) line,
      lines.length,
    ];
    final syntaxes = [
      for (final (_, syntax) in _starts.skip(1)) syntax,
      _parser?.currentSyntax,
    ];
    for (final (index, (first, _)) in _starts.indexed) {
      final end = ends[index];
      if (end <= first) continue;
      if (syntaxes[index]
          case md.EmptyBlockSyntax() ||
              md.LinkReferenceDefinitionSyntax() ||
              md.FootnoteDefSyntax() ||
              null) {
        continue;
      }
      var last = end - 1;
      while (last > first && lines[last].isBlankLine) {
        last--;
      }
      blocks.add((first: first, last: last));
    }
    return blocks;
  }
}

/// A pattern that matches no line.
final _none = RegExp(r'(?!)');

/// Names on each of [nodes], the page's top-level blocks, its lines
/// ([markdownLines]) of [lines], those [blocks] found in order, from 1;
/// and on each item of a list
/// among them, its own. An HTML block's text, and the footnotes the parser
/// puts last, name none. Where the blocks found don't pair with the nodes,
/// one by one, none is named: a block whose lines aren't known isn't
/// opened, rather than opened at the wrong ones.
void _named(
  List<md.Node> nodes,
  List<md.Line> lines,
  List<({int first, int last})> blocks,
) {
  final drawn = [
    for (final node in nodes)
      if (node is! md.Element ||
          node.tag != 'section' ||
          node.attributes['class'] != 'footnotes')
        node,
  ];
  if (drawn.length != blocks.length) return;
  String named(int first, int last) => '${first + 1}-${last + 1}';
  for (final (index, node) in drawn.indexed) {
    if (node is! md.Element) continue;
    final (:first, :last) = blocks[index];
    node.attributes[markdownLines] = named(first, last);
    if (node.tag == 'ul' || node.tag == 'ol') {
      final items = [
        for (final child in node.children ?? const <md.Node>[])
          if (child case md.Element(tag: 'li')) child,
      ];
      final starts = _itemStarts(lines, first, last);
      if (starts.length != items.length) continue;
      for (final (at, item) in items.indexed) {
        var end = at + 1 < starts.length ? starts[at + 1] - 1 : last;
        while (end > starts[at] && lines[end].isBlankLine) {
          end--;
        }
        item.attributes[markdownLines] = named(starts[at], end);
      }
    }
  }
}

/// Where each item of the list on [lines] from [first] to [last] starts,
/// as the parser's own list syntax reads them (markdown 7.3.1's
/// `ListSyntax.parse`): a line that isn't blank, holds a list's marker, and
/// doesn't stand as deep as the item before it holds its content, which
/// goes on in it; from each item's marker, its content's depth. A list's
/// marker is up to three spaces, then `-`, `*` or `+`, or up to nine digits
/// and `.` or `)`, then a space, a tab, or the line's end (its
/// `listPattern`), on no thematic break (its `hrPattern`).
List<int> _itemStarts(List<md.Line> lines, int first, int last) {
  final starts = <int>[];
  int? depth;
  for (var at = first; at <= last; at++) {
    final line = lines[at];
    if (line.isBlankLine) continue;
    if (depth != null && depth <= _indentation(line.content)) continue;
    if (_breakLine.hasMatch(line.content)) break;
    final marker = _listMarker.firstMatch(line.content);
    if (marker == null) continue;
    starts.add(at);
    depth = _contentDepth(line.content, marker[1] ?? '');
  }
  return starts;
}

/// How deep [text] stands: its spaces, and each tab to the next stop of 4,
/// as the parser counts it.
int _indentation(String text) {
  var length = 0;
  for (final unit in text.codeUnits) {
    if (unit == 0x20) {
      length++;
    } else if (unit == 0x09) {
      length += 4 - length % 4;
    } else {
      break;
    }
  }
  return length;
}

/// How deep the content of the item [text] starts stands, its [digits]
/// those of an ordered list's marker, as the parser reads it: the
/// whitespace before its marker, the marker and one space or tab, then
/// the whitespace before its words, but those as one when they're none,
/// or four or more.
int _contentDepth(String text, String digits) {
  bool white(int at) =>
      at < text.length && (text[at] == ' ' || text[at] == '\t');
  var at = 0;
  while (white(at)) {
    at++;
  }
  final before = at;
  at += digits.length + 1;
  var blank = true;
  var words = 0;
  if (at < text.length) {
    at++;
    final from = at;
    while (white(at)) {
      at++;
    }
    words = at - from;
    if (at < text.length) blank = false;
  }
  final marker = before + digits.length + 2;
  return blank || words >= 4 ? marker : marker + words;
}

/// A list's marker, as markdown's `listPattern` reads one.
final _listMarker = RegExp(
  r'^[ ]{0,3}(?:(\d{1,9})[\.)]|[*+-])(?:[ \t]+(.*))?$',
);

/// A thematic break, as markdown's `hrPattern` reads one.
final _breakLine = RegExp(r'^ {0,3}([-*_])[ \t]*\1[ \t]*\1(?:\1|[ \t])*$');

/// The app's families, the kit's ([kitFonts]), as an attribute holds
/// them.
final _fonts = kitFonts.replaceAll('&', '&amp;');

/// Each code block's text in [nodes], as lines of their own
/// (`<span class="ln">`), the last line's end left out.
void _codeLines(List<md.Node> nodes) {
  for (final node in nodes) {
    if (node case md.Element(
      tag: 'pre',
      children: [
        md.Element(tag: 'code', children: [md.Text(:final text)]) && final code,
      ],
    )) {
      final lines = text.endsWith('\n')
          ? text.substring(0, text.length - 1).split('\n')
          : text.split('\n');
      code.children!
        ..clear()
        ..addAll([
          for (final line in lines)
            md.Element('span', [md.Text(line)])..attributes['class'] = 'ln',
        ]);
    } else if (node case md.Element(:final children?)) {
      _codeLines(children);
    }
  }
}

/// The text of the first heading in [nodes], as HTML escapes it; null for
/// none.
String? _firstHeading(List<md.Node> nodes) {
  for (final node in nodes) {
    if (node is! md.Element) continue;
    if (RegExp(r'^h[1-6]$').hasMatch(node.tag)) return node.textContent;
    if (node.children case final children?) {
      if (_firstHeading(children) case final heading?) return heading;
    }
  }
  return null;
}

/// The look a Markdown page carries: the kit's tokens in both themes
/// ([kitTokens]; S208), and the chat's Markdown as the agent's words show
/// on its page (shell.md, Formatted messages; design/chat P1 C, P5 and
/// P6), at the reading size and with the headings of a Markdown page's
/// drawing (design/gallery/index.html, `.mdp`).
const markdownPageStyle =
    '''
${kitTokens}html, body { margin: 0; background: var(--page); }
.md { box-sizing: border-box; max-width: 760px; margin: 0 auto; padding: 26px 28px 48px;
      font: 14.5px/1.6 var(--font-ui); color: var(--ink-2); overflow-wrap: break-word; }
.md > :first-child { margin-top: 0; }
.md :is(h1, h2, h3, h4, h5, h6) { font-weight: 600; letter-spacing: -.01em; color: var(--ink); }
.md h1 { margin: 0 0 14px; font-size: 24px; line-height: 1.25; }
.md h2 { margin: 26px 0 10px; font-size: 18px; line-height: 1.3; }
.md h3 { margin: 22px 0 8px; font-size: 15.5px; line-height: 1.4; }
.md :is(h4, h5, h6) { margin: 18px 0 6px; font-size: 14.5px; line-height: 1.5; }
.md :is(p, ul, ol, pre, table, blockquote) { margin: 0 0 12px; }
.md :is(ul, ol) { padding-left: 20px; }
.md ul { list-style: disc; }
.md ol { list-style: decimal; }
.md li::marker { color: var(--ink-3); }
.md li { margin: 0 0 8px; }
.md li :is(ul, ol) { margin: 6px 0 0; }
.md li > p { margin: 0 0 6px; }
.md :is(strong, b) { font-weight: 600; color: var(--ink); }
.md a { color: inherit; text-decoration: underline; text-decoration-color: var(--accent); text-underline-offset: 2px; }
.md code { font: 13px/1.4 var(--font-code); color: var(--code); }
.md pre { box-sizing: border-box; width: fit-content; max-width: 100%; overflow-x: auto; padding: 7px 10px;
          border-radius: 8px; background: var(--surface); box-shadow: inset 0 0 0 1px var(--line); }
.md pre code { color: var(--ink); line-height: 1.5; white-space: pre; }
.md pre .ln { display: block; min-height: 1.5em; }
.md table { display: block; width: fit-content; max-width: 100%; overflow-x: auto; padding: 4px 10px;
            border-radius: 8px; background: var(--surface); border-collapse: collapse; font-size: 12.5px; }
.md :is(th, td) { padding: 4px 14px 5px 0; border-bottom: 1px solid var(--line); text-align: left; white-space: nowrap; }
.md tr:last-child > td { border-bottom: 0; }
.md th { font-weight: 600; color: var(--ink-2); }
.md blockquote { padding-left: 10px; box-shadow: inset 2px 0 0 var(--line-2); color: var(--ink-2); }
.md hr { margin: 20px 0; border: 0; border-top: 1px solid var(--line); }
.md img { max-width: 100%; }
/* A note's element is the line or block it's on: what a block holds lets a
   click through to it, but a link, and a code block's lines take their own. */
.md :is(strong, b, em, i, del, s, u, code, img, input, span, sup, sub, kbd, mark, small, abbr, td, th) { pointer-events: none; }
.md :is(a, pre .ln) { pointer-events: auto; }
''';
