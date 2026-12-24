// The web addresses written in a text, as a live terminal's cells and a
// licence's words hold them, each read by one rule.

/// [address] as a page on the web the app opens: one with a host, over
/// http or https; null for any other.
Uri? webAddressOf(String? address) => switch (Uri.tryParse(address ?? '')) {
  final url?
      when (url.isScheme('http') || url.isScheme('https')) &&
          url.host.isNotEmpty =>
    url,
  _ => null,
};

/// Whether [a] and [b] are one page's address: the same but for the last
/// slash of a site's root, which every request to it carries, so that no
/// server can tell `http://localhost:5173` from `http://localhost:5173/`,
/// as a view tells it (L552). A path's own last slash counts, since a
/// server may serve `/a` and `/a/` apart.
bool sameAddress(Uri a, Uri b) => _rooted(a) == _rooted(b);

Uri _rooted(Uri url) => url.path.isEmpty ? url.replace(path: '/') : url;

/// A web address written in a text: where it starts and ends in it.
typedef WrittenAddress = ({int start, int end, Uri address});

/// The web addresses written in [text], in their order: each one with a web
/// scheme, over the characters an address may hold ([inAddress]), its end's
/// punctuation left out, as a sentence's or a bracket's around it.
List<WrittenAddress> webAddressesIn(String text) {
  if (!text.contains(_scheme)) return const [];
  final found = <WrittenAddress>[];
  // Where the run of an address's characters being read starts.
  var from = 0;
  var at = 0;
  for (final rune in text.runes) {
    final next = at + (rune > 0xffff ? 2 : 1);
    if (!inAddress(rune)) {
      found.addAll(_inRun(text, from, at));
      from = next;
    }
    at = next;
  }
  return found..addAll(_inRun(text, from, at));
}

/// Those written from [from] to [to] in [text], where every character is one
/// an address may hold. Each scheme starts an address, but one that is a
/// value in the address before it, after its `=`, as a sign-in's address to
/// come back to is, or a part of its path, after a `/`, as an archived
/// page's is.
Iterable<WrittenAddress> _inRun(String text, int from, int to) sync* {
  final run = text.substring(from, to);
  final starts = [
    for (final match in _scheme.allMatches(run))
      if (match.start == 0 ||
          !_within.contains(run[match.start - 1]) ||
          !run.substring(0, match.start).contains(_scheme))
        match.start,
    run.length,
  ];
  for (var each = 0; each < starts.length - 1; each++) {
    final start = starts[each];
    final end = _endOf(run, start, starts[each + 1]);
    if (webAddressOf(run.substring(start, end)) case final address?) {
      yield (start: from + start, end: from + end, address: address);
    }
  }
}

/// What comes just before a scheme that holds it in the address before it.
const _within = '=/';

final _scheme = RegExp('https?://', caseSensitive: false);

/// Where the address that starts at [from] in [text] ends, at [to] at the
/// furthest: before the punctuation that ends a sentence, a quote, a
/// closing bracket with no opening one in it, and an opening one that
/// opens what follows it, as `(` before a second address.
int _endOf(String text, int from, int to) {
  var end = to;
  while (end > from) {
    final last = text[end - 1];
    final address = text.substring(from, end);
    final closes = switch (last) {
      ')' => '('.allMatches(address).length < ')'.allMatches(address).length,
      ']' => '['.allMatches(address).length < ']'.allMatches(address).length,
      _ => '.,:;!?\'"(['.contains(last),
    };
    if (!closes) break;
    end--;
  }
  return end;
}

/// Whether an address may hold [codePoint]: printable ASCII but a space and
/// those that end one in a message, `<`, `>`, `"`, a backtick, braces, `|`,
/// `\` and `^`; and any other letter, digit or mark, as a page named café's
/// é, but no space, symbol or line, as a box drawn around it.
bool inAddress(int codePoint) => codePoint < 0x80
    ? codePoint > 0x20 &&
          codePoint < 0x7f &&
          !'<>"`{}|\\^'.contains(String.fromCharCode(codePoint))
    : _letter.hasMatch(String.fromCharCode(codePoint));

final _letter = RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true);
