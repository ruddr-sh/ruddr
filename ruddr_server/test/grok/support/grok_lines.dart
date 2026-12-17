import 'dart:convert';

/// The lines of a Grok chat's transcript, the one the server writes as it
/// follows its session's store (GrokMirror), as it writes them: its
/// reader's (`grok/transcript_lines.mjs`), each by an id of its step's
/// place in its session, [session], [item], and the server's own.

/// What went in, [text], at [at].
String grokUser(String session, int item, String text, DateTime at) =>
    jsonEncode({
      'type': 'userText',
      'id': '$session:$item',
      'at': at.toUtc().toIso8601String(),
      'text': text,
    });

/// Its turn's last words, [text], at [at].
String grokReply(String session, int item, String text, DateTime at) =>
    jsonEncode({
      'type': 'assistantText',
      'id': '$session:$item',
      'at': at.toUtc().toIso8601String(),
      'text': text,
    });

/// A message Grok wrote itself (S429), its background command [title]'s
/// end, at [at].
String grokNotice(String session, int item, String title, DateTime at) =>
    jsonEncode({
      'type': 'notice',
      'id': '$session:$item',
      'at': at.toUtc().toIso8601String(),
      'title': title,
      'ended': {'kind': 'shell', 'status': 'completed', 'exitCode': 0},
    });

/// Its turn [turn]'s end at [at], on [model] when it names one, as the
/// server tells it at its rest, after [sent] messages, else [turn].
String grokTurn(
  String session,
  int turn,
  DateTime at, {
  String? model,
  int? sent,
}) => jsonEncode({
  'grok': 'turn',
  'id': 'grok:$session:turn:$turn',
  'turn': turn,
  'sent': sent ?? turn,
  'at': at.toUtc().toIso8601String(),
  'model': ?model,
});

/// Its call of [tool] with [args], at [at], as its store writes a call
/// once it ended.
String grokCall(
  String session,
  int item,
  String tool,
  Map<String, Object?> args,
  DateTime at,
) => jsonEncode({
  'type': 'toolCall',
  'id': '$session:$item',
  'at': at.toUtc().toIso8601String(),
  'tool': tool,
  'args': args,
});
