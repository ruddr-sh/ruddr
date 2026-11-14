import 'package:markdown/markdown.dart' as md;

/// Whether the file at [path] is a Markdown file, which a page draws
/// ([markdownPage]).
bool isMarkdownFile(String path) =>
    RegExp(r'\.(md|markdown)$', caseSensitive: false).hasMatch(path);

/// The page the server draws of [markdown], a Markdown file (S93; pages.md,
/// A Markdown file is a page), as the chat draws a message's Markdown: the
/// same parser and flavour, GitHub's (flutter_markdown_plus's), in the
/// app's text, as the chat's page shows the agent's words (shell.md,
/// Formatted messages), at a reading width, in both themes. Its first
/// heading is its `<title>`. Each line of a code block is an element of its
/// own, and what a block holds, but a link, lets a click through to it, so
/// a note's element is the line or block it's on.
String markdownPage(String markdown) {
  final document = md.Document(extensionSet: md.ExtensionSet.gitHubFlavored);
  final nodes = document.parse(markdown);
  _lines(nodes);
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

/// The app's families: Geist for its text, JetBrains Mono for code
/// (chat.md, JetBrains Mono for code).
const _fonts =
    'https://fonts.googleapis.com/css2?family=Geist:wght@400;500;600'
    '&amp;family=JetBrains+Mono:wght@400;500&amp;display=swap';

/// Each code block's text in [nodes], as lines of their own
/// (`<span class="ln">`), the last line's end left out.
void _lines(List<md.Node> nodes) {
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
      _lines(children);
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

/// The look a Markdown page carries: app.css's tokens in both themes, and
/// the chat's Markdown as the agent's words show on its page (shell.md,
/// Formatted messages; design/chat P1 C, P5 and P6), at the reading size
/// and with the headings of a Markdown page's drawing
/// (design/gallery/index.html, `.mdp`).
const markdownPageStyle = '''
:root {
  --page: #FFFFFF; --surface: #F4F4F6; --line: rgba(25, 26, 30, .09);
  --line-2: rgba(25, 26, 30, .18); --ink: #191A1E; --ink-2: #494B54;
  --ink-3: #646773; --accent: #F7A400; --code: #1F64C8;
  --font-ui: "Geist", ui-sans-serif, system-ui, -apple-system, "Segoe UI", sans-serif;
  --font-code: "JetBrains Mono", ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  color-scheme: light;
}
@media (prefers-color-scheme: dark) {
  :root:not([data-theme="light"]) {
    --page: #0C0D0F; --surface: #191A1E; --line: rgba(244, 244, 246, .08);
    --line-2: rgba(244, 244, 246, .16); --ink: #F4F4F6; --ink-2: #ADAEB7;
    --ink-3: #888B98; --code: #82B4F2;
    color-scheme: dark;
  }
}
:root[data-theme="dark"] {
  --page: #0C0D0F; --surface: #191A1E; --line: rgba(244, 244, 246, .08);
  --line-2: rgba(244, 244, 246, .16); --ink: #F4F4F6; --ink-2: #ADAEB7;
  --ink-3: #888B98; --code: #82B4F2;
  color-scheme: dark;
}
html, body { margin: 0; background: var(--page); }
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
