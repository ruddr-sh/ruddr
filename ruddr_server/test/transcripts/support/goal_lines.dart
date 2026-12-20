import 'dart:convert';

/// A goal's and a loop's lines, as each agent writes them where its kit's
/// recording keeps none of their words (S531): Claude's sanitizer left out
/// the words of the lines no adapter drew when they were recorded (L182,
/// L461). Each in the shape its probe recorded, with the words a test
/// gives it (mechanics only).

/// Claude's `goal_status` attachment [id] at [at] (L182): a sentinel sets
/// or clears its [condition], a check says whether it's [met], and why.
String claudeGoalStatus(
  String id,
  DateTime at, {
  required String condition,
  required bool met,
  bool sentinel = false,
  String? reason,
  int? iterations,
  int? durationMs,
  int? tokens,
}) => jsonEncode({
  'isSidechain': false,
  'type': 'attachment',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'attachment': {
    'type': 'goal_status',
    'met': met,
    if (sentinel) 'sentinel': true,
    'condition': condition,
    'reason': ?reason,
    'iterations': ?iterations,
    'durationMs': ?durationMs,
    'tokens': ?tokens,
  },
});

/// Claude's line of your `/loop` [args] [id] at [at] (L461): the command's
/// user line, as typed.
String claudeLoopCommand(String id, String args, DateTime at) => jsonEncode({
  'isSidechain': false,
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'role': 'user',
    'content':
        '<command-name>/loop</command-name>\n'
        '            <command-message>loop</command-message>\n'
        '            <command-args>$args</command-args>',
  },
  'origin': {'kind': 'human'},
});

/// Claude's line of your `/loop` [args] [id] at [at] as Claude 2.1.353
/// writes it (L473): the command's user line, as typed, its
/// `command-message` tag first.
String claudeLoopCommandMessageFirst(String id, String args, DateTime at) =>
    jsonEncode({
      'isSidechain': false,
      'type': 'user',
      'uuid': id,
      'timestamp': at.toUtc().toIso8601String(),
      'message': {
        'role': 'user',
        'content':
            '<command-message>loop</command-message>\n'
            '<command-name>/loop</command-name>\n'
            '<command-args>$args</command-args>',
      },
      'origin': {'kind': 'human'},
    });

/// Claude's `scheduled_task_fire` [id] at [at] of its task [taskId] (L461),
/// its own words [content], and the loop's [prompt] where given.
String claudeFire(
  String id,
  DateTime at, {
  required String taskId,
  required String content,
  String? prompt,
}) => jsonEncode({
  'isSidechain': false,
  'type': 'system',
  'subtype': 'scheduled_task_fire',
  'content': content,
  'isMeta': false,
  'timestamp': at.toUtc().toIso8601String(),
  'uuid': id,
  'taskId': taskId,
  'cron': '*/5 * * * *',
  'prompt': ?prompt,
});

/// The line of a firing's prompt [prompt], Claude's [id] at [at] (L461),
/// the turn its firing started, as a wake's `/loop` writes it again: no
/// meta line, and its own words.
String claudeFiredPrompt(String id, String prompt, DateTime at) => jsonEncode({
  'isSidechain': false,
  'type': 'user',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {'role': 'user', 'content': prompt},
  'wakeupSource': 'loop_wakeup',
  'scheduledTaskId': 'a0832b5c',
  'turnOrigin': 'scheduled',
});

/// Claude going on by itself with [prompt], [id] at [at] (L182): its queued
/// command whose origin is `auto-continuation`, as a goal replaced while it
/// works.
String claudeAutoContinuation(String id, String prompt, DateTime at) =>
    jsonEncode({
      'isSidechain': false,
      'type': 'attachment',
      'uuid': id,
      'timestamp': at.toUtc().toIso8601String(),
      'attachment': {
        'type': 'queued_command',
        'prompt': prompt,
        'delivery_id': '$id-delivery',
        'commandMode': 'prompt',
        'origin': {'kind': 'auto-continuation'},
      },
    });

/// Grok's reader's `goal` line (S531, from S530's probe): its goal as its
/// store's root holds it.
String grokGoal({
  required String objective,
  required String status,
  int idleRounds = 0,
  int? activeMs,
  int? tokens,
}) => jsonEncode({
  'type': 'goal',
  'id': 'goal',
  'goalId': 'g-1',
  'objective': objective,
  'status': status,
  'idleRounds': idleRounds,
  'activeMs': ?activeMs,
  'continuations': 0,
  'tokens': ?tokens,
});

/// Claude's `session_cron_carry` [id] at [at] (L461), as a `/clear`'s new
/// session opens with it: the cron loop [taskId] it carried, its [cron]
/// and [prompt].
String claudeCronCarry(
  String id,
  DateTime at, {
  required String taskId,
  required String cron,
  required String prompt,
}) => jsonEncode({
  'isSidechain': false,
  'type': 'attachment',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'attachment': {
    'type': 'session_cron_carry',
    'tasks': <Object>[],
    'otherArmed': [
      {
        'id': taskId,
        'cron': cron,
        'prompt': prompt,
        'createdAt': at.millisecondsSinceEpoch - 600000,
        'recurring': true,
        'maxAgeMs': 2592000000,
      },
    ],
  },
});

/// The step of Grok's goal [goalId] its mirror writes at [at] (S531;
/// GrokMirror.stepsOver): [step], `paused`, `resumed` or `met`, [by]
/// `you`, `program` or `agent`; a met's with its time active, [activeMs],
/// and its [tokens].
String grokGoalStep(
  String goalId,
  DateTime at, {
  required String step,
  required String by,
  int? activeMs,
  int? tokens,
}) => jsonEncode({
  'type': 'goalStep',
  'id': 'goal:$goalId:${at.millisecondsSinceEpoch}',
  'at': at.toUtc().toIso8601String(),
  'step': step,
  'by': by,
  'activeMs': ?activeMs,
  'tokens': ?tokens,
});

/// The mark Grok's mirror writes at [at] for the pause its process's end
/// made of its goal [goalId], active until then (S541;
/// GrokMirror.endedBefore), which draws nothing.
String grokGoalEnded(String goalId, DateTime at) => jsonEncode({
  'type': 'goalStep',
  'id': 'goal:$goalId:${at.millisecondsSinceEpoch}:end',
  'at': at.toUtc().toIso8601String(),
  'step': 'pausedAtEnd',
});
