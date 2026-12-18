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
/// session. A call whose output names none, and a poll, never count. In
/// Codex 0.169's code mode (S360's probes), a cell still running past its
/// yield is waited on with `wait`, a poll of it whose output is its exec
/// call's; and a session named after its record, as a script's summary
/// names it, stays ended.
void main() {
  const rollout = 'codex/background_commands.jsonl';

  /// Line [number] of S58's probe rollout, counting from 1.
  String line(int number) => fixtureLines(rollout)[number - 1];

  /// The probe's lines from [from] to [to], counting from 1.
  List<String> lines(int from, int to) =>
      fixtureLines(rollout).sublist(from - 1, to);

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
          final running = (await reader.left()).commands;

          expect(running, [
            (
              command: 'sleep 15; echo probe-done',
              code: true,
              since: DateTime.parse(firstAt),
            ),
          ]);
        },
      );

      test(
        'when its CommandExecution comes (line 29), '
        'then none runs.',
        () async {
          await reader.left();
          await appendLines(path, [line(29)]);

          expect((await reader.left()).commands, isEmpty);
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

          expect((await reader.left()).commands, [
            (
              command: 'sleep 15; echo probe-done',
              code: true,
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

      expect((await reader.left()).commands, isEmpty);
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

      expect((await reader.left()).commands, isEmpty);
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

          expect((await reader.left()).commands, [
            (
              command: 'sleep 15; echo probe-done',
              code: true,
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

      expect((await reader.left()).commands, isEmpty);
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

      expect((await reader.left()).commands, isEmpty);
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

      expect((await reader.left()).commands, isEmpty);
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
        await reader.left();
      });

      test(
        'when the call\'s output naming session 55229 and the turn\'s end come (lines 3 and 4), '
        'then none runs.',
        () async {
          await appendLines(
            path,
            fixtureLines('codex/end_before_output.jsonl').sublist(2),
          );

          expect((await reader.left()).commands, isEmpty);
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
          await reader.left();
          await appendLines(path, lines(46, 48));

          expect((await reader.left()).commands, isEmpty);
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

      final running = (await reader.left()).commands;

      expect(running, [
        (
          command: null,
          code: null,
          since: DateTime.parse('2026-11-10T21:06:49.846Z'),
        ),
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
          final read = (await reader.left()).commands;

          expect(
            (taken.leftRunning(secondCall), read.single.command),
            (true, 'sleep 10; echo waited'),
          );
        },
      );
    },
  );

  // S360's probes of Codex's code mode: a cell whose `exec` script ran on
  // past its yield, and each `wait` on it. The first, cell_completed.jsonl:
  // its exec call (line 18), its output naming session 93456 (20), three
  // waits (26, 32, 38), the command's CommandExecution (40) and the third
  // wait's output, `Script completed`, its summary naming session 93456
  // again (41). The second, cell_left_running.jsonl: its exec call (16),
  // its output naming session 56060 (18), one wait (24) and its output
  // naming it (26), the turn's end (32), and the command's
  // CommandExecution, after it (33).
  const completed = 'codex/cell_completed.jsonl';
  const leftRunning = 'codex/cell_left_running.jsonl';
  const sleep20 = 'sleep 20; echo finished';
  const sleep30 = 'sleep 30; echo finished > done.txt';
  const cellCall = 'call_574c5c9a753b4a43a0205bf0add2bf62';

  test(
    'Given S360\'s probe, whose cell started `sleep 20; echo finished` in session 93456 and ran on past its yield, waited on three times, the command\'s CommandExecution landing before the third wait\'s output, `Script completed`, whose summary names session 93456 again (codex/cell_completed.jsonl), '
    'when its commands are read, '
    'then none runs.',
    () async {
      final (reader, _) = await rolloutOf(fixtureLines(completed));

      expect((await reader.left()).commands, isEmpty);
    },
  );

  test(
    'Given S360\'s probe whole (codex/cell_completed.jsonl), then an exec call of `sleep 20; echo finished` made at 20:30, after session 93456 ended, whose output names session 93456 anew (lines 18 and 20 so written), '
    'when its commands are read, '
    'then `sleep 20; echo finished` runs since 20:30: an id an ended session had names the command a later call started.',
    () async {
      final probe = fixtureLines(completed);
      final (reader, _) = await rolloutOf([
        ...probe,
        swapped(probe[17], {
          cellCall: 'call_later',
          '2026-12-06T20:18:42.138Z': '2026-12-06T20:30:00.000Z',
        }),
        swapped(probe[19], {
          cellCall: 'call_later',
          '2026-12-06T20:18:48.702Z': '2026-12-06T20:30:05.000Z',
        }),
      ]);

      expect((await reader.left()).commands, [
        (
          command: sleep20,
          code: true,
          since: DateTime.parse('2026-12-06T20:30:00.000Z'),
        ),
      ]);
    },
  );

  group(
    'Given S360\'s second probe to its turn\'s end, whose cell started `sleep 30; echo finished > done.txt` in session 56060 and still ran at its one wait (codex/cell_left_running.jsonl, lines 1 to 32),',
    () {
      late CodexCommands reader;
      late String path;

      setUp(() async {
        (reader, path) = await rolloutOf(
          fixtureLines(leftRunning).sublist(0, 32),
        );
      });

      test(
        'when its commands are read, '
        'then `sleep 30; echo finished > done.txt` runs since its exec call.',
        () async {
          final running = (await reader.left()).commands;

          expect(running, [
            (
              command: sleep30,
              code: true,
              since: DateTime.parse('2026-12-06T20:20:50.841Z'),
            ),
          ]);
        },
      );

      test(
        'when the command\'s CommandExecution comes, after its turn\'s end (line 33), '
        'then none runs.',
        () async {
          await reader.left();
          await appendLines(path, fixtureLines(leftRunning).sublist(32));

          expect((await reader.left()).commands, isEmpty);
        },
      );
    },
  );

  test(
    'Given S360\'s second probe to its turn\'s end, its exec call\'s output naming no session (line 18 without session 56060), so that its wait\'s output names it first (line 26), '
    'when its commands are read, '
    'then `sleep 30; echo finished > done.txt` runs since its exec call: a wait\'s output is its cell\'s call\'s.',
    () async {
      final probe = fixtureLines(leftRunning).sublist(0, 32);
      final (reader, _) = await rolloutOf([
        ...probe.sublist(0, 17),
        swapped(probe[17], {r'\"session_id\":56060,': ''}),
        ...probe.sublist(18),
      ]);

      expect((await reader.left()).commands, [
        (
          command: sleep30,
          code: true,
          since: DateTime.parse('2026-12-06T20:20:50.841Z'),
        ),
      ]);
    },
  );
}
