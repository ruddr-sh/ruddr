/// The HTML people write among their words on GitHub, as GitHub draws it
/// (L772; github.md, *GitHub's words*): each tag becomes the node its Markdown
/// would have made, and none is left as written. Apart from the client's main
/// library, as it holds no protocol.
library;

import 'dart:math' as math;

import 'package:markdown/markdown.dart' as md;

/// The tag of what folds, GitHub's `details`: its first child is its name, a
/// [summaryTag], and the rest are the blocks it holds. It says [openAttribute]
/// where it stands open from the start.
const foldTag = 'details', summaryTag = 'summary', openAttribute = 'open';

/// The tags of a key, and of words raised and lowered.
const keyTag = 'kbd', raisedTag = 'sup', loweredTag = 'sub';

/// What an `img` says of its `picture`'s other sources (A813; github.md, *GitHub's
/// words*): the address of the one for the dark theme, and for the light.
const darkAttribute = 'dark', lightAttribute = 'light';

/// What a fold with no `summary` goes by, as in a browser.
const foldName = 'Details';

/// Each of GitHub's tags that stands among words, and the one its Markdown makes;
/// null for one that only its words show, or that GitHub drops.
const _amongWords = <String, String?>{
  'b': 'strong',
  'strong': 'strong',
  'i': 'em',
  'em': 'em',
  'cite': 'em',
  'dfn': 'em',
  'var': 'em',
  's': 'del',
  'strike': 'del',
  'del': 'del',
  'code': 'code',
  'tt': 'code',
  'samp': 'code',
  'a': 'a',
  'kbd': keyTag,
  'sup': raisedTag,
  'sub': loweredTag,
  'span': null,
  'ins': null,
  'mark': null,
  'small': null,
  'big': null,
  'q': null,
  'abbr': null,
  'time': null,
  'bdo': null,
  'ruby': null,
  'rt': null,
  'rp': null,
  'picture': null,
  'u': null,
  'font': null,
};

/// Each of GitHub's tags that stands on lines of its own.
const _blocks = {
  'div',
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'ul',
  'ol',
  'li',
  'dl',
  'dt',
  'dd',
  'blockquote',
  'pre',
  'table',
  'caption',
  'thead',
  'tbody',
  'tfoot',
  'tr',
  'th',
  'td',
  foldTag,
  summaryTag,
  'figure',
  'figcaption',
  'center',
  'section',
  'article',
  'header',
  'footer',
  'main',
  'aside',
  'nav',
};

/// Each that holds nothing, and so never closes.
const _single = {'br', 'hr', 'img', 'wbr', 'source'};

/// Whether [name] is one of GitHub's tags, in any case. Anything else that
/// stands between < and >, as `List<String>` has it, is words.
bool isGitHubTag(String name) {
  final tag = name.toLowerCase();
  return _amongWords.containsKey(tag) ||
      _blocks.contains(tag) ||
      _single.contains(tag);
}

/// Whether what stands on either side of one of GitHub's tags, [name], reads
/// apart, on lines of their own.
bool breaksWords(String name) {
  final tag = name.toLowerCase();
  return tag == 'br' || tag == 'hr' || _blocks.contains(tag);
}

/// A tag as HTML writes one: its `/` where it closes, its name and its
/// attributes. One reads its way through a character once.
const tagPattern =
    r'<(/?)([A-Za-z][A-Za-z0-9]*)'
    r'''((?:\s+[A-Za-z_:][\w.:-]*(?:\s*=\s*(?:"[^"]*"|'[^']*'|[^\s"'=<>`]+))?)*)'''
    r'\s*/?>';

final _tag = RegExp(tagPattern);

/// A tag, or a comment, in a block of HTML: there, one never closed runs to the
/// block's end.
final _tagOrComment = RegExp('$tagPattern|<!--[^]*?(?:-->|\$)');

/// The name of the tag that [written], a match of [tagPattern], writes, as
/// written.
String tagNameIn(String written) => _tag.firstMatch(written)![2]!;

