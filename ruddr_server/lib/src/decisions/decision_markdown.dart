import '../generated/protocol.dart';

/// The blocks of a decision's Markdown, as its agent sends it on standard
/// input (decisions.md, The decision's format): `q` is the `#` line, `ctx`
/// everything after it up to the first `##`, and each option is a `##`
/// heading, `## A. <title>`, or `## 1. <title>` for [DecisionKind.several],
/// with the Markdown under it. `{rec}` ending a heading marks the
/// recommendation. A check has its question and context only. A `##` line
/// inside a fenced code block is the block's text, not a heading.
///
/// Throws [AgentException] `invalid` for Markdown that isn't so: no
/// question first, a `##` heading that isn't an option, options that don't
/// run A, B, C… (or 1, 2, 3…) from the first, a decision with none, or a
/// check with some.
List<DecisionBlock> decisionBlocks(String markdown, DecisionKind kind) {
  final lines = markdown.split('\n');
  var at = 0;
  while (at < lines.length && lines[at].trim().isEmpty) {
    at++;
  }
  final question = at < lines.length
      ? RegExp(r'^# (.*\S.*)$').firstMatch(lines[at])?.group(1)?.trim()
      : null;
  if (question == null) {
    throw _invalid('a decision starts with its question, a "# " line');
  }
  final context = <String>[];
  final options = <({String id, String title, bool rec, List<String> body})>[];
  String? fence;
  for (final line in lines.skip(at + 1)) {
    final heading = fence == null && line.startsWith('## ')
        ? line.substring(3).trim()
        : null;
    if (heading == null) {
      (options.isEmpty ? context : options.last.body).add(line);
      fence = _fenceAfter(line, fence);
      continue;
    }
    final option = RegExp(
      r'^(\S+?)\.(?:\s+(.*?))?\s*?(\{rec\})?$',
    ).firstMatch(heading);
    if (option == null) {
      throw _invalid(
        '"## $heading" is no option: an option\'s heading is '
        '${kind == DecisionKind.several ? '"## 1. <title>"' : '"## A. <title>"'}',
      );
    }
    options.add((
      id: option.group(1)!,
      title: (option.group(2) ?? '').trim(),
      rec: option.group(3) != null,
      body: [],
    ));
  }
  switch (kind) {
    case DecisionKind.check when options.isNotEmpty:
      throw _invalid('a check has no options: its one answer is Done');
    case DecisionKind.one || DecisionKind.several when options.isEmpty:
      throw _invalid(
        'a decision needs its options, "## '
        '${kind == DecisionKind.several ? '1' : 'A'}. <title>" and on; '
        'one with none is a check (--check)',
      );
    default:
  }
  for (final (index, option) in options.indexed) {
    final expected = kind == DecisionKind.several
        ? '${index + 1}'
        : String.fromCharCode('A'.codeUnitAt(0) + index);
    if (option.id != expected) {
      throw _invalid(
        kind == DecisionKind.several
            ? 'option "${option.id}" where "$expected" goes: with --several, '
                  'options are numbered 1, 2, 3… in order'
            : 'option "${option.id}" where "$expected" goes: options are '
                  'lettered A, B, C… in order, or numbered with --several',
      );
    }
  }
  return [
    DecisionBlock(id: 'q', text: question, recommended: false),
    DecisionBlock(id: 'ctx', text: _trimmed(context), recommended: false),
    for (final option in options)
      DecisionBlock(
        id: option.id,
        title: option.title,
        text: _trimmed(option.body),
        recommended: option.rec,
      ),
  ];
}

/// The fence open after [line], when [open] was before it: a line of three
/// or more backticks or tildes opens one, and the same closes it.
String? _fenceAfter(String line, String? open) {
  final marker = RegExp(r'^\s{0,3}(`{3,}|~{3,})').firstMatch(line)?.group(1);
  if (marker == null) return open;
  if (open == null) return marker;
  return marker[0] == open[0] &&
          marker.length >= open.length &&
          line.trim() == marker
      ? null
      : open;
}

/// [lines] joined, without the blank lines at either end.
String _trimmed(List<String> lines) {
  var start = 0;
  var end = lines.length;
  while (start < end && lines[start].trim().isEmpty) {
    start++;
  }
  while (end > start && lines[end - 1].trim().isEmpty) {
    end--;
  }
  return lines.sublist(start, end).join('\n');
}

AgentException _invalid(String message) =>
    AgentException(kind: AgentErrorKind.invalid, message: message);
