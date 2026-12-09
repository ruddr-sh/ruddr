import 'package:markdown/markdown.dart' as md;

import '../generated/protocol.dart';

/// One rule as a doc's table gives it (S372; checks.md, 1 · A settled rule
/// stays open until it's built): its row in its table as a refusal names
/// it, as `row 3`, or `table 2, row 3` in a text of several, its section
/// and the rule, its places, a row each, the decision it comes from, where
/// it stands, and its evidence.
typedef TableRule = ({
  String where,
  String section,
  String rule,
  List<String> places,
  String? decision,
  RuleRowStatus status,
  String? evidence,
});

/// Reads a doc's rules from [text], Markdown as the chat and the pages
/// read it, GitHub's flavour (markdownPage), from each table whose header
/// has a rule column, as the navigator's audits write them, `| Section |
/// Rule | Place | Decision | Status | Evidence |`, by its header's labels,
/// whatever their order. Lines of cells after a blank line under a table,
/// with no delimiter row under their first, are more of its rows, as the
/// audits write a later pass's under the first's header
/// ([_withTablesJoined]). What Markdown reads as no table, as one in a code
/// block, is left out. Each cell is its text, its Markdown's marks left
/// out.
///
/// - **Section and Rule,** or one column of both, `Section and rule`,
///   `Section / rule` or `Section · rule`, whose cell is the section, then
///   `: ` or ` · `, then the rule; a cell with neither is a rule with no
///   section.
/// - **Place** or **Places:** the places the rule names, comma-separated,
///   a row each (checks.md, 3 · A rule for every place is checked in
///   each); none for none.
/// - **Decision:** the decision it comes from, its id first, as
///   `state-r3/p1 A`; none for none.
/// - **Status,** **Finding** or **Result:** open, as `open`, `unchecked`,
///   none, or `in flight` with the units an audit saw building it, which
///   came before their rows, for the navigator to check; `built`; `gap` or
///   `a gap`; `changed` or `changed on purpose`.
/// - **Evidence,** a label that starts with it: what shows a rule built, a
///   gap or changed, which each of those needs.
///
/// Other columns are left out. Throws [FormatException] for a text with no
/// such table, or no rule; and for a row with no rule, a status it doesn't
/// know, or one that needs evidence and has none, naming that row by its
/// table's and its own number, as `table 1, row 3`.
List<TableRule> readRuleTable(String text) {
  final document = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  );
  final tables = [
    for (final node in document.parse(_withTablesJoined(text)))
      if (node case md.Element(tag: 'table') && final table) table,
  ];
  final rules = <TableRule>[];
  var read = 0;
  for (final (index, table) in tables.indexed) {
    final head = _rowsOf(table, 'thead').firstOrNull;
    final columns = _columnsOf(head ?? const []);
    if (columns.rule == null && columns.both == null) continue;
    read++;
    for (final (at, cells) in _rowsOf(table, 'tbody').indexed) {
      if (cells.every((cell) => cell.isEmpty)) continue;
      String cell(int? column) =>
          column == null || column >= cells.length ? '' : cells[column];
      final where = tables.length == 1
          ? 'row ${at + 1}'
          : 'table ${index + 1}, row ${at + 1}';
      var section = cell(columns.section);
      var rule = cell(columns.rule);
      if (columns.both case final both?) {
        (section, rule) = _split(cell(both));
      }
      if (rule.isEmpty) throw FormatException('$where has no rule');
      final status = _statusOf(cell(columns.status));
      if (status == null) {
        throw FormatException(
          '$where: "${cell(columns.status)}" is no status: open, '
          'unchecked, in flight, built, gap or changed on purpose',
        );
      }
      final evidence = cell(columns.evidence);
      if (status != RuleRowStatus.open && evidence.isEmpty) {
        throw FormatException(
          '$where is ${statusWord(status)} with no evidence',
        );
      }
      final decision = cell(columns.decision);
      rules.add((
        where: where,
        section: section,
        rule: rule,
        places: {
          for (final place in cell(columns.places).split(','))
            if (place.trim().isNotEmpty) place.trim(),
        }.toList(),
        decision: decision.isEmpty ? null : decision,
        status: status,
        evidence: evidence.isEmpty ? null : evidence,
      ));
    }
  }
  if (read == 0) {
    throw const FormatException(
      'pipe in a table of rules: '
      '| Section | Rule | Place | Decision | Status | Evidence |',
    );
  }
  if (rules.isEmpty) throw const FormatException('its table has no rule');
  return rules;
}

