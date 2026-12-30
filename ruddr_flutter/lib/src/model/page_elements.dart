import 'dart:math' as math;

import 'package:markdown/markdown.dart' as md;

import 'package:ruddr_client/github_alerts.dart' show alertAttribute;
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart' show LineRun;

import 'page_change.dart';
import 'page_changes.dart';
import 'page_quote.dart';
import 'page_selector.dart';
import 'page_text.dart' show PageText, TypedRow;
import 'page_work.dart';
import 'quoted_words.dart';
import 'review.dart' show CodeSide;

// What a note on a Markdown page is on, as the page the server draws of the file
// names it (A756): an element of that page, by its tag, its place and its words,
// which is what a note keeps (`PageNote.path` and `PageNote.text`). The app draws
// the page by its blocks, so that a note made on either is found on the other.

/// An element of a Markdown page: a heading, a paragraph, an item, a table's row,
/// a code block's line; or what holds some of them, as a list or a quote.
final class PageElement {
  PageElement._(
    this._page,
    this.from,
    this.tag,
    this.path, {
    PageElement? around,
    this.lines,
    this._says = '',
    this._written = const {},
  }) : _in = around,
       _to = from + 1;

  final String tag;

  /// Where it is on the page the server draws, as that page's script says it: by
  /// its place among its parent's elements, from the page's root down.
  final String path;

  /// The parts of the page it holds, [from] one up to another, [to].
  final int from;
  int get to => _to;
  int _to;

  /// Its lines in the file, where the server's page names them, as a note in Files
  /// is on them: a block with nothing around it, and each item of a list. None for
  /// any other.
  final FileLines? lines;

  final PageElements _page;

  /// What it is beside its tag and its words: a code block's language, an alert's
  /// kind, or whether a task is done.
  final String _says;

  /// What the page writes on it beside its tag, that its file gave: a list's.
  final Map<String, String> _written;

  /// What holds it, none for the page; and how many elements stand in it so far,
  /// as its page is read.
  final PageElement? _in;
  int _holds = 0;

  /// Which of its parent's elements it is, from 1.
  late final int _nth = int.parse(
    path.substring(path.lastIndexOf('(') + 1, path.length - 1),
  );

  /// How many elements it stands in.
  late final int depth = _in == null ? 0 : _in.depth + 1;

  /// Its words as that page's script reads them: each run of whitespace one
  /// space, its first 300 characters. None but its own parts are asked for theirs.
  late final String text = () {
    final read = _WordsRead();
    for (
      var place = from;
      place < _to && read.length <= PageElements._most;
      place++
    ) {
      _page._writes(place, read, names: place > from || tag == 'blockquote');
    }
    return PageElements._cut(read.text);
  }();

  /// Where its words start and end in the page's own.
  int get _start {
    if (_to == from) return 0;
    final (:over, :at, end: _) = _page._words.places[from];
    // An alert's name is of its quote, and of nothing in it.
    return tag == 'blockquote' ? over : at;
  }

  int get _end => _to == from ? 0 : _page._words.places[to - 1].end;

  @override
  String toString() => 'PageElement($path, $from to $to)';
}

/// The page of a Markdown file that reads [text], an `.mdx`'s with [mdx], as two
/// versions of it are compared ([changesOf]).
List<RenderedElement> renderedMarkdownOf(String text, {bool mdx = false}) =>
    PageElements(PageChange.whole(text, mdx: mdx)?.parts ?? const []).rendered;

/// Where a note's element, or its [words] in it, stand on a page: the parts of
/// it, and of each of them a list of stretches for each of its texts, none for a
/// note on a whole element.
typedef PageNoted = ({PageElement element, List<List<List<Stretch>>>? words});

/// Words as a page's script reads them: each run of whitespace one space, with none at
/// their start.
final class _WordsRead {
  final _text = StringBuffer();
  var _isSpaced = true;

  String get text => _text.toString();
  int get length => _text.length;

  void write(String words) {
    for (final unit in words.codeUnits) {
      final blank = isBlank(unit);
      if (blank && _isSpaced) continue;
      _text.writeCharCode(blank ? 0x20 : unit);
      _isSpaced = blank;
    }
  }

