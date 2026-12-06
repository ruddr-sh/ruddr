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
/// and `ls`, its call at 36, its record at 38 and its output at 39.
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

  group('Into a turn:', () {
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
        threadIdOf: (number) => number == 4 ? 44 : null,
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
