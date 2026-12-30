import 'dart:convert';

/// Antigravity's steps as agy 1.6.4 wrote them in S732's probe, their times
/// to the second, its tasks' logs in a made-up home.

String _step(
  int index,
  String source,
  String type,
  DateTime at, {
  String status = 'DONE',
  Map<String, Object?> also = const {},
}) => jsonEncode({
  'step_index': index,
  'source': source,
  'type': type,
  'status': status,
  'created_at': '${at.toUtc().toIso8601String().split('.').first}Z',
  ...also,
});

/// Step [index]: the model runs [command] with its shell's tool.
String antigravityRuns(int index, String command, DateTime at) => _step(
  index,
  'MODEL',
  'PLANNER_RESPONSE',
  at,
  also: {
    'model': 'gemini-4-hydrogen-low',
    'tool_calls': [
      {
        'name': 'run_command',
        'args': {
          'CommandLine': command,
          'WaitMsBeforeAsync': 5000,
          'toolSummary': 'Sleep and echo',
        },
      },
    ],
  },
);

/// Step [index]: the model answers [words], and its turn ends.
String antigravityReply(int index, String words, DateTime at) => _step(
  index,
  'MODEL',
  'PLANNER_RESPONSE',
  at,
  also: {'model': 'gemini-4-hydrogen-low', 'content': words},
);

/// Step [index]: the model's step cut short, by your Esc or its terminal's
/// end, [words] written by then, null as it thought.
String antigravityCutStep(int index, DateTime at, {required String? words}) =>
    _step(
      index,
      'MODEL',
      'PLANNER_RESPONSE',
      at,
      status: 'CANCELED',
      also: {
        'model': 'gemini-4-hydrogen-low',
        'content': ?words,
        'thinking': 'Weighing the ask.',
      },
    );

/// Step [index]: the result of a command that ran to its end.
String antigravityResult(
  int index,
  DateTime at, {
  String printed = 'tide',
}) => _step(
  index,
  'MODEL',
  'GENERIC',
  at,
  also: {
    'content': 'Command exited with code 0.\n\nCommand output:\n$printed',
  },
);

/// Step [index]: the result of a command cut short.
String antigravityCutResult(int index, DateTime at) => _step(
  index,
  'MODEL',
  'GENERIC',
  at,
  status: 'CANCELED',
  also: {'content': 'Step was canceled'},
);

/// Step [index]: the result of [command], still running once its call's wait
/// was over, as task [task].
String antigravityGoesOn(
  int index,
  String command,
  DateTime at, {
  required String task,
}) => _step(
  index,
  'MODEL',
  'GENERIC',
  at,
  status: 'RUNNING',
  also: {
    'content':
        'Created At: 2026-12-26T02:38:06-03:00\n'
        'Tool is running as a background task with task id: $task\n'
        'Task Description: $command\n'
        'Task logs are available at: file:///home/you/.gemini/$task.log\n'
        'YOU MUST TAKE ONE OF THE FOLLOWING TWO ACTIONS: A) either proceed '
        'to other relevant work (if any) or, B) simply update the user with '
        'a short message (that you have launched the command and will wait '
        'for it to finish) and end the turn.\n DO NOTHING ELSE.',
  },
);

/// Step [index]: agy tells its model that task [task] [ended], "finished" or
/// "was canceled".
String antigravityTaskTold(
  int index,
  DateTime at, {
  required String task,
  required String ended,
}) => _systemStep(
  index,
  at,
  '[Message] timestamp=2026-12-26T05:38:47Z sender=$task '
  'priority=MESSAGE_PRIORITY_HIGH content=Task id "$task" $ended with '
  'result:\nDuration: 25s\nCommand exited with code 0.',
);

/// Step [index]: agy tells its model, its session back, that every task was
/// stopped.
String antigravityAllStopped(int index, DateTime at) => _systemStep(
  index,
  at,
  '[Message] timestamp=2026-12-26T05:38:20Z sender=system '
  'priority=MESSAGE_PRIORITY_LOW content=[Notice] All your subagents and '
  'background tasks have been stopped due to server restart.',
);

String _systemStep(int index, DateTime at, String message) => _step(
  index,
  'SYSTEM',
  'SYSTEM_MESSAGE',
  at,
  also: {
    'content':
        'The following is a <SYSTEM_MESSAGE> not actually sent by the user. '
        'It is provided by the system as important information to pay '
        'attention to.\n\n<SYSTEM_MESSAGE>\n$message\n</SYSTEM_MESSAGE>',
  },
);
