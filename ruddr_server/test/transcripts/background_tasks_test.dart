import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// Claude's background tasks as its transcript tells them (SPEC §8.6;
/// S39's probe on Claude Code 2.1.319): a Bash call's result names the task
/// it runs in the background, and the task ends once the agent takes its
/// `<task-notification>`, at rest as a user line or mid-turn as a queued
/// command; its enqueue alone ends nothing. Read as the file grows.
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

  test(
    'Given a transcript where task "b1" started, '
    'when it is read, '
    'then a task runs.',
    () async {
      final tasks = BackgroundTasks(await transcriptOf([started('b1')]));

      expect(await tasks.anyRunning(), isTrue);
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

      expect(await tasks.anyRunning(), isTrue);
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

      expect(await tasks.anyRunning(), isFalse);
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

      expect(await tasks.anyRunning(), isFalse);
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

      expect(await tasks.anyRunning(), isTrue);
    },
  );

  group('Given a transcript where task "b1" started, read once,', () {
    late String path;
    late BackgroundTasks tasks;

    setUp(() async {
      path = await transcriptOf([started('b1')]);
      tasks = BackgroundTasks(path);
      await tasks.anyRunning();
    });

    test(
      'when the agent takes its notification and it is read again, '
      'then no task runs.',
      () async {
        await appendLines(path, [takenAtRest('b1')]);

        expect(await tasks.anyRunning(), isFalse);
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
        await tasks.anyRunning();
      });

      test(
        'when the rest of it is written and it is read again, '
        'then a task runs.',
        () async {
          await File(path).writeAsString(
            '${line.substring(line.length ~/ 2)}\n',
            mode: FileMode.append,
          );

          expect(await tasks.anyRunning(), isTrue);
        },
      );
    },
  );
}
