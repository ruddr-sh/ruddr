import 'dart:convert';
import 'dart:math';

import '../generated/protocol.dart';
import 'decision_markdown.dart';

/// A decision one of Claude's AskUserQuestion questions opens (S66;
/// quiet.md, Nothing in the state calls you): its topic, its kind and its
/// version 1's Markdown.
typedef AskedDecision = ({String topic, DecisionKind kind, String markdown});

/// The decisions Claude's AskUserQuestion call opens, one per question of
/// [input], the hook's input whole, as its PreToolUse hook gets it, as
/// JSON (S268): its `tool_name` AskUserQuestion's, and its `tool_input`
/// `{questions: [{question, header, options: [{label, description,
/// preview}], multiSelect}]}`; or that call's input alone, as the hook sent
/// it before. Each is its question as its `#` line, then
/// each option as `## A. <label>` and on, or `## 1. <label>` and on, any
/// of which can be chosen, for a multiSelect question, with its
/// description under it and its preview, when it has one, as a code block
/// after that; its topic is the question's header as a topic
/// ([askedTopic]). A label Claude ends with "(Recommended)", as its tool
/// has it name its pick, is the decision's recommendation: its heading
/// ends with `{rec}` in place of those words.
///
/// Throws [AgentException] `invalid` for an [input] that isn't such a
/// call's input or asks no question, and as [decisionBlocks] does for
/// Markdown it refuses.
List<AskedDecision> askedDecisions(String input) {
  final Object? call;
  try {
    call = jsonDecode(input);
  } on FormatException {
    throw _invalid(_notACall);
  }
  return switch (call) {
    {
      'tool_name': 'AskUserQuestion',
      'tool_input': {'questions': final List<Object?> questions},
    }
        when questions.isNotEmpty =>
      [for (final question in questions) _decisionOf(question)],
    {'questions': final List<Object?> questions} when questions.isNotEmpty => [
      for (final question in questions) _decisionOf(question),
    ],
    _ => throw _invalid(_notACall),
  };
}

/// [header], a question's chip in Claude's dialog, as a topic: lowercase,
/// a Latin letter's accent folded to the letter ("Ação" is `acao`), each
/// run of what is still no letter or digit a `-`, none at either end;
/// `asks` for a header with no letter or digit, or none.
String askedTopic(String? header) {
  final topic =
      [
            for (final unit in (header ?? '').toLowerCase().split(''))
              _folded[unit] ?? unit,
          ]
          .join()
          // A combining accent, as a decomposed "ã" carries it, goes too.
          .replaceAll(RegExp('[̀-ͯ]'), '')
          .replaceAll(RegExp('[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
  return topic.isEmpty ? 'asks' : topic;
}

/// The Latin letters with accents, and the ligatures, lowercase, by what
/// a topic writes for them.
const _folds = {
  'a': 'àáâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđð',
  'e': 'èéêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'ìíîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľŀł',
  'n': 'ñńņňŉ',
  'o': 'òóôõöøōŏő',
  'r': 'ŕŗř',
  's': 'śŝşšș',
  't': 'ţťŧț',
  'u': 'ùúûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
  'ae': 'æ',
  'oe': 'œ',
  'ss': 'ß',
  'th': 'þ',
};

/// [_folds] by the letter folded.
final _folded = {
  for (final MapEntry(key: to, value: letters) in _folds.entries)
    for (final letter in letters.split('')) letter: to,
};

/// What Claude's AskUserQuestion hook tells its agent as it denies the
/// call, once its questions opened as the decisions [ids], as `shell/p8`:
/// that you answer in Ruddr, which decisions, where their answers come,
/// and that it asks nothing again.
String askedReason(List<String> ids) {
  if (ids.length == 1) {
    return 'The owner answers in Ruddr: your question is the decision '
        '${ids.single}, waiting in Needs you. Its answer comes typed into '
        'your chat, a line of a `<ruddr-watch>` message. $_askNothing';
  }
  final named = '${ids.take(ids.length - 1).join(', ')} and ${ids.last}';
  return 'The owner answers in Ruddr: your questions are the decisions '
      '$named, waiting in Needs you. Their answers come typed into your '
      'chat, as lines of a `<ruddr-watch>` message. $_askNothing';
}

const _askNothing =
    'Ask nothing again, neither in prose nor with AskUserQuestion.';

const _notACall =
    'no question to ask: the input is an AskUserQuestion call\'s, '
    '{"questions": [{"question", "header", "options", "multiSelect"}]}';

/// The decision [question] opens ([askedDecisions]).
AskedDecision _decisionOf(Object? question) {
  if (question case {
    'question': final String text,
    'options': final List<Object?> options,
  } when text.trim().isNotEmpty) {
    final kind = question['multiSelect'] == true
        ? DecisionKind.several
        : DecisionKind.one;
    final lines = ['# ${_oneLine(text)}'];
    for (final (index, option) in options.indexed) {
      if (option case {'label': final String label}) {
        final (:title, :recommended) = _pickOf(_oneLine(label));
        lines.add(
          '## ${optionId(kind, index)}. $title${recommended ? ' {rec}' : ''}',
        );
        if (option['description'] case final String description
            when description.trim().isNotEmpty) {
          lines.add(description.trim());
        }
        if (option['preview'] case final String preview
            when preview.trim().isNotEmpty) {
          final fence = _fenceFor(preview);
          lines.addAll([
            '',
            fence,
            preview.replaceFirst(RegExp(r'\s+$'), ''),
            fence,
          ]);
        }
      } else {
        throw _invalid('an option of "${_oneLine(text)}" has no label');
      }
    }
    final markdown = lines.join('\n');
    decisionBlocks(markdown, kind);
    return (
      topic: askedTopic(switch (question['header']) {
        final String header => header,
        _ => null,
      }),
      kind: kind,
      markdown: markdown,
    );
  }
  throw _invalid('a question with no text or no options: $_notACall');
}

/// [label]'s title, and whether Claude named it its pick: a label that
/// ends with "(Recommended)", in any case, after a title.
({String title, bool recommended}) _pickOf(String label) {
  final title = RegExp(
    r'^(.*\S)\s*\(recommended\)$',
    caseSensitive: false,
  ).firstMatch(label)?.group(1);
  return title == null
      ? (title: label, recommended: false)
      : (title: title, recommended: true);
}

/// [text] on one line, each run of white space one space.
String _oneLine(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

/// A fence for [code]: backticks, one more than its longest run of them,
/// and at least three, so no line of it closes the block.
String _fenceFor(String code) {
  final longest = RegExp(
    '`+',
  ).allMatches(code).fold(0, (most, run) => max(most, run.end - run.start));
  return '`' * max(3, longest + 1);
}

AgentException _invalid(String message) =>
    AgentException(kind: AgentErrorKind.invalid, message: message);
