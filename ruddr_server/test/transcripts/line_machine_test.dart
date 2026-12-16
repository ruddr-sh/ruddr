import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';
import 'support/line_ways.dart';

/// One machine in the server decides what names a Codex chat's live line
/// (S336; chat.md, *One machine decides it*), an edge of S330's diagram a
/// test (docs/probes/s330-live-line.md, section 2), each run four ways: a
/// tail that follows the rollout live, one that reads its open turn back
/// from its end, a new server's across a restart, its own record of the
/// commands left running read anew, and the rollout's newest page, whose
/// run is the live tail's. Every way names the same step.
///
/// The lines are the Codex kit's probes': S58's, background_commands.jsonl
/// (`bc`), with `sleep 15; echo probe-done` (its call at 18, its output
/// naming session 81943 at 20, its record at 29, after its turn's end at
/// 28) and `sleep 10; echo waited` (your prompt at 34, a thinking at 35,
/// its call at 39, its output naming session 9292 at 41, a thinking at 43,
/// its write_stdin poll at 45, its record at 47, the poll's output at 48
/// and a thinking at 50); and L220's, progress_notes.jsonl (`pn`), with its
/// notes at 14 and 20, a script that searches its tools at 16 and its
/// output at 18, a script that calls an MCP tool at 22 and its item at 24,
/// and `ls`, its call at 36, its record at 38 and its output at 39; and
/// S360's, cell_completed.jsonl (`cc`), a cell whose `exec` script ran on
/// past its yield, `sleep 20; echo finished` (its call at 18, its output
/// naming session 93456 at 20, its first `wait` at 26), and
/// cell_left_running.jsonl (`cl`), another, `sleep 30; echo finished >
/// done.txt` (its call at 16, its output at 18, its first part saying it
/// runs on as cell 1 and its second naming session 56060, its `wait` at 24
/// and that wait's output naming session 56060 at 26, its turn's end at 32
/// and the command's record at 33); and
/// cell_across_turns.jsonl (`ca`), a cell kept across turns, `sleep 45; echo
/// finished > done.txt` (its call at 16, its output naming session 74508 at
/// 18, its turn's end at 26, the next turn's `wait` at 34 and its output at
/// 36, that turn's end at 42, the command's record at 43, and a third turn's
/// `wait` at 51, whose output at 53 says its script completed).
void main() {
  /// Lines [from] to [to] of S58's probe rollout, counting from 1.
  List<String> bcs(int from, int to) =>
      fixtureLines('codex/background_commands.jsonl').sublist(from - 1, to);

  /// Line [number] of S58's probe rollout.
  String bc(int number) => bcs(number, number).single;

  /// Lines [from] to [to] of L220's probe rollout, counting from 1.
  List<String> pns(int from, int to) =>
      fixtureLines('codex/progress_notes.jsonl').sublist(from - 1, to);

  /// Line [number] of L220's probe rollout.
  String pn(int number) => pns(number, number).single;

  /// Lines [from] to [to] of S360's probe rollout, counting from 1.
  List<String> ccs(int from, int to) =>
      fixtureLines('codex/cell_completed.jsonl').sublist(from - 1, to);

  /// Line [number] of S360's probe rollout.
  String cc(int number) => ccs(number, number).single;

  /// Lines [from] to [to] of S360's second probe rollout, counting from 1.
  List<String> cls(int from, int to) =>
      fixtureLines('codex/cell_left_running.jsonl').sublist(from - 1, to);

  /// Line [number] of S360's second probe rollout.
  String cl(int number) => cls(number, number).single;

  /// Lines [from] to [to] of S360's third probe rollout, counting from 1.
  List<String> cas(int from, int to) =>
      fixtureLines('codex/cell_across_turns.jsonl').sublist(from - 1, to);

  /// [line] with [edit] made to its JSON (mechanics only).
  String edited(String line, void Function(Map<String, dynamic> json) edit) {
    final json = jsonDecode(line) as Map<String, dynamic>;
    edit(json);
    return jsonEncode(json);
  }

  const sleep15 = 'sleep 15; echo probe-done';
  const sleep10 = 'sleep 10; echo waited';
  const call15 = 'call_a007d8021d1c4145ad166d0e5ba29613';
  const call10 = 'call_58dfd6bb0c8f4717b8687dc01676d7f8';
  const poll10 = 'call_54b03d5297bd43f1a482c53df0164abf';
  const record10 = 'exec-ba64d924-2c18-446f-ac10-58584b705047';
  const note14 = 'I’ll call the probe server’s echo tool with `hello`.';
  const note20 = 'I’ll send `hello` to the probe echo tool now.';
  const callLs = 'call_7e675acd3d9b4730a972f424a8802ce2';
  const recordLs = 'exec-dda0846a-0100-4b06-af76-9d5dd0e963b6';
  const echo = 'exec-a9e68e47-e3f5-4791-ae66-caadee864de6';
  const sleep20 = 'sleep 20; echo finished';
  const wait26 = 'call_07b18c5279064ecf989fa39e1638c280';
  const sleep30 = 'sleep 30; echo finished > done.txt';
  const call30 = 'call_e353fd7024db428381cc441ffa820c2c';
  const wait24 = 'call_e693949a1e7041b29cafbda5aa06daf3';
  const record30 = 'exec-711b21ba-7273-4bc5-b53b-e1b4c32fe829';
  const sleep45 = 'sleep 45; echo finished > done.txt';
  const call45 = 'call_480128700aa0420f92691e25ded353e7';
  const record45 = 'exec-58b2a025-727f-4a7f-bc3d-a6a72c27c19d';
  const wait51 = 'call_226f9c9f19e747f284f1ff2fb74d9418';

  test(
    'Given a cell running `sleep 45; echo finished > done.txt` past its yield, session 74508, kept across its turn\'s end and a second turn\'s wait on it (ca 1 to 42), '
    'when the command\'s record lands between turns (ca 43), '
    'then no way names a step, the cell\'s call standing, ended, before that record in the page\'s run, the live tail\'s and the restarted tail\'s.',
    () async {
      final ways = await waysOf(cas(1, 42), cas(43, 43));

      const run = [
        (id: call45, running: false, noStep: null, waitsOn: null),
        (id: record45, running: false, noStep: true, waitsOn: null),
      ];
      expect(
        [ways.named, ways.page, ways.liveRun, ways.restartRun],
        [everyWay(null), run, run, run],
      );
    },
  );

  group('Into a turn:', () {
    test(
      'Given a cell running `sleep 45; echo finished > done.txt` past its yield, session 74508, kept across two turns\' ends, the command\'s record landing between them (ca 1 to 43), '
      'when a third turn waits on the cell and the wait\'s output says its script completed (ca 44 to 53), '
      'then every way names `sleep 45; echo finished > done.txt` as the wait\'s, the record standing alone in the page\'s run, the live tail\'s and the restarted tail\'s.',
      () async {
        final ways = await waysOf(cas(1, 43), cas(44, 53));

        const run = [
          (id: record45, running: false, noStep: true, waitsOn: null),
        ];
        expect(
          [ways.named, ways.page, ways.liveRun, ways.restartRun],
          [everyWay(waits(sleep45, wait51, running: false)), run, run, run],
        );
      },
    );

    test(
      'Given a cell running `sleep 45; echo finished > done.txt` past its yield, kept across two turns\' ends, none of its outputs naming session 74508, and the command\'s record between them (ca 1 to 43, without session 74508), '
      'when a third turn waits on the cell and the wait\'s output says its script completed (ca 44 to 53), '
      'then the record stands alone in the page\'s run, the live tail\'s and the restarted tail\'s.',
      () async {
        List<String> unnamed(List<String> lines) => [
          for (final line in lines)
            line.replaceAll(r'\"session_id\":74508,', ''),
        ];
        final ways = await waysOf(unnamed(cas(1, 43)), unnamed(cas(44, 53)));

        const run = [
          (id: record45, running: false, noStep: null, waitsOn: null),
        ];
        expect([ways.page, ways.liveRun, ways.restartRun], [run, run, run]);
      },
    );

    test(
      'Given the probe\'s session started (bc 1 to 12), '
      'when your prompt goes in (bc 13), '
      'then every way says Working, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 12), [bc(13)]);

        expect(
          [ways.named, ways.page],
          [everyWay(before(ChatStepKind.working)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn ended with `sleep 15; echo probe-done` left running (bc 1 to 28), '
      'when your next prompt goes in (bc 30 to 34), '
      'then every way says Working, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 28), bcs(30, 34));

        expect(
          [ways.named, ways.page],
          [everyWay(before(ChatStepKind.working)), ways.liveRun],
        );
      },
    );
  });

  group('From Working:', () {
    test(
      'Given your prompt in (bc 1 to 13), '
      'when a thinking comes (bc 14), '
      'then every way says Thinking, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 13), [bc(14)]);

        expect(
          [ways.named, ways.page],
          [everyWay(before(ChatStepKind.thinking)), ways.liveRun],
        );
      },
    );

    test(
      'Given your prompt in (pn 1 to 13), '
      'when a note comes (pn 14), '
      'then every way names the note, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 13), [pn(14)]);

        expect(
          [ways.named, ways.page],
          [everyWay(words(note14)), ways.liveRun],
        );
      },
    );

    test(
      'Given your prompt in (bc 1 to 13), '
      'when the call of `sleep 15; echo probe-done` starts (bc 18), '
      'then every way names that call running, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 13), [bc(18)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep15, call15, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn ended with `sleep 10; echo waited` left running, session 9292 (bc 1 to 17, 39, 41 and 28), and your next prompt in (bc 30 to 34), '
      'when its poll of session 9292 comes (bc 45), '
      'then every way names `sleep 10; echo waited`, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(28), ...bcs(30, 34)],
          [bc(45)],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );
  });

  group('From Thinking:', () {
    test(
      'Given your prompt in and a thinking (bc 1 to 14), '
      'when a note comes (pn 14), '
      'then every way names the note, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 14), [pn(14)]);

        expect(
          [ways.named, ways.page],
          [everyWay(words(note14)), ways.liveRun],
        );
      },
    );

    test(
      'Given your prompt in and a thinking (bc 1 to 14), '
      'when the call of `sleep 15; echo probe-done` starts (bc 18), '
      'then every way names that call running, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 14), [bc(18)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep15, call15, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn ended with `sleep 10; echo waited` left running, session 9292 (bc 1 to 17, 39, 41 and 28), your next prompt in and a thinking (bc 30 to 35), '
      'when its poll of session 9292 comes (bc 45), '
      'then every way names `sleep 10; echo waited`, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(28), ...bcs(30, 35)],
          [bc(45)],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );
  });

  group('From a note:', () {
    test(
      'Given a turn at its first note (pn 1 to 14), '
      'when a newer note comes (pn 20), '
      'then every way names the newer note, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 14), [pn(20)]);

        expect(
          [ways.named, ways.page],
          [everyWay(words(note20)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn at its first note (pn 1 to 14), '
      'when the call of `ls` starts (pn 36), '
      'then every way names that call running, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 14), [pn(36)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call('ls', callLs, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, then a note (bc 1 to 17, 39 and 41, then pn 14), '
      'when its poll of session 9292 comes (bc 45), '
      'then every way names `sleep 10; echo waited`, a poll a step after a note too, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), pn(14)],
          [
            bc(45),
          ],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn at its first note (pn 1 to 14), '
      'when a thinking comes (bc 43), '
      'then every way still names the note, a thinking no step, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 14), [bc(43)]);

        expect(
          [ways.named, ways.page],
          [everyWay(words(note14)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn at its first note (pn 1 to 14), '
      'when a script that searches its tools runs, and its output comes (pn 16 and 18), '
      'then every way still names the note, never the script\'s source, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 14), pns(16, 18));

        expect(
          [ways.named, ways.page],
          [everyWay(words(note14)), ways.liveRun],
        );
      },
    );

    test(
      'Given a turn at its second note (pn 1 to 21), '
      'when a script calls the probe\'s MCP tool, and its item lands (pn 22 to 24), '
      'then every way names the tool\'s argument, `hello`, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 21), pns(22, 24));

        expect(
          [ways.named, ways.page],
          [everyWay(call('hello', echo, running: false)), ways.liveRun],
        );
      },
    );
  });

  group('From a call running:', () {
    test(
      'Given the call of `ls` running after a note (pn 1 to 14 and 36), '
      'when its record lands (pn 38), '
      'then every way names its record, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...pns(1, 14), pn(36)], [pn(38)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call('ls', recordLs, running: false)), ways.liveRun],
        );
      },
    );

    test(
      'Given the call of `sleep 15; echo probe-done` running (bc 1 to 18), '
      'when its output comes, naming session 81943 (bc 19 and 20), '
      'then every way names that call, ended, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 18), bcs(19, 20));

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep15, call15, running: false)), ways.liveRun],
        );
      },
    );

    test(
      'Given the call of `ls` running after a note (pn 1 to 14 and 36), '
      'when its output comes with no item of its own (pn 39), '
      'then every way names that call, ended, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...pns(1, 14), pn(36)], [pn(39)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call('ls', callLs, running: false)), ways.liveRun],
        );
      },
    );
  });

  group('From a call it ran:', () {
    test(
      'Given `sleep 10; echo waited` left running, session 9292, then a script that builds `ls` in a variable, and the record of `ls` (bc 1 to 17, 39 and 41, pn 36 so written, and pn 38), '
      'when the record of `sleep 10; echo waited` lands, late (bc 47), '
      'then every way names the record of `ls`, its page\'s run the live tail\'s, the late record no step on both.',
      () async {
        final built = pn(36).replaceFirst(
          r'const r = await tools.exec_command({cmd:\"ls\",',
          r'const command = \"ls\";\nconst r = await tools.exec_command({cmd: command,',
        );

        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), built, pn(38)],
          [bc(47)],
        );

        expect(
          [
            ways.named,
            ways.page,
            ways.page.singleWhere((marks) => marks.id == record10).noStep,
          ],
          [everyWay(call('ls', recordLs, running: false)), ways.liveRun, true],
        );
      },
    );

    test(
      'Given `sleep 15; echo probe-done` left running, session 81943 (bc 1 to 20), '
      'when a note comes (pn 20), '
      'then every way names the note, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 20), [pn(20)]);

        expect(
          [ways.named, ways.page],
          [everyWay(words(note20)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 15; echo probe-done` left running, session 81943 (bc 1 to 20), '
      'when the call of `sleep 10; echo waited` starts (bc 39), '
      'then every way names that call running, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 20), [bc(39)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep10, call10, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292 (bc 1 to 17, 39 and 41), '
      'when its poll of session 9292 comes (bc 45), '
      'then every way names `sleep 10; echo waited`, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...bcs(1, 17), bc(39), bc(41)], [bc(45)]);

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292 (bc 1 to 17, 39 and 41), '
      'when a thinking comes (bc 43), '
      'then every way still names that call, ended, a thinking no step, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...bcs(1, 17), bc(39), bc(41)], [bc(43)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep10, call10, running: false)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 15; echo probe-done` left running, session 81943, then `sleep 10; echo waited` left running after it, session 9292 (bc 1 to 20, 39 and 41), '
      'when the record of `sleep 15; echo probe-done` lands, late (bc 29), '
      'then every way still names `sleep 10; echo waited`, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...bcs(1, 20), bc(39), bc(41)], [bc(29)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep10, call10, running: false)), ways.liveRun],
        );
      },
    );

    test(
      'Given the call of `ls` and its record after a note (pn 1 to 14, 36 and 38), '
      'when the call\'s output comes after its record (pn 39), '
      'then every way still names its record, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...pns(1, 14), pn(36), pn(38)], [pn(39)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call('ls', recordLs, running: false)), ways.liveRun],
        );
      },
    );
  });

  group('From a poll:', () {
    test(
      'Given a cell running `sleep 20; echo finished` past its yield, session 93456 (cc 1 to 20), '
      'when its wait comes (cc 26), '
      'then every way names `sleep 20; echo finished`, as a poll of it, never the wait\'s arguments, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(ccs(1, 20), [cc(26)]);

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep20, wait26, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given a cell running `sleep 30; echo finished > done.txt` past its yield, its exec call\'s output naming no session, and its wait (cl 1 to 17, 18 without session 56060, and 19 to 25), '
      'when the wait\'s output names session 56060 first (cl 26), '
      'then every way names `sleep 30; echo finished > done.txt` as the wait\'s, its exec call standing, ended, in the page\'s run, the live tail\'s and the restarted tail\'s.',
      () async {
        final ways = await waysOf(
          [
            ...cls(1, 17),
            cl(18).replaceFirst(r'\"session_id\":56060,', ''),
            ...cls(19, 25),
          ],
          [cl(26)],
        );

        const ended = (id: call30, running: false, noStep: null, waitsOn: null);
        expect(
          [ways.named, ways.page, ways.liveRun, ways.restartRun],
          [
            everyWay(waits(sleep30, wait24, running: false)),
            [ended],
            [ended],
            [ended],
          ],
        );
      },
    );

    test(
      'Given a cell running `sleep 30; echo finished > done.txt` past its yield, its exec call\'s output naming no session (cl 1 to 17, and 18 without session 56060), then `ls` run to its record (pn 36, 38 and 39), and the cell\'s wait (cl 24), '
      'when the wait\'s output names session 56060 first (cl 26), '
      'then the cell\'s call stands, ended, before `ls`\'s record in the page\'s run, the live tail\'s and the restarted tail\'s, as the agent wrote them.',
      () async {
        String at(String line, String time) =>
            edited(line, (json) => json['timestamp'] = time);
        final ways = await waysOf(
          [
            ...cls(1, 17),
            cl(18).replaceFirst(r'\"session_id\":56060,', ''),
            at(pn(36), '2026-12-06T20:20:54.100Z'),
            at(pn(38), '2026-12-06T20:20:54.400Z'),
            at(pn(39), '2026-12-06T20:20:54.500Z'),
            cl(24),
          ],
          [cl(26)],
        );

        const run = [
          (id: call30, running: false, noStep: null, waitsOn: null),
          (id: recordLs, running: false, noStep: null, waitsOn: null),
        ];
        expect([ways.page, ways.liveRun, ways.restartRun], [run, run, run]);
      },
    );

    test(
      'Given a cell running `sleep 30; echo finished > done.txt` past its yield, session 56060 (cl 1 to 18), its wait, whose output names a second command, session 56061 (cl 24, and 26 naming session 56061), and a later wait on it whose output says its script completed, naming no session (cc 38, and 41 without session 93456), '
      'when the first command\'s record lands (cl 33), '
      'then the cell\'s call stands, ended, in the page\'s run, the live tail\'s and the restarted tail\'s, its second command still running.',
      () async {
        String at(String line, String time) =>
            edited(line, (json) => json['timestamp'] = time);
        final ways = await waysOf(
          [
            ...cls(1, 18),
            cl(24),
            cl(26).replaceAll('56060', '56061'),
            at(cc(38), '2026-12-06T20:21:00.000Z'),
            at(
              cc(41).replaceAll(r'\"session_id\":93456,', ''),
              '2026-12-06T20:21:01.000Z',
            ),
          ],
          [cl(33)],
        );

        const run = [
          (id: call30, running: false, noStep: null, waitsOn: null),
          (id: record30, running: false, noStep: null, waitsOn: null),
        ];
        expect([ways.page, ways.liveRun, ways.restartRun], [run, run, run]);
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292 (bc 1 to 44), and a code mode poll of it, given a yield of a second (bc 45), whose script runs on past it as cell 1 (cl 18\'s first part, as the poll\'s output), '
      'when a wait on cell 1 comes (cl 24), '
      'then every way names `sleep 10; echo waited`, as the wait\'s poll of it, its page\'s run the live tail\'s.',
      () async {
        final poll = edited(bc(45), (json) {
          final payload = json['payload'] as Map<String, dynamic>;
          payload['input'] =
              '// @exec: {"yield_time_ms": 1000}\n${payload['input']}';
        });
        final ranOn = edited(cl(18), (json) {
          json['timestamp'] = '2026-11-10T21:06:54.600Z';
          final output = json['payload'] as Map<String, dynamic>;
          output['call_id'] = poll10;
          output['output'] = [(output['output'] as List).first];
        });
        final wait = edited(cl(24), (json) {
          json['timestamp'] = '2026-11-10T21:06:55.000Z';
        });
        final ways = await waysOf([...bcs(1, 44), poll, ranOn], [wait]);

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, wait24, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, a thinking and its poll (bc 1 to 17, 39, 41, 43 and 45), '
      'when its record lands before any other step (bc 47), '
      'then every way names its record, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(43), bc(45)],
          [bc(47)],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep10, record10, running: false)), ways.liveRun],
        );
      },
    );

    group(
      'Given `sleep 10; echo waited` left running, session 9292, then `sleep 15; echo probe-done`, session 81943, and the poll of session 9292 (bc 1 to 17, 39, 41, 18, 20 and 45), '
      'when the poll\'s own output comes while both still run (bc 48), as case A,',
      () {
        late Ways ways;

        setUpAll(() async {
          ways = await waysOf(
            [...bcs(1, 17), bc(39), bc(41), bc(18), bc(20), bc(45)],
            [bc(48)],
          );
        });

        test(
          'then every way still names `sleep 10; echo waited`, its page\'s run the live tail\'s.',
          () {
            expect(
              [ways.named, ways.page],
              [everyWay(waits(sleep10, poll10, running: false)), ways.liveRun],
            );
          },
        );

        test(
          'then the page\'s calls, as an app from before reads them, hold no poll, their newest the call of `sleep 15; echo probe-done`, standing ended, which names that app\'s line.',
          () {
            expect(ways.page, [
              (id: call10, running: false, noStep: null, waitsOn: null),
              (id: call15, running: false, noStep: null, waitsOn: null),
            ]);
          },
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, then `sleep 15; echo probe-done`, session 81943, and the poll of session 9292 (bc 1 to 17, 39, 41, 18, 20 and 45), '
      'when the record of `sleep 15; echo probe-done` lands (bc 29), '
      'then every way still names `sleep 10; echo waited`, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(18), bc(20), bc(45)],
          [bc(29)],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, and its poll (bc 1 to 17, 39, 41 and 45), '
      'when a note comes (pn 20), '
      'then every way names the note, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(45)],
          [
            pn(20),
          ],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(words(note20)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, and its poll (bc 1 to 17, 39, 41 and 45), '
      'when the call of `sleep 15; echo probe-done` starts (bc 18), '
      'then every way names that call running, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(45)],
          [
            bc(18),
          ],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep15, call15, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, and its poll (bc 1 to 17, 39, 41 and 45), '
      'when a thinking comes (bc 50), '
      'then every way still names `sleep 10; echo waited`, a thinking no step, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(45)],
          [
            bc(50),
          ],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );
  });

  group('Across a restart (design page 60):', () {
    test(
      'Given the call of `sleep 10; echo waited` made before a restart (bc 1 to 17 and 39), '
      'when its output, naming session 9292, comes after it (bc 41), as case B, '
      'then every way names that call, ended, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf([...bcs(1, 17), bc(39)], [bc(41)]);

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep10, call10, running: false)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited`, session 9292, then `sleep 15; echo probe-done`, session 81943, left running before a restart (bc 1 to 17, 39, 41, 18 and 20), '
      'when the poll of session 9292 comes after it (bc 45), as case C, '
      'then every way names `sleep 10; echo waited`, not the newest, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(18), bc(20)],
          [bc(45)],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(waits(sleep10, poll10, running: true)), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, and a thinking before a restart (bc 1 to 17, 39, 41 and 43), '
      'when its record lands after it (bc 47), as case D, '
      'then every way names its record, the run drawing that command once, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(43)],
          [bc(47)],
        );

        expect(
          [ways.named, ways.page],
          [everyWay(call(sleep10, record10, running: false)), ways.liveRun],
        );
      },
    );
  });

  group('By page (design page 60):', () {
    group(
      'Given `sleep 10; echo waited`, session 9292, then `sleep 15; echo probe-done`, session 81943, left running, and the poll of session 9292 (bc 1 to 17, 39, 41, 18, 20 and 45),',
      () {
        late ({String path, List<int> starts}) rollout;

        setUpAll(() async {
          rollout = await rolloutOf([
            ...bcs(1, 17),
            bc(39),
            bc(41),
            bc(18),
            bc(20),
            bc(45),
          ]);
        });

        test(
          'when its newest page, begun after the call of `sleep 10; echo waited`, at the call of `sleep 15; echo probe-done`, is read, as case F, '
          'then the poll on it waits on `sleep 10; echo waited`.',
          () async {
            final items = await pageAt(rollout.path, from: rollout.starts[19]);

            expect(
              items.singleWhere((item) => item.id == poll10).waitsOn,
              sleep10,
            );
          },
        );

        test(
          'when the line is named through its newest page, begun after the call of `sleep 10; echo waited`, at the call of `sleep 15; echo probe-done`, as case F, '
          'then it names the poll waiting on `sleep 10; echo waited`, as live.',
          () async {
            final named = await namedFromPage(
              rollout.path,
              from: rollout.starts[19],
            );

            expect(named, waits(sleep10, poll10, running: true));
          },
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, a thinking, then its record (bc 1 to 17, 39, 41, 43 and 47), '
      'when the page that ends before its record and the page from it are read, the older with nothing read past its end, as case G, '
      'then the call is drawn on neither, its record once, a step.',
      () async {
        final rollout = await rolloutOf([
          ...bcs(1, 17),
          bc(39),
          bc(41),
          bc(43),
          bc(47),
        ]);

        final older = await pageAt(
          rollout.path,
          to: rollout.starts[20],
          lookAhead: 0,
        );
        final newer = await pageAt(rollout.path, from: rollout.starts[20]);

        expect(
          [
            for (final item in [...older, ...newer])
              if (item.id == call10 || item.id == record10)
                (item.id, item.noStep),
          ],
          [(record10, null)],
        );
      },
    );

    test(
      'Given the call of `sleep 10; echo waited`, its output naming session 9292 grown past what a page reads past its end, 320 KB of log lines, then its record (bc 1 to 17, 39, 41 so grown, and 47), '
      'when the page that ends before that output and the page from it are read, as case G, '
      'then the call is drawn on neither, its record once.',
      () async {
        final grown = bc(41).replaceFirst(
          r'\"output\":\"\"',
          '\\"output\\":\\"${r'log line\\n' * 32000}\\"',
        );
        final rollout = await rolloutOf([...bcs(1, 17), bc(39), grown, bc(47)]);

        final older = await pageAt(rollout.path, to: rollout.starts[18]);
        final newer = await pageAt(rollout.path, from: rollout.starts[18]);

        expect(
          [
            for (final item in [...older, ...newer])
              if (item.id == call10 || item.id == record10) item.id,
          ],
          [record10],
        );
      },
    );

    test(
      'Given `sleep 10; echo waited` left running, session 9292, its poll, the poll\'s output naming it still running, then `sleep 15; echo probe-done` left running (bc 1 to 17, 39, 41, 45, the output of 41 given the poll\'s id, 18 and 20), '
      'when the record of `sleep 10; echo waited` lands, late (bc 47), as case L, '
      'then every way names `sleep 15; echo probe-done`, the newer call, its page\'s run the live tail\'s, the record no step on both.',
      () async {
        final pollsOutput = bc(41).replaceFirst(call10, poll10);

        final ways = await waysOf(
          [...bcs(1, 17), bc(39), bc(41), bc(45), pollsOutput, bc(18), bc(20)],
          [bc(47)],
        );

        expect(
          [
            ways.named,
            ways.page,
            ways.page.singleWhere((marks) => marks.id == record10).noStep,
          ],
          [everyWay(call(sleep15, call15, running: false)), ways.liveRun, true],
        );
      },
    );
  });

  test(
    'In a side thread: Given a turn ended (bc 1 to 28), and your prompt tagged with the chat\'s thread t4, its id 44, going in (bc 30 to 33, and 34 tagged), '
    'when a note and the call of `sleep 10; echo waited` come (pn 14, then bc 39), '
    'then every way names that call running in thread 44, its page\'s run the live tail\'s.',
    () async {
      final tagged = bc(34).replaceFirst(
        '"text":"Run the shell command',
        '"text":"[thread t4 · Parser] Run the shell command',
      );

      final ways = await waysOf(
        [...bcs(1, 28), ...bcs(30, 33), tagged],
        [pn(14), bc(39)],
        threadOf: (number) => number == 4 ? (id: 44, words: null) : null,
      );

      expect(
        [ways.named, ways.page],
        [
          everyWay(call(sleep10, call10, running: true, thread: 44)),
          ways.liveRun,
        ],
      );
    },
  );

  group('Out of a turn:', () {
    test(
      'Given L220\'s turn through its last call\'s output (pn 1 to 40), '
      'when its answer and its end come (pn 41 to 45), '
      'then no way names anything, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(pns(1, 40), pns(41, 45));

        expect(
          [ways.named, ways.page],
          [everyWay(null), ways.liveRun],
        );
      },
    );

    test(
      'Given `sleep 15; echo probe-done` left running, session 81943, the turn at its answer (bc 1 to 27), '
      'when its end comes (bc 28), '
      'then no way names anything, its page\'s run the live tail\'s.',
      () async {
        final ways = await waysOf(bcs(1, 27), [bc(28)]);

        expect(
          [ways.named, ways.page],
          [everyWay(null), ways.liveRun],
        );
      },
    );
  });
}
