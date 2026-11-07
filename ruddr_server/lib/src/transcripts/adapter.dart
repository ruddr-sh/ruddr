import 'dart:convert';

import '../generated/protocol.dart';
import 'claude_adapter.dart';
import 'codex_adapter.dart';
import 'entry.dart';

/// Reads one agent's transcript lines (SPEC §9.4, §9.5). Each line is at most
/// one chat item, and the same line always gives the same entry, so pages and
/// the live tail agree on every id.
abstract interface class TranscriptAdapter {
  /// The entry for [line], a whole line without its newline. A line that is
  /// not JSON is [Skipped].
  TranscriptEntry parse(String line);

  /// What a line that queues a message, takes one from the queue, or shows
  /// the queue empty holds, at least one of: a cheap test before [parse].
  /// Empty for an agent whose transcript has no queue.
  List<String> get queueHints;
}

/// The adapter for [kind]'s transcripts.
TranscriptAdapter adapterFor(AgentKind kind) => switch (kind) {
  AgentKind.claude => const ClaudeAdapter(),
  AgentKind.codex => const CodexAdapter(),
  AgentKind.unknown => const _NoAdapter(),
};

final class _NoAdapter implements TranscriptAdapter {
  const _NoAdapter();

  @override
  TranscriptEntry parse(String line) => const Skipped();

  @override
  List<String> get queueHints => const [];
}

/// Decodes [line] as a JSON object, or null.
Map<String, Object?>? jsonObject(String line) {
  try {
    final value = jsonDecode(line);
    return value is Map<String, Object?> ? value : null;
  } on FormatException {
    return null;
  }
}

/// [value] when it is a string; a field of another type reads as absent.
String? stringOf(Object? value) => value is String ? value : null;

/// The time an entry was written, or the epoch when it has none.
DateTime entryTime(Object? timestamp) =>
    (timestamp is String ? DateTime.tryParse(timestamp)?.toUtc() : null) ??
    DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

/// A chat item with the flags the adapters rarely set.
ChatItem chatItem({
  required String id,
  required ChatItemKind kind,
  required DateTime at,
  String? messageId,
  String? text,
  bool truncated = false,
  String? toolName,
  String? toolCallId,
  String? toolSummary,
  String? artifactUrl,
  String? artifactTitle,
  bool running = false,
  bool queued = false,
}) => ChatItem(
  id: id,
  kind: kind,
  messageId: messageId,
  text: text,
  truncated: truncated,
  toolName: toolName,
  toolCallId: toolCallId,
  toolSummary: toolSummary,
  artifactUrl: artifactUrl,
  artifactTitle: artifactTitle,
  running: running,
  queued: queued,
  at: at,
);

/// The most of a tool's text a chat item carries, in UTF-8 bytes.
const toolTextLimit = 4096;

/// A tool's text cut to [toolTextLimit] bytes at a character's edge, and
/// whether it was cut.
({String text, bool truncated}) toolText(String text) {
  // A UTF-16 unit is at most three bytes of UTF-8.
  if (text.length * 3 <= toolTextLimit) return (text: text, truncated: false);
  final bytes = utf8.encode(text);
  if (bytes.length <= toolTextLimit) return (text: text, truncated: false);
  var end = toolTextLimit;
  while (end > 0 && bytes[end] & 0xC0 == 0x80) {
    end--;
  }
  return (text: utf8.decode(bytes.sublist(0, end)), truncated: true);
}

/// One line of at most [max] characters: the start of [text]'s first
/// non-blank line.
String oneLine(String text, {int max = 200}) {
  final line = text
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  return line.length <= max ? line : '${line.substring(0, max - 1)}…';
}

/// [text] without its ANSI escape sequences.
String withoutAnsi(String text) =>
    text.replaceAll(RegExp(r'\x1B\[[0-9;?]*[ -/]*[@-~]'), '');
