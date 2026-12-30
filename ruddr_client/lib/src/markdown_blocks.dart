part of '../markdown_file.dart';

/// The blocks of [text], a Markdown file's, in its order, as a review draws
/// them (S936; review.md, *A Markdown file reads as its page*): each once, none
/// inside another, what holds it named by [MarkdownBlock.within]. With [mdx],
/// an `.mdx`'s, whose imports and components are read as such, and whose depth
/// makes no code. Its words are as written, never escaped for HTML, as a
/// message's are.
///
/// What it gives is plain data, which a thread of its own can send back. A line
/// no block holds is a blank one, a quote's or an item's mark alone, a code
/// block's fence, or a table's `|---|`.
List<MarkdownBlock> markdownBlocksOf(String text, {bool mdx = false}) {
  final lines = LineSplitter.split(text).map(md.Line.new).toList();
  final first = lines.indexWhere((line) => !line.isBlankLine);
  if (first < 0) return [];
  final file = (
    first: first + 1,
    last: lines.lastIndexWhere((line) => !line.isBlankLine) + 1,
  );
  final starts = _Starts(lines);
  final List<md.Node> nodes;
  final _Document document;
  try {
    document = _Document(
      encodeHtml: false,
      withDefaultBlockSyntaxes: !mdx,
      blockSyntaxes: [
        starts,
        _FrontMatter(starts),
        if (mdx) ...[_ModuleLines(starts), _ComponentTag(starts)],
        _DirectiveLine(starts),
        ..._gitHubs(starts),
        _HtmlLines(starts),
        // The parser's own, but for code by its depth, which an .mdx has none
        // of: what a component holds stands as deep as you like.
        if (mdx) ...const [
          md.EmptyBlockSyntax(),
          md.SetextHeaderSyntax(),
          md.HeaderSyntax(),
          md.HorizontalRuleSyntax(),
          md.LinkReferenceDefinitionSyntax(),
          md.ParagraphSyntax(),
        ],
      ],
      inlineSyntaxes: [ImageWordsSyntax(), NearAddressSyntax()],
      extensionSet: _inlines,
    );
    nodes = document.parseLineList(lines);
  } on Error {
    // The parser gives up on a text it can't get through, as a message's does.
    return [MarkdownWritten(file, const [], MarkdownUndrawn.unread)];
  }
  return _Blocks(
    starts,
    _linesOf(nodes, starts),
    _Places(text, document),
  ).read(nodes, file);
}

/// A block of a Markdown file ([markdownBlocksOf]).
sealed class MarkdownBlock {
  const MarkdownBlock(this.lines, this.within);

  final FileLines lines;

  /// The quotes and the lists' items it stands in, the outermost first. Two
  /// blocks of one item hold the same object, so an item's first block is the
  /// one before which it wasn't there.
  final List<MarkdownHolder> within;
}

/// A heading, `h1` to `h6` by its [level].
final class MarkdownHeading extends MarkdownBlock {
  const MarkdownHeading(
    super.lines,
    super.within, {
    required this.level,
    required this.anchor,
    required this.node,
    this.places,
  });

  final int level;

  /// What a link names it by, as GitHub makes one of its words: the second of
  /// the same words ends in `-1`.
  final String anchor;
  final md.Element node;

  /// Where its words stand in the file; null where that can't be told.
  final MarkdownPlaces? places;
}

/// A paragraph, and an item's words in a tight list; an item with no words has
/// one with none.
final class MarkdownParagraph extends MarkdownBlock {
  const MarkdownParagraph(
    super.lines,
    super.within,
    this.node, {
    this.picture,
    this.places,
  });

  /// Its `p`.
  final md.Element node;

  /// The picture it is, where it holds one and nothing else (S946); null for
  /// words, and for a picture among them, which its run says
  /// ([LineMarks.picture]).
  final MarkdownPicture? picture;

  /// Where its words stand in the file; null where that can't be told.
  final MarkdownPlaces? places;
}

/// A picture alone in its paragraph, which stands on that one's lines.
final class MarkdownPicture {
  const MarkdownPicture({
    required this.address,
    required this.words,
    required this.link,
    this.alt,
  });

  /// Where it is, as the file has it.
  final String address;

  /// What stands for it where it can't be drawn ([pictureWordsOf]).
  final String words;

