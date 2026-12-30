/// GitHub's alerts, `> [!NOTE]`, as every place that draws Markdown reads them
/// (A714; docs.md, *You type into the page*). Apart from the client's main
/// library, as it holds no protocol.
library;

import 'package:markdown/markdown.dart' as md;

/// What an alert is, by its marker, and the name it's drawn with.
enum AlertKind {
  note('Note'),
  tip('Tip'),
  important('Important'),
  warning('Warning'),
  caution('Caution');

  const AlertKind(this.label);

  final String label;
}

/// The attribute a quote says its alert's kind in, by its name.
const alertAttribute = 'data-alert';

/// The alert [node] is; null for a plain quote, and for anything else.
AlertKind? alertOf(md.Node? node) => node is md.Element
    ? AlertKind.values.asNameMap()[node.attributes[alertAttribute]]
    : null;

/// The parser's syntax for an alert: a quote whose first line is a kind's
/// marker alone, in any case, with words under it. It's drawn as that quote,
/// without the marker, and says its kind ([alertOf]). As on GitHub, one that
/// stands in a list's item, in another quote or in a footnote is a plain quote,
/// its marker drawn as written, and so is one with nothing drawn under its
/// marker, as a link's definition alone.
///
/// One is for one parse, and stands first among its syntaxes: the first parser
/// to ask it is then the text's own.
class AlertSyntax extends md.BlockquoteSyntax {
  AlertSyntax();

  static final _marker = RegExp(
    r'^ {0,3}>[ \t]?[ \t]{0,3}\[!(note|tip|important|warning|caution)\][ \t]*$',
    caseSensitive: false,
  );

  /// The alert the quote being parsed is: none stands in another, so its own
  /// parse is the last to say.
  AlertKind? _kind;

  /// The parser of the text itself. That of a footnote's words names no parent
  /// either.
  md.BlockParser? _top;

  @override
  bool canParse(md.BlockParser parser) =>
      identical(_top ??= parser, parser) &&
      _marker.hasMatch(parser.current.content);

  @override
  List<md.Line> parseChildLines(md.BlockParser parser) {
    final name = _marker.firstMatch(parser.current.content)![1]!.toLowerCase();
    final lines = super.parseChildLines(parser);
    _kind = _draws(lines.sublist(1)) ? AlertKind.values.byName(name) : null;
    // Blank rather than gone, so that each line keeps its place in the file.
    if (_kind != null) lines[0] = md.Line('');
    return lines;
  }

  /// Whether Markdown draws anything of [lines] where they stand, read in a
  /// document of their own, which leaves the text's as it was: a link's
  /// definition draws nothing, nor does a footnote's, an `li` alone, there.
  static bool _draws(List<md.Line> lines) => md.BlockParser(
    lines,
    md.Document(extensionSet: md.ExtensionSet.gitHubFlavored),
  ).parseLines().any((node) => node is! md.Element || node.tag != 'li');

  @override
  md.Node parse(md.BlockParser parser) {
    final quote = super.parse(parser) as md.Element;
    if (_kind case final kind?) quote.attributes[alertAttribute] = kind.name;
    return quote;
  }
}
