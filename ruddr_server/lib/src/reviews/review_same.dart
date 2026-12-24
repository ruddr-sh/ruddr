import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ruddr_client/word_edits.dart';

import '../generated/protocol.dart';
import '../languages/languages.dart';
import 'review_diff.dart' show DiffLine;

// The same change in several places (S201; review.md, Round 4: "The same change
// in several places counts as one"), at the token level of the review's first
// design, the one for any language: each edit of a change ([wordEditsOf]) is
// keyed `language|tokens|from→to`, as the review's first design keys an edit of
// a language it has no grammar for (`analyze.js`'s edits), and changes whose
// edits are the same edits are one. Punctuation alone is never a same change. A
// language's own depth, by its syntax tree, waits for the contract each
// language plugs into.

/// What each change of [files], a part of a review, changes, by its id, as
/// same changes are told ([withSameOf]; S605): its key's hash, a change
/// with no key ([sameChangeKeyOf]) none. Read once as the part is read, so
/// a review read again in part tells its same changes over all its parts
/// with no part's lines read again.
Map<String, String> sameChangesIn(List<ReviewFile> files) => {
  for (final file in files)
    for (final change in file.changes)
      if (sameChangeKeyOf(file.path, change.lines) case final key?)
        change.id: _hashOf(key),
};

/// [files], a review's, with each change that makes the same change as
/// another of the review's keyed by it ([ReviewChange.same]), as [parts],
/// what each of its parts' changes change ([sameChangesIn]), tell them:
/// those whose edits are the same, wherever they are, the others' keys
/// none.
List<ReviewFile> withSameOf(
  List<ReviewFile> files,
  List<Map<String, String>> parts,
) {
  // A change's id carries its part's key ([changeIdsOf]): no two parts
  // share one.
  final keyOf = {for (final part in parts) ...part};
  final count = <String, int>{};
  for (final key in keyOf.values) {
    count[key] = (count[key] ?? 0) + 1;
  }
  String? sameOf(ReviewChange change) => switch (keyOf[change.id]) {
    final key? when count[key]! > 1 => key,
    _ => null,
  };

  return [
    for (final file in files)
      file.copyWith(
        changes: [
          for (final change in file.changes)
            change.copyWith(same: sameOf(change)),
        ],
      ),
  ];
}

/// What the change of [lines], of the file at [path], changes, as a same
/// change is keyed: each of its edits' keys, `language|tokens|from→to`, as
/// many times as it makes it, wherever along it, so that a change making
/// an edit twice is never one making it once. An edit's `from` and `to`
/// are the words it removes and adds as written ([_textOf]); its language
/// the file's ([sameChangeLanguageOf]). Null for a change with no edit, as
/// one of no lines, and for one whose edits are punctuation alone, none of
/// their words holding a letter, a digit or `_`.
String? sameChangeKeyOf(String path, List<ReviewLine> lines) => _keyOf(path, [
  for (final line in lines) (kind: line.kind, text: line.text),
]);

/// What the change of [lines], a hunk's of the file at [path] as a diff
/// reads them, changes, as [sameChangeKeyOf] keys it, hashed as same
/// changes are told ([sameChangesIn]): what a review's list reads of a
/// change as its lines are read, before they go (S606). Null as
/// [sameChangeKeyOf] is.
String? sameChangeOfDiff(String path, List<DiffLine> lines) =>
    switch (_keyOf(path, [
      for (final line in lines) (kind: line.kind, text: line.text),
    ])) {
      final key? => _hashOf(key),
      null => null,
    };

/// [sameChangeKeyOf]'s key of [lines], each a line's kind and its text.
String? _keyOf(
  String path,
  List<({ReviewLineKind kind, String text})> lines,
) {
  final texts = [for (final line in lines) line.text];
  final edits = wordEditsOf([
    for (final line in lines)
      (
        side: switch (line.kind) {
          ReviewLineKind.removed => EditSide.removed,
          ReviewLineKind.added => EditSide.added,
          _ => null,
        },
        text: line.text,
      ),
  ]);
  bool wordy(EditWord word) =>
      _wordy.hasMatch(texts[word.line].substring(word.start, word.end));
  if (!edits.any((edit) => [...edit.removed, ...edit.added].any(wordy))) {
    return null;
  }
  final language = sameChangeLanguageOf(path);
  final keys = [
    for (final edit in edits)
      '$language|tokens|${_textOf(texts, edit.removed)}→'
          '${_textOf(texts, edit.added)}',
  ]..sort();
  return keys.join('\n');
}

/// The language of the file at [path], as a same change's key names it:
/// as the review's first design names it, by its ending (`core.js`'s `langOf`):
/// `dart`, `yaml`, `md`, `sql` or `json`; else as Ruddr's languages name it
/// ([Languages.usual]), as `typescript`; else its ending, as `txt`; else
/// `text`, for a name with none.
String sameChangeLanguageOf(String path) {
  final name = path.substring(path.lastIndexOf('/') + 1).toLowerCase();
  final ending = name.lastIndexOf('.') > 0
      ? name.substring(name.lastIndexOf('.') + 1)
      : null;
  return switch (ending) {
    'dart' => 'dart',
    'yaml' || 'yml' || 'spy' => 'yaml',
    'md' || 'markdown' || 'mdown' => 'md',
    'sql' => 'sql',
    'json' => 'json',
    _ => Languages.usual.of(path)?.id ?? ending ?? 'text',
  };
}

/// A letter, a digit or `_`: what a word of an edit holds that punctuation
/// doesn't.
final _wordy = RegExp(r'\w');

/// [words] as written on their lines, [texts]: on each line, from the first of
/// them to the last, taken out to whole words, up to the spaces around them, as
/// the review's first design reads them (`analyze.js`'s `runText`); each line's
/// after the last's, a space between them.
String _textOf(List<String> texts, List<EditWord> words) {
  final byLine = <int, List<EditWord>>{};
  for (final word in words) {
    (byLine[word.line] ??= []).add(word);
  }
  return [
    for (final MapEntry(key: line, value: on) in byLine.entries)
      _wholeWords(texts[line], on.first.start, on.last.end),
  ].join(' ');
}

/// [text] from [start] to [end], taken out on each side to the space
/// around it, or its end.
String _wholeWords(String text, int start, int end) {
  var from = start;
  var to = end;
  while (from > 0 && !_space.hasMatch(text[from - 1])) {
    from--;
  }
  while (to < text.length && !_space.hasMatch(text[to])) {
    to++;
  }
  return text.substring(from, to);
}

final _space = RegExp(r'\s');

/// [key], as short as the wire carries it.
String _hashOf(String key) =>
    sha256.convert(utf8.encode(key)).toString().substring(0, 20);