  /// Where a click on it leads; null for no link.
  final String? link;

  /// The words the file gives it; null for none.
  final String? alt;
}

/// A row of a table, the first its head.
final class MarkdownRow extends MarkdownBlock {
  const MarkdownRow(
    super.lines,
    super.within, {
    required this.table,
    required this.node,
    required this.isHead,
    this.places = const [],
  });

  final MarkdownTable table;

  /// Its `tr`.
  final md.Element node;
  final bool isHead;

  /// Where each cell's words stand in the file; null for one where that can't
  /// be told, or that the row leaves out.
  final List<MarkdownPlaces?> places;
}

/// A line of a code block; a block with none has one with no [text], on its
/// fences' lines.
final class MarkdownCodeLine extends MarkdownBlock {
  const MarkdownCodeLine(
    super.lines,
    super.within, {
    required this.code,
    required this.text,
    this.places,
  });

  final MarkdownCode code;
  final String text;

  /// Where [text] stands in the file; null where that can't be told, as with a
  /// tab drawn as part of its depth, or with no line of its own.
  final MarkdownPlaces? places;
}

/// A line across, `---`.
final class MarkdownBreak extends MarkdownBlock {
  const MarkdownBreak(super.lines, super.within);
}

/// What a page can't draw, which stands as its lines.
final class MarkdownWritten extends MarkdownBlock {
  const MarkdownWritten(super.lines, super.within, this.kind);

  final MarkdownUndrawn kind;
}

/// What a page can't draw.
enum MarkdownUndrawn {
  /// The settings at a file's top, between two `---`.
  frontMatter,

  /// HTML, up to the blank line that parts it from Markdown, or its tag alone
  /// in an `.mdx`.
  html,

  /// An `import` or an `export` of an `.mdx`.
  module,

  /// A component's own tag, or a value in braces, of an `.mdx`: the Markdown
  /// between two is drawn.
  component,

  /// A `:::` line, which opens a block or closes one: the Markdown between two
  /// is drawn.
  directive,

  /// A link's `[name]: address`, which shows nothing.
  definition,

  /// A footnote's words, which show nothing where they stand.
  footnote,

  /// What holds a block whose lines couldn't be told: whole, rather than on
  /// the wrong ones.
  unread,
}

/// A whole table, its [node] `table`.
final class MarkdownTable {
  const MarkdownTable(this.lines, this.node);

  final FileLines lines;
  final md.Element node;
}

/// A whole code block, its fences among its [lines].
final class MarkdownCode {
  const MarkdownCode(this.lines, this.language, {this.own});

  final FileLines lines;

  /// Those of them that it draws, its fences left out; null for one with none.
  final FileLines? own;

  /// As its fence names it; null for none.
  final String? language;
}

/// What a block stands in ([MarkdownBlock.within]).
sealed class MarkdownHolder {
  const MarkdownHolder(this.lines);

  final FileLines lines;
}

final class MarkdownQuote extends MarkdownHolder {
  const MarkdownQuote(super.lines, {this.alert});

  /// The one of GitHub's alerts it is, whose marker stands on its first line,
  /// which no block holds (A714); null for a plain quote.
  final AlertKind? alert;
}

/// An item of a list.
final class MarkdownItem extends MarkdownHolder {
  const MarkdownItem(
    super.lines, {
    required this.list,
    required this.number,
    required this.checked,
    required this.isLoose,
  });

  /// The list it's of, a `ul` or an `ol`: another than that of an item beside it
  /// where the two are written apart, as one with `-` and one with `*`.
  final md.Element list;

  /// The number it's drawn with, its list's first and its place there; null
  /// for a disc.
  final int? number;

  /// Whether its task's box is checked; null for no box.
  final bool? checked;

  /// Whether its list's items stand apart, a blank line between two of them or
  /// between what one holds.
  final bool isLoose;
}

/// The blocks a parse gave, as a review draws them, by the lines each stands on.
final class _Blocks {
  _Blocks(this._starts, this._lines, this._places);

  final _Starts _starts;
  final Map<md.Node, FileLines> _lines;
  final _Places _places;

  final _all = <MarkdownBlock>[];

  /// Each quote and item read, in its order, after those it stands in.
  final _holders = <List<MarkdownHolder>>[];