final _attribute = RegExp(
  r'''([A-Za-z_:][\w.:-]*)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?''',
);

/// A tag where the parser met it, until [tagsDrawn] reads it.
class _Tag extends md.Element {
  _Tag(this.name, this.written, {required this.closes}) : super.empty('tag');

  factory _Tag.of(Match match) => _Tag(
    match[2]!.toLowerCase(),
    match[3] ?? '',
    closes: match[1] == '/',
  );

  final String name;

  /// Its attributes, as written.
  final String written;
  final bool closes;
}

/// A tag among a paragraph's words, or a comment there, which shows nothing. One
/// in code is code before this is asked.
class TagSyntax extends md.InlineSyntax {
  TagSyntax() : super(tagPattern, startCharacter: _open);

  /// The code unit of `<`.
  static const _open = 0x3C;

  /// The words, last read, that close no comment from here on, so that each `<!--`
  /// in them isn't looked through to their end.
  String? _unclosed;

  @override
  bool tryMatch(md.InlineParser parser, [int? startMatchPos]) {
    final source = parser.source;
    final at = startMatchPos ?? parser.pos;
    if (source.codeUnitAt(at) != _open) return false;
    if (source.startsWith('<!--', at)) {
      if (identical(_unclosed, source)) return false;
      final end = source.indexOf('-->', at + 4);
      if (end < 0) {
        _unclosed = source;
        return false;
      }
      parser
        ..writeText()
        ..consume(end + 3 - at);
      return true;
    }
    final match = _tag.matchAsPrefix(source, at);
    if (match == null || !isGitHubTag(match[2]!)) return false;
    parser
      ..writeText()
      ..addNode(_Tag.of(match))
      ..consume(match.end - at);
    return true;
  }

  /// Never asked: [tryMatch] reads the whole of it.
  @override
  bool onMatch(md.InlineParser parser, Match match) => false;
}

/// A block of HTML, as the parser cuts it: its lines as written, until
/// [tagsDrawn] reads them.
class TagBlockSyntax extends md.HtmlBlockSyntax {
  const TagBlockSyntax();

  static const _tag = 'html';

  @override
  md.Node parse(md.BlockParser parser) => md.Element.text(
    _tag,
    parseChildLines(parser).map((line) => line.content).join('\n'),
  );
}

/// [nodes], parsed with [TagSyntax] and [TagBlockSyntax], with each tag in them as
/// what it makes, wherever it opens and closes: what's Markdown inside it stays
/// so. One never closed ends with the block that holds it. A block of HTML's own
/// words are read by [read], which knows its characters written by name, `&amp;`,
/// and what else GitHub finds in words that aren't Markdown.
List<md.Node> tagsDrawn(
  List<md.Node> nodes, {
  required List<md.Node> Function(String words) read,
}) {
  final first = _Drawing(read)..nodes(nodes);
  final drawn = first.ended();
  // Which tags never close is known once all are read: those whose block ends
  // before then are read again, each ending with it.
  if (first.outlived.isEmpty) return drawn;
  return (_Drawing(read, ends: first.outlived)..nodes(nodes)).ended();
}

/// What's open as the words are read, the last innermost.
class _Drawing {
  _Drawing(this.read, {this.ends = const {}});

  final List<md.Node> Function(String words) read;

  /// The tags that end with the block of HTML that opens them, by how many opened
  /// before each.
  final Set<int> ends;

  /// Those never closed that stood open past the end of theirs.
  final outlived = <int>{};
  var _opened = 0;
  final _open = [_Part('')];

  /// How many tags stand open in one another at the most. Past it, one more shows
  /// its words alone, as nobody writes so many, and what's drawn nests as they do.
  static const _deepest = 32;
  var _tagsOpen = 0;

  /// Those past it, by their names, whose closing tags are theirs.
  final _past = <String, int>{};

  void nodes(List<md.Node> nodes) => nodes.forEach(node);

