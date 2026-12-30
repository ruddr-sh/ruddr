import '../generated/protocol.dart';
import '../word_list.dart';

/// The blocks of a decision's Markdown, as its agent sends it on standard
/// input (decisions.md, The decision's format): `q` is the `#` line, `ctx`
/// everything after it up to the first `##`, and each option is a `##`
/// heading, `## A. <title>`, or `## 1. <title>` for [DecisionKind.several],
/// with the Markdown under it. `{rec}` ending a heading marks the
/// recommendation. A check has its question and context only. A `##` line
/// inside a fenced code block is the block's text, not a heading. Lines
/// end with a line feed, or a carriage return and a line feed, as a file
/// written on Windows has them.
///
/// With [addresses], as every decision its agent writes from S181 on
/// (decisions.md, A page is published with its decision), an option's
/// heading ends with its marks in any order: `{rec}`, and `{#<state>}`,
/// the page's state it's drawn in, its address. Without, as every decision
/// stored before S181 and Claude's asks, a heading reads as it always did:
/// `{rec}` alone at its end is a mark, and the rest is its title as
/// written.
///
/// An option naming two states is refused as its Markdown is [written];
/// one a version stored keeps them in its title, with no address, so that
/// no read of what's stored fails.
///
/// Throws [AgentException] `invalid` for Markdown that isn't so: no
/// question first, a `##` heading that isn't an option, options that don't
/// run A, B, C… (or 1, 2, 3…) from the first, with [addresses] [written]
/// an option naming two states, a decision with none, or a check with
/// some, naming the check's one answer, [answer] (S86).
List<DecisionBlock> decisionBlocks(
  String markdown,
  DecisionKind kind, {
  String answer = 'Done',
  bool addresses = false,
  bool written = false,
}) => _parsed(
  markdown,
  kind,
  answer: answer,
  addresses: addresses,
  written: written,
).map((part) => part.block).toList();

/// The id the option at [index], from 0, has in a decision of [kind]: a
/// letter, A first, or with several choices a number, 1 first.
String optionId(DecisionKind kind, int index) => kind == DecisionKind.several
    ? '${index + 1}'
    : String.fromCharCode('A'.codeUnitAt(0) + index);

/// [markdown], a version of a decision of [kind], with its block [id]
/// replaced whole by [block], or with [block] appended as the next option
/// (decisions.md, Patches by block). [block] is the block's Markdown: its
/// `# ` line alone for `q`, the context's text for `ctx`, and for an option
/// its heading, `## A. <title>`, then its text, each read with
/// [addresses] or without, as its decision's are ([decisionBlocks]). The
/// rest stays as it was sent, its lines ending in line feeds.
///
/// Throws [AgentException] `invalid` for an [id] that is no block of it and
/// not its next option, a check's option, a [block] not shaped as its
/// block, with [addresses] an option's naming two states, or one that
/// would change any other block.
String patchedDecision(
  String markdown,
  DecisionKind kind,
  String id,
  String block, {
  bool addresses = false,
}) {
  markdown = _lineFed(markdown);
  block = _lineFed(block);
  final parts = _parsed(markdown, kind, addresses: addresses);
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
      _optionOf(
        given.first.substring(3).trim(),
        kind,
        addresses: addresses,
        written: true,
      );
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
    after = decisionBlocks(result, kind, addresses: addresses);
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

(String, String?, String, bool, String?) _shape(DecisionBlock block) => (
  block.id,
  block.title,
  block.text,
  block.recommended,
  block.address,
);

/// An option's heading after its letter or number, as a decision's read
/// without addresses: its title as written, and `{rec}` at its end.
final _optionHeading = RegExp(r'^(\S+?)\.(?:\s+(.*?))?\s*?(\{rec\})?$');

/// An option's heading after its letter or number, as a decision's read
/// with addresses (S181): its title, then its marks, each in braces, in any
/// order: `{rec}` for the recommendation, and `{#<state>}` for its address.
final _addressedHeading = RegExp(
  r'^(\S+?)\.(?:\s+(.*?))?((?:\s*\{(?:rec|#[^\s{}]+)\})*)$',
);

/// One of an option's marks, as [_addressedHeading] ends with them.
final _optionMark = RegExp(r'\{(rec|#[^\s{}]+)\}');

/// [markdown] with its lines ending in line feeds, a carriage return
/// before one, or alone, read as one.
String _lineFed(String markdown) => markdown.replaceAll(RegExp('\r\n?'), '\n');

/// The option [heading], a `##` line after its `## `, names: its id, its
/// title, whether it's the recommendation, and with [addresses] its address
/// ([decisionBlocks]); two addresses stay in a stored heading's title.
///
/// Throws [AgentException] `invalid` for a heading that is no option of a
/// decision of [kind], and with [addresses] for one [written] naming two
/// states.
({String id, String title, bool rec, String? address}) _optionOf(
  String heading,
  DecisionKind kind, {
  required bool addresses,
  bool written = false,
}) {
  final option = (addresses ? _addressedHeading : _optionHeading).firstMatch(
    heading,
  );
  if (option == null) {
    throw _invalid(
      '"## $heading" is no option: an option\'s heading is '
      '${kind == DecisionKind.several ? '"## 1. <title>"' : '"## A. <title>"'}',
    );
  }
  final title = (option.group(2) ?? '').trim();
  if (!addresses) {
    return (
      id: option.group(1)!,
      title: title,
      rec: option.group(3) != null,
      address: null,
    );
  }
  final marks = [
    for (final mark in _optionMark.allMatches(option.group(3)!)) mark[1]!,
  ];
  final named = [
    for (final mark in marks)
      if (mark.startsWith('#')) mark,
  ];
  if (named.length > 1 && written) {
    throw _invalid(
      'option "${option.group(1)}" names ${named.length} states, '
      '${wordList(named)}: an option names the one it\'s drawn in, '
      'as {#a-optb}',
    );
  }
  return (
    id: option.group(1)!,
    title: named.length > 1
        ? [
            if (title.isNotEmpty) title,
            for (final at in named) '{$at}',
          ].join(' ')
        : title,
    rec: marks.contains('rec'),
    address: named.length == 1 ? named.single : null,
  );
}

/// [markdown]'s blocks, each with the lines it spans, from [start] up to
/// [end], as [decisionBlocks] reads them, with [addresses] or without,
/// [written] now or stored; a check's refusal names its one [answer].
List<({DecisionBlock block, int start, int end})> _parsed(
  String markdown,
  DecisionKind kind, {
  String answer = 'Done',
  bool addresses = false,
  bool written = false,
}) {
  final lines = _lineFed(markdown).split('\n');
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
      <
        ({
          String id,
          String title,
          bool rec,
          String? address,
          List<String> body,
          int start,
        })
      >[];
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
    final option = _optionOf(
      heading,
      kind,
      addresses: addresses,
      written: written,
    );
    options.add((
      id: option.id,
      title: option.title,
      rec: option.rec,
      address: option.address,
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
          address: option.address,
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
