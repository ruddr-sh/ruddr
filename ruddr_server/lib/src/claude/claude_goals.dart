import '../cron.dart';
import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/goal_book.dart';

// Claude's goal and its loop, as its transcript writes them (S531; L182,
// L461): a goal's `goal_status` lines; a loop's `/loop` command line, its
// CronCreate or ScheduleWakeup and their results, each
// `scheduled_task_fire`, and the CronDelete or stop that ends it.

/// What a `goal_status` attachment of Claude's, [status], tells (L182):
/// set, a sentinel `met: false` naming its condition; checked and not
/// met, `met: false` with Claude's reason; met, with its iterations, time
/// and tokens; cleared, a sentinel `met: true`.
typedef ClaudeGoalStatus = ({
  String condition,
  bool met,
  bool sentinel,
  String? reason,
  int? iterations,
  int? durationMs,
  int? tokens,
});

/// [attachment] as a `goal_status`, or null for any other.
ClaudeGoalStatus? claudeGoalStatusOf(Object? attachment) {
  if (attachment is! Map || attachment['type'] != 'goal_status') return null;
  final condition = stringOf(attachment['condition']);
  if (condition == null) return null;
  int? count(String field) => switch (attachment[field]) {
    final int value when value >= 0 => value,
    _ => null,
  };
  return (
    condition: condition,
    met: attachment['met'] == true,
    sentinel: attachment['sentinel'] == true,
    reason: stringOf(attachment['reason']),
    iterations: count('iterations'),
    durationMs: count('durationMs'),
    tokens: count('tokens'),
  );
}

/// The line a `goal_status` [status] draws in its chat's thread (S531;
/// goals.md, The thread tells each step), by its line's [id], written
/// [at]: your goal, as your message, its condition its words, which went
/// in and starts its turn (S529, D1), and proves the `/goal` typed (D2);
/// the check not met, with its reason; met, with its checks, time and
/// tokens; your clear, which proves `/goal clear` typed. A check that
/// failed, which Claude's code names but L182 never saw, draws nothing.
TranscriptEntry claudeGoalEntry(
  ClaudeGoalStatus status, {
  required String id,
  required DateTime at,
}) {
  ChatItem line(String? words, GoalLine goalLine) =>
      goalNotice(id: id, at: at, line: goalLine, words: words);
  final (:condition, :met, :sentinel, :reason) = (
    condition: status.condition,
    met: status.met,
    sentinel: status.sentinel,
    reason: status.reason,
  );
  if (sentinel && !met) {
    final words = _withImageMarks(condition);
    return ItemEntry(
      chatItem(
        id: id,
        kind: ChatItemKind.userText,
        at: at,
        text: words,
      ).copyWith(
        goalLine: GoalLine(
          step: GoalStep.started,
          loop: false,
          typedAs: '/goal $words',
        ),
      ),
      typedIn: true,
    );
  }
  if (sentinel) {
    return ItemEntry(
      line(
        null,
        GoalLine(
          step: GoalStep.cleared,
          loop: false,
          by: GoalActor.you,
          typedAs: goalClearCommand,
        ),
      ),
    );
  }
  if (met) {
    return ItemEntry(
      line(
        null,
        GoalLine(
          step: GoalStep.met,
          loop: false,
          checks: status.iterations,
          durationMs: status.durationMs,
          tokens: status.tokens,
        ),
      ),
    );
  }
  if (reason == null) return const Skipped();
  return ItemEntry(
    line(reason, GoalLine(step: GoalStep.notMet, loop: false, reason: reason)),
  );
}

/// What a `/loop` command's user line, [content], holds (L461): its
/// arguments, its `command-args` tag's, on a line of a command's tags,
/// whose `command-name` is `/loop`, its tags in any order (L473: Claude
/// 2.1.353 writes its `command-message` first); null for any other line.
String? claudeLoopArgsOf(String content) {
  if (!content.trimLeft().startsWith('<command-') ||
      !_loopCommand.hasMatch(content)) {
    return null;
  }
  return _commandArgs.firstMatch(content)?[1] ?? '';
}

/// The command a line of a command's tags, [content], holds, as it was
/// typed: `/greet Ada`, its name, then its arguments where it has any, its
/// tags in any order (S740). Null for any other line.
String? claudeCommandIn(String content) {
  if (!content.trimLeft().startsWith('<command-')) return null;
  final name = _commandName.firstMatch(content)?[1]?.trim() ?? '';
  if (name.isEmpty) return null;
  final args = _commandArgs.firstMatch(content)?[1]?.trim() ?? '';
  return args.isEmpty ? name : '$name $args';
}

/// The command [claudeCommandIn] reads in [content] without the placeholders of
/// its images, which Claude puts ahead of its arguments, and how many it has
/// (S790): `/harbor [Image #1] Look at it` as `/harbor Look at it` and 1. Null
/// for any other line.
({String words, int images})? claudeCommandTyped(String content) {
  final command = claudeCommandIn(content);
  if (command == null) return null;
  final name = command.split(RegExp(r'\s')).first;
  final args = _withoutImages(command.substring(name.length).trimLeft());
  return (
    words: args.words.isEmpty ? name : '$name ${args.words}',
    images: args.images,
  );
}