  void node(md.Node node) {
    switch (node) {
      case final _Tag tag:
        if (tag.closes) {
          closes(tag.name);
        } else {
          _opened++;
          opens(tag.name, tag.written);
        }
      case md.Element(tag: TagBlockSyntax._tag):
        html(node.textContent);
      case md.Element(:final children?)
          when node.tag != 'pre' && node.tag != 'code':
        final part = _Part(node.tag, markdown: node);
        _open.add(part);
        nodes(children);
        // A block opened in it may have ended it already.
        if (_open.contains(part)) _closeTo(part);
      case _:
        _open.last.children.add(node);
    }
  }

  /// [written], a block of HTML.
  void html(String written) {
    var from = 0;
    for (final match in _tagOrComment.allMatches(written)) {
      final name = match[2];
      if (name != null && !isGitHubTag(name)) continue;
      words(written.substring(from, match.start));
      from = match.end;
      if (name == null) continue;
      if (match[1] == '/') {
        closes(name.toLowerCase());
      } else {
        _opened++;
        opens(name.toLowerCase(), match[3]!);
      }
    }
    words(written.substring(from));
    _endsBlock();
  }

  /// A block of HTML ended: with it, each of its tags never closed, around what it
  /// holds so far. What's open in one and closes later goes on after it.
  void _endsBlock() {
    for (var at = _open.length - 1; at > 0; at--) {
      final part = _open[at];
      if (ends.contains(part.at)) {
        _open.removeAt(at);
        _tagsOpen--;
        final around = _open[at - 1];
        around.children.addAll(part.drawn(around.tag));
      } else {
        part.outlives = true;
      }
    }
  }

  /// The words of a block of HTML, whose lines run on, but in a `pre`.
  void words(String written) {
    if (written.isEmpty) return;
    final part = _open.last;
    if (_open.any((part) => part.tag == 'pre')) {
      part.children.addAll(read(written));
      return;
    }
    final last = part.children.lastOrNull;
    final said = written.replaceAll(_room, ' ');
    // Before the first words, after a line break and between two blocks, room is
    // no words.
    final begins =
        last == null ||
        _isBlock(last) ||
        last is md.Element && last.tag == 'br';
    if (begins ? said.trimLeft() : said case final kept when kept.isNotEmpty) {
      part.children.addAll(read(kept));
    }
  }

  static final _room = RegExp(r'\s+');

  void opens(String name, String written) {
    if (breaksWords(name) && name != 'br') _endsParagraph();
    _endsBefore(name);
    switch (name) {
      case 'br' || 'hr':
        _open.last.children.add(md.Element.empty(name));
      case 'img':
        final said = _attributesOf(written);
        _open.last.children.add(
          md.Element.empty('img', {
            'src': said['src'] ?? '',
            'alt': said['alt'] ?? '',
            'title': ?said['title'],
            'width': ?said['width'],
            'height': ?said['height'],
            ...?_picture?.sources,
          }),
        );
      case 'source':
        _picture?.takes(_attributesOf(written));
      case 'wbr':
        break;
      // A cell with no row around it makes its own.
      case 'td' || 'th' when _open.last.tag != 'tr' && _inTable:
        opens('tr', '');
        opens(name, written);
      case _ when _tagsOpen >= _deepest:
        _past[name] = (_past[name] ?? 0) + 1;
      case _:
        _tagsOpen++;
        _open.add(
          _Part(name, at: _opened, attributes: _attributesOf(written)),
        );
    }
  }

  /// The `picture` that what opens now stands in; null in none.
  _Part? get _picture =>
      _open.reversed.where((part) => part.tag == 'picture').firstOrNull;

  /// Whether what opens now stands in a table's own rows, none of its cells.
  bool get _inTable => const {
    'table',
    'thead',
    'tbody',
    'tfoot',
  }.contains(_open.last.tag);

