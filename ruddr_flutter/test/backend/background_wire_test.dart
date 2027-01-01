import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/wire_fixtures.dart';

// What runs under a chat's agent, as its row lists it (A771 over S975; chat.md,
// *What runs under its agent*): each command it left running and each subagent of
// its, and which of them the step it's at names. A row from an older server lists
// none, and tells the newest command alone.

/// When the first of them began: 14:19 on 6 November 2026.
final _since = DateTime.utc(2026, 11, 6, 14, 19);

/// [minutes] after that.
DateTime _later(int minutes) => _since.add(Duration(minutes: minutes));

/// Retry fix's row, its agent at rest, [runs] listed under it.
wire.ChatListRow _atRest(List<wire.BackgroundRun>? runs) => retryFixRow(
  status: statusOf(wire.AgentState.idle, word: 'done'),
).copyWith(atWork: false, background: runs);

/// Retry fix's row, its agent at work on [step], [runs] listed under it.
wire.ChatListRow _atWork(
  wire.ChatStep step, {
  required List<wire.BackgroundRun> runs,
}) => retryFixRow(
  status: statusOf(wire.AgentState.working),
).copyWith(atWork: true, turnOpen: true, step: step, background: runs);

/// A step at an agent's call [name] on [words], naming [run] of what runs under
/// it.
wire.ChatStep _step(
  wire.ChatStepKind kind, {
  required String name,
  required String words,
  required String? run,
}) => wire.ChatStep(
  kind: kind,
  text: words,
  runId: run,
  item: wire.ChatItem(
    id: 'call-1',
    at: _since,
    kind: wire.ChatItemKind.toolCall,
    toolName: name,
    toolSummary: words,
    toolSummaryCode: false,
    toolCallId: 'call-1',
    running: true,
    truncated: false,
    queued: false,
  ),
);

