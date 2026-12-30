import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_server/src/claude/claude_reads.dart' show BackgroundTasks;
import 'package:ruddr_server/src/claude/claude_subagents.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/subagent_runs.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../support/cut_reads.dart';
import 'support/subagent_sessions.dart';

/// A stop ends the long reads under way and those that wait, and says so once for
/// them all: a subagent whose own record one was for says nothing of it (S968).
/// The stop is the process's own, once, so this file holds no other read.
void main() {
  test(
    'Given a server that follows a subagent at work, whose own record is too long to read on its loop and waits for two such reads, '
    'when the server stops, '
    'then its log says nothing of that subagent.',
    () async {
      final path = await claudeSession(
        'subagents',
        35,
        cut: {claudeCounts: 24},
      );
      final own = File(claudeSubagentPath(path, claudeCounts));
      await own.writeAsString(
        '${jsonEncode({
          'type': 'assistant',
          'isSidechain': true,
          'message': {
            'id': 'msg_long',
            'content': [
              {'type': 'text', 'text': 'At six. ' * (inlineBytes ~/ 8)},
            ],
          },
        })}\n',
        mode: FileMode.append,
      );
      for (var read = 0; read < readsApart; read++) {
        readApart(_never).ignore();
      }
      final said = <String>[];
      final runs = SubagentRuns(
        records: ClaudeSubagents(path),
        readerOf: BackgroundTasks.new,
        since: DateTime.utc(2026, 12, 29),
        changed: () {},
        log: said.add,
      );
      addTearDown(runs.close);
      runs.take((await BackgroundTasks(path).left()).runs);
      await until(
        () => readsWaiting == 1,
        what: 'the subagent\'s record to wait for its turn',
      );

      endsReadsHere(stopReadsApart);
      await pumpEventQueue();

      expect(said, isEmpty);
    },
  );
}

/// A read whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => ReceivePort('never').first;