  static bool isBlank(int unit) =>
      unit == 0x20 || unit >= 0x09 && unit <= 0x0d || unit == 0xa0;
}

/// An item's place in its list, from 1, of how many; and how many lists it's in,
/// its own the last.
typedef ItemPlace = ({int place, int count, int level});

/// The elements of the page that [parts] make, each a note can be on.
final class PageElements {
  PageElements(this._parts) : _lineBy = null, _goesOn = const {} {
    _read();
  }

  /// Those of [rows], each a part of [page], a text you type in: read by its
  /// sections, whose lines each stand further down the file, and whose items may go
  /// on the list of the section over them.
  PageElements.typed(List<TypedRow> rows, PageText page)
    : _parts = [for (final row in rows) row.part],
      _lineBy = [for (final row in rows) row.lineBy],
      _goesOn = page.listsGoOn {
    _read();
  }

  final List<PagePart> _parts;

  /// How many of the file's lines stand before what each part's lines count from;
  /// none where they say the file's.
  final List<int>? _lineBy;

  /// Those of [_lineBy] whose first item goes on the list over it.
  final Set<int> _goesOn;

  /// Whether the part at [place] begins a section that goes on the list over it.
  bool _isNextItem(int place) => switch (_lineBy) {
    final by? =>
      place > 0 && by[place] != by[place - 1] && _goesOn.contains(by[place]),
    null => false,
  };

  FileLines? _inFile(FileLines? lines, int place) => switch (_lineBy?[place]) {
    final by? when by != 0 && lines != null => (
      first: lines.first + by,
      last: lines.last + by,
    ),
    _ => lines,
  };

  /// Down the page, each before those it holds.
  final _all = <PageElement>[];

  /// The one a note on each part is on.
  final _on = <PageElement>[];

  /// What stands [on] an element that is no element of a note's own: what's marked
  /// among its words, a task's box and an alert's name, from its child at [place].
  final _among = <({PageElement on, int place, List<md.Node> nodes})>[];

  /// The page's words, as its script reads them; and where those of each part
  /// stand among them, [over] with the name of the alert it begins.
  late final ({String text, List<({int over, int at, int end})> places})
  _words = () {
    final read = _WordsRead();
    final places = [
      for (var place = 0; place < _parts.length; place++)
        _writes(place, read, names: true),
    ];
    return (text: read.text, places: places);
  }();

  /// Writes the words of the part at [place] in [read], after those of the one before
  /// it, with the name of the alert it begins where it [names] that; and says where they
  /// stand there.
  ({int over, int at, int end}) _writes(
    int place,
    _WordsRead read, {
    required bool names,
  }) {
    final part = _parts[place];
    final block = part.block;
    // Its lines stand in elements of their own, with nothing between them.
    final goesOn =
        place > 0 &&
        block.block is MarkdownCodeLine &&
        _parts[place - 1].card == part.card;
    if (!goesOn) read.write(' ');
    final over = read.length;
    if (names) {
      if (block.alert case final alert?) read.write('${alert.label} ');
    }
    final at = read.length;
    read.write(_wordsOf(part));
    return (over: over, at: at, end: read.length);
  }

  static String _wordsOf(PagePart part) {
    assert(worksThrough(PageWork.rows, 1));
    return [for (final each in part.block.words) each.text].join(' ');
  }

  /// Where the character at [at] of the words of the part at [place], as it says
  /// them, stands among the page's own.
  int _standsAt(int place, int at) {
    final (over: _, at: from, end: _) = _words.places[place];
    var stands = from;
    var spaced = from == 0 || _words.text.codeUnitAt(from - 1) == 0x20;
    for (final unit in _wordsOf(_parts[place]).codeUnits.take(at)) {
      final blank = _WordsRead.isBlank(unit);
      if (!(blank && spaced)) stands++;
      spaced = blank;
    }
    return stands;
  }

  /// The element a note on the part at [place] is on: the block it draws.
  PageElement of(int place) => _on[place];

  /// The element of [tag] that the part at [place] is in, the one nearest to as many
  /// deep as [depth]; the block it draws, where it's in none.
  PageElement likest(int place, {required String tag, required int depth}) {
    int off(PageElement on) => (on.depth - depth).abs();
    PageElement? found;
    for (PageElement? on = of(place); on != null; on = on._in) {
      if (on.tag == tag && (found == null || off(on) < off(found))) found = on;
    }
    return found ?? of(place);
  }

