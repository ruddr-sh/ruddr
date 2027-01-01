import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

// What an agent runs beside its turn, as its chat tells it (A765; design page
// 150): what its server lists, or the one command an older server tells.

/// A chat whose agent rests, or works on a turn where [atWork], its [step] in
/// it, with [background] listed, null from an older server, whose one [command]
/// stands beside [running], and nothing new since [latestAt].
Chat _chat({
  bool atWork = false,
  LiveStep? step,
  BackgroundRuns? background,
  bool running = false,
  String? command,
  bool stopping = false,
  DateTime? latestAt,
}) => Chat(
  id: const ChatId(1),
  name: 'Release desk',
  project: 'kestrel',
  folder: '~/code/kestrel',
  state: atWork ? AgentState.working : AgentState.idle,
  machineAtWork: atWork,
  step: step,
  background: background,
  running: running,
  stopping: stopping,
  latestAt: latestAt,
  command: command,
  commandSince: command == null ? null : DateTime(2026, 11, 6, 14, 19),
);

const _tests = BackgroundCommand(id: 'tests', words: 'Run the tests');
const _build = BackgroundCommand(id: 'build', words: 'Build the web app');
const _map = Subagent(id: 'map', type: 'Explore', words: 'Map the pane');

void main() {
  test(
    'Given an agent at work with a subagent alone beside its turn, nothing new since 14:00, '
    'when its avatar asks at 15:00 whether it is quiet, '
    'then it is not, as its subagent works.',
    () {
      final chat = _chat(
        atWork: true,
        latestAt: DateTime(2026, 11, 6, 14),
        background: const BackgroundRuns([_map]),
      );

      final quiet = chat.quietAt(DateTime(2026, 11, 6, 15));

      expect(quiet, isFalse);
    },
  );

  test(
    'Given an agent at work with nothing beside its turn, as its server lists, and nothing new since 14:00, '
    'when its avatar asks at 15:00 whether it is quiet, '
    'then it is.',
    () {
      final chat = _chat(
        atWork: true,
        latestAt: DateTime(2026, 11, 6, 14),
        background: BackgroundRuns.none,
      );

      final quiet = chat.quietAt(DateTime(2026, 11, 6, 15));

      expect(quiet, isTrue);
    },
  );

  test(
    'Given an agent at rest with a subagent and two commands left running, '
    'when its row asks what it left running, '
    'then it is one subagent and two commands, with no words of their own.',
    () {
      final chat = _chat(
        background: const BackgroundRuns([_map, _tests, _build]),
      );

      final left = chat.leftRunning;

      expect(left, (
        commands: 2,
        subagents: 1,
        command: null,
        words: null,
        code: null,
        since: null,
      ));
    },
  );

  test(
    'Given an agent at rest with nothing its server lists, whose row still says a command runs, '
    'when its row asks what it left running, '
    'then it left nothing running, as the list says.',
    () {
      final chat = _chat(
        background: BackgroundRuns.none,
        running: true,
        command: 'dart test',
      );

      final left = chat.leftRunning;

      expect((left, chat.runsInBackground), (null, false));
    },
  );

  test(
    'Given an agent at rest with a command left running since 14:19, on a server that lists none, '
    'when its row asks what it left running, '
    'then it is that command, by its own words, since 14:19.',
    () {
      final chat = _chat(running: true, command: 'dart test');

      final left = chat.leftRunning;

      expect(left, (
        commands: 1,
        subagents: 0,
        command: 'command',
        words: 'dart test',
        code: null,
        since: DateTime(2026, 11, 6, 14, 19),
      ));
    },
  );

  test(
    'Given an agent at work on a call of its turn, on a server that lists nothing beside it, '
    'when its foot asks what runs beside its turn, '
    'then nothing does.',
    () {
      final chat = _chat(atWork: true, running: true, command: 'dart test');

      final beside = chat.besideStep;

      expect(beside, BackgroundRuns.none);
    },
  );

  test(
    'Given an agent at work with two commands left running, its step a poll of the first, '
    'when its foot asks what runs beside its turn, '
    'then it is the other alone, as its step names the first (held/p1 A).',
    () {
      final chat = _chat(
        atWork: true,
        step: const StepWaits('Run the tests', run: 'tests'),
        background: const BackgroundRuns([_tests, _build]),
      );

      final beside = chat.besideStep;

      expect(beside, const BackgroundRuns([_build]));
    },
  );

  test(
    'Given an agent at work, its step a poll of the one command it left running, and your Stop on its way to it, '
    'when its foot asks what runs beside its turn, '
    'then it is that command, as the line says Stopping in the place of its step.',
    () {
      final chat = _chat(
        atWork: true,
        step: const StepWaits('Run the tests', run: 'tests'),
        background: const BackgroundRuns([_tests]),
        stopping: true,
      );

      final beside = chat.besideStep;

      expect(beside, const BackgroundRuns([_tests]));
    },
  );

  test(
    'Given an agent at rest with a subagent left at work whose kind is told and not its task, '
    'when its row asks what it left running, '
    'then it goes by its kind.',
    () {
      final chat = _chat(
        background: const BackgroundRuns([
          Subagent(id: 'map', type: 'Explore'),
        ]),
      );

      final left = chat.leftRunning;

      expect(left?.words, 'Explore');
    },
  );

  test(
    'Given an agent whose turn ended on a poll of the command it left running, its step still told, '
    'when its foot asks what runs beside its turn, '
    'then it is that command, as no step names it any more.',
    () {
      final chat = _chat(
        step: const StepWaits('Run the tests', run: 'tests'),
        background: const BackgroundRuns([_tests]),
      );

      final beside = chat.besideStep;

      expect(beside, const BackgroundRuns([_tests]));
    },
  );
}