  void closes(String name) {
    if (name == 'br') return opens(name, '');
    if (_past[name] case final past? when past > 0) {
      _past[name] = past - 1;
      return;
    }
    if (_innermost(name) case final part?) _closeTo(part, closed: true);
  }

  /// The paragraph that a block opening in it ends, as in a browser.
  void _endsParagraph() {
    for (final part in _open.reversed) {
      if (part.tag == 'p') return _closeTo(part, closed: true);
      if (_blocks.contains(part.tag)) return;
    }
  }

  /// What a tag never closed ends at, as [name] opens beside it: an item at the
  /// next, and a cell or a row.
  void _endsBefore(String name) {
    final (ends, within) = switch (name) {
      'li' => (const {'li'}, const {'ul', 'ol'}),
      'dt' || 'dd' => (const {'dt', 'dd'}, const {'dl'}),
      'td' || 'th' => (const {'td', 'th'}, const {'tr'}),
      'tr' => (const {'tr'}, const {'thead', 'tbody', 'tfoot'}),
      'thead' ||
      'tbody' ||
      'tfoot' => (const {'thead', 'tbody', 'tfoot'}, const <String>{}),
      _ => (const <String>{}, const <String>{}),
    };
    if (ends.isEmpty) return;
    for (final part in _open.reversed) {
      if (within.contains(part.tag) || part.tag == 'table') return;
      if (ends.contains(part.tag)) return _closeTo(part, closed: true);
    }
  }

  /// The innermost open that [name] closes: in a cell, none outside it, but for
  /// the table's own.
  _Part? _innermost(String name) {
    final ofTable = _ofTable.contains(name);
    for (final part in _open.reversed) {
      if (part.tag == name && part != _open.first) return part;
      if (part.tag == 'table') return null;
      if (!ofTable && (part.tag == 'td' || part.tag == 'th')) return null;
    }
    return null;
  }

  static const _ofTable = {
    'table',
    'thead',
    'tbody',
    'tfoot',
    'tr',
    'td',
    'th',
  };

  /// Ends [part], [closed] by its own tag or by what ends one with none written,
  /// and all that's open in it.
  void _closeTo(_Part part, {bool closed = false}) {
    while (true) {
      final ended = _open.removeLast();
      final last = identical(ended, part);
      if (ended.markdown == null) {
        _tagsOpen--;
        final closes = closed && (last || _endsWithout.contains(ended.tag));
        if (ended.outlives && !closes) outlived.add(ended.at);
      }
      _open.last.children.addAll(ended.drawn(_open.last.tag));
      if (last) return;
    }
  }

  /// The tags HTML ends with what holds them, their own closing one left out.
  static const _endsWithout = {
    'p',
    'li',
    'dt',
    'dd',
    'thead',
    'tbody',
    'tfoot',
    'tr',
    'td',
    'th',
  };

  List<md.Node> ended() {
    if (_open.length > 1) _closeTo(_open[1]);
    return _inBlocks(_open.single.children);
  }

  static Map<String, String> _attributesOf(String written) => {
    for (final match in _attribute.allMatches(written))
      match[1]!.toLowerCase(): _characters(
        match[2] ?? match[3] ?? match[4] ?? '',
      ),
  };

  /// [written], an attribute's value, its characters by name as themselves.
  static String _characters(String written) => !written.contains('&')
      ? written
      : md.Document(
          extensionSet: md.ExtensionSet.none,
          encodeHtml: false,
          withDefaultInlineSyntaxes: false,
          inlineSyntaxes: [md.DecodeHtmlSyntax()],
        ).parseInline(written).map((node) => node.textContent).join();
}

/// Something open: a tag, or Markdown's own element, and what's in it so far.
class _Part {
  _Part(this.tag, {this.at = 0, this.attributes = const {}, this.markdown});

  final String tag;
  final Map<String, String> attributes;

  /// The element it is where Markdown made it; null for a tag.
  final md.Element? markdown;
  final children = <md.Node>[];