  /// What the element that [part] draws says ([PageElement.text]).
  static String textOf(PagePart part) =>
      _cut((_WordsRead()..write(_wordsOf(part))).text);

  static String _cut(String text) {
    final words = text.trim();
    return words.length <= _most ? words : words.substring(0, _most);
  }

  /// The most of an element's words that are its text.
  static const _most = 300;

  /// The place in its list of the item that the part at [place] begins, the
  /// innermost; null for one that begins none.
  ItemPlace? itemFrom(int place) {
    PageElement? item;
    var level = 0;
    for (PageElement? on = of(place); on != null; on = on._in) {
      if (on.tag != 'li') continue;
      if (item == null && on.from != place) return null;
      item ??= on;
      level++;
    }
    return item == null
        ? null
        : (place: item._nth, count: item._in!._holds, level: level);
  }

  /// The whole of the code block that the part at [place] is a line of.
  PageElement codeOn(int place) {
    var on = of(place);
    while (on.tag != 'pre') {
      final around = on._in;
      if (around == null) break;
      on = around;
    }
    return on;
  }

  /// The element that a note in Files is on, on the part at [place]: the innermost
  /// that names its lines ([PageElement.lines]).
  PageElement namedOn(int place) {
    var on = of(place);
    while (on.lines == null) {
      final around = on._in;
      if (around == null) break;
      on = around;
    }
    return on;
  }

  /// The one of those that holds the first of [lines], the innermost; else, for a
  /// first line that none holds, as a blank one, the first that starts among them.
  /// Null for none.
  PageElement? byLines(FileLines lines) {
    bool holds(FileLines its) =>
        its.first <= lines.first && lines.first <= its.last;
    bool startsIn(FileLines its) =>
        lines.first <= its.first && its.first <= lines.last;
    PageElement? found;
    for (final each in _all) {
      if (each.lines case final its? when holds(its)) found = each;
    }
    return found ??
        _all
            .where((each) => each.lines != null && startsIn(each.lines!))
            .firstOrNull;
  }

  /// Where a way to [lines] lands: on the one [byLines] finds, else, as the file
  /// has changed, on the nearest before them; null for none.
  PageElement? landingOn(FileLines lines) {
    if (byLines(lines) case final found?) return found;
    var before = 0;
    for (final PageElement(lines: its) in _all) {
      if (its != null && its.last < lines.first && its.last > before) {
        before = its.last;
      }
    }
    return before == 0 ? null : byLines((first: before, last: before));
  }

  /// The heading a link to [anchor] on the page names, with or without its `#`;
  /// null for none.
  PageElement? heading(String anchor) {
    final name = anchor.startsWith('#') ? anchor.substring(1) : anchor;
    for (final (place, part) in _parts.indexed) {
      if (part.block.block case MarkdownHeading(
        anchor: final its,
      ) when its == name) {
        return of(place);
      }
    }
    return null;
  }

  /// It as two versions of a page are compared ([changesOf]), down the page.
  List<RenderedElement> get rendered {
    final own = <PageElement, StringBuffer>{};
    for (final (place, on) in _on.indexed) {
      final says = own[on] ??= StringBuffer();
      for (final words in _parts[place].block.words) {
        for (final LineRun(:words, :marks) in words.runs) {
          says
            ..write(words)
            // What a page draws of them beside: a link that leads elsewhere is one
            // that changed.
            ..writeAll([
              if (marks.bold) 'b',
              if (marks.italic) 'i',
              if (marks.struck) 's',
              if (marks.code) 'c',
              ?marks.link,
              ?marks.picture,
            ], '\u0001')
            ..write('\u0002');
        }
        says.write('\u0003');
      }
    }
    return [
      for (final each in _all)
        RenderedElement(
          depth: '>'.allMatches(each.path).length,
          path: each.path.replaceAll(' > ', '>'),
          tag: each.tag,
          attributes: each._says,
          ownText: '${own[each] ?? ''}',
          textStart: own.containsKey(each)
              ? each.text.substring(0, math.min(80, each.text.length))
              : '',
        ),
    ];
  }