  /// How many more headings had each anchor's words.
  final _anchors = <String, int>{};

  /// The blocks of [nodes], the whole of a file that stands on [file].
  List<MarkdownBlock> read(List<md.Node> nodes, FileLines file) {
    _read(nodes, const [], file, outside: const []);
    for (final (:lines, :kind) in _starts.definitions) {
      if (_all.any((each) => _isUnread(each) && _holds(each.lines, lines))) {
        continue;
      }
      final after = _all.indexWhere((each) => each.lines.first > lines.first);
      _all.insert(
        after < 0 ? _all.length : after,
        MarkdownWritten(
          lines,
          _holders.lastWhere(
            (holders) => _holds(holders.last.lines, lines),
            orElse: () => const [],
          ),
          kind,
        ),
      );
    }
    return _all;
  }

  static bool _isUnread(MarkdownBlock block) =>
      block is MarkdownWritten && block.kind == MarkdownUndrawn.unread;

  static bool _holds(FileLines whole, FileLines part) =>
      whole.first <= part.first && part.last <= whole.last;

  /// Reads [nodes], what stands [within] these: the whole of what stands on
  /// [whole], itself [outside] them. Where one's lines aren't known, that stands
  /// as its lines.
  void _read(
    List<md.Node> nodes,
    List<MarkdownHolder> within,
    FileLines whole, {
    required List<MarkdownHolder> outside,
  }) {
    if (nodes.any((node) => !_lines.containsKey(node) && !_isAside(node))) {
      _all.add(MarkdownWritten(whole, outside, MarkdownUndrawn.unread));
      return;
    }
    var at = 0;
    while (at < nodes.length) {
      final node = nodes[at];
      final lines = _lines[node];
      if (lines == null) {
        at++;
      } else if (_isBlock(node)) {
        _block(node as md.Element, lines, within);
        at++;
      } else {
        // The words of one paragraph, which a tight list drew bare.
        final words = <md.Node>[];
        while (at < nodes.length &&
            !_isBlock(nodes[at]) &&
            _lines[nodes[at]] == lines) {
          words.add(nodes[at++]);
        }
        _paragraph(words, lines, within);
      }
    }
  }

  static bool _isBlock(md.Node node) =>
      node is md.Element && _blockTags.contains(node.tag);

  /// Whether [node] is no block of its own where it stands: a task's box, which
  /// its item says, or a footnote's words, which its definition holds.
  static bool _isAside(md.Node node) =>
      node is md.Element &&
      (node.tag == 'input' || node.tag == 'li' || node.tag == 'section');

