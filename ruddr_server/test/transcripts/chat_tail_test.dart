import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/transcripts/line_machine.dart'
    show CommandLedger;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePrompt;
import '../hc/support/waits.dart';
import 'support/fixtures.dart';

void main() {
  const claude = ClaudeAdapter();
  const codex = CodexAdapter();

  /// [tail]'s events as they come, each given to [hearing] first when
  /// given, as it's told; the tail closes after the test.
  List<TailEvent> collect(
    ChatTail tail, {
    void Function(TailEvent event)? hearing,
  }) {
    final events = <TailEvent>[];
    final subscription = tail.events.listen((event) {
      hearing?.call(event);
      events.add(event);
    });
    addTearDown(() async {
      await subscription.cancel();
      await tail.close();
    });
    return events;
  }

  List<ChatItem> tailItems(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.items,
  ];

  List<String> removedIds(List<TailEvent> events) => [
    for (final event in events)
      if (event is TailItems) ...event.removedIds,
  ];

  /// Appends [lines] a few at a time, as an agent writes.
  Future<void> appendInBursts(String path, List<String> lines) async {
    for (var i = 0; i < lines.length; i += 7) {
      await appendLines(path, lines.skip(i).take(7));
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  final enqueuedAt = DateTime.utc(2026, 11, 7, 7, 4, 45, 641);
  final queuedId = 'live:q:${enqueuedAt.millisecondsSinceEpoch}';

  test(
    'Given a tail that asks whether Ruddr typed what Claude queues, '
    'when it reads at once your "Continue", which Claude took, and your "Continue" again, which Claude queued, '
    'then it has told the first by the time it asks of the second (S857).',
    () async {
      final path = '${(await scratchFolder()).path}/twice.jsonl';
      await File(path).writeAsString('');
      final told = <String>[];
      final tail = ChatTail(
        adapter: claude,
        key: 'twice',
        path: path,
        typedByRuddr: (words, at, place, {bool asWritten = false}) {
          told.add('asks of $words');
          return true;
        },
      );
      collect(
        tail,
        hearing: (event) => told.addAll([
          if (event case TailItems(:final items))
            for (final item in items)
              item.queued ? 'queued ${item.text}' : 'took ${item.text}',
        ]),
      );
      await tail.ready;

      await appendLines(path, [
        claudePrompt('prompt-1', 'Continue', enqueuedAt),
        claudeEnqueue('Continue', enqueuedAt.add(const Duration(seconds: 1))),
      ]);
      await until(() => told.length >= 3, what: 'both told');

      expect(told, ['took Continue', 'asks of Continue', 'queued Continue']);
    },
  );

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/mid.jsonl';
      await File(path).writeAsString('');
      final tail = ChatTail(
        adapter: claude,
        key: 'mid',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
    });

    group(
      'when the agent writes the mid-turn probe session into it,',
      () {
        setUpAll(() async {
          await appendInBursts(path, fixtureLines('claude/mid_turn.jsonl'));
          await until(() => events.whereType<TailTurnFinished>().isNotEmpty);
        });

        test(
          'then every item of the session comes once, in order, with the queued message after the result it was sent during.',
          () {
            final drawn = [
              for (final item in itemsOf(
                entriesOf(claude, 'claude/mid_turn.jsonl'),
              ))
                item.id,
            ];
            final queuedAfter = drawn.indexOf(
              '0e2d50bc-2418-4090-bd83-6fe885539b8a',
            );

            expect(
              [for (final item in tailItems(events)) item.id],
              [
                ...drawn.take(queuedAfter + 1),
                queuedId,
                ...drawn.skip(queuedAfter + 1),
              ],
            );
          },
        );

        test('then the queued message shows as queued, with your text.', () {
          final queued = tailItems(
            events,
          ).firstWhere((item) => item.id == queuedId);

          expect(
            (queued.queued, queued.kind, queued.text, queued.at),
            (
              true,
              ChatItemKind.userText,
              'Also end your reply with the word blue.',
              enqueuedAt,
            ),
          );
        });

        test(
          'then the queued message goes as the queue gives it up, before the item that draws it where the agent read it.',
          () {
            final removal = events.indexWhere(
              (event) =>
                  event is TailItems && event.removedIds.contains(queuedId),
            );
            final drawn = events.indexWhere(
              (event) =>
                  event is TailItems &&
                  event.items.any(
                    (item) => item.id == 'cef7f697-0688-4247-8fab-2bc7050fc69a',
                  ),
            );

            expect(removedIds(events), [queuedId]);
            expect(removal, inInclusiveRange(0, drawn));
          },
        );

        test('then its turn finishes, with its duration.', () {
          expect(
            [
              for (final event in events)
                if (event is TailTurnFinished) event.duration?.inMilliseconds,
            ],
            [7511],
          );
        });

        test('then the agent\'s title comes.', () {
          expect(
            events.whereType<TailTitle>().map((event) => event.title).toSet(),
            {'Command_server directory entry counts'},
          );
        });
      },
    );
  });

  group(
    'Given a Claude transcript that ends just after a message was queued,',
    () {
      late String path;
      late List<String> rest;

      setUp(() async {
        path = '${(await scratchFolder()).path}/mid.jsonl';
        final lines = fixtureLines('claude/mid_turn.jsonl');
        final enqueue = lines.indexWhere((line) => line.contains('"enqueue"'));
        await writeLines(path, lines.take(enqueue + 1));
        rest = lines.skip(enqueue + 1).toList();
      });

      group('when a tail starts at its end,', () {
        late ChatTail tail;
        late List<TailEvent> events;
        late List<ChatItem> queuedAtStart;

        setUp(() async {
          tail = ChatTail(
            adapter: claude,
            key: 'mid',
            path: path,
            typedByRuddr: typedThroughHc,
          );
          events = collect(tail);
          await tail.ready;
          queuedAtStart = tail.queued;
        });

        test('then the message counts as queued already.', () {
          expect(
            [for (final item in queuedAtStart) (item.id, item.text)],
            [(queuedId, 'Also end your reply with the word blue.')],
          );
        });

        test(
          'and the rest of the session is written, '
          'then the queued message goes and the queue is empty.',
          () async {
            await appendInBursts(path, rest);
            await until(() => events.whereType<TailTurnFinished>().isNotEmpty);

            expect(removedIds(events), [queuedId]);
            expect(tail.queued, isEmpty);
          },
        );
      });

      group(
        'when a tail starts at its end, and the server stops before it has read back what runs there,',
        () {
          late List<TailEvent> events;
          var wentOn = false;

          setUp(() async {
            final running = Completer<CommandLedger?>();
            final tail = ChatTail(
              adapter: claude,
              key: 'mid',
              path: path,
              typedByRuddr: typedThroughHc,
              ledgerOf: (_) => running.future,
            );
            events = collect(tail);
            final waiting = tail.settled().then((_) => wentOn = true);
            tail.stopReading();
            await waiting;
            running.complete(null);
            await tail.close();
          });

          test('then who waits for it goes on (S828).', () {
            expect(wentOn, isTrue);
          });

          test('then it tells nothing, the queued message neither.', () {
            expect(events, isEmpty);
          });
        },
      );
    },
  );

  group('Given a tail following an empty Claude transcript,', () {
    late String path;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/twice.jsonl';
      await File(path).writeAsString('');
      final tail = ChatTail(
        adapter: claude,
        key: 'twice',
        path: path,
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
    });

    test(
      'when two messages are queued in the same millisecond, '
      'then they stay two, the second with a counter.',
      () async {
        String enqueue(String text) => jsonEncode({
          'type': 'queue-operation',
          'operation': 'enqueue',
          'timestamp': '2026-11-07T08:00:00.000Z',
          'content': text,
        });
        await appendLines(path, [enqueue('Same'), enqueue('Same')]);
        await until(() => tailItems(events).length == 2);
        final ms = DateTime.utc(2026, 11, 7, 8).millisecondsSinceEpoch;

        expect(
          [for (final item in tailItems(events)) item.id],
          ['live:q:$ms', 'live:q:$ms:1'],
        );
      },
    );
  });

  group('Given a tail following an empty Codex transcript,', () {
    late String path;
    late List<TailEvent> events;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/codex.jsonl';
      await File(path).writeAsString('');
      final tail = ChatTail(adapter: codex, key: 'codex', path: path);
      events = collect(tail);
      await tail.ready;
    });

    test(
      'when the agent writes the probe session into it, '
      'then each call comes running and goes after its output lands.',
      () async {
        await appendInBursts(path, fixtureLines('codex/main.jsonl'));
        await until(() => events.whereType<TailTurnFinished>().length == 5);
        final calls = [
          for (final item in tailItems(events))
            if (item.id.startsWith('call_')) item,
        ];

        expect(calls.length, 5);
        expect(calls.every((call) => call.running), isTrue);
        expect(removedIds(events), [for (final call in calls) call.id]);
      },
    );
  });

  group(
    'Given a tail following Codex 0.180\'s recording of a goal through its agent\'s call that meets it, still running,',
    () {
      const meets = 'call_24531d86b16147e79265cf98b5fccb69';
      late String path;
      late List<TailEvent> events;

      setUp(() async {
        path = '${(await scratchFolder()).path}/codex.jsonl';
        await writeLines(
          path,
          linesThrough('codex/goal_replaced.jsonl', meets),
        );
        final tail = ChatTail(adapter: codex, key: 'codex', path: path);
        events = collect(tail);
        await tail.ready;
      });

      test(
        'when its output is written, which says the goal is met, '
        'then the call goes, and the goal\'s line comes.',
        () async {
          final output = linesThrough(
            'codex/goal_replaced.jsonl',
            meets,
            nth: 2,
          ).last;

          await appendLines(path, [output]);
          await until(() => removedIds(events).isNotEmpty, what: 'its call');

          expect(removedIds(events), [meets]);
          expect(
            [for (final item in tailItems(events)) item.goalLine?.step],
            [GoalStep.met],
          );
        },
      );
    },
  );

  group(
    'Given L220\'s probe\'s Codex transcript through its fourth progress note, of 17:45:44.605, and the call of `ls` of 17:45:45.181 after it,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/codex.jsonl';
        await writeLines(
          path,
          linesThrough(
            'codex/progress_notes.jsonl',
            '"custom_tool_call"',
            nth: 4,
          ),
        );
      });

      test(
        'when a tail follows it from its end, as after a restart, '
        'then its words are none, the call naming its line (S321).',
        () async {
          final tail = ChatTail(adapter: codex, key: 'codex', path: path);
          collect(tail);
          await tail.ready;

          expect((tail.words, tail.step?.text), (null, 'ls'));
        },
      );
    },
  );

  group(
    'Given L220\'s probe\'s Codex transcript through its second progress note, of 17:45:40.963, and the script of 17:45:41.286 after it, which calls the probe\'s MCP tool and names no command,',
    () {
      late String path;

      setUp(() async {
        path = '${(await scratchFolder()).path}/codex.jsonl';
        await writeLines(
          path,
          linesThrough(
            'codex/progress_notes.jsonl',
            '"custom_tool_call"',
            nth: 2,
          ),
        );
      });

      test(
        'when a tail follows it from its end, as after a restart, '
        'then its words are still the second note\'s, the script no step, its source never named (S336).',
        () async {
          final tail = ChatTail(adapter: codex, key: 'codex', path: path);
          collect(tail);
          await tail.ready;

          expect(tail.words, 'I’ll send `hello` to the probe echo tool now.');
        },
      );
    },
  );

  group(
    'Given the Antigravity kit\'s turn through its call of `ls`, the step that calls it holding the words "I\'ll list them." (turn.jsonl\'s first two lines),',
    () {
      const antigravity = AntigravityAdapter();
      late String path;
      late List<String> turn;

      /// The kit's step that calls `ls`, made the next step, of 10:48:18,
      /// calling `ruddr state fact s1 'Lists' 'done'` alone, with no words.
      String factStep() {
        final step = jsonDecode(turn[1]) as Map<String, Object?>;
        return jsonEncode({
          ...step,
          'step_index': 5,
          'created_at': '2026-11-30T10:48:18Z',
          'tool_calls': [
            {
              'name': 'run_command',
              'args': {'CommandLine': "ruddr state fact s1 'Lists' 'done'"},
            },
          ],
        });
      }

      setUp(() async {
        path = '${(await scratchFolder()).path}/steps.jsonl';
        turn = fixtureLines('antigravity/turn.jsonl');
        await writeLines(path, [
          turn[0],
          jsonEncode({
            ...jsonDecode(turn[1]) as Map<String, Object?>,
            'content': 'I\'ll list them.',
          }),
        ]);
      });

      test(
        'when a tail follows it, and a step calling `ruddr state fact` alone, with no words, is written, '
        'then its words are none, that call its step (S321).',
        () async {
          final tail = ChatTail(
            adapter: antigravity,
            key: 'antigravity',
            path: path,
          );
          final events = collect(tail);
          await tail.ready;
          await appendLines(path, [factStep()]);
          await until(() => tailItems(events).isNotEmpty);

          expect(tail.words, isNull);
        },
      );

      test(
        'when a step calling `ruddr state fact` alone, with no words, is written, and a tail follows it from its end, as after a restart, '
        'then its words are none, that call its step (S321).',
        () async {
          await appendLines(path, [factStep()]);
          final tail = ChatTail(
            adapter: antigravity,
            key: 'antigravity',
            path: path,
          );
          collect(tail);
          await tail.ready;

          expect(tail.words, isNull);
        },
      );
    },
  );

  group('Given a tail at the end of the main Claude transcript,', () {
    late String folder;
    late List<TailEvent> events;
    late ChatTail tail;

    setUpAll(() async {
      folder = (await scratchFolder()).path;
      await File(fixture('claude/main.jsonl')).copy('$folder/main.jsonl');
      tail = ChatTail(
        adapter: claude,
        key: 'main',
        path: '$folder/main.jsonl',
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
      // What its start told, as what its open turn runs (S279), is before
      // the switch.
      events.clear();
    });

    group(
      'when /clear starts a new transcript, the tail switches to it and the agent writes it,',
      () {
        setUpAll(() async {
          await tail.switchTo(key: 'cleared', path: '$folder/cleared.jsonl');
          await File(
            fixture('claude/cleared.jsonl'),
          ).copy('$folder/cleared.jsonl');
          await until(() => events.whereType<TailTurnFinished>().isNotEmpty);
        });

        test('then the switch comes first, naming the new transcript.', () {
          expect(
            switch (events.first) {
              TailSwitched(:final key, :final path) => (key, path),
              _ => null,
            },
            ('cleared', '$folder/cleared.jsonl'),
          );
        });

        test(
          'then the new transcript\'s items come from its start, and none of the old one\'s.',
          () {
            expect(
              [for (final item in tailItems(events)) item.text],
              ['Reply with one word: cleared.', 'cleared.'],
            );
          },
        );
      },
    );
  });

  test(
    'Given a tail with no transcript yet, and one its agent has written already, '
    'when the tail moves to it and settles, '
    'then it has told what stands in it.',
    () async {
      final tail = ChatTail(adapter: claude, typedByRuddr: typedThroughHc);
      final events = collect(tail);
      await tail.ready;

      unawaited(
        tail.switchTo(key: 'cleared', path: fixture('claude/cleared.jsonl')),
      );
      await tail.settled();

      expect(
        [for (final item in tailItems(events)) item.text],
        ['Reply with one word: cleared.', 'cleared.'],
      );
    },
  );

  group(
    'Given a tail at the end of the main Claude transcript, '
    'and a listener noting, as each switch is told to it, the transcript the tail follows and where the tail is ready to read once it is,',
    () {
      late String folder;
      late ChatTail tail;
      final followed = <String?>[];
      final readyAt = <Future<int>>[];

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        await File(fixture('claude/main.jsonl')).copy('$folder/main.jsonl');
        tail = ChatTail(
          adapter: claude,
          key: 'main',
          path: '$folder/main.jsonl',
          typedByRuddr: typedThroughHc,
        );
        collect(
          tail,
          hearing: (event) {
            if (event is TailSwitched) {
              followed.add(tail.path);
              readyAt.add(tail.ready.then((_) => tail.readTo));
            }
          },
        );
        await tail.ready;
      });

      group(
        'when /clear starts a new transcript, its agent writes a turn there, and the tail switches to it,',
        () {
          late int readyTo;
          late int written;

          setUpAll(() async {
            await writeLines(
              '$folder/cleared.jsonl',
              fixtureLines('claude/cleared.jsonl'),
            );
            written = File('$folder/cleared.jsonl').lengthSync();
            await tail.switchTo(key: 'cleared', path: '$folder/cleared.jsonl');
            readyTo = await readyAt.single;
          });

          test(
            'then the listener finds the tail following the new transcript (S427).',
            () {
              expect(followed, ['$folder/cleared.jsonl']);
            },
          );

          test(
            'then the tail the listener waited for is ready where the new transcript ends (S427).',
            () {
              expect(readyTo, written);
            },
          );
        },
      );
    },
  );

  group(
    'Given a tail at the end of the main Claude transcript, '
    'and a listener writing a turn into the transcript /clear starts the moment a switch is told to it,',
    () {
      late String folder;
      late List<TailEvent> events;
      late ChatTail tail;

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        await File(fixture('claude/main.jsonl')).copy('$folder/main.jsonl');
        tail = ChatTail(
          adapter: claude,
          key: 'main',
          path: '$folder/main.jsonl',
          typedByRuddr: typedThroughHc,
        );
        events = collect(
          tail,
          hearing: (event) {
            if (event is TailSwitched) {
              File('$folder/cleared.jsonl').writeAsStringSync(
                [
                  for (final line in fixtureLines('claude/cleared.jsonl'))
                    '$line\n',
                ].join(),
              );
            }
          },
        );
        await tail.ready;
        // What its start told, as what its open turn runs (S279), is before
        // the switch.
        events.clear();
      });

      test(
        'when /clear starts that transcript and the tail switches to it, '
        'then the turn\'s items come after the switch, each once (S493).',
        () async {
          await tail.switchTo(key: 'cleared', path: '$folder/cleared.jsonl');
          await until(
            () => events.whereType<TailTurnFinished>().isNotEmpty,
            what: 'the end of the turn written at the switch',
          );

          expect(
            [
              for (final event in events)
                if (event is TailSwitched)
                  'switched'
                else if (event is TailItems)
                  for (final item in event.items) item.text,
            ],
            ['switched', 'Reply with one word: cleared.', 'cleared.'],
          );
        },
      );
    },
  );

  group(
    'Given a tail with no transcript yet, whose read of the commands left running fails at once,',
    () {
      late String folder;
      late ChatTail tail;
      late List<TailEvent> events;

      setUp(() async {
        folder = (await scratchFolder()).path;
        await File(fixture('claude/main.jsonl')).copy('$folder/main.jsonl');
        tail = ChatTail(
          adapter: claude,
          typedByRuddr: typedThroughHc,
          ledgerOf: (_) => throw const FileSystemException('unreadable'),
        );
        events = collect(tail);
      });

      test(
        'when it switches to its first transcript, '
        'then the switch is told before what its open turn runs (S427).',
        () async {
          await tail.switchTo(key: 'main', path: '$folder/main.jsonl');

          expect(
            [for (final event in events.take(2)) event.runtimeType],
            [TailSwitched, TailCallsRunning],
          );
        },
      );
    },
  );

  group('Given a tail at the end of the transcript /clear started,', () {
    late String folder;
    late List<TailEvent> events;
    late ChatTail tail;

    setUpAll(() async {
      folder = (await scratchFolder()).path;
      await File(fixture('claude/cleared.jsonl')).copy('$folder/cleared.jsonl');
      tail = ChatTail(
        adapter: claude,
        key: 'cleared',
        path: '$folder/cleared.jsonl',
        typedByRuddr: typedThroughHc,
      );
      events = collect(tail);
      await tail.ready;
      // What its start told, as what its open turn runs (S279), is before
      // the switch.
      events.clear();
    });

    test(
      'when a resume switches it to the earlier transcript, which already exists, and the agent writes a line there, '
      'then only that new line comes, after the switch.',
      () async {
        final lines = fixtureLines('claude/main.jsonl');
        final last = lines.lastIndexWhere(
          (line) => line.contains('"assistant"'),
        );
        await writeLines('$folder/main.jsonl', lines.take(last));
        await tail.switchTo(key: 'main', path: '$folder/main.jsonl');
        await appendLines('$folder/main.jsonl', [lines[last]]);
        await until(() => tailItems(events).isNotEmpty);

        expect(events.first, isA<TailSwitched>());
        expect([for (final item in tailItems(events)) item.text], ['after']);
      },
    );
  });

  group(
    'Given a tail at the end of the transcript /clear started, '
    'and the earlier transcript holding the main Claude transcript up to its last reply, '
    'and a listener appending that reply there the moment a switch is told to it,',
    () {
      late String folder;
      late List<TailEvent> events;
      late ChatTail tail;

      setUpAll(() async {
        folder = (await scratchFolder()).path;
        await File(
          fixture('claude/cleared.jsonl'),
        ).copy('$folder/cleared.jsonl');
        final lines = fixtureLines('claude/main.jsonl');
        final last = lines.lastIndexWhere(
          (line) => line.contains('"assistant"'),
        );
        await writeLines('$folder/main.jsonl', lines.take(last));
        tail = ChatTail(
          adapter: claude,
          key: 'cleared',
          path: '$folder/cleared.jsonl',
          typedByRuddr: typedThroughHc,
        );
        events = collect(
          tail,
          hearing: (event) {
            if (event is TailSwitched) {
              File(
                '$folder/main.jsonl',
              ).writeAsStringSync('${lines[last]}\n', mode: FileMode.append);
            }
          },
        );
        await tail.ready;
        // What its start told, as what its open turn runs (S279), is before
        // the switch.
        events.clear();
      });

      test(
        'when a resume switches the tail to the earlier transcript, '
        'then that reply comes after the switch, and alone (S493).',
        () async {
          await tail.switchTo(key: 'main', path: '$folder/main.jsonl');
          await until(
            () => tailItems(events).isNotEmpty,
            what: 'the reply appended at the switch',
          );

          expect(
            [
              for (final event in events)
                if (event is TailSwitched)
                  'switched'
                else if (event is TailItems)
                  for (final item in event.items) item.text,
            ],
            ['switched', 'after'],
          );
        },
      );
    },
  );

  group(
    'Given half of the main Claude transcript and a tail started at its end,',
    () {
      late String path;
      late List<String> lines;
      late List<TailEvent> events;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/main.jsonl';
        lines = fixtureLines('claude/main.jsonl');
        await writeLines(path, lines.take(lines.length ~/ 2));
        final tail = ChatTail(
          adapter: claude,
          key: 'main',
          path: path,
          typedByRuddr: typedThroughHc,
        );
        events = collect(tail);
        await tail.ready;
      });

      group(
        'when the agent appends a quarter more, the newest page is read and the agent writes the rest,',
        () {
          late TranscriptPage page;

          setUpAll(() async {
            final half = lines.length ~/ 2;
            final quarter = lines.length * 3 ~/ 4;
            await appendLines(path, lines.sublist(half, quarter));
            page = await const TranscriptPager(
              adapter: claude,
            ).page([TranscriptFile(key: 'main', path: path)]);
            await appendLines(path, lines.sublist(quarter));
            final last = itemsOf(entriesOf(claude, 'claude/main.jsonl')).last;
            await until(
              () => tailItems(events).any((item) => item.id == last.id),
            );
          });

          test(
            'then the page and the tail together hold every item of the transcript, each id once after merging, in order.',
            () {
              final merged = <String>[];
              for (final item in [...page.items, ...tailItems(events)]) {
                if (item.queued || merged.contains(item.id)) continue;
                merged.add(item.id);
              }

              expect(merged, [
                for (final item in itemsOf(
                  entriesOf(claude, 'claude/main.jsonl'),
                ))
                  item.id,
              ]);
            },
          );

          test(
            'then an item both hold is the same item in both.',
            () {
              final paged = {for (final item in page.items) item.id: item};
              final both = [
                for (final item in tailItems(events))
                  if (paged[item.id] case final ChatItem p)
                    (p.kind, p.text) == (item.kind, item.text),
              ];

              expect(
                (both.isNotEmpty, both.every((same) => same)),
                (
                  true,
                  true,
                ),
              );
            },
          );
        },
      );
    },
  );
}
