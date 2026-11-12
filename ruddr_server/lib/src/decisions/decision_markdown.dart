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
/// check with some, naming the check's one answer, [answer] (S86).
List<DecisionBlock> decisionBlocks(
  String markdown,
  DecisionKind kind, {
  String answer = 'Done',
}) =>
    _parsed(markdown, kind, answer: answer).map((part) => part.block).toList();

/// The id the option at [index], from 0, has in a decision of [kind]: a
/// letter, A first, or with several choices a number, 1 first.
String optionId(DecisionKind kind, int index) => kind == DecisionKind.several
    ? '${index + 1}'
    : String.fromCharCode('A'.codeUnitAt(0) + index);

/// [markdown], a version of a decision of [kind], with its block [id]
/// replaced whole by [block], or with [block] appended as the next option
/// (decisions.md, Patches by block). [block] is the block's Markdown: its
/// `# ` line alone for `q`, the context's text for `ctx`, and for an option
/// its heading, `## A. <title>`, then its text. The rest stays as it was
/// sent.
///
/// Throws [AgentException] `invalid` for an [id] that is no block of it and
/// not its next option, a check's option, a [block] not shaped as its
/// block, or one that would change any other block.
String patchedDecision(
  String markdown,
  DecisionKind kind,
  String id,
  String block,
) {
  final parts = _parsed(markdown, kind);
  final options = parts.length - 2;
  final next = kind == DecisionKind.check ? null : optionId(kind, options);
  final known = parts.where((part) => part.block.id == id).firstOrNull;
  if (known == null && id != next) {
    throw _invalid(
      next == null
          ? 'no block "$id": a check\'s blocks are q and ctx'
          : 'no block "$id": a patch replaces q, ctx or an option, or '
                'appends $next',
    );
  }
  final given = _trimmedLines(block.split('\n'));
  switch (id) {
    case 'q' when given.length != 1 || !given.single.startsWith('# '):
      throw _invalid('block q is its "# " line alone');
    case 'q' || 'ctx':
      break;
    default:
      if (given.isEmpty || !given.first.startsWith('## $id.')) {
        throw _invalid('block $id starts with its heading, "## $id. <title>"');
      }
  }
  final lines = markdown.split('\n');
  final List<String> patched;
  if (known == null) {
    patched = [...lines, ...given];
  } else {
    var keep = known.end;
    while (keep > known.start + 1 && lines[keep - 1].trim().isEmpty) {
      keep--;
    }
    patched = [
      ...lines.sublist(0, known.start),
      ...given,
      ...lines.sublist(keep, known.end),
      ...lines.sublist(known.end),
    ];
  }
  final result = patched.join('\n');
  final List<DecisionBlock> after;
  try {
    after = decisionBlocks(result, kind);
  } on AgentException {
    throw _changesOthers(id);
  }
  final others = [
    for (final part in parts)
      if (part.block.id != id) _shape(part.block),
  ];
  final othersAfter = [
    for (final block in after)
      if (block.id != id) _shape(block),
  ];
  if (after.length != others.length + 1 ||
      othersAfter.length != others.length ||
      others.indexed.any((other) => other.$2 != othersAfter[other.$1])) {
    throw _changesOthers(id);
  }
  return result;
}

/// The code references in [text], a block's Markdown (decisions.md,
/// Embeds): each `[[path:lines]]` on a line of its own, outside fenced
/// code, as written between its brackets, once each, in order. The app
/// draws these apart, with their lines.
List<String> codeReferencesOf(String text) {
  final references = <String>[];
  String? fence;
  for (final line in text.split('\n')) {
    if (fence == null) {
      if (_codeReference.firstMatch(line)?.group(1)?.trim()
          case final reference? when !references.contains(reference)) {
        references.add(reference);
      }
    }
    fence = _fenceAfter(line, fence);
  }
  return references;
}

final _codeReference = RegExp(r'^\s*\[\[([^\]\n]+)\]\]\s*$');

AgentException _changesOthers(String id) =>
    _invalid('block $id\'s Markdown would change the other blocks');

(String, String?, String, bool) _shape(DecisionBlock block) =>
    (block.id, block.title, block.text, block.recommended);

/// [markdown]'s blocks, each with the lines it spans, from [start] up to
/// [end]; a check's refusal names its one [answer].
List<({DecisionBlock block, int start, int end})> _parsed(
  String markdown,
  DecisionKind kind, {
  String answer = 'Done',
}) {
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
  final options =
      <({String id, String title, bool rec, List<String> body, int start})>[];
  String? fence;
  for (var index = at + 1; index < lines.length; index++) {
    final line = lines[index];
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
      start: index,
    ));
  }
  switch (kind) {
    case DecisionKind.check when options.isNotEmpty:
      throw _invalid('a check has no options: its one answer is $answer');
    case DecisionKind.one || DecisionKind.several when options.isEmpty:
      throw _invalid(
        'a decision needs its options, "## '
        '${kind == DecisionKind.several ? '1' : 'A'}. <title>" and on; '
        'one with none is a check (--check)',
      );
    default:
  }
  for (final (index, option) in options.indexed) {
    final expected = optionId(kind, index);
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
  final contextEnd = options.firstOrNull?.start ?? lines.length;
  return [
    (
      block: DecisionBlock(id: 'q', text: question, recommended: false),
      start: at,
      end: at + 1,
    ),
    (
      block: DecisionBlock(
        id: 'ctx',
        text: _trimmedLines(context).join('\n'),
        recommended: false,
      ),
      start: at + 1,
      end: contextEnd,
    ),
    for (final (index, option) in options.indexed)
      (
        block: DecisionBlock(
          id: option.id,
          title: option.title,
          text: _trimmedLines(option.body).join('\n'),
          recommended: option.rec,
        ),
        start: option.start,
        end: index + 1 < options.length
            ? options[index + 1].start
            : lines.length,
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

/// [lines] without the blank lines at either end.
List<String> _trimmedLines(List<String> lines) {
  var start = 0;
  var end = lines.length;
  while (start < end && lines[start].trim().isEmpty) {
    start++;
  }
  while (end > start && lines[end - 1].trim().isEmpty) {
    end--;
  }
  return lines.sublist(start, end);
}

AgentException _invalid(String message) =>
    AgentException(kind: AgentErrorKind.invalid, message: message);
