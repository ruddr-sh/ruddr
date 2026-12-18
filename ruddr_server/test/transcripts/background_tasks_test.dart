import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_reads.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeAgentCall,
        claudeAgentStarted,
        claudeMonitorCall,
        claudeMonitorEvent,
        claudeMonitorStarted,
        claudeTaskNotice;
import 'support/fixtures.dart';

/// Claude's background tasks as its transcript tells them (SPEC §8.6;
/// S39's probe on Claude Code 2.1.319, S39b's on 2.1.321): a Bash call's
/// result names the task it runs in the background, and the task ends once
/// the agent takes its `<task-notification>`, at rest as a user line or
/// mid-turn as a queued command, or once the agent's TaskStop of it has its
/// result; its enqueue alone ends nothing. Read as the file grows.
void main() {
  /// The result of the Bash call that runs task [taskId] in the background.
  String started(String taskId) => jsonEncode({
    'type': 'user',
    'uuid': 'started-$taskId',
    'message': {
      'content': [
        {
          'type': 'tool_result',
          'tool_use_id': 'toolu_$taskId',
          'content': 'Command running in background with ID: $taskId.',
        },
      ],
    },
    'toolUseResult': {
      'stdout': '',
      'stderr': '',
      'interrupted': false,
      'backgroundTaskId': taskId,
    },
  });

  /// Task [taskId]'s notification, as Claude Code words it.
  String notification(String taskId) =>
      '<task-notification>\n'
      '<task-id>$taskId</task-id>\n'
      '<tool-use-id>toolu_$taskId</tool-use-id>\n'
      '<status>completed</status>\n'
      '</task-notification>';

  /// The agent taking task [taskId]'s notification at rest.
  String takenAtRest(String taskId) => jsonEncode({
    'type': 'user',
    'uuid': 'rest-$taskId',
    'origin': {'kind': 'task-notification'},
    'message': {'content': notification(taskId)},
  });

  /// The agent taking task [taskId]'s notification mid-turn.
  String takenMidTurn(String taskId) => jsonEncode({
    'type': 'attachment',
    'uuid': 'turn-$taskId',
    'attachment': {
      'type': 'queued_command',
      'prompt': notification(taskId),
      'commandMode': 'task-notification',
    },
  });

  /// Task [taskId]'s notification queued for the agent, not taken yet.
  String enqueued(String taskId) => jsonEncode({
    'type': 'queue-operation',
    'operation': 'enqueue',
    'content': notification(taskId),
  });

  /// A transcript holding [lines], in a scratch folder.
  Future<String> transcriptOf(List<String> lines) async {
    final path = '${(await scratchFolder()).path}/tasks.jsonl';
    await writeLines(path, lines);
    return path;
  }

  /// S39b's probe (fixtures/README.md): Claude ran `sleep 300` as task
  /// bmyj0p2i8 in the background, read its output, then stopped it with
  /// TaskStop, whose result is the line [stopResultOf] finds.
  List<String> probeLines() => fixtureLines('claude/task_stop.jsonl');

  /// The index of the TaskStop's result, naming bmyj0p2i8, in [lines].
  int stopResultOf(List<String> lines) => lines.indexWhere(
    (line) => line.contains('"toolUseResult":{"task_id":"bmyj0p2i8"}'),
  );

  test(
    'Given a transcript where task "b1" started, '
    'when it is read, '
    'then a task runs.',
    () async {
      final tasks = BackgroundTasks(await transcriptOf([started('b1')]));

      expect((await tasks.left()).commands, isNotEmpty);
    },
  );

  test(
    'Given a transcript where task "b1" started and its notification is only queued, '
    'when it is read, '
    'then a task runs.',
    () async {
      final tasks = BackgroundTasks(
        await transcriptOf([started('b1'), enqueued('b1')]),
      );

      expect((await tasks.left()).commands, isNotEmpty);
    },
  );

  test(
    'Given a transcript where task "b1" started and the agent took its notification mid-turn, '
    'when it is read, '
    'then no task runs.',
    () async {
      final tasks = BackgroundTasks(
        await transcriptOf([started('b1'), enqueued('b1'), takenMidTurn('b1')]),
      );

      expect((await tasks.left()).commands, isEmpty);
    },
  );

  test(
    'Given a transcript where task "b1" started and the agent took its notification at rest, '
    'when it is read, '
    'then no task runs.',
    () async {
      final tasks = BackgroundTasks(
        await transcriptOf([started('b1'), takenAtRest('b1')]),
      );

      expect((await tasks.left()).commands, isEmpty);
    },
  );

  test(
    'Given a transcript where tasks "b1" and "b2" started and the agent took b1\'s notification, '
    'when it is read, '
    'then a task runs.',
    () async {
      final tasks = BackgroundTasks(
        await transcriptOf([started('b1'), started('b2'), takenAtRest('b1')]),
      );

      expect((await tasks.left()).commands, isNotEmpty);
    },
  );

  group('Given a transcript where task "b1" started, read once,', () {
    late String path;
    late BackgroundTasks tasks;

    setUp(() async {
      path = await transcriptOf([started('b1')]);
      tasks = BackgroundTasks(path);
      await tasks.left();
    });

    test(
      'when the agent takes its notification and it is read again, '
      'then no task runs.',
      () async {
        await appendLines(path, [takenAtRest('b1')]);

        expect((await tasks.left()).commands, isEmpty);
      },
    );
  });

  group(
    'Given a transcript whose line starting task "b1" was read half written,',
    () {
      late String path;
      late BackgroundTasks tasks;
      late String line;

      setUp(() async {
        line = started('b1');
        path = await transcriptOf([]);
        await File(path).writeAsString(line.substring(0, line.length ~/ 2));
        tasks = BackgroundTasks(path);
        await tasks.left();
      });

      test(
        'when the rest of it is written and it is read again, '
        'then a task runs.',
        () async {
          await File(path).writeAsString(
            '${line.substring(line.length ~/ 2)}\n',
            mode: FileMode.append,
          );

          expect((await tasks.left()).commands, isNotEmpty);
        },
      );
    },
  );

  test(
    'Given the probe\'s transcript up to its TaskStop\'s result, where Claude started task "bmyj0p2i8" in the background, read its output and called TaskStop on it, '
    'when it is read, '
    'then a task runs.',
    () async {
      final lines = probeLines();
      final tasks = BackgroundTasks(
        await transcriptOf(lines.sublist(0, stopResultOf(lines))),
      );

      expect((await tasks.left()).commands, isNotEmpty);
    },
  );

  test(
    'Given the probe\'s transcript, where Claude started task "bmyj0p2i8" in the background, read its output, then stopped it with TaskStop, '
    'when it is read, '
    'then no task runs.',
    () async {
      final tasks = BackgroundTasks(await transcriptOf(probeLines()));

      expect((await tasks.left()).commands, isEmpty);
    },
  );

  group(
    'Given the probe\'s transcript up to its TaskStop\'s result, read once,',
    () {
      late List<String> lines;
      late String path;
      late BackgroundTasks tasks;

      setUp(() async {
        lines = probeLines();
        path = await transcriptOf(lines.sublist(0, stopResultOf(lines)));
        tasks = BackgroundTasks(path);
        await tasks.left();
      });

      test(
        'when the rest of it, the result first, is written and it is read again, '
        'then no task runs.',
        () async {
          await appendLines(path, lines.sublist(stopResultOf(lines)));

          expect((await tasks.left()).commands, isEmpty);
        },
      );
    },
  );

  group(
    'Given a transcript where a Monitor of `for i in 1 2 3; do echo tick-\$i; sleep 15; done` started task "m1" at 17:52, read once (S452),',
    () {
      final startedAt = DateTime.utc(2026, 12, 14, 17, 52, 39);
      late String path;
      late BackgroundTasks tasks;

      setUp(() async {
        path = await transcriptOf([
          claudeMonitorCall(
            'm1',
            r'for i in 1 2 3; do echo tick-$i; sleep 15; done',
            startedAt,
            description: 'probe ticks',
          ),
          claudeMonitorStarted('m1', startedAt),
        ]);
        tasks = BackgroundTasks(path);
        await tasks.left();
      });

      test(
        'when its notice of the line tick-1 is taken and it is read again, '
        'then its task runs, as its Monitor call shows it.',
        () async {
          await appendLines(path, [
            claudeMonitorEvent(
              'm1',
              'tick-1',
              startedAt.add(const Duration(seconds: 1)),
            ),
          ]);

          expect((await tasks.left()).commands, [
            (
              command: r'for i in 1 2 3; do echo tick-$i; sleep 15; done',
              code: false,
              since: startedAt,
            ),
          ]);
        },
      );

      test(
        'when its notice of its end is taken and it is read again, '
        'then no task runs.',
        () async {
          await appendLines(path, [
            claudeTaskNotice(
              'm1',
              'Monitor "probe ticks" stream ended',
              startedAt.add(const Duration(seconds: 47)),
              call: 'toolu_m1',
            ),
          ]);

          expect((await tasks.left()).commands, isEmpty);
        },
      );
    },
  );

  group(
    'Given a transcript where a background Agent "Check the parser" started task "a1" at 17:54, read once (S452),',
    () {
      final startedAt = DateTime.utc(2026, 12, 14, 17, 54, 40);
      late String path;
      late BackgroundTasks tasks;

      setUp(() async {
        path = await transcriptOf([
          claudeAgentCall('a1', 'Check the parser', startedAt),
          claudeAgentStarted('a1', startedAt),
        ]);
        tasks = BackgroundTasks(path);
        await tasks.left();
      });

      test(
        'when it is read again with nothing after it, '
        'then its task runs, as its Agent call shows it.',
        () async {
          expect((await tasks.left()).commands, [
            (command: 'Check the parser', code: false, since: startedAt),
          ]);
        },
      );

      test(
        'when its notice of its end is taken and it is read again, '
        'then no task runs.',
        () async {
          await appendLines(path, [
            claudeTaskNotice(
              'a1',
              'Agent "Check the parser" finished',
              startedAt.add(const Duration(seconds: 9)),
              call: 'toolu_a1',
            ),
          ]);

          expect((await tasks.left()).commands, isEmpty);
        },
      );
    },
  );
}