  void _block(
    md.Element node,
    FileLines lines,
    List<MarkdownHolder> within,
  ) {
    switch (node.tag) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        _all.add(
          MarkdownHeading(
            lines,
            within,
            level: int.parse(node.tag.substring(1)),
            anchor: _anchorOf(node.textContent),
            node: node,
            places: _places.ofWords(
              node.children ?? const [],
              lines,
              isHeading: true,
            ),
          ),
        );
      case 'p':
        _paragraph(node.children ?? const [], lines, within, of: node);
      case 'pre':
        _code(node, lines, within);
      case 'table':
        _table(node, lines, within);
      case 'hr':
        _all.add(MarkdownBreak(lines, within));
      case 'blockquote':
        _held(node, MarkdownQuote(lines, alert: alertOf(node)), within);
      case 'ul' || 'ol':
        _list(node, lines, within);
      case _undrawnTag:
        _all.add(MarkdownWritten(lines, within, _starts.undrawn[node]!));
    }
  }

  /// A paragraph of [words], on [lines]: [of] them already, but for a task's
  /// box, and for the line break a tight list puts before words that follow a
  /// block. None for no words.
  void _paragraph(
    List<md.Node> words,
    FileLines lines,
    List<MarkdownHolder> within, {
    md.Element? of,
  }) {
    final own = [
      for (final word in words)
        if (!_isAside(word)) word,
    ];
    if (own.firstOrNull case md.Text(text: '\n')) own.removeAt(0);
    if (own.isEmpty) return;
    _all.add(
      MarkdownParagraph(
        lines,
        within,
        of != null && own.length == words.length ? of : md.Element('p', own),
        picture: _pictureOf(own),
        places: _places.ofWords(own, lines),
      ),
    );
  }

  /// The picture [words], a paragraph's, are; null for any more than it.
  static MarkdownPicture? _pictureOf(List<md.Node> words) {
    final own = [
      for (final word in words)
        if (word is! md.Text || word.text.trim().isNotEmpty) word,
    ];
    final (image, link) = switch (own) {
      [md.Element(tag: 'img') && final image] => (image, null),
      [
        md.Element(
          tag: 'a',
          children: [md.Element(tag: 'img') && final image],
          :final attributes,
        ),
      ] =>
        (image, attributes['href']),
      _ => (null, null),
    };
    if (image == null) return null;
    return MarkdownPicture(
      address: image.attributes['src'] ?? '',
      words: pictureWordsOf(image),
      link: link,
      alt: image.attributes['alt'],
    );
  }

  /// What [node] holds, [holder] drawn round it.
  void _held(
    md.Element node,
    MarkdownHolder holder,
    List<MarkdownHolder> within,
  ) {
    final inside = List<MarkdownHolder>.unmodifiable([...within, holder]);
    _holders.add(inside);
    _read(
      node.children ?? const [],
      inside,
      holder.lines,
      outside: within,
    );
  }

  void _list(md.Element list, FileLines lines, List<MarkdownHolder> within) {
    final items = [
      for (final child in list.children ?? const <md.Node>[])
        if (child case md.Element(tag: 'li')) child,
    ];
    if (!items.every(_lines.containsKey)) {
      _all.add(MarkdownWritten(lines, within, MarkdownUndrawn.unread));
      return;
    }
    final start = list.tag == 'ol'
        ? int.tryParse(list.attributes['start'] ?? '') ?? 1
        : null;
    final isLoose = items.any(
      (item) => (item.children ?? const []).any(
        (child) => child is md.Element && child.tag == 'p',
      ),
    );
    for (final (at, item) in items.indexed) {
      final holder = MarkdownItem(
        _lines[item]!,
        list: list,
        number: start == null ? null : start + at,
        checked: switch (_boxIn(item.children ?? const [])) {
          null => null,
          final box => box.attributes['checked'] == 'true',
        },
        isLoose: isLoose,
      );
      final before = _all.length;
      _held(item, holder, within);
      if (_all.length > before) continue;
      _all.add(
        MarkdownParagraph(
          holder.lines,
          _holders.last,
          md.Element('p', []),
          places: _places.ofWords(const [], holder.lines),
        ),
      );
    }
  }

  /// The task's box among [children], an item's: its own, or its first
  /// paragraph's.
  static md.Element? _boxIn(List<md.Node> children) =>
      switch (children.firstOrNull) {
        final md.Element box when box.tag == 'input' => box,
        md.Element(tag: 'p', children: [final md.Element box, ...])
            when box.tag == 'input' =>
          box,
        _ => null,
      };

  void _table(md.Element node, FileLines lines, List<MarkdownHolder> within) {
    final table = MarkdownTable(lines, node);
    for (final part in node.children ?? const <md.Node>[]) {
      if (part is! md.Element) continue;
      final isHead = part.tag == 'thead';
      for (final (at, row) in (part.children ?? const []).indexed) {
        // Each row is a line, `|---|` the one after its head's.
        final line = lines.first + (isHead ? 0 : 2 + at);
        _all.add(
          MarkdownRow(
            (first: line, last: line),
            within,
            table: table,
            node: row as md.Element,
            isHead: isHead,
            places: _places.ofRow(row, line),
          ),
        );
      }
    }
  }

  void _code(md.Element node, FileLines lines, List<MarkdownHolder> within) {
    final text = node.textContent;
    final first = lines.first + (_starts.fenced.contains(node) ? 1 : 0);
    // Its text ends each line; the blank ones a fence never closed leaves after
    // its last are no block's. With no text, a blank line may still stand
    // between its fences.
    final own = text.isEmpty
        ? [for (var line = first; line < lines.last; line++) '']
        : (text.split('\n')..removeLast()).take(lines.last - first + 1);
    final code = MarkdownCode(
      lines,
      switch (node.children) {
        [md.Element(:final attributes)] => attributes['class']?.replaceFirst(
          'language-',
          '',
        ),
        _ => null,
      },
      own: own.isEmpty ? null : (first: first, last: first + own.length - 1),
    );
    if (own.isEmpty) {
      _all.add(MarkdownCodeLine(lines, within, code: code, text: ''));
    }
    for (final (at, line) in own.indexed) {
      _all.add(
        MarkdownCodeLine(
          (first: first + at, last: first + at),
          within,
          code: code,
          text: line,
          places: _places.ofCode(
            line,
            first + at,
            isFenced: _starts.fenced.contains(node),
          ),
        ),
      );
    }
  }

  /// The anchor of a heading of [words], as GitHub makes one: in lower case,
  /// its marks gone, `-` for a space, and a number after one there already.
  String _anchorOf(String words) {
    final own = words.toLowerCase().replaceAll(_marks, '').replaceAll(' ', '-');
    var anchor = own;
    while (_anchors.containsKey(anchor)) {
      final more = _anchors[own]! + 1;
      _anchors[own] = more;
      anchor = '$own-$more';
    }
    _anchors[anchor] = 0;
    return anchor;
  }

  /// What GitHub leaves out of an anchor: all but letters, digits, `_`, `-` and
  /// spaces, in any script.
  static final _marks = RegExp(
    r'[^\p{L}\p{M}\p{Nd}\p{Pc}\- ]',
    unicode: true,
  );
}

