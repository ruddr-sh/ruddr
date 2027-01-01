// A PR's checks by their names (A750, A814; design pages 149 and 163): which job
// GitHub ran each for, and which of a matrix's it is.

/// [name], a check's, as its kind and which of them it is: `Integration tests`
/// and `embedded PG, ubuntu-latest` of `Integration tests (embedded PG,
/// ubuntu-latest)`. What's in the last parentheses, however many it holds, is
/// none of its kind.
({String kind, String? which}) checkNameOf(String name) {
  final whole = (kind: name, which: null);
  if (!name.endsWith(')')) return whole;
  var depth = 0;
  for (var at = name.length - 1; at > 0; at--) {
    switch (name[at]) {
      case ')':
        depth++;
      case '(' when --depth == 0:
        final kind = name.substring(0, at).trimRight();
        final which = name.substring(at + 1, name.length - 1).trim();
        return kind.isEmpty || which.isEmpty
            ? whole
            : (kind: kind, which: which);
    }
  }
  return whole;
}

final _parts = RegExp(r'\d+|\D+');

/// [of] by their names as [named] says them, each number in one by how much it is, so
/// that `(2)` comes before `(10)`; those of one name as they stood. A name is read
/// once, however many it's held to.
List<T> sortedByNumbers<T>(Iterable<T> of, String Function(T each) named) {
  final read = [
    for (final (at, each) in of.indexed)
      (
        at: at,
        each: each,
        parts: [
          for (final part in _parts.allMatches(named(each)))
            (words: part[0]!, number: BigInt.tryParse(part[0]!)),
        ],
      ),
  ];
  read.sort((a, b) {
    for (var at = 0; at < a.parts.length && at < b.parts.length; at++) {
      final (x, y) = (a.parts[at], b.parts[at]);
      final order = switch ((x.number, y.number)) {
        (final x?, final y?) => x.compareTo(y),
        _ => x.words.compareTo(y.words),
      };
      if (order != 0) return order;
    }
    final order = a.parts.length.compareTo(b.parts.length);
    return order != 0 ? order : a.at.compareTo(b.at);
  });
  return [for (final (at: _, :each, parts: _) in read) each];
}