  /// The element at [path], as [rendered] says it; null for none.
  PageElement? at(String path) {
    final whole = path.replaceAll('>', ' > ');
    return _all.where((each) => each.path == whole).firstOrNull;
  }

  /// The words of the page's first heading, its title; null for none.
  String? get firstHeading {
    for (final (place, part) in _parts.indexed) {
      if (part.block.block is MarkdownHeading) return of(place).text;
    }
    return null;
  }

  /// The first element that [selector] names, as a question on the page says which
  /// one it decides, and a browser finds it on the page the server draws: the block
  /// that holds it, for one among its words, as a link. Null for one the page
  /// hasn't.
  PageElement? select(String selector) => _drawn.select(selector)?.of;

  /// The page as a selector sees it: its elements, and those among their words.
  late final SelectedElement<PageElement> _drawn = () {
    final main = _all.first;
    final root = SelectedElement('html', main);
    SelectedElement('head', main, around: root);
    final body = SelectedElement('body', main, around: root);
    final drawn = Map<PageElement, SelectedElement<PageElement>>.identity();
    void words(
      List<md.Node>? nodes,
      PageElement on,
      SelectedElement<PageElement> around,
    ) {
      for (final node in nodes ?? const <md.Node>[]) {
        if (node is! md.Element) continue;
        words(
          node.children,
          on,
          SelectedElement(
            node.tag,
            on,
            attributes: node.attributes,
            around: around,
          ),
        );
      }
    }

    // They were read down the page, as it's drawn here.
    final among = _among.iterator;
    var more = among.moveNext();
    // What stands in [around] before its element at [place], as its own words.
    void upTo(PageElement around, int? place) {
      while (more &&
          identical(among.current.on, around) &&
          (place == null || among.current.place < place)) {
        words(among.current.nodes, around, drawn[around]!);
        more = among.moveNext();
      }
    }

    void draw(PageElement each, SelectedElement<PageElement> around) {
      drawn[each] = SelectedElement(
        each.tag,
        each,
        attributes: _attributesOf(each),
        around: around,
      );
      for (final held in _held[each] ?? const <PageElement>[]) {
        upTo(each, held._nth);
        draw(held, drawn[each]!);
      }
      upTo(each, null);
    }

    draw(main, body);
    return root;
  }();

  /// What each element holds of the others, in order.
  late final _held = () {
    final held = Map<PageElement, List<PageElement>>.identity();
    for (final each in _all) {
      if (each._in case final around?) (held[around] ??= []).add(each);
    }
    return held;
  }();

  /// What the server's page writes on [each] beside its tag.
  Map<String, String> _attributesOf(PageElement each) {
    final block = _parts.elementAtOrNull(each.from)?.block.block;
    return {
      ...each._written,
      if (each.lines case (:final first, :final last)?)
        'data-lines': '$first-$last',
      ...switch (each.tag) {
        'main' => const {'class': 'md'},
        'span' => const {'class': 'ln'},
        'code' when each._says.isNotEmpty => {
          'class': 'language-${each._says}',
        },
        'blockquote' when each._says.isNotEmpty => {alertAttribute: each._says},
        'li' when each._says.isNotEmpty => const {'class': 'task-list-item'},
        _ => switch (block) {
          MarkdownHeading(:final anchor) => {'id': anchor},
          _ => const <String, String>{},
        },
      },
    };
  }

  /// What a note on [blocks], words selected down the page, each with where it
  /// starts in its part's own, is on: the element that holds them all, and the
  /// words as they stand in it.
  ({PageElement element, QuotedWords words})? quoted(
    List<({int place, QuotedWords words})> blocks,
  ) {
    if (blocks.isEmpty) return null;
    final (place: first, words: starts) = blocks.first;
    final (place: last, words: ends) = blocks.last;
    final from = _standsAt(first, starts.start);
    final to = _standsAt(last, ends.start + ends.text.length);
    final words = _words.text.substring(from, math.max(from, to));
    if (words.trim().isEmpty) return null;
    final element = holding(first, last + 1);
    final lead = words.length - words.trimLeft().length;
    return (
      element: element,
      words: QuotedWords(
        text: words.trim(),
        start: from + lead - element._start,
      ),
    );
  }