/// The tag of what stands for a block a page can't draw ([_Undrawn]).
const _undrawnTag = 'undrawn';

/// A syntax for what a page can't draw, whose lines go by: an element stands
/// for them, [_Starts] told what it is.
abstract class _Undrawn extends md.BlockSyntax {
  _Undrawn(this._starts);

  final _Starts _starts;

  @override
  RegExp get pattern => _none;

  /// Whether [parser] is at a line of the file's top level.
  bool _isTop(md.BlockParser parser) => identical(parser.lines, _starts.lines);

  /// Takes its lines from [parser], and says what they are.
  MarkdownUndrawn _take(md.BlockParser parser);

  static void _pass(md.BlockParser parser, int lines) {
    for (var line = 0; line < lines; line++) {
      parser.advance();
    }
  }

  @override
  md.Node parse(md.BlockParser parser) {
    final node = md.Element(_undrawnTag, []);
    _starts.undrawn[node] = _take(parser);
    return node;
  }
}

/// The settings at a file's top (`---`, then a name and its value a line, then
/// `---` or `...`).
final class _FrontMatter extends _Undrawn {
  _FrontMatter(super._starts);

  static final _setting = RegExp(
    r'''^(?:#|["']?[\w.-]+["']?[ \t]*:(?:\s|$))''',
  );

  int? _length(md.BlockParser parser) {
    if (!_isTop(parser) ||
        !identical(parser.current, _starts.lines.first) ||
        parser.current.content.trimRight() != '---') {
      return null;
    }
    for (var at = 1; ; at++) {
      final line = parser.peek(at)?.content.trimRight();
      if (line == null) return null;
      if (line == '---' || line == '...') return at + 1;
      // A line across at a file's top is one, whatever comes after it.
      if (at == 1 && !_setting.hasMatch(line)) return null;
    }
  }

  @override
  bool canParse(md.BlockParser parser) => _length(parser) != null;

  @override
  MarkdownUndrawn _take(md.BlockParser parser) {
    _Undrawn._pass(parser, _length(parser)!);
    return MarkdownUndrawn.frontMatter;
  }
}

/// An `import` or an `export` of an `.mdx`, up to the next blank line outside
/// its brackets and its templates ([_Tags]).
final class _ModuleLines extends _Undrawn {
  _ModuleLines(super._starts);

  static final _begins = RegExp(r'''^(?:import|export)(?=[\s{*'"])''');

  @override
  bool canEndBlock(md.BlockParser parser) => false;

  @override
  bool canParse(md.BlockParser parser) =>
      _isTop(parser) && _begins.hasMatch(parser.current.content);

  @override
  MarkdownUndrawn _take(md.BlockParser parser) {
    _Undrawn._pass(parser, _Tags.ofModule().linesAt(parser, () => false));
    return MarkdownUndrawn.module;
  }
}

