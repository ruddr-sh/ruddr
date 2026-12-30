/// [names] as a sentence lists them, wherever the server does: `S80`, `S80 and
/// S81`, `S80, S81 and S82`, or with `or`, as [last]; empty for none.
String wordList(List<String> names, {String last = 'and'}) => switch (names) {
  [] => '',
  [final only] => only,
  [...final rest, final end] => '${rest.join(', ')} $last $end',
};
