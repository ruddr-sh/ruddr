import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/cron.dart' show localOffsetAt;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/goal_book.dart';
import 'package:ruddr_server/src/transcripts/goal_reader.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, codexCommandOutput, codexTurnAborted, codexTurnEnd;
import '../codex/support/codex_goals.dart';
import '../grok/support/grok_lines.dart'
    show grokLoopCall, grokLoopFired, grokUser;
import 'support/counted_reads.dart';
import 'support/fixtures.dart';
import 'support/goal_lines.dart';

/// A chat's goal and its loop as they stand (S531; goals.md, It stands on
/// the box's head), as its agent's transcripts tell them, read once and
/// read on from there (ChatGoalReader): Claude's goal from its
/// `goal_status` lines, set, checked and met or cleared, waiting for your
/// message once a turn ends before it's met; its loops from its CronCreate
/// and ScheduleWakeup calls, their results and their firings, each next
/// firing told, and a `/clear`'s carry; Grok's from your `/goal`, its
/// agent's goal calls and its store's goal, and its loops from the
/// commands its agent runs (L182, L461, S530). Codex's goal is its row's in its
/// own database, its lines saying who paused or cleared it (S534).
void main() {
  /// When your goal of [activeAtEndOf]'s scenarios was set.
  final at = DateTime.utc(2026, 12, 19, 14, 30);

  /// Chat 1's goal, Grok's, that its process's end paused, active until
  /// then, as [lines] tell it, read from a transcript in a scratch folder
  /// (S541; ChatGoalReader.activeAtEnd; mechanics only).
  Future<ChatGoal?> activeAtEndOf(List<String> lines) async {
    final folder = (await scratchFolder()).path;
    final path = '$folder/transcript.jsonl';
    await writeLines(path, lines);
    return ChatGoalReader(
      directory: '$folder/goals',
    ).activeAtEnd(1, AgentKind.grok, [path]);
  }

  /// Chat 1's newest loop that Grok's resume drops, as [lines] tell it,
  /// read from a transcript in a scratch folder (S541;
  /// ChatGoalReader.droppedOnResume; mechanics only).
  Future<ChatLoop?> droppedOf(List<String> lines) async {
    final folder = (await scratchFolder()).path;
    final path = '$folder/transcript.jsonl';
    await writeLines(path, lines);
    return ChatGoalReader(
      directory: '$folder/goals',
    ).droppedOnResume(1, AgentKind.grok, [path]);
  }

  /// Chat 1's goal and loop, an agent of [kind]'s, as [lines] tell them,
  /// read from a transcript in a scratch folder, on a machine whose clock
  /// is [offsetAt] from UTC when given, else on this one's (mechanics
  /// only).
  Future<GoalStand> standOf(
    AgentKind kind,
    List<String> lines, {
    Duration Function(DateTime at)? offsetAt,
  }) async {
    final folder = (await scratchFolder()).path;
    final path = '$folder/transcript.jsonl';
    await writeLines(path, lines);
    return ChatGoalReader(
      directory: '$folder/goals',
      offsetAt: offsetAt ?? localOffsetAt,
    ).read(1, kind, [path]);
  }

  group('Given Claude\'s goal recording, L182\'s,', () {
    test(
      'when it is read through your /goal at 13:29:40, '
      'then its goal stands unchecked since then, its condition its objective, taking Clear.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/goal.jsonl', '05adac38'),
        );

        expect(
          stand.goal?.toJson(),
          ChatGoal(
            objective:
                'the file notes.txt in this folder holds exactly three '
                'lines: one, two, three',
            state: ChatGoalState.unchecked,
            since: DateTime.utc(2026, 11, 20, 13, 29, 40, 525),
            actions: [GoalAction.clear],
          ).toJson(),
        );
      },
    );

    test(
      'when it is read through its goal\'s second check not met, at 13:34:24, '
      'then its goal stands checking, 2 checks, with Claude\'s reason.',
      () async {
        final goal = (await standOf(
          AgentKind.claude,
          linesThrough('claude/goal.jsonl', '8532c8ba'),
        )).goal;

        expect(
          (goal?.state, goal?.checks, goal?.reason?.substring(0, 47)),
          (
            ChatGoalState.checking,
            2,
            'Only two replies in the transcript end with the',
          ),
        );
      },
    );

    test(
      'when it is read through your interrupt at 13:30:39 of the turn its goal was checked in, '
      'then its goal stands waiting for your message.',
      () async {
        final goal = (await standOf(
          AgentKind.claude,
          linesThrough('claude/goal.jsonl', '1fa046da'),
        )).goal;

        expect(goal?.state, ChatGoalState.waiting);
      },
    );

    test(
      'when it is read through your interrupt at 13:30:39 of the turn its goal was checked in, then Claude\'s line of your /context at 13:31, its tags message first, as Claude 2.1.353 writes them, '
      'then its goal stands waiting for your message still: a local command begins no turn (L473).',
      () async {
        final goal = (await standOf(AgentKind.claude, [
          ...linesThrough('claude/goal.jsonl', '1fa046da'),
          claudePrompt(
            'x1',
            '<command-message>context</command-message>\n'
                '<command-name>/context</command-name>\n'
                '<command-args></command-args>',
            DateTime.utc(2026, 11, 20, 13, 31),
          ),
        ])).goal;

        expect(goal?.state, ChatGoalState.waiting);
      },
    );

    test(
      'when it is read through your interrupt at 13:30:39 of the turn its goal was checked in, then Claude\'s line of your /loop 5m "Check the nightly build" at 13:31, its tags message first, as Claude 2.1.353 writes them, '
      'then its goal stands unchecked, waiting no more: your /loop begins a turn (L473).',
      () async {
        final goal = (await standOf(AgentKind.claude, [
          ...linesThrough('claude/goal.jsonl', '1fa046da'),
          claudeLoopCommandMessageFirst(
            'x1',
            '5m Check the nightly build',
            DateTime.utc(2026, 11, 20, 13, 31),
          ),
        ])).goal;

        expect(goal?.state, ChatGoalState.unchecked);
      },
    );

    test(
      'when it is read through its goal met at 13:34:25, '
      'then no goal stands.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/goal.jsonl', '366391de'),
        );

        expect(stand.goal, isNull);
      },
    );

    test(
      'when it is read through your goal cleared at 13:36:38, '
      'then no goal stands.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/goal.jsonl', 'b2108984'),
        );

        expect(stand.goal, isNull);
      },
    );
  });

  group('Given Claude\'s loop recording, L461\'s,', () {
    test(
      'when it is read through its CronCreate\'s result at 11:53:24, a loop every minute, '
      'then its loop stands since then, every 60 seconds, its next firing at 11:54:22.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/loop.jsonl', 'aae70907'),
        );

        expect(
          stand.loop?.toJson(),
          ChatLoop(
            prompt:
                'Run `sleep 10` with the Bash tool, then reply with the one '
                'word tick.',
            everySeconds: 60,
            schedule: 'Every minute',
            nextAt: DateTime.utc(2026, 12, 19, 11, 54, 22, 160),
            since: DateTime.utc(2026, 12, 19, 11, 53, 24, 745),
            taskId: 'bd19b933',
          ).toJson(),
        );
      },
    );

    test(
      'when it is read through its first firing at 11:54:22, '
      'then its loop\'s next firing is at 11:55:22.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/loop.jsonl', '95dff826'),
        );

        expect(
          stand.loop?.nextAt,
          DateTime.utc(2026, 12, 19, 11, 55, 22, 160),
        );
      },
    );

    test(
      'when it is read through its agent\'s CronDelete at 12:00:55, '
      'then no loop stands.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/loop.jsonl', 'fa2424e7'),
        );

        expect(stand.loop, isNull);
      },
    );

    test(
      'when it is read through the result of the ScheduleWakeup of your /loop with no interval, at 12:01:19, '
      'then its loop stands at its own pace, no interval, its next wake at 12:03.',
      () async {
        final loop = (await standOf(
          AgentKind.claude,
          linesThrough('claude/loop.jsonl', 'b3a363ed'),
        )).loop;

        expect(
          (loop?.everySeconds, loop?.nextAt, loop?.since),
          (
            null,
            DateTime.utc(2026, 12, 19, 12, 3),
            DateTime.utc(2026, 12, 19, 12, 1, 19, 84),
          ),
        );
      },
    );

    test(
      'when it is read through that loop\'s wake at 12:03, '
      'then its loop stands with no next wake, until its turn sets one.',
      () async {
        final loop = (await standOf(
          AgentKind.claude,
          linesThrough('claude/loop.jsonl', '0bcf3b35'),
        )).loop;

        expect(
          (loop?.since, loop?.nextAt),
          (DateTime.utc(2026, 12, 19, 12, 1, 19, 84), null),
        );
      },
    );

    test(
      'when it is read through the ScheduleWakeup that stopped it, at 12:05:08, '
      'then no loop stands.',
      () async {
        final stand = await standOf(
          AgentKind.claude,
          linesThrough('claude/loop.jsonl', 'ba9ac1fb'),
        );

        expect(stand.loop, isNull);
      },
    );
  });

  group(
    'Given a chat whose first session\'s goal stands, as Claude\'s goal recording tells it, L182\'s,',
    () {
      late String folder;
      late String first;
      late String newest;

      setUp(() async {
        folder = (await scratchFolder()).path;
        first = '$folder/first.jsonl';
        newest = '$folder/newest.jsonl';
        await writeLines(first, linesThrough('claude/goal.jsonl', '05adac38'));
      });

      group(
        'when its goal is read by a server just started, its newest session holding your message alone,',
        () {
          late GoalStand stand;
          late CountedReads reads;

          setUp(() async {
            await writeLines(newest, [
              claudePrompt('n1', 'Read the tide table.', at),
            ]);
            reads = CountedReads(only: (path) => path.endsWith('.jsonl'));
            stand = await reads.run(
              () => ChatGoalReader(
                directory: '$folder/goals',
              ).read(1, AgentKind.claude, [first, newest]),
            );
          });

          test('then none stands: a goal is its own session\'s.', () {
            expect(stand.goal, isNull);
          });

          test(
            'then its newest session\'s transcript alone is read (S913).',
            () {
              expect({for (final read in reads.ranges) read.path}, {newest});
            },
          );
        },
      );

      test(
        'when its goal is read as its newest session has no transcript yet, '
        'then its first session\'s stands still.',
        () async {
          final stand = await ChatGoalReader(
            directory: '$folder/goals',
          ).read(1, AgentKind.claude, [first, newest]);

          expect(stand.goal?.state, ChatGoalState.unchecked);
        },
      );
    },
  );

  test(
    'Given a /clear\'s new Claude transcript opening at 14:02 with the loop it carried, task 4f2a9c10 every 5 minutes, "Check the nightly build", '
    'when it is read, '
    'then that loop stands, every 300 seconds, its next firing at 14:05.',
    () async {
      final loop = (await standOf(AgentKind.claude, [
        claudeCronCarry(
          'c1',
          DateTime.utc(2026, 12, 19, 14, 2),
          taskId: '4f2a9c10',
          cron: '*/5 * * * *',
          prompt: 'Check the nightly build',
        ),
      ])).loop;

      expect(
        (loop?.prompt, loop?.taskId, loop?.everySeconds, loop?.nextAt),
        (
          'Check the nightly build',
          '4f2a9c10',
          300,
          DateTime.utc(2026, 12, 19, 14, 5),
        ),
      );
    },
  );

  group(
    'Given a /clear\'s new Claude transcript opening at 12:30 UTC, 09:30 on its machine at -03:00, with the loop it carried, task 5e1b7d20 every two hours, its cron "0 */2 * * *", "Check the build",',
    () {
      final opened = DateTime.utc(2026, 12, 19, 12, 30);
      final carried = claudeCronCarry(
        'c1',
        opened,
        taskId: '5e1b7d20',
        cron: '0 */2 * * *',
        prompt: 'Check the build',
      );

      Duration minusThree(DateTime _) => const Duration(hours: -3);

      test(
        'when it is read, '
        'then that loop\'s next firing is at 10:00 there, 13:00 UTC: Claude reads its cron in its machine\'s time.',
        () async {
          final loop = (await standOf(
            AgentKind.claude,
            [carried],
            offsetAt: minusThree,
          )).loop;

          expect(loop?.nextAt, DateTime.utc(2026, 12, 19, 13));
        },
      );

      test(
        'when it is read through that loop\'s firing at 13:00:23 UTC, '
        'then its next firing is at 12:00 there, 15:00 UTC.',
        () async {
          final loop = (await standOf(
            AgentKind.claude,
            [
              carried,
              claudeFire(
                'f1',
                DateTime.utc(2026, 12, 19, 13, 0, 23),
                taskId: '5e1b7d20',
                content: 'Check the build',
              ),
            ],
            offsetAt: minusThree,
          )).loop;

          expect(loop?.nextAt, DateTime.utc(2026, 12, 19, 15));
        },
      );
    },
  );

  group('Given Grok\'s goal recording, S530\'s,', () {
    test(
      'when it is read through its agent\'s CreateGoal at 12:51:19 after your /goal at 12:51:13, '
      'then its goal stands working since your /goal, taking Pause.',
      () async {
        final goal = (await standOf(
          AgentKind.grok,
          linesThrough(
            'grok/goal.jsonl',
            '55f488ff-3396-44dd-8642-771475883dfc:2',
          ),
        )).goal;

        expect(
          [goal?.state, goal?.since, goal?.actions],
          [
            ChatGoalState.working,
            DateTime.utc(2026, 12, 19, 12, 51, 13, 426),
            [GoalAction.pause],
          ],
        );
      },
    );

    test(
      'when it is read through its agent\'s UpdateGoal complete at 12:53:55, '
      'then no goal stands.',
      () async {
        final stand = await standOf(
          AgentKind.grok,
          linesThrough(
            'grok/goal.jsonl',
            '53aa9a56-b0d1-4a8d-a4e0-c52b04b0a560:6',
          ),
        );

        expect(stand.goal, isNull);
      },
    );
  });

  test(
    'Given Grok\'s goal "Make the importer\'s tests pass" its store holds paused after 3 goal turns that called nothing, '
    'when it is read, '
    'then its goal stands paused by Grok itself, taking Resume.',
    () async {
      final goal = (await standOf(AgentKind.grok, [
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'paused',
          idleRounds: 3,
        ),
      ])).goal;

      expect(
        [goal?.state, goal?.pausedBy, goal?.actions],
        [
          ChatGoalState.paused,
          GoalActor.program,
          [GoalAction.resume],
        ],
      );
    },
  );

  test(
    'Given Grok\'s goal "Make the importer\'s tests pass" its store holds paused after one goal turn that called nothing, '
    'when it is read, '
    'then its goal stands paused by you.',
    () async {
      final goal = (await standOf(AgentKind.grok, [
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'paused',
          idleRounds: 1,
        ),
      ])).goal;

      expect(
        (goal?.state, goal?.pausedBy),
        (ChatGoalState.paused, GoalActor.you),
      );
    },
  );

  group(
    'Given Grok\'s goal "Make the importer\'s tests pass", set by your /goal at 14:30, its store holding it active, then paused after no goal turn that called nothing, then the mark of the pause its process\'s end made, at 14:41, as its mirror writes them where that end came while it followed,',
    () {
      final lines = [
        grokUser('s-ended', 1, '/goal Make the importer\'s tests pass', at),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'active',
        ),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'paused',
        ),
        grokGoalEnded('g-1', at.add(const Duration(minutes: 11))),
      ];

      test(
        'when they are read, '
        'then its goal stands paused by no one (S541, the coordinator\'s answer 4).',
        () async {
          final goal = (await standOf(AgentKind.grok, lines)).goal;

          expect(
            (goal?.state, goal?.pausedBy),
            (ChatGoalState.paused, null),
          );
        },
      );

      test(
        'when they are read for what a resume puts back going, '
        'then it is that goal.',
        () async {
          final goal = await activeAtEndOf(lines);

          expect(goal?.objective, 'Make the importer\'s tests pass');
        },
      );
    },
  );

  test(
    'Given Grok\'s goal "Make the importer\'s tests pass", set by your /goal at 14:30, its store holding it active, then the mark of the pause its process\'s end made, at 14:41, then its store holding it paused after no goal turn that called nothing, as its mirror writes them where it first read that end, '
    'when they are read for what a resume puts back going, '
    'then it is that goal.',
    () async {
      final goal = await activeAtEndOf([
        grokUser('s-ended', 1, '/goal Make the importer\'s tests pass', at),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'active',
        ),
        grokGoalEnded('g-1', at.add(const Duration(minutes: 11))),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'paused',
        ),
      ]);

      expect(goal?.objective, 'Make the importer\'s tests pass');
    },
  );

  test(
    'Given Grok\'s goal "Make the importer\'s tests pass" its process\'s end paused at 14:41, then active again, then paused after no goal turn that called nothing, by you, '
    'when they are read for what a resume puts back going, '
    'then it is none: a goal you paused stays paused.',
    () async {
      final goal = await activeAtEndOf([
        grokUser('s-ended', 1, '/goal Make the importer\'s tests pass', at),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'active',
        ),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'paused',
        ),
        grokGoalEnded('g-1', at.add(const Duration(minutes: 11))),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'active',
        ),
        grokGoal(
          objective: 'Make the importer\'s tests pass',
          status: 'paused',
        ),
        grokGoalStep(
          'g-1',
          at.add(const Duration(minutes: 20)),
          step: 'paused',
          by: 'you',
        ),
      ]);

      expect(goal, isNull);
    },
  );

  test(
    'Given Grok\'s loop-again recording, S541\'s, '
    'when it is read through the first message after its resume, at 07:42:47, whose reminder names the loop every minute killed, '
    'then no loop stands.',
    () async {
      final stand = await standOf(
        AgentKind.grok,
        linesThrough(
          'grok/loop-again.jsonl',
          'c92a34ae-3f6f-496b-b639-f3a598b5b497',
        ),
      );

      expect(stand.loop, isNull);
    },
  );

  test(
    'Given Grok\'s loop recording, S530\'s, '
    'when it is read through the wake its agent armed for your "/loop run the shell command `sleep 5`, then reply with the word tock. Stop the loop after your second tock.", whose command echoes words of its own, '
    'then the loop a resume drops holds your words whole, your stop after the second tock with them (S541).',
    () async {
      final loop = await droppedOf(
        linesThrough('grok/loop.jsonl', '"background":"90974"'),
      );

      expect(
        loop?.prompt,
        'run the shell command `sleep 5`, then reply with the word tock. '
        'Stop the loop after your second tock.',
      );
    },
  );

  test(
    'Given your /loop at its own pace, "Check the nightly build. Stop after the second check.", at 14:30, whose command Grok echoes as "Check the nightly build", its wake at 14:31, and the next wake its firing\'s turn armed, '
    'when they are read, '
    'then the loop a resume drops still holds your words whole (S541).',
    () async {
      final loop = await droppedOf([
        grokUser(
          's-wake',
          1,
          '/builtin:loop Check the nightly build. Stop after the second check.',
          at,
        ),
        grokLoopCall(
          's-wake',
          2,
          '700',
          at,
          prompt: 'Check the nightly build',
          every: 60,
          wake: true,
        ),
        grokLoopFired(
          's-wake',
          3,
          2,
          'Check the nightly build',
          at.add(const Duration(minutes: 1)),
        ),
        grokLoopCall(
          's-wake',
          4,
          '701',
          at.add(const Duration(minutes: 1)),
          prompt: 'Check the nightly build',
          every: 60,
          wake: true,
        ),
      ]);

      expect(
        loop?.prompt,
        'Check the nightly build. Stop after the second check.',
      );
    },
  );

  group('Given Grok\'s loop recording, S530\'s,', () {
    test(
      'when it is read through the command its agent ran for your /loop 1m, at 13:10:51, '
      'then its loop stands every 60 seconds, its next firing a minute on.',
      () async {
        final loop = (await standOf(
          AgentKind.grok,
          linesThrough(
            'grok/loop.jsonl',
            '1ed8b851-20de-4e81-9a37-6204e66fc97e:7',
          ),
        )).loop;

        expect(
          (
            loop?.prompt,
            loop?.everySeconds,
            loop?.nextAt?.difference(loop.since),
          ),
          (
            'run the shell command `sleep 20`, then reply with the word tick',
            60,
            const Duration(seconds: 60),
          ),
        );
      },
    );

    test(
      'when it is read through its first firing at 13:12:00, '
      'then its next firing is a minute after it, at 13:13:00.',
      () async {
        final loop = (await standOf(
          AgentKind.grok,
          linesThrough('grok/loop.jsonl', 'a9bd278a'),
        )).loop;

        expect(loop?.nextAt, DateTime.utc(2026, 12, 19, 13, 13, 0, 292));
      },
    );

    test(
      'when it is read through its agent\'s call that ended the loop\'s command, at 13:19:15, after your "Stop the loop.", '
      'then no loop stands.',
      () async {
        final stand = await standOf(
          AgentKind.grok,
          linesThrough(
            'grok/loop.jsonl',
            'd344e05d-f436-423e-98d6-23d1e9a43578:4',
          ),
        );

        expect(stand.loop, isNull);
      },
    );
  });

  test(
    'Given Claude\'s goal recording read through its first check not met, at 13:34:21, its reading kept, '
    'when a reader started again reads it on through its second, '
    'then its goal stands as one reading of it whole: checking, 2 checks.',
    () async {
      final folder = (await scratchFolder()).path;
      final path = '$folder/transcript.jsonl';
      await writeLines(path, linesThrough('claude/goal.jsonl', 'e92a8bb0'));
      await ChatGoalReader(
        directory: '$folder/goals',
      ).read(1, AgentKind.claude, [path]);

      await writeLines(path, linesThrough('claude/goal.jsonl', '8532c8ba'));
      final goal = (await ChatGoalReader(
        directory: '$folder/goals',
      ).read(1, AgentKind.claude, [path])).goal;

      expect((goal?.state, goal?.checks), (ChatGoalState.checking, 2));
    },
  );

  test(
    'Given Grok\'s goal, set by your "/goal Match this drawing" and set over by Grok in its own words, kept by a server that didn\'t tell yours apart, '
    'when a reader started again reads it with no line added, '
    'then your words are told beside Grok\'s, for the strip to show.',
    () async {
      final folder = (await scratchFolder()).path;
      final path = '$folder/transcript.jsonl';
      final kept = File('$folder/goals/1.json');
      await writeLines(path, [
        grokUser('s790', 1, '/goal Match this drawing', at),
        grokGoal(
          objective: 'Draw what /pictures/first.png shows',
          status: 'active',
        ),
      ]);
      await ChatGoalReader(
        directory: '$folder/goals',
      ).read(1, AgentKind.grok, [path]);
      final readings =
          jsonDecode(await kept.readAsString()) as Map<String, Object?>;
      final transcripts = readings['transcripts']! as Map<String, Object?>;
      for (final reading in transcripts.values.cast<Map<String, Object?>>()) {
        reading.remove('lines');
        (reading['book']! as Map<String, Object?>).remove('yours');
      }
      await kept.writeAsString(jsonEncode(readings));

      final goal =
          (await ChatGoalReader(
                directory: '$folder/goals',
              ).read(
                1,
                AgentKind.grok,
                [path],
                words: (told, {yours}) => '$told | $yours',
              ))
              .goal;

      expect(
        goal?.objective,
        'Draw what /pictures/first.png shows | Match this drawing',
      );
    },
  );

  group(
    'Given a loop of Grok\'s, "reply with the word tick", that its resume dropped (S541),',
    () {
      ChatLoop every(int? seconds) => ChatLoop(
        prompt: 'reply with the word tick',
        everySeconds: seconds,
        since: at,
      );

      test(
        'when it runs every 30 seconds and its command is made, '
        'then it is "/loop 30s reply with the word tick".',
        () {
          expect(
            loopCommandOf(every(30)),
            '/loop 30s reply with the word tick',
          );
        },
      );

      test(
        'when it runs every 90 seconds and its command is made, '
        'then it is "/loop 90s reply with the word tick": its interval in seconds, as no larger unit tells it whole.',
        () {
          expect(
            loopCommandOf(every(90)),
            '/loop 90s reply with the word tick',
          );
        },
      );

      test(
        'when it runs every 5 minutes and its command is made, '
        'then it is "/loop 5m reply with the word tick".',
        () {
          expect(
            loopCommandOf(every(300)),
            '/loop 5m reply with the word tick',
          );
        },
      );

      test(
        'when it runs every 2 hours and its command is made, '
        'then it is "/loop 2h reply with the word tick".',
        () {
          expect(
            loopCommandOf(every(7200)),
            '/loop 2h reply with the word tick',
          );
        },
      );

      test(
        'when it runs every day and its command is made, '
        'then it is "/loop 1d reply with the word tick".',
        () {
          expect(
            loopCommandOf(every(86400)),
            '/loop 1d reply with the word tick',
          );
        },
      );

      test(
        'when it runs at its own pace and its command is made, '
        'then it is "/loop reply with the word tick", its words alone.',
        () {
          expect(loopCommandOf(every(null)), '/loop reply with the word tick');
        },
      );
    },
  );

  group(
    'Given Codex 0.180\'s recording of a goal, and no database of its goals,',
    () {
      test(
        'when it is read through the goal you set at 05:13:11, '
        'then its goal stands working since then, with no time or tokens yet, taking Pause and Clear.',
        () async {
          final goal = (await standOf(
            AgentKind.codex,
            linesThrough('codex/goal_turns.jsonl', 'thread_goal_updated'),
          )).goal;

          expect(
            goal?.toJson(),
            ChatGoal(
              objective:
                  'Create a file named seven.txt containing the word met.',
              state: ChatGoalState.working,
              since: DateTime.utc(2026, 12, 26, 5, 13, 11),
              workedMs: 0,
              tokens: 0,
              actions: [GoalAction.pause, GoalAction.clear],
            ).toJson(),
          );
        },
      );

      test(
        'when it is read through your pause, '
        'then its goal stands paused by you, taking Resume and Clear.',
        () async {
          final goal = (await standOf(
            AgentKind.codex,
            linesThrough(
              'codex/goal_turns.jsonl',
              'thread_goal_updated',
              nth: 2,
            ),
          )).goal;

          expect(
            [goal?.state, goal?.pausedBy, ...?goal?.actions],
            [
              ChatGoalState.paused,
              GoalActor.you,
              GoalAction.resume,
              GoalAction.clear,
            ],
          );
        },
      );

      test(
        'when it is read through its agent\'s answer that the goal is met, '
        'then no goal stands.',
        () async {
          final stand = await standOf(
            AgentKind.codex,
            linesThrough('codex/goal_turns.jsonl', 'Goal achieved'),
          );

          expect(stand.goal, isNull);
        },
      );

      test(
        'when it is read through its agent\'s answer that the goal is blocked, '
        'then its goal stands blocked, taking Resume and Clear.',
        () async {
          final goal = (await standOf(
            AgentKind.codex,
            linesThrough(
              'codex/goal_resumed.jsonl',
              r'\"status\":\"blocked\"',
            ),
          )).goal;

          expect(
            [goal?.state, ...?goal?.actions],
            [ChatGoalState.blocked, GoalAction.resume, GoalAction.clear],
          );
        },
      );

      test(
        'when it is read through your clear, '
        'then no goal stands.',
        () async {
          final stand = await standOf(
            AgentKind.codex,
            linesThrough('codex/goal_replaced.jsonl', 'User cleared the goal'),
          );

          expect(stand.goal, isNull);
        },
      );
    },
  );

  group(
    'Given a Codex session whose lines tell its goal "The build is green", set at 14:30 and paused by you at 14:40,',
    () {
      late CodexGoals goals;
      late List<String> lines;

      setUp(() async {
        goals = await CodexGoals.start();
        lines = [
          codexGoalUpdated(
            at,
            objective: 'The build is green',
            status: 'active',
          ),
          codexGoalUpdated(
            at.add(const Duration(minutes: 10)),
            objective: 'The build is green',
            status: 'paused',
            setAt: at,
            tokens: 41200,
            seconds: 180,
          ),
        ];
      });

      /// The goal of [session] as [lines] and its row now tell it (mechanics
      /// only).
      Future<ChatGoal?> goalOf(String session, List<String> lines) async {
        final folder = (await scratchFolder()).path;
        final path = '$folder/transcript.jsonl';
        await writeLines(path, lines);
        final stand = await ChatGoalReader(directory: '$folder/goals').read(
          1,
          AgentKind.codex,
          [path],
          held: (program) => program.goalHeldIn(goals.home, session),
        );
        return stand.goal;
      }

      test(
        'when its row says it is paused, '
        'then it stands paused by you, since 14:30, with its time and its tokens.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'paused',
            setAt: at,
            tokens: 41200,
            seconds: 180,
          );

          expect(
            (await goalOf('s1', lines))?.toJson(),
            ChatGoal(
              objective: 'The build is green',
              state: ChatGoalState.paused,
              since: at,
              pausedBy: GoalActor.you,
              workedMs: 180000,
              tokens: 41200,
              actions: [GoalAction.resume, GoalAction.clear],
            ).toJson(),
          );
        },
      );

      test(
        'when its row says it is active, its count moved on since, '
        'then it stands working, with its row\'s time and tokens, taking Pause and Clear.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'active',
            setAt: at,
            tokens: 52000,
            seconds: 240,
          );
          final goal = await goalOf('s1', lines);

          expect(
            [
              goal?.state,
              goal?.pausedBy,
              goal?.workedMs,
              goal?.tokens,
              ...?goal?.actions,
            ],
            [
              ChatGoalState.working,
              null,
              240000,
              52000,
              GoalAction.pause,
              GoalAction.clear,
            ],
          );
        },
      );

      test(
        'when its row says it is blocked, '
        'then it stands blocked, taking Resume and Clear.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'blocked',
            setAt: at,
          );
          final goal = await goalOf('s1', lines);

          expect(
            [goal?.state, ...?goal?.actions],
            [ChatGoalState.blocked, GoalAction.resume, GoalAction.clear],
          );
        },
      );

      test(
        'when its row says its account ran out of usage, '
        'then it stands blocked, taking Resume and Clear.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'usage_limited',
            setAt: at,
          );
          final goal = await goalOf('s1', lines);

          expect(
            [goal?.state, ...?goal?.actions],
            [ChatGoalState.blocked, GoalAction.resume, GoalAction.clear],
          );
        },
      );

      test(
        'when its row says it went over its budget, 12,508 of 4,000 tokens, '
        'then it stands over its budget, with both, taking Clear alone.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'budget_limited',
            setAt: at,
            tokens: 12508,
            budget: 4000,
          );
          final goal = await goalOf('s1', lines);

          expect(
            [goal?.state, goal?.tokens, goal?.budget, ...?goal?.actions],
            [ChatGoalState.overBudget, 12508, 4000, GoalAction.clear],
          );
        },
      );

      test(
        'when its row says it is complete, '
        'then no goal stands.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'complete',
            setAt: at,
          );

          expect(await goalOf('s1', lines), isNull);
        },
      );

      test(
        'when it has no row any more, another session\'s still there, '
        'then no goal stands.',
        () async {
          goals.put(
            's2',
            objective: 'Another',
            status: 'active',
            setAt: at,
          );

          expect(await goalOf('s1', lines), isNull);
        },
      );

      test(
        'when its lines tell your clear at 14:50, before Codex took its row out, '
        'then no goal stands.',
        () async {
          goals.put(
            's1',
            objective: 'The build is green',
            status: 'paused',
            setAt: at,
          );

          expect(
            await goalOf('s1', [
              ...lines,
              codexGoalNoteLine(
                'n1',
                'User cleared the goal.',
                at.add(const Duration(minutes: 20)),
              ),
            ]),
            isNull,
          );
        },
      );

      test(
        'when its lines tell your clear at 14:50, and its row a goal set 18 ms after, "The docs are up", '
        'then that goal stands working.',
        () async {
          final cleared = at.add(const Duration(minutes: 20));
          goals.put(
            's1',
            objective: 'The docs are up',
            status: 'active',
            setAt: cleared.add(const Duration(milliseconds: 18)),
          );
          final goal = await goalOf('s1', [
            ...lines,
            codexGoalNoteLine('n1', 'User cleared the goal.', cleared),
          ]);

          expect(
            (goal?.objective, goal?.state),
            ('The docs are up', ChatGoalState.working),
          );
        },
      );
    },
  );

  group(
    'Given a Codex session whose goal "The build is green" was set at 14:30, in a turn that began then,',
    () {
      /// When its agent met it: 14:33:20.
      final metAt = at.add(const Duration(minutes: 3, seconds: 20));

      /// When that turn ended: 14:33:40.
      final ended = at.add(const Duration(minutes: 3, seconds: 40));
      late CodexGoals goals;
      late String folder;

      setUp(() async {
        goals = await CodexGoals.start();
        folder = (await scratchFolder()).path;
      });

      /// Has its row say it was met at 14:33:20, after [seconds] and 41,200
      /// tokens (mechanics only).
      void rowMet({required int seconds, DateTime? changedAt}) => goals.put(
        's1',
        objective: 'The build is green',
        status: 'complete',
        setAt: at.add(const Duration(milliseconds: 412)),
        changedAt: changedAt ?? metAt,
        tokens: 41200,
        seconds: seconds,
      );

      /// The goal met that no line of [lines] says so of, with when its own
      /// line closes it, as they and its row tell it to a server that starts
      /// (mechanics only).
      Future<(String, DateTime)?> unsaid(List<String> lines) async {
        final path = '$folder/transcript.jsonl';
        await writeLines(path, [
          codexTurnStarts(at),
          codexGoalUpdated(
            at,
            objective: 'The build is green',
            status: 'active',
          ),
          ...lines,
        ]);
        final stand = await ChatGoalReader(directory: '$folder/goals').read(
          1,
          AgentKind.codex,
          [path],
          held: (program) => program.goalHeldIn(goals.home, 's1'),
        );
        return switch (stand.met) {
          final met? => (met.goal.objective, met.closesAt),
          null => null,
        };
      }

      test(
        'when its agent met it at 14:33:20 with nothing printed, and the turn ended at 14:33:40, '
        'then its line closes it at the turn\'s end.',
        () async {
          rowMet(seconds: 200);

          expect(
            await unsaid([codexTurnEnd(ended)]),
            ('The build is green', ended),
          );
        },
      );

      test(
        'when its agent met it at 14:33:20 with nothing printed, and you stopped the turn at 14:33:40, '
        'then its line closes it there.',
        () async {
          rowMet(seconds: 200);

          expect(
            await unsaid([codexTurnAborted(ended)]),
            ('The build is green', ended),
          );
        },
      );

      test(
        'when its agent met it at 14:33:20, its script printing its tool\'s answer, and the turn ended, '
        'then no line is owed: that one says so.',
        () async {
          rowMet(seconds: 200);

          expect(
            await unsaid([
              codexCommandOutput(
                'call-1',
                codexGoalMetAnswer(
                  'The build is green',
                  setAt: at,
                  metAt: metAt,
                  seconds: 200,
                  tokens: 41200,
                ),
                metAt,
              ),
              codexTurnEnd(ended),
            ]),
            isNull,
          );
        },
      );

      test(
        'when its agent met it within a second, its script printing its tool\'s answer, which then notes nothing achieved, and the turn ended, '
        'then its line closes it at the turn\'s end.',
        () async {
          rowMet(seconds: 0);

          expect(
            await unsaid([
              codexCommandOutput(
                'call-1',
                codexGoalMetAnswer(
                  'The build is green',
                  setAt: at,
                  metAt: metAt,
                  seconds: 0,
                  tokens: 41200,
                ),
                metAt,
              ),
              codexTurnEnd(ended),
            ]),
            ('The build is green', ended),
          );
        },
      );

      test(
        'when a turn of yours went by at 14:50, after the one that met it with nothing printed, before the server read either, '
        'then its line closes it as it was met, at 14:33:20.',
        () async {
          final yours = at.add(const Duration(minutes: 20));
          rowMet(seconds: 200);

          expect(
            await unsaid([
              codexTurnEnd(ended),
              codexTurnStarts(yours),
              codexTurnEnd(yours.add(const Duration(minutes: 1))),
            ]),
            ('The build is green', metAt),
          );
        },
      );

      test(
        'when its script printed that it was met, you resumed it at 14:50, and its agent met it again by 14:51 with nothing printed, '
        'then its line closes it at that turn\'s end.',
        () async {
          final resumed = at.add(const Duration(minutes: 20));
          final again = at.add(const Duration(minutes: 21));
          rowMet(
            seconds: 240,
            changedAt: again.subtract(const Duration(seconds: 5)),
          );

          expect(
            await unsaid([
              codexCommandOutput(
                'call-1',
                codexGoalMetAnswer(
                  'The build is green',
                  setAt: at,
                  metAt: metAt,
                  seconds: 200,
                  tokens: 41200,
                ),
                metAt,
              ),
              codexTurnEnd(ended),
              codexGoalUpdated(
                resumed,
                objective: 'The build is green',
                status: 'active',
                setAt: at,
                tokens: 41200,
                seconds: 200,
              ),
              codexTurnStarts(resumed),
              codexTurnEnd(again),
            ]),
            ('The build is green', again),
          );
        },
      );

      test(
        'when the server starts again after its script printed that it was met, and the turn ends then, '
        'then no line is owed still.',
        () async {
          final printed = [
            codexCommandOutput(
              'call-1',
              codexGoalMetAnswer(
                'The build is green',
                setAt: at,
                metAt: metAt,
                seconds: 200,
                tokens: 41200,
              ),
              metAt,
            ),
          ];
          rowMet(seconds: 200);
          await unsaid(printed);

          expect(await unsaid([...printed, codexTurnEnd(ended)]), isNull);
        },
      );
    },
  );
}
