import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/github_alerts.dart';
import 'package:ruddr_client/markdown_file.dart'
    show FileLines, markdownNodesOf;
import 'package:ruddr_client/page_kit.dart';

import 'shown_html.dart';

/// The page the server draws of [markdown], a Markdown file (S93; pages.md,
/// A Markdown file is a page), as the chat draws a message's Markdown: the
/// same parser and flavour, GitHub's (flutter_markdown_plus's), in the
/// app's text, as the chat's page shows the agent's words (shell.md,
/// Formatted messages), at a reading width, in both themes. Its first
/// heading is its `<title>`. Each line of a code block is an element of its
/// own, and what a block holds, but a link, lets a click through to it, so
/// a note's element is the line or block it's on. Each block names its
/// lines in the file ([markdownLines]; S408), which Edit opens. What the file
/// brings is shown, and never run (S959): its HTML is [shownHtml], and the page
/// takes no script ([markdownPolicy]).
String markdownPage(String markdown) {
  final (:nodes, lines: _) = _drawn(markdown);
  final title = _firstHeading(nodes)?.trim();
  return '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="$markdownPolicy">
<meta name="viewport" content="width=device-width, initial-scale=1">
${title == null || title.isEmpty ? '' : '<title>${title.replaceAll(RegExp(r'\s+'), ' ')}</title>\n'}<link rel="stylesheet" href="$kitFonts">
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
/// one item of a list of one. An item or a quote that starts before them
/// stands as the blocks it holds, at any depth (S423): a nested item you
/// edited stands alone, and with what your edit made of it beside it, as
/// a paragraph its item holds now. So a block closed after an edit stands
/// in its place drawn in the page's own context, its links' definitions
/// and its list's spacing, and a block your edit split stands as its
/// parts; null for none there. No second drawer of Markdown: the page's
/// own.
String? markdownBlock(
  String markdown, {
  required int from,
  required int to,
  required bool item,
}) {
  final (:nodes, :lines) = _drawn(markdown);
  final found = <md.Node>[];
  void find(List<md.Node> nodes) {
    for (final node in nodes) {
      final list = node is md.Element && (node.tag == 'ul' || node.tag == 'ol');
      if (lines[node] case (
        :final first,
        :final last,
      ) when first >= from && first <= to && !(list && (item || last > to))) {
        found.add(node);
      } else if (node case md.Element(
        tag: 'ul' || 'ol' || 'li' || 'blockquote',
        :final children?,
      )) {
        find(children);
      }
    }
  }

  find(nodes);
  if (found.isEmpty) return null;
  return md.renderToHtml(found);
}

/// The attribute a block's element names its lines in, as `12-14`: its
/// first and last line in the file, from 1 (S408; docs.md, Build notes).
/// A block is a top-level heading, paragraph, table, code block or quote,
/// and each list item at any depth, in a list or a quote (S423): an
/// item's lines hold those of the items it holds, and each of those names
/// its own. Its lines say where it sits, not what it says: a version's
/// comparison leaves them out.
const markdownLines = 'data-lines';

/// [markdown]'s nodes as a page draws them ([markdownNodesOf]), with only what a
/// page shows of what it brings ([keepShown]), each code block's lines apart
/// ([_codeLines]), each alert's name over its words ([_alertNames]) and each
/// block naming its lines ([_named]), and the [lines] each block drawn stands
/// on, at any depth, named or not, as the words of a paragraph a tight list drew
/// bare do.
({List<md.Node> nodes, Map<md.Node, FileLines> lines}) _drawn(
  String markdown,
) {
  final read = markdownNodesOf(markdown);
  // Before what Ruddr draws of its own, which a file can't write.
  keepShown(read.nodes, read.lines);
  _named(read.nodes, read.lines);
  _codeLines(read.nodes);
  _alertNames(read.nodes);
  return read;
}

/// Each of [nodes] that is one of GitHub's alerts with a line over its words,
/// its kind's icon and its name (A714).
void _alertNames(List<md.Node> nodes) {
  for (final node in nodes) {
    if (alertOf(node) case final kind?) {
      (node as md.Element).children!.insert(
        0,
        md.Element('p', [
          md.Text(
            '<svg viewBox="0 0 16 16" fill="none" stroke="currentColor" '
            'stroke-linecap="round" stroke-linejoin="round" '
            'aria-hidden="true">${_alertIcon(kind)}</svg>${kind.label}',
          ),
        ])..attributes['class'] = 'alert-name',
      );
    }
  }
}

/// [kind]'s icon as the app draws it (its `Glyphs`), on a square of 16.
String _alertIcon(AlertKind kind) => switch (kind) {
  AlertKind.note =>
    '<circle cx="8" cy="8" r="6" stroke-width="1.2"/>'
        '<path d="M8 7.4v3.4M8 5.1v.2" stroke-width="1.3"/>',
  AlertKind.tip =>
    '<path d="M5.6 10.4A4.3 4.3 0 1 1 10.4 10.4c-.6.5-.9 1.1-.9 1.8H6.5'
        'c0-.7-.3-1.3-.9-1.8zM6.6 14h2.8" stroke-width="1.35"/>',
  AlertKind.important =>
    '<path d="M3 3.2h10a1 1 0 0 1 1 1v6.2a1 1 0 0 1-1 1H8.2L5 13.6v-2.2H3'
        'a1 1 0 0 1-1-1V4.2a1 1 0 0 1 1-1zM8 5.2v2.4M8 9.4v.1" '
        'stroke-width="1.35"/>',
  AlertKind.warning =>
    '<path d="M8 2.6l5.8 10.2H2.2z" stroke-width="1.4"/>'
        '<path d="M8 6.6v3M8 11.3v.1" stroke-width="1.5"/>',
  AlertKind.caution =>
    '<path d="M5.6 2.2h4.8l3.4 3.4v4.8l-3.4 3.4H5.6l-3.4-3.4V5.6z" '
        'stroke-width="1.35"/>'
        '<path d="M8 5v3.4M8 10.9v.1" stroke-width="1.45"/>',
};

/// Names on each of [nodes], the page's top-level blocks, its [lines] in the
/// file ([markdownLines]), and on each list item at any depth, its own. One
/// whose lines aren't known names none.
void _named(
  List<md.Node> nodes,
  Map<md.Node, FileLines> lines, {
  bool atTop = true,
}) {
  for (final node in nodes) {
    if (node is! md.Element) continue;
    if (lines[node] case (
      :final first,
      :final last,
    ) when atTop || node.tag == 'li') {
      node.attributes[markdownLines] = '$first-$last';
    }
    if (node.children case final children?) {
      _named(children, lines, atTop: false);
    }
  }
}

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
.md blockquote[$alertAttribute] { --tone: var(--ink); box-shadow: inset 2px 0 0 var(--tone); }
.md blockquote[$alertAttribute=tip] { --tone: var(--positive); }
.md blockquote[$alertAttribute=caution] { --tone: var(--negative); }
/* Its element is the alert's, as what a block holds. */
.md .alert-name { display: flex; align-items: center; gap: 6px; margin-bottom: 4px;
                  font-weight: 600; color: var(--tone); pointer-events: none; }
.md .alert-name svg { flex: none; width: 14px; height: 14px; }
.md hr { margin: 20px 0; border: 0; border-top: 1px solid var(--line); }
.md img { max-width: 100%; }
/* A note's element is the line or block it's on: what a block holds lets a
   click through to it, but a link, and a code block's lines take their own. */
.md :is(strong, b, em, i, del, s, u, code, img, input, span, sup, sub, kbd, mark, small, abbr, td, th) { pointer-events: none; }
.md :is(a, pre .ln) { pointer-events: auto; }
''';