/// A tag's start in an `.mdx`, its name the group: none for `<>` and `</>`.
final _tagStart = RegExp(
  r'<(?:/?([A-Za-z][\w.-]*(?::[\w-]+)?)(?=[\s/>{]|$)|/?>)',
);

/// Reads the tags and the values of an `.mdx` a line at a time, for where they
/// end. In one it knows four things alone: strings, comments, and the braces it
/// counts. Any other sign is a sign, so a brace or a quote in a regular
/// expression is read wrong; [linesAt] keeps what that takes small.
final class _Tags {
  _Tags() : _braces = 0, _isModule = false;

  /// Starts in the script of an import or an export.
  _Tags.ofModule() : _braces = 1, _isModule = true;

  /// How many braces are open; of a module's, how many brackets of any kind.
  int _braces;
  final bool _isModule;
  bool _isInTag = false;
  bool _isEndTag = false;
  bool _isInComment = false;

  /// The quote that ends the string it's in; null outside one.
  String? _quote;

  /// How many elements are open.
  int _elements = 0;

  /// How many tags and values it came to.
  int pieces = 0;

  /// Whether words stood between them, and whether some did in no element.
  bool hasWords = false;
  bool hasOwnWords = false;

  /// Whether every tag and value it came to has ended.
  bool get isBetween => !_isInTag && _braces == 0;

  bool get hasOpenElement => _elements > 0;

  /// Whether a blank line here stands inside something that may hold one: a
  /// template, or a module's bracket.
  bool get _holdsBlank => _quote == '`' || (_isModule && _braces > 1);

  /// How many lines what [parser] is at stands on: up to one after which it
  /// [hasEnded], or up to the next blank line outside a template, so that
  /// nothing past that is ever taken with what never ends. A module's brackets
  /// may hold a blank line too, where they close.
  int linesAt(md.BlockParser parser, bool Function() hasEnded) {
    int? blank;
    for (var at = 0; ; at++) {
      final line = parser.peek(at);
      if (line == null) return blank ?? at;
      if (line.isBlankLine) {
        if (!_holdsBlank) return at;
        blank ??= at;
      }
      _read(line.content);
      if (!_holdsBlank) blank = null;
      if (hasEnded()) return at + 1;
    }
  }

  void _read(String line) {
    for (var at = 0; at < line.length; at++) {
      final sign = line[at];
      if (isBetween) {
        final tag = _tagStart.matchAsPrefix(line, at);
        if (tag != null) {
          pieces++;
          _isInTag = true;
          _isEndTag = line.startsWith('</', at);
        } else if (sign == '{') {
          pieces++;
          _braces++;
        } else if (sign.trim().isNotEmpty) {
          hasWords = true;
          if (!hasOpenElement) hasOwnWords = true;
        }
      } else if (_isInComment) {
        if (line.startsWith('*/', at)) {
          _isInComment = false;
          at++;
        }
      } else if (_quote != null) {
        if (sign == _quote) {
          _quote = null;
        } else if (sign == r'\' && _braces > 0) {
          at++;
        }
      } else if (_braces > 0 && line.startsWith('//', at)) {
        break;
      } else if (_braces > 0 && line.startsWith('/*', at)) {
        _isInComment = true;
        at++;
      } else if (sign == '"' || sign == "'" || (sign == '`' && _braces > 0)) {
        _quote = sign;
      } else if (sign == '{' || (_isModule && '(['.contains(sign))) {
        _braces++;
      } else if (sign == '}' || (_isModule && ')]'.contains(sign))) {
        _braces--;
      } else if (sign == '>' && _braces == 0) {
        _isInTag = false;
        if (_isEndTag) {
          if (hasOpenElement) _elements--;
        } else if (at == 0 || line[at - 1] != '/') {
          _elements++;
        }
      }
    }
    // Of the strings in braces, a template's alone goes on past its line.
    if (_braces > 0 && _quote != '`') _quote = null;
  }
}

/// A `:::` line, `:::tip[Its title]` or `:::` alone.
final class _DirectiveLine extends _Undrawn {
  _DirectiveLine(super._starts);

  static final _line = RegExp(r'^ {0,3}:{3,}(?!:)(?:[ \t]*[A-Za-z].*)?[ \t]*$');

  /// Its own, which a footnote's words end at.
  @override
  RegExp get pattern => _line;