/// [args], a command's, without the placeholders of its images ahead of them,
/// and how many those are.
({String words, int images}) _withoutImages(String args) {
  final marks = leadingImagePlaceholders.matchAsPrefix(args);
  return marks == null
      ? (words: args, images: 0)
      : (
          words: args.substring(marks.end),
          images: imagePlaceholdersIn(marks[0]!),
        );
}

/// [args], a command's, as your message shows them: each image Claude attached
/// that no line of it names `[image]`, after its words.
String _withImageMarks(String args) {
  final (:words, :images) = _withoutImages(args);
  return withImageMarks(words, images);
}

/// Whether [json], a line of a command's tags, is one of yours that the agent
/// takes on in its turn, a skill's or a command file's, as Claude marks each
/// message of yours, never a command it runs itself, as `/compact` (2.1.358,
/// S740's probe).
bool isTakenOn(Map<String, Object?> json) => switch (json['origin']) {
  {'kind': 'human'} => true,
  _ => false,
};

final _commandName = RegExp(r'<command-name>([^<]*)</command-name>');
final _loopCommand = RegExp(r'<command-name>/loop</command-name>');
final _commandArgs = RegExp(r'<command-args>([\s\S]*?)</command-args>');

/// Your loop, as its `/loop` command's line [id] draws it, written [at],
/// its arguments [args] (S531): your message, its words without the
/// interval they lead with, which marks its kind and interval for its time
/// line; it went in, and starts its turn, the agent setting the loop and
/// running its prompt in it (L461); and it proves the `/loop` typed.
ItemEntry claudeLoopEntry(
  String args, {
  required String id,
  required DateTime at,
}) {
  final words = _withImageMarks(args.trim());
  final (:prompt, :everySeconds) = loopWordsOf(words);
  return ItemEntry(
    chatItem(
      id: id,
      kind: ChatItemKind.userText,
      at: at,
      text: prompt,
    ).copyWith(
      goalLine: GoalLine(
        step: GoalStep.started,
        loop: true,
        everySeconds: everySeconds,
        typedAs: '/loop $words',
      ),
    ),
    typedIn: true,
  );
}

/// A loop's firing, Claude's `scheduled_task_fire` [json] by its line's
/// [id], written [at] (L461): its line, opening the turn it starts (S529,
/// D1), with the loop's words, its `prompt`, else the line's own,
/// "Running scheduled task (Dec 19 8:54am)".
TranscriptEntry claudeFiredEntry(
  Map<String, Object?> json, {
  required String id,
  required DateTime at,
}) {
  final words = switch (stringOf(json['prompt'])) {
    final prompt? when prompt.trim().isNotEmpty => loopPromptOf(prompt),
    _ => withoutAnsi(stringOf(json['content']) ?? ''),
  };
  return ItemEntry(
    goalNotice(
      id: id,
      at: at,
      line: GoalLine(step: GoalStep.fired, loop: true),
      words: words,
    ),
    startsTurn: true,
  );
}

/// The line of a stop of a loop's, its agent's [call] of CronDelete, or
/// its ScheduleWakeup that stops it (L461), drawn in that call's place, by
/// its id (S531): the loop's one stop line, by its agent, or by you where
/// it's in the turn a Stop of yours opened (SendOnce.withSendId). It names
/// no call: a notice that does is a job's end (ChatItem.toolCallId), and
/// its result ends none running.
ChatItem claudeStopLine(ChatItem call) => goalNotice(
  id: call.id,
  at: call.at,
  messageId: call.messageId,
  line: GoalLine(step: GoalStep.stopped, loop: true, by: GoalActor.agent),
);

/// Whether a tool [block] of Claude's stops a loop: CronDelete, or a
/// ScheduleWakeup with `stop` (L461).
bool claudeStopsLoop(Map<dynamic, dynamic> block) =>
    switch ((block['name'], block['input'])) {
      ('CronDelete', _) => true,
      ('ScheduleWakeup', {'stop': true}) => true,
      _ => false,
    };

/// What a line of Claude's transcript tells of its goal or its loop
/// (S531; GoalBook): its `goal_status` lines; its turns' starts, a message
/// that went in, a firing, and their ends, the turn's end and your
/// interrupt; its CronCreate, ScheduleWakeup and CronDelete calls and
/// their results; each `scheduled_task_fire`; and the loops a `/clear`
/// carried, `session_cron_carry`'s `otherArmed`.
List<GoalFact> claudeGoalFacts(String line) {
  if (!_needles.any(line.contains)) return const [];
  // A call's output, but a loop's call's: CronCreate's and
  // ScheduleWakeup's results name when they fire.
  if (line.contains('"tool_result"') &&
      !line.contains('"humanSchedule"') &&
      !line.contains('"scheduledFor"')) {
    return const [];
  }
  final json = jsonObject(line);
  if (json == null || json['isSidechain'] == true) return const [];
  final at = entryTime(json['timestamp']);
  return switch (json['type']) {
    'attachment' => _attachmentFacts(json['attachment'], at),
    'system' => switch (json['subtype']) {
      'turn_duration' => [TurnEnds(at)],
      'scheduled_task_fire' => [
        TurnBegins(at),
        LoopFired(
          at,
          task: stringOf(json['taskId']),
          selfPaced: json['taskKind'] == 'loop',
        ),
      ],
      _ => const [],
    },
    'assistant' => _callFacts(json['message'], at),
    'user' => _userFacts(json, at),
    _ => const [],
  };
}