  /// Whether a note on [element], or on [words] in it, takes in whole what
  /// [noted] says another is on.
  bool takesIn(PageElement element, QuotedWords? words, PageNoted noted) {
    final its = noted.element;
    final within =
        its.path == element.path || its.path.startsWith('${element.path} > ');
    if (!within) return false;
    if (words == null) return true;
    final from = element._start + words.start;
    final to = from + words.text.length;
    final (start, end) = switch (noted.words) {
      null => (its._start, its._end),
      final parts => _spanOf(its.from, parts),
    };
    return from <= start && end <= to;
  }

  (int, int) _spanOf(int from, List<List<List<Stretch>>> parts) {
    int? start;
    var end = 0;
    for (final (at, texts) in parts.indexed) {
      final words = _parts[from + at].block.words;
      var before = 0;
      for (final (cell, stretches) in texts.indexed) {
        for (final stretch in stretches) {
          start ??= _standsAt(from + at, before + stretch.from);
          end = _standsAt(from + at, before + stretch.to);
        }
        // The space between two cells.
        before += words[cell].text.length + 1;
      }
    }
    return (start ?? 0, end);
  }

  /// The innermost element that holds the parts [from] one up to another, [to],
  /// as of words selected across them.
  PageElement holding(int from, int to) => to == from + 1
      ? of(from)
      : _all.lastWhere(
          (each) => each.from <= from && each.to >= to,
          orElse: () => _all.first,
        );

  /// The element a note says it's on, by its [path] and its [text], found as the
  /// page's script finds it: by its words first, among those of its tag, then by
  /// its place; null for one that's gone.
  PageElement? find(String path, String text) {
    final at =
        _all.where((each) => each.path == path).firstOrNull ?? select(path);
    if (text.isEmpty) return at;
    final tag = path.split('>').last.trim().split(':').first;
    if (at != null && at.text == text) return at;
    return _all
            .where((each) => each.tag == tag && each.text == text)
            .firstOrNull ??
        at;
  }

  /// Where a note on the element at [path] with [text] stands, or on [words] in
  /// it: they come first, as they're found wherever they stand now, in the element
  /// of that text, in the one at that place, or in the first that has them; with
  /// none, its element whole. Null for one that's gone.
  PageNoted? noted(String path, String text, {QuotedWords? words}) {
    if (words != null) {
      final alike = _all.where((each) => each.text == text);
      final candidates = [
        ...alike.where((each) => each.path == path),
        ...alike,
        ..._all.where((each) => each.path == path),
        ..._on,
        ..._all.reversed,
      ];
      final tried = Set<PageElement>.identity();
      for (final element in candidates) {
        if (!tried.add(element)) continue;
        final found = stretchesIn(element.from, element.to, words);
        if (found.any((texts) => texts.any((each) => each.isNotEmpty))) {
          return (element: element, words: found);
        }
      }
    }
    return switch (find(path, text)) {
      final element? => (element: element, words: null),
      null => null,
    };
  }

  /// Where [words] stand in the parts [from] one up to another, [to].
  List<List<List<Stretch>>> stretchesIn(int from, int to, QuotedWords words) =>
      stretchesAmong(_parts.getRange(from, to), words);

  /// Where [words] stand in [parts], some of a page's one after another.
  static List<List<List<Stretch>>> stretchesAmong(
    Iterable<PagePart> parts,
    QuotedWords words,
  ) {
    assert(worksThrough(PageWork.rows, parts.length));
    return stretchesOf(
      [
        for (final part in parts)
          (
            part: part,
            pieces: [
              for (final each in part.block.words) each.read(PageWord.stays),
            ],
          ),
      ],
      words,
      CodeSide.head,
    );
  }