  /// Which of the tags it is, in the order they open, and whether it still stood
  /// open as the block of HTML that opened it ended.
  final int at;
  var outlives = false;

  /// A `picture`'s addresses for a theme, by what its `img` says them with.
  final sources = <String, String>{};

  /// A `source` in it, that says [attributes]: the first for a theme is its
  /// address there, and of several, each for a density, the first.
  void takes(Map<String, String> attributes) {
    final theme = _theme.firstMatch(attributes['media'] ?? '')?[1];
    final address = attributes['srcset']?.trim().split(_apart).first ?? '';
    if (theme == null || address.isEmpty) return;
    sources.putIfAbsent(
      theme.toLowerCase() == 'dark' ? darkAttribute : lightAttribute,
      () => address,
    );
  }

  static final _theme = RegExp(
    r'\(\s*prefers-color-scheme\s*:\s*(dark|light)\s*\)',
    caseSensitive: false,
  );
  static final _apart = RegExp(r',?\s');

  /// What it makes, in an element of [parent]'s tag.
  List<md.Node> drawn(String parent) {
    if (!(_held[tag]?.contains(parent) ?? true)) return _inBlocks(children);
    if (markdown case final made?) return _ofMarkdown(made);
    return switch (tag) {
      'pre' => _code(),
      'a' => switch (attributes['href']) {
        final href? when href.isNotEmpty => _wrapped(
          children,
          (words) => md.Element('a', words, {'href': href}),
        ),
        _ => children,
      },
      'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' => _filled(tag, children),
      'ul' || 'ol' => _list(),
      'li' => [_item(_inBlocks(children))],
      'blockquote' => switch (_inBlocks(children)) {
        [] => const [],
        final blocks => [md.Element(tag, blocks)],
      },
      'table' => _table(null),
      'caption' => _inBlocks(children),
      'thead' || 'tbody' || 'tfoot' || 'tr' => [md.Element(tag, children)],
      'td' || 'th' => [
        md.Element(tag, _inLine(children), {
          'align': ?_side,
          'colspan': ?attributes['colspan'],
          'rowspan': ?attributes['rowspan'],
        }),
      ],
      summaryTag => switch (_foldsApart(children)) {
        (:final words, :final folds) => [md.Element(tag, words), ...folds],
      },
      foldTag => [_fold()],
      _ when _blocks.contains(tag) => _inBlocks(children),
      _ => switch (_amongWords[tag]) {
        null => children,
        'code' || keyTag => _word(_amongWords[tag]!),
        final makes => _wrapped(children, (words) => md.Element(makes, words)),
      },
    };
  }

  /// The side a cell's words stand at, where it says one.
  String? get _side => switch (attributes['align']?.toLowerCase()) {
    final side? when const {'left', 'center', 'right'}.contains(side) => side,
    _ => null,
  };

  List<md.Node> _ofMarkdown(md.Element made) => switch (tag) {
    // A block opened among its words stands under them, on its own.
    'p' when children.any(_isBlock) => _inBlocks(children),
    'p' when children.every(_isRoom) => const [],
    'table' => _table(made),
    'td' || 'th' => [_as(made, _inLine(children))],
    'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' => switch (_foldsApart(
      children,
    )) {
      (:final words, :final folds) => [
        if (words.isNotEmpty) _as(made, words),
        ...folds,
      ],
    },
    'strong' || 'em' || 'del' || 'a' => _wrapped(
      children,
      (words) => _as(made, words),
    ),
    _ => [_as(made, children)],
  };

  /// [made] around [children].
  static md.Element _as(md.Element made, List<md.Node> children) =>
      md.Element(made.tag, children, made.attributes)
        ..generatedId = made.generatedId
        ..footnoteLabel = made.footnoteLabel;

  /// Its words alone, as [made] draws them.
  List<md.Node> _word(String made) => switch (_textOf(children)) {
    final words when words.trim().isEmpty => const [],
    final words => [md.Element.text(made, words)],
  };

