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

/// What its session runs on from [at], its [pick]th, as the server tells it
/// at its rest: [model] by its id in Grok's list, at [effort].
String grokPicked(
  String session,
  int pick,
  DateTime at, {
  required String model,
  required String effort,
}) => jsonEncode({
  'grok': 'runs_on',
  'id': 'grok:$session:runs_on:$pick',
  'model': model,
  'effort': effort,
  'at': at.toUtc().toIso8601String(),
});

/// Its context, [tokens] at [at], as the server tells it at its rest.
String grokContext(String session, int tokens, DateTime at) => jsonEncode({
  'grok': 'context',
  'id': 'grok:$session:context:$tokens',
  'at': at.toUtc().toIso8601String(),
  'tokens': tokens,
});

/// Its call of [tool] with [args], at [at], as its store writes a call
/// once it ended.
String grokCall(
  String session,
  int item,
  String tool,
  Map<String, Object?> args,
  DateTime at, {
  List<String> wakes = const [],
}) => jsonEncode({
  'type': 'toolCall',
  'id': '$session:$item',
  'at': at.toUtc().toIso8601String(),
  'tool': tool,
  'args': args,
  if (wakes.isNotEmpty) 'wakes': wakes,
});

/// Its await of task [task], at [at], that saw it end, a loop's command,
/// as its reader marks it: that loop's stop (S541; `stopsLoop`).
String grokLoopStop(String session, int item, String task, DateTime at) =>
    jsonEncode({
      'type': 'toolCall',
      'id': '$session:$item',
      'at': at.toUtc().toIso8601String(),
      'tool': 'awaitToolCall',
      'args': {'taskId': task, 'blockUntilMs': 5000},
      'ends': [task],
      'stopsLoop': true,
    });

/// Its loop's command, the loop skill's (S530), at [at], left running in
/// the background as task [task] and watched for its pattern, its echo
/// carrying [prompt], Grok's own words for the loop: every [every] seconds,
/// or one wake [every] seconds on where [wake], a loop at its own pace.
String grokLoopCall(
  String session,
  int item,
  String task,
  DateTime at, {
  required String prompt,
  required int every,
  required bool wake,
}) {
  final mark = wake ? 'AGENT_LOOP_WAKE_loop' : 'AGENT_LOOP_TICK_loop';
  final echo = "echo '$mark ${jsonEncode({'prompt': prompt})}'";
  return jsonEncode({
    'type': 'toolCall',
    'id': '$session:$item',
    'at': at.toUtc().toIso8601String(),
    'tool': 'shellToolCall',
    'args': {
      'command': wake
          ? 'sleep $every\n$echo'
          : 'while true; do\n  sleep $every\n  $echo\ndone',
      'outputNotification': {'pattern': '^$mark'},
    },
    'background': task,
  });
}

/// Its loop's firing at [at], a match of the output of the call whose
/// line is [session]'s [call], as its reader marks it, with the loop's
/// words its command echoes, [prompt] (S531).
String grokLoopFired(
  String session,
  int item,
  int call,
  String prompt,
  DateTime at,
) => jsonEncode({
  'type': 'notice',
  'id': '$session:$item',
  'at': at.toUtc().toIso8601String(),
  'call': '$session:$call',
  'event': true,
  'loop': true,
  'prompt': prompt,
});
