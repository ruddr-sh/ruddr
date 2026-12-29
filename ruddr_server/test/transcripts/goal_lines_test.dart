import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/codex/codex_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show codexCommandOutput;
import '../codex/support/codex_goals.dart';
import 'support/fixtures.dart';
import 'support/goal_lines.dart';

/// The thread tells each step of a goal's and a loop's (S531; goals.md,
/// The thread tells each step), as a page of its history reads it from
/// what Claude and Grok write (L182, L461, S530): your goal or loop as
/// your message, marked with its kind and a loop's interval; a check not
/// met, with Claude's reason; a goal turn Grok starts; a firing, with its
/// time and its words; a clear or a stop, each with who did it; met, with
/// its checks, time and tokens. A goal replaced while Claude works, and a
/// firing's prompt, are never your message (S529, D3). Codex's come from its
/// 0.180's recordings (S534).
void main() {
  /// Every item a page reads of the transcript at [path], by [adapter],
  /// oldest first (mechanics only).
  Future<List<ChatItem>> paged(TranscriptAdapter adapter, String path) async {
    final file = TranscriptFile(key: 'goal', path: path);
    final pager = TranscriptPager(adapter: adapter);
    final pages = [
      await pager.page([file]),
    ];
    while (pages.last.before != null) {
      pages.add(await pager.page([file], before: pages.last.before));
    }
    return [
      for (final page in pages.reversed) ...page.items,
    ];
  }

  /// A copy of the probe fixture [name], or of [lines] when given, in a
  /// scratch folder (mechanics only).
  Future<String> copyOf(String name, {List<String>? lines}) async {
    final path = '${(await scratchFolder()).path}/${name.split('/').last}';
    if (lines != null) {
      await writeLines(path, lines);
    } else {
      await File(fixture(name)).copy(path);
    }
    return path;
  }

  /// The item [id] among [items].
  ChatItem itemOf(List<ChatItem> items, String id) =>
      items.singleWhere((item) => item.id == id);

  final at = DateTime.utc(2026, 12, 19, 14, 30);

  group('Given Claude\'s goal recording, L182\'s, when a page reads it whole,', () {
    late List<ChatItem> items;

    setUpAll(() async {
      items = await paged(
        const ClaudeAdapter(),
        await copyOf('claude/goal.jsonl'),
      );
    });

    test(
      'then the goal you set at 13:29:40 is your message, its condition its words, marked a goal\'s.',
      () {
        final set = itemOf(items, '05adac38-3b8c-437b-9b8f-5b976c880bd9');

        expect(
          (set.kind, set.text, set.goalLine?.step, set.goalLine?.loop),
          (
            ChatItemKind.userText,
            'the file notes.txt in this folder holds exactly three lines: '
                'one, two, three',
            GoalStep.started,
            false,
          ),
        );
      },
    );

    test(
      'then its first check not met, at 13:34:21, is a line of its own with Claude\'s reason.',
      () {
        final check = itemOf(items, 'e92a8bb0-dca1-4e10-82ec-4b9b52af9113');

        expect(
          (
            check.kind,
            check.goalLine?.step,
            check.goalLine?.reason?.startsWith(
              'Only one reply in the transcript ends with "ready"',
            ),
          ),
          (ChatItemKind.notice, GoalStep.notMet, true),
        );
      },
    );

    test(
      'then its goal met at 13:34:25 is a line with its 3 checks, 6,671 ms and 642 tokens.',
      () {
        final met = itemOf(items, '366391de-1604-47f8-923c-dd6a8a6d3c15');

        expect(
          (
            met.kind,
            met.goalLine?.step,
            met.goalLine?.checks,
            met.goalLine?.durationMs,
            met.goalLine?.tokens,
          ),
          (ChatItemKind.notice, GoalStep.met, 3, 6671, 642),
        );
      },
    );

    test(
      'then the goal you cleared at 13:36:38 is a line of its own, by you.',
      () {
        final cleared = itemOf(items, 'b2108984-575a-4508-8dd2-74e475e35363');

        expect(
          (cleared.kind, cleared.goalLine?.step, cleared.goalLine?.by),
          (ChatItemKind.notice, GoalStep.cleared, GoalActor.you),
        );
      },
    );

    test(
      'then the goal you replaced while it worked, "Goal set: the file other.txt in this folder holds the word other", is never your message.',
      () {
        expect(
          [
            for (final item in items)
              if (item.kind == ChatItemKind.userText) item.text,
          ],
          isNot(
            contains(
              'Goal set: the file other.txt in this folder holds the word other',
            ),
          ),
        );
      },
    );
  });

  group('Given Claude\'s loop recording, L461\'s, when a page reads it whole,', () {
    late List<ChatItem> items;

    setUpAll(() async {
      items = await paged(
        const ClaudeAdapter(),
        await copyOf('claude/loop.jsonl'),
      );
    });

    test(
      'then its first firing, at 11:54:22, is a line of its own, a loop\'s, with its words.',
      () {
        final fired = itemOf(items, '95dff826-85f9-486d-a62b-6d0616692940');

        expect(
          (fired.kind, fired.goalLine?.step, fired.goalLine?.loop, fired.text),
          (
            ChatItemKind.notice,
            GoalStep.fired,
            true,
            'Running scheduled task (Dec 19 8:54am)',
          ),
        );
      },
    );

    test(
      'then the agent\'s CronDelete at 12:00:55 is the loop\'s stop, by its agent, in its call\'s place.',
      () {
        final stop = itemOf(items, 'fa2424e7-b88a-4fa4-9e85-8b47c351d2c1');

        expect(
          (stop.kind, stop.goalLine?.step, stop.goalLine?.by),
          (ChatItemKind.notice, GoalStep.stopped, GoalActor.agent),
        );
      },
    );

    test(
      'then none of its firings\' prompts is your message: your messages are the five you typed.',
      () {
        expect(
          [
            for (final item in items)
              if (item.kind == ChatItemKind.userText) item.text,
          ],
          [
            'Reply with the one word hello.',
            'Run `sleep 100` with the Bash tool, then reply with the one word done.',
            'Stop the loop.',
            'Use CronList and tell me which jobs are scheduled.',
            'Use CronList and tell me which jobs are scheduled.',
          ],
        );
      },
    );
  });

  group(
    'Given Claude\'s line of your /loop 5m "Check the nightly build and say what broke", when a page reads it,',
    () {
      late ChatItem loop;

      setUpAll(() async {
        final items = await paged(
          const ClaudeAdapter(),
          await copyOf(
            'claude/loop.jsonl',
            lines: [
              claudeLoopCommand(
                'l1',
                '5m Check the nightly build and say what broke',
                at,
              ),
            ],
          ),
        );
        loop = items.single;
      });

      test(
        'then it is your message, its words "Check the nightly build and say what broke".',
        () {
          expect(
            (loop.kind, loop.text),
            (
              ChatItemKind.userText,
              'Check the nightly build and say what broke',
            ),
          );
        },
      );

      test('then it is marked a loop\'s, every 300 seconds.', () {
        expect(
          (
            loop.goalLine?.step,
            loop.goalLine?.loop,
            loop.goalLine?.everySeconds,
          ),
          (GoalStep.started, true, 300),
        );
      });
    },
  );

  group(
    'Given Claude\'s line of your /loop 5m "Check the nightly build and say what broke", its tags message first, as Claude 2.1.353 writes them, when a page reads it,',
    () {
      late ChatItem loop;

      setUpAll(() async {
        final items = await paged(
          const ClaudeAdapter(),
          await copyOf(
            'claude/loop.jsonl',
            lines: [
              claudeLoopCommandMessageFirst(
                'l1',
                '5m Check the nightly build and say what broke',
                at,
              ),
            ],
          ),
        );
        loop = items.single;
      });

      test(
        'then it is your message, its words "Check the nightly build and say what broke" (L473).',
        () {
          expect(
            (loop.kind, loop.text),
            (
              ChatItemKind.userText,
              'Check the nightly build and say what broke',
            ),
          );
        },
      );

      test('then it is marked a loop\'s, every 300 seconds (L473).', () {
        expect(
          (
            loop.goalLine?.step,
            loop.goalLine?.loop,
            loop.goalLine?.everySeconds,
          ),
          (GoalStep.started, true, 300),
        );
      });
    },
  );

  test(
    'Given Claude\'s firing at 14:35 whose prompt is "Check the nightly build", then its prompt\'s own line, '
    'when a page reads them, '
    'then the firing reads the loop\'s words, and its prompt\'s line draws nothing.',
    () async {
      final fired = at.add(const Duration(minutes: 5));
      final items = await paged(
        const ClaudeAdapter(),
        await copyOf(
          'claude/loop.jsonl',
          lines: [
            claudeFire(
              'f1',
              fired,
              taskId: 'bd19b933',
              content: 'Running scheduled task (Dec 19 2:35pm)',
              prompt: 'Check the nightly build',
            ),
            claudeFiredPrompt('p1', 'Check the nightly build', fired),
          ],
        ),
      );

      expect(
        [
          for (final item in items)
            (item.id, item.kind, item.goalLine?.step, item.text, item.at),
        ],
        [
          (
            'f1',
            ChatItemKind.notice,
            GoalStep.fired,
            'Check the nightly build',
            fired,
          ),
        ],
      );
    },
  );

  test(
    'Given Claude going on by itself with "Goal set: the file other.txt holds other", its queued command\'s origin auto-continuation, '
    'when a page reads it, '
    'then it draws nothing: it is never your message.',
    () async {
      final items = await paged(
        const ClaudeAdapter(),
        await copyOf(
          'claude/goal.jsonl',
          lines: [
            claudeAutoContinuation(
              'a1',
              'Goal set: the file other.txt holds other',
              at,
            ),
          ],
        ),
      );

      expect(items, isEmpty);
    },
  );

  group('Given Grok\'s goal recording, S530\'s, when a page reads it whole,', () {
    late List<ChatItem> items;

    setUpAll(() async {
      items = await paged(const GrokAdapter(), await copyOf('grok/goal.jsonl'));
    });

    test(
      'then your first /goal at 12:49:41 is your message, its objective its words, marked a goal\'s.',
      () {
        final set = itemOf(items, '57f92026-8850-4c91-8734-a1847aa44d99');

        expect(
          (set.kind, set.text, set.goalLine?.step, set.goalLine?.typedAs),
          (
            ChatItemKind.userText,
            'the file notes.txt in this folder holds exactly three lines: '
                'one, two, three',
            GoalStep.started,
            '/goal the file notes.txt in this folder holds exactly three '
                'lines: one, two, three',
          ),
        );
      },
    );

    test(
      'then its first goal turn, at 12:51:36, opens with a line of its own.',
      () {
        final turn = itemOf(items, 'd130873c-8194-45db-9356-994cca7e1830');

        expect(
          (turn.kind, turn.goalLine?.step),
          (ChatItemKind.notice, GoalStep.goalTurn),
        );
      },
    );

    test(
      'then its agent\'s UpdateGoal complete at 12:49:54 is its call alone, no line of the goal met after it: its store\'s goal going complete gives that line.',
      () {
        final call = items.indexWhere(
          (item) => item.id == '57f92026-8850-4c91-8734-a1847aa44d99:14',
        );

        expect(
          [
            items[call].kind,
            [
              for (final item in items)
                if (item.goalLine?.step == GoalStep.met) item.id,
            ],
          ],
          [ChatItemKind.toolCall, isEmpty],
        );
      },
    );
  });

  group(
    'Given the steps of Grok\'s goal its mirror wrote: paused by you at 14:30, resumed by you at 14:31, paused by Grok itself at 14:40, then met by its agent at 14:50, 125,000 ms active and 4,200 tokens, when a page reads them,',
    () {
      late List<ChatItem> items;

      setUpAll(() async {
        items = await paged(
          const GrokAdapter(),
          await copyOf(
            'grok/goal.jsonl',
            lines: [
              grokGoalStep('g-1', at, step: 'paused', by: 'you'),
              grokGoalStep(
                'g-1',
                at.add(const Duration(minutes: 1)),
                step: 'resumed',
                by: 'you',
              ),
              grokGoalStep(
                'g-1',
                at.add(const Duration(minutes: 10)),
                step: 'paused',
                by: 'program',
              ),
              grokGoalStep(
                'g-1',
                at.add(const Duration(minutes: 20)),
                step: 'met',
                by: 'agent',
                activeMs: 125000,
                tokens: 4200,
              ),
            ],
          ),
        );
      });

      test(
        'then each is a line of its own, with who took it: paused by you, resumed by you, paused by Grok, met by its agent.',
        () {
          expect(
            [
              for (final item in items)
                (item.kind, item.goalLine?.step, item.goalLine?.by, item.text),
            ],
            [
              (
                ChatItemKind.notice,
                GoalStep.paused,
                GoalActor.you,
                'Goal paused',
              ),
              (
                ChatItemKind.notice,
                GoalStep.resumed,
                GoalActor.you,
                'Goal resumed',
              ),
              (
                ChatItemKind.notice,
                GoalStep.paused,
                GoalActor.program,
                'Goal paused',
              ),
              (ChatItemKind.notice, GoalStep.met, GoalActor.agent, 'Goal met'),
            ],
          );
        },
      );

      test(
        'then yours stand for the commands the box types, /goal pause and /goal resume, and Grok\'s for none.',
        () {
          expect(
            [for (final item in items) item.goalLine?.typedAs],
            ['/goal pause', '/goal resume', null, null],
          );
        },
      );

      test(
        'then its met line carries its time active and its tokens, 125,000 ms and 4,200, and no checks: Grok checks nothing.',
        () {
          final met = items.last.goalLine;

          expect(
            (met?.durationMs, met?.tokens, met?.checks),
            (125000, 4200, null),
          );
        },
      );
    },
  );

  group('Given Grok\'s loop recording, S530\'s, when a page reads it whole,', () {
    late List<ChatItem> items;

    setUpAll(() async {
      items = await paged(const GrokAdapter(), await copyOf('grok/loop.jsonl'));
    });

    test(
      'then your /loop 1m, which Grok writes /builtin:loop 1m, is your message, every 60 seconds, standing for /loop 1m.',
      () {
        final set = itemOf(items, '1ed8b851-20de-4e81-9a37-6204e66fc97e');

        expect(
          (
            set.kind,
            set.text,
            set.goalLine?.everySeconds,
            set.goalLine?.typedAs,
          ),
          (
            ChatItemKind.userText,
            'run the shell command `sleep 20`, then reply with the word tick',
            60,
            '/loop 1m run the shell command `sleep 20`, then reply with the '
                'word tick',
          ),
        );
      },
    );

    test(
      'then its first firing, at 13:12:00, opens its turn with the loop\'s words.',
      () {
        final fired = itemOf(items, 'a9bd278a-7f05-4504-a098-a602442108e1');

        expect(
          (fired.goalLine?.step, fired.text),
          (
            GoalStep.fired,
            'run the shell command `sleep 20`, then reply with the word tick',
          ),
        );
      },
    );

    test(
      'then its agent\'s own stop of your loop of tocks, in the turn of its second firing, at 13:25:03, is that loop\'s stop line, by its agent, in the place of its await (S541).',
      () {
        final stop = itemOf(items, 'b069e7e7-c833-4424-a244-1a2043139026:7');

        expect(
          (stop.goalLine?.step, stop.goalLine?.loop, stop.goalLine?.by),
          (GoalStep.stopped, true, GoalActor.agent),
        );
      },
    );
  });

  group(
    'Given Grok\'s wake-again recording, S541\'s, where its wake at its own pace came and its turn armed the next, then the notice of the spent wake\'s end came, when a page reads it whole,',
    () {
      late List<ChatItem> items;

      setUpAll(() async {
        items = await paged(
          const GrokAdapter(),
          await copyOf('grok/wake-again.jsonl'),
        );
      });

      test(
        'then its wake, at 07:46:07, opens its turn as the loop\'s firing, with the loop\'s words.',
        () {
          final fired = itemOf(items, '58e38c6c-abd3-41de-b03c-f8bd815afd29');

          expect(
            (fired.goalLine?.step, fired.text),
            (
              GoalStep.fired,
              'run the shell command `echo tock`, then reply with the word tock',
            ),
          );
        },
      );

      test(
        'then the notice of the spent wake\'s end, at 07:46:15, is no second firing: it reads as that command\'s end, as any background command\'s does (the coordinator\'s answer on S541).',
        () {
          final ended = itemOf(items, 'df044fcd-9926-4bcd-8dfe-c5fbf68b4123');

          expect(
            (ended.kind, ended.goalLine, ended.text),
            (
              ChatItemKind.notice,
              null,
              'Background command "Loop dynamic: echo tock" completed (exit code 0)',
            ),
          );
        },
      );

      test(
        'then the await after your Stop, at 07:46:47, is the loop\'s stop line, by its agent, in its place.',
        () {
          final stop = itemOf(items, '81f79e13-21ef-4fdc-b60a-2a308fff72e8:9');

          expect(
            (stop.goalLine?.step, stop.goalLine?.loop, stop.goalLine?.by),
            (GoalStep.stopped, true, GoalActor.agent),
          );
        },
      );
    },
  );

  test(
    'Given Grok\'s wake-again recording, S541\'s, where its wake at its own pace came at 07:46:07 and its turn replied "tock", then the notice of the spent wake\'s end came at 07:46:15 and Grok replied "tock" again, '
    'when the Grok adapter reads its lines, '
    'then each "tock" stands in its own turn: the first in the firing\'s, the second in the one the end\'s notice began, as Grok ran it (the coordinator\'s answer on S541).',
    () {
      final turnOf = <String, DateTime?>{};
      DateTime? start;
      for (final line in fixtureLines('grok/wake-again.jsonl')) {
        final entry = const GrokAdapter().parse(line);
        start = turnStartOf(entry) ?? start;
        if (entry case ItemEntry(
          :final item,
        ) when item.kind == ChatItemKind.assistantText) {
          turnOf[item.id] = start;
        }
      }

      expect(
        (
          turnOf['58e38c6c-abd3-41de-b03c-f8bd815afd29:11'],
          turnOf['df044fcd-9926-4bcd-8dfe-c5fbf68b4123:1'],
        ),
        (
          DateTime.utc(2026, 12, 20, 7, 46, 7, 418),
          DateTime.utc(2026, 12, 20, 7, 46, 15, 333),
        ),
      );
    },
  );

  test(
    'Given Claude\'s goal met at 14:30, '
    'when its line is read, '
    'then it is an information line whose words read "Goal met", as an app that draws no goal line shows it.',
    () {
      final met = const ClaudeAdapter().parse(
        claudeGoalStatus(
          'm1',
          at,
          condition: 'Capture B with no search history',
          met: true,
          iterations: 2,
        ),
      );

      expect(
        ((met as ItemEntry).item.kind, met.item.text),
        (ChatItemKind.notice, 'Goal met'),
      );
    },
  );

  group(
    'Given Claude\'s goal and loop recordings, L182\'s and L461\'s, and Grok\'s goal recording, S530\'s, each read whole by a page, and of them the lines marked a goal\'s or a loop\'s,',
    () {
      late List<ChatItem> marked;

      setUpAll(() async {
        marked = [
          for (final (adapter, name) in [
            (const ClaudeAdapter() as TranscriptAdapter, 'claude/goal.jsonl'),
            (const ClaudeAdapter(), 'claude/loop.jsonl'),
            (const GrokAdapter(), 'grok/goal.jsonl'),
          ])
            for (final item in await paged(adapter, await copyOf(name)))
              if (item.goalLine != null) item,
        ];
      });

      test(
        'when an app from before S531 decodes them as the wire gives them, knowing no goal line, '
        'then each still reads as words of its own, your message or an information line.',
        () {
          final read = [
            for (final item in marked)
              ChatItem.fromJson(item.toJsonForProtocol()..remove('goalLine')),
          ];

          expect(
            [
              read.length,
              {
                for (final item in read)
                  (item.kind, item.text?.trim().isNotEmpty ?? false),
              },
            ],
            [
              marked.length,
              everyElement(
                anyOf(
                  (ChatItemKind.userText, true),
                  (ChatItemKind.notice, true),
                ),
              ),
            ],
          );
        },
      );
    },
  );

  test(
    'Given the chat model\'s goal event for chat 4, its goal "Make the importer\'s tests pass" set, as the server sends it, '
    'when an app from before S531 decodes it, its kinds naming no goal, as it decodes any kind it doesn\'t name, '
    'then it reads an event of unknown kind, for chat 4, which that app passes over.',
    () {
      final sent = ChatModelEvent(
        kind: ChatModelEventKind.goal,
        chatId: 4,
        goal: ChatGoal(
          objective: 'Make the importer\'s tests pass',
          state: ChatGoalState.unchecked,
        ),
      ).toJsonForProtocol();

      final read = ChatModelEvent.fromJson({
        ...sent,
        // The name it doesn't know, as goal is to it.
        'kind': 'kindAfterIt',
      });

      expect(
        (sent['kind'], read.kind, read.chatId),
        ('goal', ChatModelEventKind.unknown, 4),
      );
    },
  );

  /// The step each of [items]' goal lines tells, and who took it, in order.
  List<(GoalStep, GoalActor?)> stepsOf(List<ChatItem> items) => [
    for (final item in items)
      if (item.goalLine case final line?) (line.step, line.by),
  ];

  group(
    'Given Codex 0.180\'s recording of a goal it took seven turns toward, paused and resumed by you midway, when a page reads it whole,',
    () {
      late List<ChatItem> items;

      setUpAll(() async {
        items = await paged(
          const CodexAdapter(),
          await copyOf('codex/goal_turns.jsonl'),
        );
      });

      test(
        'then the goal you set at 05:13:11 is your message, its objective its words, marked a goal\'s.',
        () {
          final set = items.first;

          expect(
            (set.kind, set.text, set.goalLine?.step, set.goalLine?.loop),
            (
              ChatItemKind.userText,
              'Create a file named seven.txt containing the word met.',
              GoalStep.started,
              false,
            ),
          );
        },
      );

      test(
        'then each turn Codex started, your pauses, your resume and each goal met by its agent have a line, in order, the second goal, its agent\'s own, set by none.',
        () {
          expect(stepsOf(items), [
            (GoalStep.started, null),
            (GoalStep.goalTurn, null),
            (GoalStep.goalTurn, null),
            (GoalStep.goalTurn, null),
            (GoalStep.goalTurn, null),
            (GoalStep.goalTurn, null),
            (GoalStep.goalTurn, null),
            (GoalStep.paused, GoalActor.you),
            (GoalStep.resumed, GoalActor.you),
            (GoalStep.goalTurn, null),
            (GoalStep.paused, GoalActor.you),
            (GoalStep.met, GoalActor.agent),
            (GoalStep.met, GoalActor.agent),
          ]);
        },
      );

      test(
        'then its goal met at 05:14:12 is a line with its 31 seconds and 25,298 tokens.',
        () {
          final met = items.firstWhere(
            (item) => item.goalLine?.step == GoalStep.met,
          );

          expect(
            (met.kind, met.goalLine?.durationMs, met.goalLine?.tokens),
            (ChatItemKind.notice, 31000, 25298),
          );
        },
      );

      test('then none of its calls still runs.', () {
        expect(items.where((item) => item.running), isEmpty);
      });
    },
  );

  test(
    'Given Codex 0.180\'s recording of a goal you replaced as it worked, of its agent\'s next goal, spent past its budget, and of your clear, '
    'when a page reads it whole, '
    'then its lines tell each in order, and none tells of the budget.',
    () async {
      final items = await paged(
        const CodexAdapter(),
        await copyOf('codex/goal_replaced.jsonl'),
      );

      expect(stepsOf(items), [
        (GoalStep.started, null),
        (GoalStep.goalTurn, null),
        (GoalStep.cleared, GoalActor.you),
        (GoalStep.started, null),
        (GoalStep.met, GoalActor.agent),
        (GoalStep.goalTurn, null),
        (GoalStep.goalTurn, null),
        (GoalStep.goalTurn, null),
        (GoalStep.cleared, GoalActor.you),
      ]);
    },
  );

  test(
    'Given Codex 0.180\'s recording of a goal through the output of the call that met it, its turn still going, '
    'when a page reads it, '
    'then no call of it runs.',
    () async {
      final items = await paged(
        const CodexAdapter(),
        await copyOf(
          'codex/goal_replaced.jsonl',
          lines: linesThrough(
            'codex/goal_replaced.jsonl',
            'call_24531d86b16147e79265cf98b5fccb69',
            nth: 2,
          ),
        ),
      );

      expect(items.where((item) => item.running), isEmpty);
    },
  );

  test(
    'Given a goal of yours met before, which Codex\'s agent reads again with its goal tool, '
    'when a page reads it, '
    'then no line says it met again.',
    () async {
      final items = await paged(
        const CodexAdapter(),
        await copyOf(
          'codex/read_again.jsonl',
          lines: [
            codexCommandOutput(
              'call-1',
              jsonEncode({
                'goal': {
                  'objective': 'The build is green',
                  'status': 'complete',
                  'tokensUsed': 41000,
                  'timeUsedSeconds': 180,
                },
                'remainingTokens': null,
                'completionBudgetReport': null,
              }),
              at,
            ),
          ],
        ),
      );

      expect(stepsOf(items), isEmpty);
    },
  );

  test(
    'Given Codex 0.169\'s recording of a paused goal you edited to "run the shell command `sleep 5` two separate times, then reply with the word done", '
    'when a page reads it whole, '
    'then those words are never your message.',
    () async {
      final items = await paged(
        const CodexAdapter(),
        await copyOf('codex/goal.jsonl'),
      );

      expect(
        [
          for (final item in items)
            if (item.goalLine?.step == GoalStep.started) item.text,
        ],
        [
          'write the file notes.txt in this folder with exactly three lines: '
              'one, two, three',
          'run the shell command `sleep 20` three separate times, one call '
              'after another, then reply with the word done',
          'reply with the word ready',
          'run the shell command `sleep 20` three separate times, one call '
              'after another, then reply with the word done',
        ],
      );
    },
  );

  test(
    'Given a goal of Codex\'s you set at 14:30, paused at 14:31 and resumed at 14:32, before it counted a token or a second, '
    'when a page reads it, '
    'then your message comes once, then its pause and its resume.',
    () async {
      final set = DateTime.utc(2026, 12, 19, 14, 30);
      final paused = set.add(const Duration(minutes: 1));
      final resumed = set.add(const Duration(minutes: 2));
      final items = await paged(
        const CodexAdapter(),
        await copyOf(
          'codex/resumed_uncounted.jsonl',
          lines: [
            codexGoalUpdated(
              set,
              objective: 'The build is green',
              status: 'active',
            ),
            codexGoalNoteLine(
              'n1',
              'User set goal status: "paused".',
              paused,
            ),
            codexGoalUpdated(
              paused,
              objective: 'The build is green',
              status: 'paused',
              setAt: set,
            ),
            codexGoalNoteLine(
              'n2',
              'User set goal status: "active".',
              resumed,
            ),
            codexGoalUpdated(
              resumed,
              objective: 'The build is green',
              status: 'active',
              setAt: set,
            ),
          ],
        ),
      );

      expect(stepsOf(items), [
        (GoalStep.started, null),
        (GoalStep.paused, GoalActor.you),
        (GoalStep.resumed, GoalActor.you),
      ]);
    },
  );

  test(
    'Given a goal of 900 characters you set, which Codex\'s note of it leaves out as too long, '
    'when a page reads it, '
    'then your message holds it whole.',
    () async {
      final objective = 'Keep the nightly build green. ' * 30;
      final items = await paged(
        const CodexAdapter(),
        await copyOf(
          'codex/long_goal.jsonl',
          lines: [
            codexGoalNoteLine(
              'n1',
              'User set the goal: [objective omitted; exceeds the evidence '
                  'limit].\nUser set goal status: "active".',
              at,
            ),
            codexGoalUpdated(at, objective: objective, status: 'active'),
          ],
        ),
      );

      expect([for (final item in items) item.text], [objective]);
    },
  );
}