  @override
  MarkdownUndrawn _take(md.BlockParser parser) {
    parser.advance();
    return MarkdownUndrawn.directive;
  }
}

/// A block of HTML, as the parser reads one.
final class _HtmlLines extends _Undrawn {
  _HtmlLines(super._starts);

  static const _html = md.HtmlBlockSyntax();

  @override
  RegExp get pattern => _html.pattern;

  @override
  bool canParse(md.BlockParser parser) => _html.canParse(parser);

  @override
  bool canEndBlock(md.BlockParser parser) => _html.canEndBlock(parser);

  @override
  MarkdownUndrawn _take(md.BlockParser parser) {
    _html.parseChildLines(parser);
    return MarkdownUndrawn.html;
  }
}

/// A tag of an `.mdx` that stands on lines of its own, a component's or HTML's,
/// or a value in braces that does. What comes after it as deep as its first line
/// is read as if it stood at the margin, since a component's words may stand in
/// it at any depth.
final class _ComponentTag extends _Undrawn {
  _ComponentTag(super._starts);

  static final _white = RegExp(r'[ \t]');

  /// The tags whose words are no Markdown up to their end, which HTML's syntax
  /// reads.
  static const _raw = {'pre', 'script', 'style', 'textarea'};

  @override
  bool canParse(md.BlockParser parser) => _taken(parser) != null;

  @override
  MarkdownUndrawn _take(md.BlockParser parser) {
    final (:lines, :kind) = _taken(parser)!;
    _Undrawn._pass(parser, lines);
    _outdent(parser);
    return kind;
  }

  ({int lines, MarkdownUndrawn kind})? _taken(md.BlockParser parser) {
    final text = parser.current.content;
    final from = text.length - text.trimLeft().length;
    final tag = _tagStart.matchAsPrefix(text, from);
    if (tag == null && !text.startsWith('{', from)) return null;
    final name = tag?[1];
    if (_raw.contains(name)) return null;
    // As JSX tells the two: a component's name starts in upper case, or is one
    // inside another.
    final isComponent =
        name == null || name.contains('.') || name[0] != name[0].toLowerCase();
    final lines = _length(parser, isComponent: isComponent);
    return lines == null
        ? null
        : (
            lines: lines,
            kind: isComponent
                ? MarkdownUndrawn.component
                : MarkdownUndrawn.html,
          );
  }

  /// How many lines the tag or the value [parser] is at stands on; null where
  /// words stand beside it, which are a paragraph's. After a component's or a
  /// value, its last line may hold more tags and values, and the words of
  /// elements that end there too.
  static int? _length(md.BlockParser parser, {required bool isComponent}) {
    final tags = _Tags();
    final lines = tags.linesAt(
      parser,
      () => tags.isBetween || tags.hasOwnWords,
    );
    final hasParagraph = isComponent
        ? tags.hasOwnWords ||
              (tags.isBetween && tags.hasOpenElement && tags.hasWords)
        : tags.pieces > 1 || tags.hasWords;
    return hasParagraph ? null : lines;
  }

  /// Has the lines [parser] comes to next, those as deep as the first of them,
  /// stand that much less deep.
  void _outdent(md.BlockParser parser) {
    var ahead = 0;
    while (parser.peek(ahead)?.isBlankLine ?? false) {
      ahead++;
    }
    final next = parser.peek(ahead);
    if (next == null) return;
    final depth = _depthOf(next);
    if (depth == 0) return;
    final at = _starts.at(parser);
    for (var line = parser.peek(ahead); line != null;) {
      if (!line.isBlankLine) {
        if (_depthOf(line) < depth) return;
        _starts.put(parser, at + ahead, md.Line(_lessDeep(line, depth)));
      }
      line = parser.peek(++ahead);
    }
  }

  /// [line]'s words [depth] less deep, which is no more than they stand: with
  /// what's left of its own spaces and tabs where that stands as deep, else with
  /// spaces.
  static String _lessDeep(md.Line line, int depth) {
    final left = _depthOf(line) - depth;
    final text = line.content;
    for (var at = 0; ; at++) {
      final rest = text.substring(at);
      if (_depthOf(md.Line(rest)) == left) return rest;
      if (!rest.startsWith(_white)) return '${' ' * left}$rest';
    }
  }
}
