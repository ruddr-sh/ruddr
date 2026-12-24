/// Where an agent's input box stands on its screen, for one drawn between
/// two rules, as Claude's and Antigravity's are (S57's and S661's looks): a
/// line of `─`, the box's first line behind its pointer, its others
/// indented, and a line of `─`.
library;

/// Where the box behind [pointer] is among [lines], a screen's: its first
/// line, and the rule that closes it; null for none. A dialog of the
/// agent's takes the box's place, its options under every rule, so what's
/// in the box is never one's, whatever it says (S661).
({int first, int end})? ruledBoxIn(
  List<String> lines, {
  required String pointer,
}) {
  final rules = rulesIn(lines);
  if (rules.length < 2) return null;
  final first = rules[rules.length - 2] + 1;
  final end = rules.last;
  if (first == end || !lines[first].trimLeft().startsWith(pointer)) {
    return null;
  }
  return (first: first, end: end);
}

/// The indexes of [lines] that are rules, as the two around a box are: a
/// line of `─` ten or more long.
List<int> rulesIn(List<String> lines) {
  bool isRule(String line) {
    final text = line.trim();
    return text.length >= 10 && text.startsWith('─') && text.endsWith('─');
  }

  return [
    for (final (index, line) in lines.indexed)
      if (isRule(line)) index,
  ];
}
