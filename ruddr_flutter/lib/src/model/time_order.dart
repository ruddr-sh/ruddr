/// How [a] and [b] go in a list with the latest first: one whose time isn't
/// known after those whose is, and 0 for two at once.
int laterFirst(DateTime? a, DateTime? b) => switch ((a, b)) {
  (final a?, final b?) => b.compareTo(a),
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
};

/// How [a] and [b] go in a list with the soonest first: one whose time isn't
/// known after those whose is, and 0 for two at once.
int soonerFirst(DateTime? a, DateTime? b) => switch ((a, b)) {
  (final a?, final b?) => a.compareTo(b),
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
};
