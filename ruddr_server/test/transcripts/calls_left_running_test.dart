import 'dart:io';

import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';

/// A Codex call that leaves its command running stands in the run, ended,
/// until the command's record takes its place, a record no step of its
/// agent's (S321; chat.md, *Its next step*, 3), as S58's probe rollout tells
/// it (codex/background_commands.jsonl): its exec call's output names the
/// session its command runs on, and the command's CommandExecution, written
/// once it ends, names that session too. The live tail draws it so, and a
/// page read back does too.
void main() {
  const codex = CodexAdapter();
  const rollout = 'codex/background_commands.jsonl';

  /// The probe's lines from [from] to [to], counting from 1.
  List<String> lines(int from, int to) =>
      fixtureLines(rollout).sublist(from - 1, to);

  /// Line [number] of the probe's rollout, counting from 1.
  String line(int number) => fixtureLines(rollout)[number - 1];

  // The probe's `sleep 15; echo probe-done`: its exec call (line 18), its
  // output naming session 81943 (line 20), its CommandExecution, after its
  // turn ended (line 29).
  const firstCall = 'call_a007d8021d1c4145ad166d0e5ba29613';
  const firstRecord = 'exec-f8bea8b8-62e2-4286-b662-327ce39a5048';
  // Its `sleep 10; echo waited`: its exec call (line 39), its output naming
  // session 9292 (line 41), its write_stdin poll of it (line 45), its
  // CommandExecution (line 47) and the poll's output (line 48).
  const secondCall = 'call_58dfd6bb0c8f4717b8687dc01676d7f8';
  const poll = 'call_54b03d5297bd43f1a482c53df0164abf';
  const secondRecord = 'exec-ba64d924-2c18-446f-ac10-58584b705047';

  /// A tail following a scratch rollout from its start, [written] into it
  /// as the agent writes, and told; then the events it tells from there on,
  /// as they come. It closes after the test.
  Future<(ChatTail, List<TailEvent>, String)> tailOf(
    List<String> written,
  ) async {
    final path = '${(await scratchFolder()).path}/rollout.jsonl';
    await File(path).writeAsString('');
    final tail = ChatTail(adapter: codex, key: 'codex', path: path);
    final events = <TailEvent>[];
    final subscription = tail.events.listen(events.add);
    addTearDown(() async {
      await subscription.cancel();
      await tail.close();
    });
    await tail.ready;
    await appendLines(path, written);
    // A tail is ready before its follower first looks at its file, and until
    // then caughtUp reads nothing: its first items say it follows the file.
    await until(
      () => events.whereType<TailItems>().isNotEmpty,
      what: 'the tail to follow its rollout',
    );
    await tail.caughtUp();
    events.clear();
    return (tail, events, path);
  }

  /// The items [events] told, oldest first, and the ids they took away.
  ({List<ChatItem> items, List<String> removed}) toldIn(
    List<TailEvent> events,
  ) => (
    items: [
      for (final event in events)
        if (event is TailItems) ...event.items,
    ],
    removed: [
      for (final event in events)
        if (event is TailItems) ...event.removedIds,
    ],
  );

  /// The newest page of a scratch rollout holding [written], read in
  /// windows of [window] bytes.
  Future<List<ChatItem>> pageOf(
    List<String> written, {
    int window = 1024 * 1024,
  }) async {
    final path = '${(await scratchFolder()).path}/rollout.jsonl';
    await writeLines(path, written);
    final page = await TranscriptPager(
      adapter: codex,
      window: window,
      firstWindow: window,
    ).page([TranscriptFile(key: 'codex', path: path)]);
    return page.items;
  }

  group(
    'Given a tail following the probe\'s rollout through its exec call of `sleep 15; echo probe-done` (lines 1 to 19),',
    () {
      late ChatTail tail;
      late List<TailEvent> events;
      late String path;

      setUp(() async {
        (tail, events, path) = await tailOf(lines(1, 19));
      });

      test(
        'when its output, naming session 81943, is written (line 20), '
        'then the call stands, ended, its command left running.',
        () async {
          await appendLines(path, [line(20)]);
          await tail.caughtUp();

          final told = toldIn(events);
          expect(
            [
              for (final item in told.items)
                if (item.id == firstCall) item.running,
            ],
            [false],
          );
          expect(told.removed, isNot(contains(firstCall)));
        },
      );

      test(
        'when its output and then its CommandExecution are written, before any other step of its agent\'s (lines 20 and 29), '
        'then the CommandExecution takes the call\'s place, a step of its agent\'s, as the call was.',
        () async {
          await appendLines(path, [line(20), line(29)]);
          await tail.caughtUp();

          final told = toldIn(events);
          expect(
            (
              gone: told.removed.contains(firstCall),
              noStep: told.items.singleWhere((i) => i.id == firstRecord).noStep,
            ),
            (gone: true, noStep: null),
          );
        },
      );

      test(
        'when its output, the rest of its turn, a note and its end among it, and its CommandExecution are written (lines 20 to 29), '
        'then the CommandExecution takes the call\'s place, no step of its agent\'s.',
        () async {
          await appendLines(path, lines(20, 29));
          await tail.caughtUp();

          final told = toldIn(events);
          expect(
            (
              gone: told.removed.contains(firstCall),
              noStep: told.items.singleWhere((i) => i.id == firstRecord).noStep,
            ),
            (gone: true, noStep: true),
          );
        },
      );
    },
  );

  test(
    'Given a tail following the probe\'s rollout through the output of its exec call of `sleep 10; echo waited`, naming session 9292, and a reasoning of its agent\'s since (lines 1 to 44), '
    'when its write_stdin poll of session 9292, the command\'s CommandExecution and the poll\'s output are written (lines 45 to 48), '
    'then the poll goes with its output, and the CommandExecution takes the call\'s place, a step of its agent\'s, as its poll was.',
    () async {
      final (tail, events, path) = await tailOf(lines(1, 44));

      await appendLines(path, lines(45, 48));
      await tail.caughtUp();

      final told = toldIn(events);
      expect(told.removed, containsAll([secondCall, poll]));
      expect(
        told.items.singleWhere((i) => i.id == secondRecord).noStep,
        isNull,
      );
    },
  );

  test(
    'Given a tail following the probe\'s rollout through `sleep 10; echo waited` left running, naming session 9292, then `sleep 15; echo probe-done` left running after it, naming session 81943, and the write_stdin poll of session 9292 (lines 1 to 17, 39, 41, 18, 20 and 45), '
    'when the CommandExecution of `sleep 15; echo probe-done` is written (line 29), '
    'then the poll stays its agent\'s latest step, the CommandExecution taking its call\'s place, no step of its agent\'s.',
    () async {
      final (tail, events, path) = await tailOf([
        ...lines(1, 17),
        line(39),
        line(41),
        line(18),
        line(20),
        line(45),
      ]);

      await appendLines(path, [line(29)]);
      await tail.caughtUp();

      final told = toldIn(events);
      expect(
        (
          gone: told.removed.contains(firstCall),
          noStep: told.items.singleWhere((i) => i.id == firstRecord).noStep,
          pollGone: told.removed.contains(poll),
        ),
        (gone: true, noStep: true, pollGone: false),
      );
    },
  );

  test(
    'Given a tail following the probe\'s rollout through `sleep 10; echo waited` left running, its exec call and its output naming session 9292, then `sleep 15; echo probe-done` left running after it, naming session 81943 (lines 1 to 17, 39, 41, 18 and 20), '
    'when its write_stdin poll of session 9292 is written (line 45), '
    'then the poll waits on `sleep 10; echo waited`, the command of the session it polls, not the newest.',
    () async {
      final (tail, events, path) = await tailOf([
        ...lines(1, 17),
        line(39),
        line(41),
        line(18),
        line(20),
      ]);

      await appendLines(path, [line(45)]);
      await tail.caughtUp();

      expect(
        toldIn(events).items.singleWhere((i) => i.id == poll).waitsOn,
        'sleep 10; echo waited',
      );
    },
  );

  test(
    'Given a tail following the probe\'s rollout through its exec call of `sleep 15; echo probe-done` (lines 1 to 19), '
    'when its CommandExecution comes before the output naming its session (line 29, then line 20), as a command its call waited on, '
    'then the call goes with its output, the CommandExecution standing for it, a step\'s.',
    () async {
      final (tail, events, path) = await tailOf(lines(1, 19));

      await appendLines(path, [line(29), line(20)]);
      await tail.caughtUp();

      final told = toldIn(events);
      expect(
        (
          gone: told.removed.contains(firstCall),
          noStep: told.items.singleWhere((i) => i.id == firstRecord).noStep,
        ),
        (gone: true, noStep: null),
      );
    },
  );

  test(
    'Given the probe\'s rollout to its first turn\'s end, `sleep 15; echo probe-done` left running past its exec call (lines 1 to 28), '
    'when its newest page is read, '
    'then it draws the call, ended.',
    () async {
      final items = await pageOf(lines(1, 28));

      expect(
        [
          for (final item in items)
            if (item.id == firstCall) item.running,
        ],
        [false],
      );
    },
  );

  test(
    'Given the probe\'s rollout through the CommandExecution of `sleep 15; echo probe-done` (lines 1 to 29), '
    'when its newest page is read, '
    'then the CommandExecution takes the call\'s place, no step of its agent\'s.',
    () async {
      final items = await pageOf(lines(1, 29));

      expect(
        (
          call: items.any((item) => item.id == firstCall),
          noStep: items.singleWhere((i) => i.id == firstRecord).noStep,
        ),
        (call: false, noStep: true),
      );
    },
  );

  test(
    'Given the probe\'s rollout through the CommandExecution of `sleep 15; echo probe-done` (lines 1 to 29), '
    'when its newest page is read a window of 1 KiB at a time, the CommandExecution in a newer window than the call\'s output, '
    'then the CommandExecution is no step of its agent\'s still.',
    () async {
      final items = await pageOf(lines(1, 29), window: 1024);

      expect(items.singleWhere((i) => i.id == firstRecord).noStep, isTrue);
    },
  );

  test(
    'Given the probe\'s rollout through the output of its exec call of `sleep 15; echo probe-done`, naming session 81943, then its CommandExecution, before any other step of its agent\'s (lines 1 to 20, then 29), '
    'when its newest page is read, '
    'then the CommandExecution takes the call\'s place, a step of its agent\'s, as the call was.',
    () async {
      final items = await pageOf([...lines(1, 20), line(29)]);

      expect(
        (
          call: items.any((item) => item.id == firstCall),
          noStep: items.singleWhere((i) => i.id == firstRecord).noStep,
        ),
        (call: false, noStep: null),
      );
    },
  );

  test(
    'Given the probe\'s rollout through `sleep 10; echo waited` left running, naming session 9292, then `sleep 15; echo probe-done` left running after it, and the write_stdin poll of session 9292, still running (lines 1 to 17, 39, 41, 18, 20 and 45), '
    'when its newest page is read, '
    'then the poll waits on `sleep 10; echo waited`, the command of the session it polls, not the newest.',
    () async {
      final items = await pageOf([
        ...lines(1, 17),
        line(39),
        line(41),
        line(18),
        line(20),
        line(45),
      ]);

      expect(
        items.singleWhere((i) => i.id == poll).waitsOn,
        'sleep 10; echo waited',
      );
    },
  );

  test(
    'Given the probe\'s rollout through `sleep 10; echo waited` left running, naming session 9292, then `sleep 15; echo probe-done` left running after it, the write_stdin poll of session 9292, and the CommandExecution of `sleep 15; echo probe-done` (lines 1 to 17, 39, 41, 18, 20, 45 and 29), '
    'when its newest page is read, '
    'then the poll stays its agent\'s latest step, waiting on `sleep 10; echo waited`, the CommandExecution no step of its agent\'s.',
    () async {
      final items = await pageOf([
        ...lines(1, 17),
        line(39),
        line(41),
        line(18),
        line(20),
        line(45),
        line(29),
      ]);

      expect(
        (
          noStep: items.singleWhere((i) => i.id == firstRecord).noStep,
          waitsOn: items.singleWhere((i) => i.id == poll).waitsOn,
        ),
        (noStep: true, waitsOn: 'sleep 10; echo waited'),
      );
    },
  );

  test(
    'Given the probe\'s rollout through the output of its exec call of `sleep 10; echo waited`, naming session 9292, a reasoning of its agent\'s since, its write_stdin poll of session 9292, the command\'s CommandExecution and the poll\'s output (lines 1 to 48), '
    'when its newest page is read, '
    'then the CommandExecution takes the call\'s place, a step of its agent\'s, as its poll was.',
    () async {
      final items = await pageOf(lines(1, 48));

      expect(
        (
          call: items.any((item) => item.id == secondCall),
          poll: items.any((item) => item.id == poll),
          noStep: items.singleWhere((i) => i.id == secondRecord).noStep,
        ),
        (call: false, poll: false, noStep: null),
      );
    },
  );

  test(
    'Given the probe\'s rollout through its exec call of `sleep 15; echo probe-done`, its CommandExecution, then the output naming its session (lines 1 to 19, 29, then 20), as a command its call waited on, '
    'when its newest page is read, '
    'then the CommandExecution stands for the call, a step\'s.',
    () async {
      final items = await pageOf([...lines(1, 19), line(29), line(20)]);

      expect(
        (
          call: items.any((item) => item.id == firstCall),
          noStep: items.singleWhere((i) => i.id == firstRecord).noStep,
        ),
        (call: false, noStep: null),
      );
    },
  );
}