/// A line of cells, as a table's rows are written: a pipe first, after
/// three spaces at most.
final _cellsLine = RegExp(r'^[ ]{0,3}\|');

/// [text] without the blank lines that part a line of cells from the
/// lines of cells after them, so that Markdown reads those as more rows of
/// the table above them, as the audits mean them (S372): a later pass's
/// rows under the first's header, a blank line between. Markdown itself
/// starts a table of their own at a line of cells with a delimiter row
/// under it, there as anywhere; lines in a code block stay its code.
String _withTablesJoined(String text) {
  final lines = text.split('\n');
  final joined = <String>[];
  for (var at = 0; at < lines.length; at++) {
    if (lines[at].trim().isEmpty &&
        joined.isNotEmpty &&
        _cellsLine.hasMatch(joined.last)) {
      var next = at + 1;
      while (next < lines.length && lines[next].trim().isEmpty) {
        next++;
      }
      final more = next < lines.length && _cellsLine.hasMatch(lines[next]);
      if (more) {
        at = next - 1;
        continue;
      }
    }
    joined.add(lines[at]);
  }
  return joined.join('\n');
}

/// [status] as a row's line says it: `changed on purpose` for changed.
String statusWord(RuleRowStatus status) => switch (status) {
  RuleRowStatus.changed => 'changed on purpose',
  _ => status.name,
};

/// The status a table's cell [cell] says; null for one it doesn't.
RuleRowStatus? _statusOf(String cell) {
  final word = cell.toLowerCase().trim();
  if (word == 'in flight' || word.startsWith('in flight ')) {
    return RuleRowStatus.open;
  }
  return switch (word) {
    '' || 'open' || 'unchecked' => RuleRowStatus.open,
    'built' => RuleRowStatus.built,
    'gap' || 'a gap' => RuleRowStatus.gap,
    'changed' || 'changed on purpose' => RuleRowStatus.changed,
    _ => null,
  };
}

/// The section and the rule of a cell of both: before and after its first
/// `: ` or ` · `; a rule alone with neither.
(String, String) _split(String cell) {
  final marks = [
    for (final mark in [': ', ' · '])
      if (cell.indexOf(mark) case final at when at > 0) (at, mark.length),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  if (marks.isEmpty) return ('', cell);
  final (at, length) = marks.first;
  return (cell.substring(0, at).trim(), cell.substring(at + length).trim());
}

/// The rows of [table]'s part [part], `thead` or `tbody`, each its cells'
/// text, trimmed; none for a part it hasn't.
List<List<String>> _rowsOf(md.Element table, String part) => [
  for (final section in table.children ?? const <md.Node>[])
    if (section case md.Element(tag: final tag) when tag == part)
      for (final row in section.children ?? const <md.Node>[])
        if (row case md.Element(tag: 'tr'))
          [
            for (final cell in row.children ?? const <md.Node>[])
              cell.textContent.trim(),
          ],
];

/// Where each of a table's columns is, by its header's [labels]: null for
/// one it hasn't.
({
  int? section,
  int? rule,
  int? both,
  int? places,
  int? decision,
  int? status,
  int? evidence,
})
_columnsOf(List<String> labels) {
  int? section, rule, both, places, decision, status, evidence;
  for (final (at, raw) in labels.indexed) {
    final label = raw.toLowerCase().replaceAll('*', '').trim();
    switch (label) {
      case 'section':
        section ??= at;
      case 'rule':
        rule ??= at;
      case 'section and rule' || 'section / rule' || 'section · rule':
        both ??= at;
      case 'place' || 'places':
        places ??= at;
      case 'decision':
        decision ??= at;
      case 'status' || 'finding' || 'result':
        status ??= at;
      case _ when label.startsWith('evidence'):
        evidence ??= at;
    }
  }
  return (
    section: section,
    rule: rule,
    both: rule == null ? both : null,
    places: places,
    decision: decision,
    status: status,
    evidence: evidence,
  );
}
