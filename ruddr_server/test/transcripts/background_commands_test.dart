import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/codex/codex_reads.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/line_machine.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

/// The commands a Codex agent left running past their exec call, as its
/// rollout tells them (S58's probes on Codex 0.167, fixtures/README.md): its
/// exec call's output names the session the command runs on in, and the
/// command ends with its CommandExecution, whose `process_id` is that
/// session. A call whose output names none, and a poll, never count.
void main() {
  const rollout = 'codex/background_commands.jsonl';

  /// Line [number] of S58's probe rollout, counting from 1.
  String line(int number) => fixtureLines(rollout)[number - 1];

  /// The probe's lines from [from] to [to], counting from 1.
  List<String> lines(int from, int to) =>
      fixtureLines(rollout).sublist(from - 1, to);

  /// [line] with each of [swaps]' keys replaced by its value.
  String swapped(String line, Map<String, String> swaps) => swaps.entries.fold(
    line,
    (line, swap) => line.replaceAll(swap.key, swap.value),
  );

  /// A reader of a rollout holding [written], in a scratch folder.
  Future<(CodexCommands, String)> rolloutOf(List<String> written) async {
    final path = '${(await scratchFolder()).path}/rollout.jsonl';
    await writeLines(path, written);
    return (CodexCommands(path), path);
  }

  // The probe's `sleep 15; echo probe-done`: its exec call (line 18), its
  // output naming session 81943 (line 20), its CommandExecution (line 29).
  const firstCall = 'call_a007d8021d1c4145ad166d0e5ba29613';
  const firstAt = '2026-11-10T21:06:19.486Z';
  const firstOutputAt = '2026-11-10T21:06:20.710Z';
  const sessionOutput = r'\"session_id\":81943,';

  // The probe's `sleep 10; echo waited`: its exec call (line 39), its
  // output naming session 9292 (line 41).
  const secondCall = 'call_58dfd6bb0c8f4717b8687dc01676d7f8';

  group(
    'Given the probe\'s rollout to its first turn\'s end, `sleep 15; echo probe-done` left running past its exec call (lines 1 to 28),',
    () {
      late CodexCommands reader;
      late String path;

      setUp(() async {
        (reader, path) = await rolloutOf(lines(1, 28));
      });

      test(
        'when its commands are read, '
        'then `sleep 15; echo probe-done` runs since its exec call.',
        () async {
          final running = await reader.running();

          expect(running, [
            (
              command: 'sleep 15; echo probe-done',
              since: DateTime.parse(firstAt),
            ),
          ]);
        },
      );

      test(
        'when its CommandExecution comes (line 29), '
        'then none runs.',
        () async {
          await reader.running();
          await appendLines(path, [line(29)]);

          expect(await reader.running(), isEmpty);
        },
      );
    },
  );

  group(
    'Given `sleep 15; echo probe-done` left running twice, the first run in session 81943 (lines 18 and 20), the second in session 81944 from 21:06:30,',
    () {
      late CodexCommands reader;
      late String path;

      setUp(() async {
        (reader, path) = await rolloutOf([
          line(18),
          line(20),
          swapped(line(18), {
            firstCall: 'call_second',
            firstAt: '2026-11-10T21:06:30.000Z',
          }),
          swapped(line(20), {
            firstCall: 'call_second',
            firstOutputAt: '2026-11-10T21:06:31.000Z',
            '81943': '81944',
          }),
        ]);
      });

      test(
        'when session 81944\'s CommandExecution comes, '
        'then the first run, in session 81943, still runs.',
        () async {
          await appendLines(path, [
            swapped(line(29), {'"process_id":"81943"': '"process_id":"81944"'}),
          ]);

          expect(await reader.running(), [
            (
              command: 'sleep 15; echo probe-done',
              since: DateTime.parse(firstAt),
            ),
          ]);
        },
      );
    },
  );

  test(
    'Given `sleep 15; echo probe-done`\'s exec call, its output naming no session (line 18, and line 20 without session 81943), '
    'when its commands are read, '
    'then none runs.',
    () async {
      final (reader, _) = await rolloutOf([
        line(18),
        swapped(line(20), {sessionOutput: ''}),
      ]);

      expect(await reader.running(), isEmpty);
    },
  );

  test(
    'Given `sleep 10; echo waited`\'s exec call, its output naming no session (line 39, and line 41 without session 9292), then a write_stdin poll of it whose output names session 9292 (line 45, and line 48 naming it for its exit code), '
    'when its commands are read, '
    'then none runs: a poll starts nothing.',
    () async {
      final (reader, _) = await rolloutOf([
        line(39),
        swapped(line(41), {r'\"session_id\":9292,': ''}),
        line(45),
        swapped(line(48), {r'\"exit_code\":0,': r'\"session_id\":9292,'}),
      ]);

      expect(await reader.running(), isEmpty);
    },
  );

  group(
    'Given `sleep 15; echo probe-done` left running in session 81943 (lines 18 and 20), and run again from 21:06:30 in a call that waits on it,',
    () {
      late CodexCommands reader;
      late String path;

      setUp(() async {
        (reader, path) = await rolloutOf([
          line(18),
          line(20),
          swapped(line(18), {
            firstCall: 'call_second',
            firstAt: '2026-11-10T21:06:30.000Z',
          }),
        ]);
      });

      test(
        'when the second run\'s CommandExecution comes, in session 81950, before its call\'s output, '
        'then the first run, in session 81943, still runs.',
        () async {
          await appendLines(path, [
            swapped(line(29), {'"process_id":"81943"': '"process_id":"81950"'}),
          ]);

          expect(await reader.running(), [
            (
              command: 'sleep 15; echo probe-done',
              since: DateTime.parse(firstAt),
            ),
          ]);
        },
      );
    },
  );

  test(
    'Given S58\'s review probe, whose `printf s58-refused-probe` policy refused: its exec script failed, naming no session, and its turn ended (codex/refused_command.jsonl), '
    'when its commands are read, '
    'then none runs.',
    () async {
      final (reader, _) = await rolloutOf(
        fixtureLines('codex/refused_command.jsonl'),
      );

      expect(await reader.running(), isEmpty);
    },
  );

  test(
    'Given S58\'s second review probe, whose script caught its refused `printf s58-refused-probe`: its script completed, printing the refusal, naming no session, and its turn ended (codex/caught_refusal.jsonl), '
    'when its commands are read, '
    'then none runs.',
    () async {
      final (reader, _) = await rolloutOf(
        fixtureLines('codex/caught_refusal.jsonl'),
      );

      expect(await reader.running(), isEmpty);
    },
  );

  test(
    'Given S58\'s third review probe, whose script started `sleep 3; echo s58-waited` in session 55229 and waited on it, its output naming the session after the command\'s CommandExecution (codex/end_before_output.jsonl), '
    'when a restart reads its commands, '
    'then none runs.',
    () async {
      final (reader, _) = await rolloutOf(
        fixtureLines('codex/end_before_output.jsonl'),
      );

      expect(await reader.running(), isEmpty);
    },
  );

  group(
    'Given S58\'s third review probe read up to session 55229\'s CommandExecution (codex/end_before_output.jsonl, lines 1 and 2),',
    () {
      late CodexCommands reader;
      late String path;

      setUp(() async {
        final probe = fixtureLines('codex/end_before_output.jsonl');
        (reader, path) = await rolloutOf(probe.sublist(0, 2));
        await reader.running();
      });

      test(
        'when the call\'s output naming session 55229 and the turn\'s end come (lines 3 and 4), '
        'then none runs.',
        () async {
          await appendLines(
            path,
            fixtureLines('codex/end_before_output.jsonl').sublist(2),
          );

          expect(await reader.running(), isEmpty);
        },
      );
    },
  );

  group(
    'Given the probe\'s rollout with `sleep 10; echo waited` left running in session 9292 and polled with write_stdin in its turn (lines 1 to 45),',
    () {
      late CodexCommands reader;
      late String path;

      setUp(() async {
        (reader, path) = await rolloutOf(lines(1, 45));
      });

      test(
        'when the command ends and the poll\'s output comes (lines 46 to 48), '
        'then none runs.',
        () async {
          await reader.running();
          await appendLines(path, lines(46, 48));

          expect(await reader.running(), isEmpty);
        },
      );
    },
  );

  test(
    'Given `sleep 10; echo waited`\'s exec call building its command in a variable (line 39 so written), its output naming session 9292 (line 41), and its turn\'s end (line 56) before its CommandExecution, '
    'when its commands are read, '
    'then one runs since its exec call, named by nothing until its CommandExecution names it (S336; chat.md, *One machine decides it*, 5).',
    () async {
      final (reader, _) = await rolloutOf([
        ...lines(1, 38),
        line(39).replaceFirst(
          r'const r = await tools.exec_command({cmd: \"sleep 10; echo waited\"',
          r'const command = \"sleep 10; echo waited\";\n'
              r'const r = await tools.exec_command({cmd: command',
        ),
        ...lines(40, 41),
        line(56),
      ]);

      final running = await reader.running();

      expect(running, [
        (command: null, since: DateTime.parse('2026-11-10T21:06:49.846Z')),
      ]);
    },
  );

  group(
    'Given a reader of the probe\'s rollout to its second prompt\'s note (lines 1 to 38), and the record of the commands left running it gave, as a tail takes it,',
    () {
      late CodexCommands reader;
      late String path;
      late CommandLedger taken;

      setUp(() async {
        (reader, path) = await rolloutOf(lines(1, 38));
        taken = (await reader.ledger())!;
      });

      test(
        'when more than a mebibyte of other lines, then `sleep 10; echo waited`\'s exec call and its output naming session 9292 (lines 39 and 41), are written and read, '
        'then the record it gave holds that command running, as its reader does.',
        () async {
          final filler = jsonEncode({'payload': 'x' * (inlineBytes + 1)});
          await File(path).writeAsString(
            [filler, line(39), line(41), ''].join('\n'),
            mode: FileMode.append,
          );
          final read = await reader.running();

          expect(
            (taken.leftRunning(secondCall), read.single.command),
            (true, 'sleep 10; echo waited'),
          );
        },
      );
    },
  );
}
