/// What a page or a stylesheet loads by an address it writes, a `<link>`'s or
/// an `@import`'s, where a browser would read it as one (A633): never what only
/// shows on the page or stands in it as words, as in a `<textarea>`, a comment,
/// a script or another attribute. So its server can give a load another
/// address, and leave every other byte as the page's agent wrote it. What reads
/// its tags reads those a Markdown file brings too (S959). Apart from the
/// client's main library, as it holds no protocol.
library;

/// An address loaded: read, as [address], and where it's written, its quotes
/// aside, from [start] to [end]. A `<link>`'s has the words of its `rel` too,
/// in lower case, and its [tag], with the space after it.
typedef PageLoad = ({
  String address,
  int start,
  int end,
  Set<String> rel,
  ({int start, int end})? tag,
});

/// What [text], a page's or a stylesheet's as [isPage] says, loads, in the
/// order it stands.
List<PageLoad> loadsIn(String text, {required bool isPage}) =>
    isPage ? _inPage(text) : _inStyle(text, 0, text.length).toList();

/// [text] with each of [edits], in order and apart, in place of what stands
/// from its start to its end.
String edited(
  String text,
  Iterable<({int start, int end, String text})> edits,
) {
  final into = StringBuffer();
  var at = 0;
  for (final (:start, :end, text: next) in edits) {
    into
      ..write(text.substring(at, start))
      ..write(next);
    at = end;
  }
  return '${into..write(text.substring(at))}';
}

List<PageLoad> _inPage(String text) {
  final loads = <PageLoad>[];
  for (var at = text.indexOf('<'); at != -1; at = text.indexOf('<', at)) {
    if (text.startsWith('<!--', at)) {
      final end = text.indexOf('-->', at + 2);
      if (end == -1) break;
      at = end + 3;
      continue;
    }
    final name = _name.matchAsPrefix(text, at)?[1];
    if (name == null) {
      at++;
      continue;
    }
    final start = at;
    at = endOfTag(text, start + 1 + name.length);
    if (at == -1) break;
    final kind = name.toLowerCase();
    if (kind == 'link') {
      if (_linkIn(text, start, at) case final load?) loads.add(load);
    } else if (_holdText.contains(kind)) {
      final close = closeOf(kind, text, at);
      if (kind == 'style') {
        loads.addAll(_inStyle(text, at, close ?? text.length));
      }
      at = close ?? text.length;
    }
  }
  return loads;
}

/// A tag's name, as it opens.
final _name = RegExp(r'<([a-zA-Z][^\s/>]*)');

/// The elements whose content is words to the browser, up to their close, the
/// tags in it too.
const _holdText = {
  'style', 'script', 'textarea', 'title', //
  'xmp', 'iframe', 'noembed', 'noframes',
};

/// Where the tag that closes an element named [name] next stands in [text], from
/// [at]; null for none.
int? closeOf(String name, String text, int at) => RegExp(
  '</$name(?=[\\s/>])',
  caseSensitive: false,
).allMatches(text, at).firstOrNull?.start;

/// Where the tag of [text] whose name ends [at] ends, past its `>`; -1 for one
/// that never does. A quote opens a value right after its `=` alone.
int endOfTag(String text, int at) {
  var opens = false;
  for (; at < text.length; at++) {
    switch (text[at]) {
      case '>':
        return at + 1;
      case '=':
        opens = true;
      case ' ' || '\t' || '\n' || '\r' || '\f':
        break;
      case final quote && ('"' || "'") when opens:
        at = text.indexOf(quote, at + 1);
        if (at == -1) return -1;
        opens = false;
      default:
        opens = false;
    }
  }
  return -1;
}

/// What the `<link>` of [text] from [start] to [end] loads; null for one with
/// no address.
PageLoad? _linkIn(String text, int start, int end) {
  final attributes = attributesIn(text, start + '<link'.length, end);
  final href = attributes['href'];
  if (href == null) return null;
  final rel = switch (attributes['rel']) {
    (:final start, :final end) => text.substring(start, end).toLowerCase(),
    null => '',
  };
  return (
    address: text
        .substring(href.start, href.end)
        .replaceAll('&amp;', '&')
        .trim(),
    start: href.start,
    end: href.end,
    rel: {
      for (final word in rel.split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    },
    tag: (start: start, end: _space.matchAsPrefix(text, end)!.end),
  );
}

/// The attributes of the tag of [text] whose name ends [from] and which ends
/// [end] ([endOfTag]), by their names in lower case, in its order: where each
/// one's value stands, its quotes aside; null for one with none. The first of a
/// name counts, as the browser has it.
Map<String, ({int start, int end})?> attributesIn(
  String text,
  int from,
  int end,
) {
  final attributes = <String, ({int start, int end})?>{};
  for (final each in _attribute.allMatches(text.substring(from, end - 1))) {
    final name = each[1]!.toLowerCase();
    if (attributes.containsKey(name)) continue;
    final value = each[2];
    final quoted = value != null && (value[0] == '"' || value[0] == "'")
        ? 1
        : 0;
    attributes[name] = value == null
        ? null
        : (
            start: from + each.end - value.length + quoted,
            end: from + each.end - quoted,
          );
  }
  return attributes;
}

final _space = RegExp(r'\s*');

/// An attribute, and its value, quoted or not.
final _attribute = RegExp(
  r"""([^\s"'>/=]+)(?:\s*=\s*("[^"]*"|'[^']*'|[^\s"'>]+))?""",
);

/// What the style of [text] from [start] to [end] loads.
Iterable<PageLoad> _inStyle(String text, int start, int end) sync* {
  for (final each in _imports.allMatches(text.substring(start, end))) {
    final address = each[1] ?? each[2];
    if (address == null) continue;
    final quoted = address[0] == '"' || address[0] == "'" ? 1 : 0;
    yield (
      address: address.substring(quoted, address.length - quoted).trim(),
      start: start + each.end - address.length + quoted,
      end: start + each.end - quoted,
      rel: const {},
      tag: null,
    );
  }
}

/// A comment, an `@import` with its address, in quotes or bare in its `url()`,
/// or any other words in quotes: only the second loads.
final _imports = RegExp(
  r'/\*[\s\S]*?(?:\*/|$)'
  r"""|@import\s*(?:url\(\s*)?("[^"]*"|'[^']*')"""
  r"""|@import\s+url\(\s*([^\s"')]+)"""
  r'|"(?:[^"\\\n]|\\[\s\S])*"'
  r"|'(?:[^'\\\n]|\\[\s\S])*'",
  caseSensitive: false,
);