  /// A block of code, by the language it names, as a fence's.
  List<md.Node> _code() {
    final written = _textOf(children);
    // The line break after `<pre>` is none of its code's.
    final code = written.startsWith('\n') ? written.substring(1) : written;
    if (code.trim().isEmpty) return const [];
    return [
      md.Element(tag, [
        md.Element.text('code', code, {
          if (attributes['lang'] case final language? when language.isNotEmpty)
            'class': 'language-$language',
        }),
      ]),
    ];
  }

  List<md.Node> _list() {
    final items = <md.Node>[];
    var words = <md.Node>[];
    void close() {
      if (_inBlocks(words) case final blocks when blocks.isNotEmpty) {
        items.add(_item(blocks));
      }
      words = [];
    }

    for (final child in children) {
      if (child is md.Element && child.tag == 'li') {
        close();
        items.add(child);
      } else {
        words.add(child);
      }
    }
    close();
    if (items.isEmpty) return const [];
    final start = int.tryParse(attributes['start'] ?? '');
    return [
      md.Element(tag, items, {
        if (tag == 'ol' && start != null) 'start': '$start',
      }),
    ];
  }

  /// An item of [blocks], its words with no paragraph around them where they're
  /// all it holds, as Markdown makes a list with no line between its items.
  static md.Element _item(List<md.Node> blocks) => switch (blocks) {
    [md.Element(tag: 'p', :final children?)] => md.Element('li', children),
    _ => md.Element('li', blocks),
  };

  md.Element _fold() {
    final at = children.indexWhere(
      (child) => child is md.Element && child.tag == summaryTag,
    );
    final name = at < 0 ? null : children.removeAt(at) as md.Element;
    return md.Element(
      foldTag,
      [
        name == null || name.children!.every(_isRoom)
            ? md.Element.text(summaryTag, foldName)
            : name,
        ..._inBlocks(children),
      ],
      {
        if (attributes.containsKey(openAttribute)) openAttribute: '',
      },
    );
  }

  /// The table, [made] by Markdown or a tag's, as Markdown makes one: a head and
  /// a body, each row as long as the longest, and what stands in it outside its
  /// rows over it.
  List<md.Node> _table(md.Element? made) {
    final head = <md.Element>[];
    final body = <md.Element>[];
    final over = <md.Node>[];
    void rowsOf(List<md.Node> nodes, List<md.Element> to) {
      for (final node in nodes) {
        switch (node) {
          case md.Element(tag: 'thead', :final children?):
            rowsOf(children, head);
          case md.Element(tag: 'tbody' || 'tfoot', :final children?):
            rowsOf(children, body);
          case md.Element(tag: 'tr'):
            to.add(node);
          case _:
            over.add(node);
        }
      }
    }

    rowsOf(children, body);
    // A first row of names alone is its head, wherever it was written.
    if (head.isEmpty &&
        body.isNotEmpty &&
        body.first.children!.whereType<md.Element>().every(
          (cell) => cell.tag != 'td',
        )) {
      head.add(body.removeAt(0));
    }
    final rows = _squared([...head, ...body]);
    if (rows == null) {
      return _inBlocks([
        ...over,
        for (final row in [...head, ...body])
          ..._inBlocks([
            for (final cell in row.children!.whereType<md.Element>()) ...[
              ...cell.children ?? const [],
              md.Text(' '),
            ],
          ]),
      ]);
    }
    final across = rows.firstOrNull?.children?.length ?? 0;
    return [
      ..._inBlocks(over),
      if (across > 0)
        md.Element('table', [
          if (head.isNotEmpty)
            md.Element('thead', rows.sublist(0, head.length)),
          if (body.isNotEmpty) md.Element('tbody', rows.sublist(head.length)),
        ], made?.attributes),
    ];
  }

  /// How many columns or rows one cell takes at the most.
  static const _widest = 32;

  /// How many cells a table takes once each of its rows is as long as the
  /// longest: what a big one written whole does, or some times those it has.
  static const _most = 4096, _timesWritten = 8;