const _needles = [
  'goal_status',
  'session_cron_carry',
  'turn_duration',
  'scheduled_task_fire',
  '"CronCreate"',
  '"ScheduleWakeup"',
  '"CronDelete"',
  '"type":"user"',
];

List<GoalFact> _attachmentFacts(Object? attachment, DateTime at) {
  if (claudeGoalStatusOf(attachment) case final status?) {
    return [
      if (status.sentinel && !status.met)
        GoalSet(
          at,
          objective: _withoutImages(status.condition).words,
          state: ChatGoalState.unchecked,
        )
      else if (status.sentinel)
        GoalCleared(at)
      else if (status.met)
        GoalMet(at)
      else
        GoalChecked(at, reason: status.reason),
    ];
  }
  if (attachment is Map && attachment['type'] == 'session_cron_carry') {
    return [
      for (final task in attachment['otherArmed'] as List? ?? const [])
        if (task case {
          'id': final String id,
          'cron': final String cron,
          'prompt': final String prompt,
          'recurring': true,
        })
          LoopSet(
            at,
            task: id,
            prompt: prompt,
            cron: cron,
            everySeconds: everySecondsOfCron(cron),
            // Its next firing the book reads from its cron, in the
            // machine's zone (GoalBook.offsetAt).
          ),
    ];
  }
  return const [];
}

List<GoalFact> _callFacts(Object? message, DateTime at) {
  if (message is! Map) return const [];
  final content = message['content'];
  if (content is! List) return const [];
  return [
    for (final block in content.whereType<Map>())
      if (block['type'] == 'tool_use')
        if (stringOf(block['id']) case final call?)
          ?switch ((block['name'], block['input'])) {
            ('CronCreate', final Map input) => LoopAsked(
              at,
              call: call,
              prompt: stringOf(input['prompt']),
              cron: stringOf(input['cron']),
              recurring: input['recurring'] != false,
            ),
            ('ScheduleWakeup', {'stop': true}) => LoopAsked(
              at,
              call: call,
              stop: true,
            ),
            ('ScheduleWakeup', final Map input) => LoopAsked(
              at,
              call: call,
              prompt: stringOf(input['prompt']),
              selfPaced: true,
            ),
            ('CronDelete', {'id': final String task}) => LoopEnded(
              at,
              tasks: [task],
            ),
            _ => null,
          },
  ];
}

List<GoalFact> _userFacts(Map<String, Object?> json, DateTime at) {
  final message = json['message'];
  final content = message is Map ? message['content'] : null;
  if (content is List) {
    final blocks = content.whereType<Map>().toList();
    final result = blocks
        .where((block) => block['type'] == 'tool_result')
        .firstOrNull;
    if (result != null) {
      final call = stringOf(result['tool_use_id']);
      final answer = json['toolUseResult'];
      if (call == null || answer is! Map) return const [];
      return [
        LoopAnswered(
          at,
          call: call,
          task: stringOf(answer['id']),
          schedule: stringOf(answer['humanSchedule']),
          nextAt: _msTime(answer['nextFireAt'] ?? answer['scheduledFor']),
          stopped: answer['stopped'] == true,
        ),
      ];
    }
    // Your interrupt ends its turn, as its line tells it.
    final text = [
      for (final block in blocks)
        if (block['type'] == 'text') '${block['text'] ?? ''}',
    ].join('\n');
    if (text.startsWith('[$interruptLine')) {
      return [TurnEnds(at)];
    }
  }
  // A message that went in begins a turn: yours, another agent's, a
  // notice; never Claude's own meta lines, its local commands, nor a
  // firing's prompt, whose firing began it.
  if (json['isMeta'] == true ||
      json['isCompactSummary'] == true ||
      json['turnOrigin'] == 'scheduled') {
    return const [];
  }
  // A local command's lines, but `/loop`'s (L461), a skill's and a command
  // file's, which the agent takes on in that turn (S740).
  if (content is String &&
      content.trimLeft().startsWith('<command-') &&
      claudeLoopArgsOf(content) == null &&
      !isTakenOn(json)) {
    return const [];
  }
  return content == null ? const [] : [TurnBegins(at)];
}

/// A time in milliseconds since the epoch, as Claude's results write
/// one, a fraction and all; null for none, or 0.
DateTime? _msTime(Object? ms) => switch (ms) {
  final num value when value > 0 => DateTime.fromMillisecondsSinceEpoch(
    value.round(),
    isUtc: true,
  ),
  _ => null,
};

/// The words Claude's `/goal` takes for itself rather than a condition, all
/// of which clear its goal (L182).
const claudeGoalWords = {'clear', 'stop', 'off', 'reset', 'none', 'cancel'};
