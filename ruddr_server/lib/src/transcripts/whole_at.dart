import 'dart:convert';

import '../generated/protocol.dart';
import 'entry.dart';

/// The most of an item's text, summary or result a chat's model and its
/// history send, in characters (S154): the rest is read as it opens.
const modelCutAt = 1024;

/// The kinds a chat's model sends whole, however long: your words and its
/// agent's, as their bubbles draw them, its progress notes, as its words'
/// lines draw them (L220), and a run's rest, which holds no text (A170).
const modelWholeKinds = {
  ChatItemKind.userText,
  ChatItemKind.assistantText,
  ChatItemKind.progressNote,
  ChatItemKind.runRest,
};

/// The longest of [item]'s text, summary and result, in characters: its
/// whole length when its page already cut it ([ChatItem.wholeLength]).
int longestOf(ChatItem item) => [
  item.text?.length ?? 0,
  item.toolSummary?.length ?? 0,
  item.result?.length ?? 0,
  item.wholeLength ?? 0,
].reduce((a, b) => a > b ? a : b);

/// Whether a chat's model cuts [item], given a place to read it whole.
bool modelCuts(ChatItem item) =>
    !modelWholeKinds.contains(item.kind) && longestOf(item) > modelCutAt;

/// [entry], read from the line at [offset] in the transcript [key] names,
/// with each item of it a model cuts told where it reads whole
/// ([ChatItem.wholeAt]); any other entry as it is.
TranscriptEntry withWholeAt(TranscriptEntry entry, String key, int offset) {
  if (entry is! ItemEntry) return entry;
  ChatItem placed(ChatItem item) => modelCuts(item)
      ? item.copyWith(wholeAt: wholeAtOf(key, offset, item.id))
      : item;
  final item = placed(entry.item);
  final after = [for (final each in entry.after) placed(each)];
  if (identical(item, entry.item) &&
      after.indexed.every((each) => identical(each.$2, entry.after[each.$1]))) {
    return entry;
  }
  return entry.drawing(item).followedBy(after);
}

/// Where item [id] reads whole: the line at [offset] in the transcript
/// [key] names, as a page's cursor is written, `whole`, the offset, then
/// the key and the id in base64url, in base64url.
String wholeAtOf(String key, int offset, String id) => base64Url.encode(
  utf8.encode(
    [
      'whole',
      offset,
      base64Url.encode(utf8.encode(key)),
      base64Url.encode(utf8.encode(id)),
    ].join(':'),
  ),
);

/// What [wholeAt] names ([wholeAtOf]); throws [FormatException] for one
/// this server did not write.
({String key, int offset, String id}) wholeAtParts(String wholeAt) {
  FormatException refused() =>
      FormatException('not where an item reads whole', wholeAt);
  try {
    final parts = utf8.decode(base64Url.decode(wholeAt)).split(':');
    if (parts.length != 4 || parts[0] != 'whole') throw refused();
    final offset = int.tryParse(parts[1]);
    if (offset == null || offset < 0) throw refused();
    return (
      key: utf8.decode(base64Url.decode(parts[2])),
      offset: offset,
      id: utf8.decode(base64Url.decode(parts[3])),
    );
  } on FormatException {
    throw refused();
  }
}