  /// [rows] with an empty cell wherever one that takes several columns or rows
  /// reaches, and at the end of each that's short; null where that makes many
  /// more cells than were written, as one long row over many short ones does:
  /// its rows are then lines of words.
  static List<md.Element>? _squared(List<md.Element> rows) {
    final written = rows.fold(0, (sum, row) => sum + row.children!.length);
    final most = math.max(_most, written * _timesWritten);
    var made = 0;
    int spanOf(md.Element cell, String attribute) =>
        (int.tryParse(cell.attributes[attribute] ?? '') ?? 1).clamp(1, _widest);

    md.Element blank() => md.Element('td', [md.Text('')]);
    // How many rows more a cell above reaches into, by its column.
    final reaches = <int, int>{};
    final squared = <List<md.Node>>[];
    for (final row in rows) {
      final cells = <md.Node>[];
      void reached() {
        while ((reaches[cells.length] ?? 0) > 0) {
          reaches[cells.length] = reaches[cells.length]! - 1;
          cells.add(blank());
        }
      }

      for (final cell in row.children!.whereType<md.Element>()) {
        if (cell.tag != 'td' && cell.tag != 'th') continue;
        reached();
        final down = spanOf(cell, 'rowspan') - 1;
        final across = spanOf(cell, 'colspan');
        for (var column = 0; column < across; column++) {
          reaches[cells.length] = down;
          cells.add(column == 0 ? cell : blank());
        }
      }
      reached();
      squared.add(cells);
      if ((made += cells.length) > most) return null;
    }
    final across = squared.fold(0, (long, row) => math.max(long, row.length));
    if (across * squared.length > most) return null;
    return [
      for (final cells in squared)
        md.Element('tr', [
          ...cells,
          for (var at = cells.length; at < across; at++) blank(),
        ]),
    ];
  }
}

/// [children] in one block of [tag], as a heading's words; none for none.
List<md.Node> _filled(String tag, List<md.Node> children) =>
    switch (_foldsApart(children)) {
      (:final words, :final folds) => [
        if (words.isNotEmpty) md.Element(tag, words),
        ...folds,
      ],
    };

/// [children] as the words of one line, a heading's or a fold's name, and what
/// folds in them apart, which stands under it.
({List<md.Node> words, List<md.Node> folds}) _foldsApart(
  List<md.Node> children,
) {
  final words = <md.Node>[];
  final folds = <md.Node>[];
  for (final node in _inLine(children)) {
    if (node is! md.Element || node.tag != foldTag) {
      words.add(node);
      continue;
    }
    folds.add(node);
    // The line it had to itself.
    if (words.lastOrNull case md.Element(tag: 'br')) words.removeLast();
  }
  return (words: _trimmed(words), folds: folds);
}

/// What holds each part of a list or a table; elsewhere, as after a tag that
/// closed the list itself, it's its words alone.
const _held = {
  'li': {'ul', 'ol'},
  'caption': {'table'},
  'thead': {'table'},
  'tbody': {'table'},
  'tfoot': {'table'},
  'tr': {'table', 'thead', 'tbody', 'tfoot'},
  'td': {'tr'},
  'th': {'tr'},
  summaryTag: {foldTag},
};

bool _isBlock(md.Node node) =>
    node is md.Element && (node.tag == 'hr' || _blocks.contains(node.tag));

/// Whether [node] is room between words, and none.
bool _isRoom(md.Node node) => node is md.Text && node.text.trim().isEmpty;

/// [nodes] as blocks alone: the words that run between them in paragraphs of
/// their own.
List<md.Node> _inBlocks(List<md.Node> nodes) {
  final blocks = <md.Node>[];
  var words = <md.Node>[];
  void close() {
    if (_trimmed(words) case final said when said.isNotEmpty) {
      blocks.add(md.Element('p', said));
    }
    words = [];
  }

  for (final node in nodes) {
    if (node case md.Element(
      :final tag,
      :final children?,
    ) when _held.containsKey(tag)) {
      close();
      blocks.addAll(_inBlocks(children));
    } else if (_isBlock(node)) {
      close();
      blocks.add(node);
    } else {
      words.add(node);
    }
  }
  close();
  return blocks;
}

