/// A finding's kind, as a review names each (S310; team/p15 A, design page
/// 46, item 1): a blocker holds its unit, and from round 2 says how; a fix
/// holds it on its first round; a nit and a flag never hold it, and ride
/// the pass.
enum FindingKind { blocker, fix, nit, flag }

/// One item of a review's findings: its kind, and its words, from its
/// kind's line to the next item's.
typedef Finding = ({FindingKind kind, String text});

/// The items of findings [text], in order (S310): each starts at a line
/// whose first word is its kind and a colon, `blocker:`, `fix:`, `nit:` or
/// `flag:`, after a list's mark (`-`, `*`, `+` or `1.`) or bold's `**`, and
/// runs to the next item's line. The words before the first item, such as
/// a report's first line, are no item's.
List<Finding> findingsIn(String text) {
  final items = <Finding>[];
  FindingKind? kind;
  final lines = <String>[];
  void close() {
    if (kind case final kind?) items.add((kind: kind, text: lines.join('\n')));
  }

  for (final line in text.split('\n')) {
    if (_item.firstMatch(line) case final match?) {
      close();
      kind = FindingKind.values.byName(match[1]!.toLowerCase());
      lines
        ..clear()
        ..add(line);
    } else if (kind != null) {
      lines.add(line);
    }
  }
  close();
  return items;
}

/// Whether blocker [item]'s words say how it holds from round 2 (S310;
/// team/p15 A): `meets:`, how the owner meets it, or `regression:`, the
/// fix it broke, each a word of its own, on its kind's line or another,
/// with its words after it on its line: a label alone says nothing.
bool saysHowItHolds(String item) => _holds
    .allMatches(item)
    .any(
      (label) => _said.hasMatch(item.substring(label.end).split('\n').first),
    );

/// The words after [label] and its colon on each of [text]'s lines that it
/// labels, in order (S373; checks.md, checks 2 and 5): a line whose first
/// word is the label, after spaces and a list's mark (`-`, `*`, `+` or
/// `1.`) or bold's `**`, as a finding's kind's line is. A label later in a
/// line's prose labels nothing: a note's lines are read where they're
/// labelled, never guessed from what it says.
List<String> labelledIn(String text, String label) {
  final labelled = _labelled(label);
  return [
    for (final line in text.split('\n'))
      if (labelled.firstMatch(line) case final match?) match[1]!.trim(),
  ];
}

/// [text] with the words after [label] on each of the lines it labels
/// ([labelledIn]) as [change] gives them (S721), all else as it was.
String withLabelled(
  String text,
  String label,
  String Function(String words) change,
) {
  final labelled = _labelled(label);
  return [
    for (final line in text.split('\n'))
      if (labelled.firstMatch(line)?[1] case final words?)
        '${line.substring(0, line.length - words.length)}${change(words)}'
      else
        line,
  ].join('\n');
}

/// A line that [label] labels ([labelledIn]), its words after it.
RegExp _labelled(String label) => RegExp(
  r'^\s*(?:[-*+]\s+|\d+[.)]\s+)?(?:\*\*)?' +
      RegExp.escape(label) +
      r'(?:\*\*)?:(?:\*\*)?(.*)$',
  caseSensitive: false,
);

/// Whether [words], a labelled line's ([labelledIn]), say there's nothing:
/// `none` or `nothing` alone, as `Leaves: none` and `Changes: none` do
/// (S373; L358, L362).
bool saysNothing(String words) => _nothing.hasMatch(words);

final _nothing = RegExp(r'^(?:none|nothing)\.?$', caseSensitive: false);

final _item = RegExp(
  r'^\s*(?:[-*+]\s+|\d+[.)]\s+)?(?:\*\*)?(blocker|fix|nit|flag)(?:\*\*)?:',
  caseSensitive: false,
);

final _holds = RegExp(
  r'(?<![\w-])(?:\*\*)?(?:meets|regression)(?:\*\*)?:',
  caseSensitive: false,
);

/// Words: a letter or a digit, past a bold's or a code span's marks.
final _said = RegExp(r'[\p{L}\p{N}]', unicode: true);