  void _read() {
    const page = 'html > body:nth-child(2) > main:nth-child(1)';
    final main = PageElement._(this, 0, 'main', page);
    // A page of nothing drawn, as of links' definitions alone, holds no part.
    if (_parts.isEmpty) main._to = 0;
    _all.add(main);
    // What holds the part being read, the outermost first.
    final open = <({MarkdownHolder holder, PageElement its})>[];
    // Each list read, whose items go on in it; and the last with nothing round it.
    final lists = Map<md.Element, PageElement>.identity();
    PageElement? outer;
    ({Object card, PageElement its})? card;
    PageElement? body;
    Object? written;

    for (final (place, part) in _parts.indexed) {
      final block = part.block.block;
      PageElement added(
        PageElement holder,
        String tag, {
        FileLines? lines,
        String says = '',
        Map<String, String> written = const {},
      }) {
        final path = '${holder.path} > $tag:nth-child(${++holder._holds})';
        final element = PageElement._(
          this,
          place,
          tag,
          path,
          around: holder,
          lines: tag == 'li' || identical(holder, main)
              ? _inFile(lines, place)
              : null,
          says: says,
          written: written,
        );
        _all.add(element);
        return element;
      }

      final within = block.within;
      var kept = 0;
      while (kept < open.length &&
          kept < within.length &&
          identical(open[kept].holder, within[kept])) {
        kept++;
      }
      if (kept < open.length) open.length = kept;
      PageElement held() => open.lastOrNull?.its ?? main;
      for (final holder in within.skip(kept)) {
        switch (holder) {
          case MarkdownItem(:final list, :final checked, :final isLoose):
            final isOuter = open.isEmpty;
            if (isOuter && _isNextItem(place) && outer != null) {
              lists[list] ??= outer;
            }
            final its = lists[list] ??= added(
              held(),
              list.tag,
              written: list.attributes,
            );
            if (isOuter) outer = its;
            final item = added(
              its,
              'li',
              lines: holder.lines,
              says: '${checked ?? ''}',
            );
            // A task's box is an element of its item's own.
            if (checked != null && !isLoose) {
              final box = md.Element.empty('input')
                ..attributes['type'] = 'checkbox';
              if (checked) box.attributes['checked'] = 'true';
              _among.add((on: item, place: ++item._holds, nodes: [box]));
            }
            open.add((holder: holder, its: item));
          case MarkdownQuote(:final alert):
            final quote = added(
              held(),
              'blockquote',
              lines: holder.lines,
              says: alert?.name ?? '',
            );
            // So is an alert's name.
            if (alert != null) {
              final name = md.Element.text('p', alert.label)
                ..attributes['class'] = 'alert-name';
              _among.add((on: quote, place: ++quote._holds, nodes: [name]));
            }
            open.add((holder: holder, its: quote));
        }
      }

      final holder = held();
      final PageElement on;
      switch (block) {
        case MarkdownHeading(:final level, :final node):
          on = added(holder, 'h$level', lines: block.lines);
          _among.add((on: on, place: 1, nodes: node.children ?? const []));
        case MarkdownParagraph(:final node):
          // A tight list's words are the item's own, and what's marked among them
          // are elements of it.
          if (within.lastOrNull case MarkdownItem(isLoose: false)) {
            final marked = (node.children ?? const <md.Node>[])
                .whereType<md.Element>()
                .toList();
            _among.add((on: holder, place: holder._holds + 1, nodes: marked));
            holder._holds += marked.length;
            on = holder;
          } else {
            on = added(holder, 'p', lines: block.lines);
            _among.add((on: on, place: 1, nodes: node.children ?? const []));
          }
        case MarkdownRow(:final table, :final node, :final isHead):
          if (!identical(card?.card, table)) {
            card = (
              card: table,
              its: added(holder, 'table', lines: table.lines),
            );
            body = null;
          }
          final its = card!.its;
          on = added(
            isHead ? added(its, 'thead') : body ??= added(its, 'tbody'),
            'tr',
          );
          _among.add((on: on, place: 1, nodes: node.children ?? const []));
        case MarkdownCodeLine(:final code):
          if (!identical(card?.card, code)) {
            final pre = added(
              holder,
              'pre',
              lines: code.lines,
              says: code.language ?? '',
            );
            card = (card: code, its: added(pre, 'code'));
          }
          on = added(card!.its, 'span');
        case MarkdownBreak():
          on = added(holder, 'hr', lines: block.lines);
        case MarkdownWritten():
          // Its lines are one element, as far as the app can tell.
          on = identical(written, block)
              ? _on.last
              : added(holder, 'div', lines: block.lines);
          written = block;
      }
      _on.add(on);
      for (PageElement? each = on; each != null; each = each._in) {
        each._to = place + 1;
      }
    }
  }
}