/// [words] without the room, or the line breaks, before the first and after the
/// last.
List<md.Node> _trimmed(List<md.Node> words) {
  bool empty(md.Node node) =>
      _isRoom(node) || node is md.Element && node.tag == 'br';
  var from = 0;
  var to = words.length;
  while (from < to && empty(words[from])) {
    from++;
  }
  while (to > from && empty(words[to - 1])) {
    to--;
  }
  final kept = words.sublist(from, to);
  if (kept.firstOrNull case md.Text(:final text)) {
    kept.first = md.Text(text.trimLeft());
  }
  if (kept.lastOrNull case md.Text(:final text)) {
    kept.last = md.Text(text.trimRight());
  }
  return kept;
}

/// [nodes] with their words in what [around] makes, as bold, each block keeping
/// its own.
List<md.Node> _wrapped(
  List<md.Node> nodes,
  md.Element Function(List<md.Node> words) around,
) {
  final made = <md.Node>[];
  var words = <md.Node>[];
  void close() {
    if (words.isEmpty) return;
    // Room alone is drawn as it is.
    if (words.every(_isRoom)) {
      made.addAll(words);
    } else {
      made.add(around(words));
    }
    words = [];
  }

  for (final node in nodes) {
    if (!_isBlock(node)) {
      words.add(node);
      continue;
    }
    close();
    made.add(switch (node) {
      md.Element(
        tag: final tag &&
            ('p' || 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6' || 'li'),
        :final children?,
        :final attributes,
      )
          when !children.any(_isBlock) =>
        md.Element(tag, [around(children)], attributes),
      _ => node,
    });
  }
  close();
  return made;
}

/// [nodes] where only words can stand, as in a heading or a table's cell: each
/// block's on lines of their own, an item's after its mark, a block of code's
/// as code, and what folds as it is, on a line of its own.
List<md.Node> _inLine(List<md.Node> nodes) {
  if (!nodes.any(_isBlock)) return nodes;
  final words = <md.Node>[];
  void line(List<md.Node> said) {
    if (said.isEmpty) return;
    if (words.isNotEmpty) words.add(md.Element.empty('br'));
    words.addAll(said);
  }

  void block(md.Node node, {String mark = ''}) {
    if (node is! md.Element) return;
    final children = node.children ?? const [];
    switch (node.tag) {
      case 'hr':
        break;
      case foldTag:
        line([node]);
      case 'pre':
        line([md.Element.text('code', node.textContent.trimRight())]);
      case 'ul' || 'ol':
        final first = int.tryParse(node.attributes['start'] ?? '') ?? 1;
        for (final (at, item) in children.indexed) {
          block(item, mark: node.tag == 'ol' ? '${first + at}. ' : '• ');
        }
      case _ when children.any(_isBlock):
        for (final child in _inBlocks(children)) {
          block(child, mark: mark);
        }
      case 'tr':
        line([
          for (final (at, cell) in children.indexed) ...[
            if (at > 0) md.Text(' '),
            ...(cell as md.Element).children!,
          ],
        ]);
      case _:
        line([if (mark.isNotEmpty) md.Text(mark), ...children]);
    }
  }

  for (final node in _inBlocks(nodes)) {
    block(node);
  }
  return words;
}

/// The words [nodes] hold, a line break as one, and a picture's its own.
String _textOf(List<md.Node> nodes) => [
  for (final node in nodes)
    switch (node) {
      md.Element(tag: 'br') => '\n',
      md.Element(tag: 'img') => node.attributes['alt'] ?? '',
      md.Element(:final children?) => _textOf(children),
      _ => node.textContent,
    },
].join();