void main() {
  test(
    "Given Retry fix's row at rest, one command left running under it, "
    'when the app maps it, '
    'then its chat has that command alone, by its words and since 14:19.',
    () {
      final chat = chatOf(
        _atRest([commandRun('tests', words: 'Run the tests', since: _since)]),
      );

      expect(
        chat.background,
        BackgroundRuns([
          BackgroundCommand(
            id: 'tests',
            words: 'Run the tests',
            code: false,
            since: _since,
          ),
        ]),
      );
    },
  );

  test("Given Retry fix's row at rest, eight commands left running under it, "
      'when the app maps it, '
      'then its chat has all eight, in the order they began.', () {
    final chat = chatOf(
      _atRest([
        for (var n = 1; n <= 8; n++)
          commandRun('command-$n', words: 'Watch $n', since: _later(n)),
      ]),
    );

    expect(
      [for (final run in chat.background!.all) run.id],
      [
        'command-1',
        'command-2',
        'command-3',
        'command-4',
        'command-5',
        'command-6',
        'command-7',
        'command-8',
      ],
    );
  });

  test(
    "Given Retry fix's row at rest, a subagent under it, one that subagent started, and a command of the second's, "
    'when the app maps it, '
    'then its chat has each by what it is, and by which started it.',
    () {
      final chat = chatOf(
        _atRest([
          subagentRun(
            'map',
            words: 'Map the review pane as built',
            model: 'Haiku 5.5',
            since: _since,
          ),
          subagentRun(
            'rows',
            words: "Read the pane's rows",
            type: 'Plan',
            since: _later(1),
            startedBy: 'map',
          ),
          commandRun(
            'tests',
            words: 'dart test',
            code: true,
            since: _later(2),
            startedBy: 'rows',
          ),
        ]),
      );

      expect(
        chat.background,
        BackgroundRuns([
          Subagent(
            id: 'map',
            words: 'Map the review pane as built',
            type: 'Explore',
            model: 'Haiku 5.5',
            since: _since,
          ),
          Subagent(
            id: 'rows',
            words: "Read the pane's rows",
            type: 'Plan',
            since: _later(1),
            startedBy: 'map',
          ),
          BackgroundCommand(
            id: 'tests',
            words: 'dart test',
            code: true,
            since: _later(2),
            startedBy: 'rows',
          ),
        ]),
      );
    },
  );

  test(
    "Given Retry fix's row at rest, a command under it and a thing of a kind the app doesn't know, from a newer server, "
    'when the app maps it, '
    'then its chat has the command alone.',
    () {
      final chat = chatOf(
        _atRest([
          wire.BackgroundRun(
            id: 'browser',
            kind: wire.BackgroundRunKind.unknown,
            words: 'Holding a browser open',
            since: _since,
          ),
          commandRun('tests', words: 'Run the tests', since: _later(1)),
        ]),
      );

      expect([for (final run in chat.background!.all) run.id], ['tests']);
    },
  );

  test(
    "Given Retry fix's row at rest, nothing listed under it, though it still names dart test as running, "
    'when the app maps it, '
    'then its chat has nothing left running.',
    () {
      final chat = chatOf(
        _atRest(
          const [],
        ).copyWith(runningCommand: 'dart test', runningSince: _since),
      );

      expect(chat.background, BackgroundRuns.none);
      expect(chat.leftRunning, isNull);
    },
  );

  test(
    "Given Retry fix's row at rest from a server before the list, dart test left running since 14:19, "
    'when the app maps it, '
    'then its chat has that command alone, of a list the server has none of.',
    () {
      final chat = chatOf(
        _atRest(null).copyWith(
          runningCommand: 'dart test',
          runningSince: _since,
          runningCommandCode: true,
        ),
      );

      expect(chat.background, isNull);
      expect(chat.inBackground.listed, isFalse);
      expect(chat.leftRunning, (
        commands: 1,
        subagents: 0,
        command: 'command',
        words: 'dart test',
        code: true,
        since: _since,
      ));
    },
  );

  test(
    "Given Retry fix's row at work, its step a poll of the first of the two commands under it, "
    'when the app maps it, '
    "then its chat's step names that command, and the other runs beside it (held/p1 A).",
    () {
      final chat = chatOf(
        _atWork(
          _step(
            wire.ChatStepKind.waits,
            name: 'BashOutput',
            words: 'Run the tests',
            run: 'tests',
          ),
          runs: [
            commandRun('tests', words: 'Run the tests', since: _since),
            commandRun('build', words: 'Build the web app', since: _later(1)),
          ],
        ),
      );

      expect(chat.polled, 'tests');
      expect([for (final run in chat.besideStep.all) run.id], ['build']);
    },
  );

  test(
    "Given Retry fix's row at work, its step a poll of a command that the list under it doesn't have, "
    'when the app maps it, '
    'then its chat names none of those that run beside it.',
    () {
      final chat = chatOf(
        _atWork(
          _step(
            wire.ChatStepKind.waits,
            name: 'BashOutput',
            words: 'Run the tests',
            run: null,
          ),
          runs: [
            commandRun('build', words: 'Build the web app', since: _later(1)),
          ],
        ),
      );

      expect(chat.polled, isNull);
      expect([for (final run in chat.besideStep.all) run.id], ['build']);
    },
  );

  test(
    "Given Retry fix's row at work, its step the call that started the second of the two subagents under it, "
    'when the app maps it, '
    'then its chat has the step name that one, of two at work (held/p2 A).',
    () {
      final chat = chatOf(
        _atWork(
          _step(
            wire.ChatStepKind.call,
            name: 'Agent',
            words: "Extract the viewer's styles",
            run: 'styles',
          ),
          runs: [
            subagentRun('map', words: 'Map the pane', since: _since),
            subagentRun(
              'styles',
              words: "Extract the viewer's styles",
              since: _later(1),
            ),
          ],
        ),
      );

      expect((chat.step! as StepCall).run, 'styles');
      expect(chat.startedByStep, (id: 'styles', atWork: 2));
    },
  );

  test(
    "Given Retry fix's row at work, its step the call that started a subagent whose line the server has none of, another at work under it, "
    'when the app maps it, '
    "then its chat's step names no subagent, for the call's own words.",
    () {
      final chat = chatOf(
        _atWork(
          _step(
            wire.ChatStepKind.call,
            name: 'Agent',
            words: "Extract the viewer's styles",
            run: null,
          ),
          runs: [subagentRun('map', words: 'Map the pane', since: _since)],
        ),
      );

      expect(chat.startedByStep, isNull);
    },
  );
}
