import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show routineNote, typedNote;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudeCommandCall,
        claudeCommandEnded,
        claudeEnqueue,
        claudePrompt,
        claudeRemove,
        claudeReply,
        claudeTakenMidTurn,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// A turn your note began, on a page, a review or a decision, calls you once it
/// ends with words, which are a message to you (S941; quiet.md, *Whose turn it
/// is*), as a turn your message began does; one that ends with `·` alone calls
/// no one. So does the turn that a job's end begins, where the job was left
/// running in a turn of yours, by your message or your note, and one that a wake
/// begins which its agent asked for in such a turn (S966).
void main() {
  withServerpod('Calls for a note of yours', (sessionBuilder, _) {
    group('Given a working chat with its transcript,', () {
      const note =
          'harbor-review page note n3 on the review · “Can this be fixed?”';
      late CallWorld world;
      late AgentView agent;
      late File transcript;
      late DateTime at;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        transcript = await world.transcriptOf(agent);
        at = DateTime.now().toUtc();
      });

      /// The calls made once the turn that a watch of [lines] begins has ended
      /// with [words], 3 s after [at] (mechanics only).
      Future<List<(CallType, int)>> callsAfter(
        List<String> lines, {
        required String words,
      }) async {
        final end = at.add(const Duration(seconds: 3));
        await world.write(agent, transcript, [
          claudePrompt(
            'w1',
            typedNote(lines),
            at.add(const Duration(seconds: 1)),
          ),
          claudeReply(
            'r1',
            words,
            at.add(const Duration(seconds: 2)),
            tokens: 3000,
          ),
          claudeTurnEnd('e1', end),
        ], end: end);
        return [
          for (final call in await world.made()) (call.type, call.chatId),
        ];
      }

      test(
        'when the turn of your note on a review ends with "Two drafts still have the old wording.", '
        'then one finished call is made for its chat.',
        () async {
          final calls = await callsAfter([
            note,
          ], words: 'Two drafts still have the old wording.');

          expect(calls, [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when the turn of your note on a review ends with "Two drafts still have the old wording.", '
        'then its row says it answered you then.',
        () async {
          await callsAfter([
            note,
          ], words: 'Two drafts still have the old wording.');

          expect(
            world.chats.list.rowOf(agent.chatId)!.answeredAt,
            at.add(const Duration(seconds: 3)),
          );
        },
      );

      test(
        'when the turn of a watch that holds your note beside a unit\'s step ends with "Both are in.", '
        'then one finished call is made for its chat.',
        () async {
          final calls = await callsAfter([
            'unit S1 passed',
            note,
          ], words: 'Both are in.');

          expect(calls, [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when the turn of your note on a review ends with `·` alone, '
        'then no call is made.',
        () async {
          final calls = await callsAfter([note], words: '·');

          expect(calls, isEmpty);
        },
      );

      test(
        'when the turn of your note on a review says "The answer is in its thread.", then `·` alone right after, and ends, '
        'then no call is made.',
        () async {
          final end = at.add(const Duration(seconds: 4));
          await world.write(agent, transcript, [
            claudePrompt(
              'w1',
              typedNote([note]),
              at.add(const Duration(seconds: 1)),
            ),
            claudeReply(
              'r1',
              'The answer is in its thread.',
              at.add(const Duration(seconds: 2)),
              tokens: 3000,
            ),
            claudeReply(
              'r2',
              '·',
              at.add(const Duration(seconds: 3)),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', end),
          ], end: end);

          expect(await world.made(), isEmpty);
        },
      );

      /// Writes the turn that [prompt] begins, 1 s after [at], which leaves the
      /// tests running and ends with no words (mechanics only).
      Future<void> leavesTests(String prompt) async {
        final end = at.add(const Duration(seconds: 4));
        await world.write(agent, transcript, [
          claudePrompt('w1', prompt, at.add(const Duration(seconds: 1))),
          claudeBackgroundCall(
            'tests',
            'dart test',
            at.add(const Duration(seconds: 2)),
          ),
          claudeTaskStarted('tests', at.add(const Duration(seconds: 3))),
          claudeTurnEnd('e1', end),
        ], end: end);
      }

      /// Writes the turn that the tests' end begins, which ends with [words] 9 s
      /// after [at] (mechanics only).
      Future<void> testsEnd({required String words}) async {
        final end = at.add(const Duration(seconds: 9));
        await world.write(agent, transcript, [
          claudeTaskNotice(
            'tests',
            'The tests completed',
            at.add(const Duration(seconds: 7)),
            call: 'toolu_tests',
          ),
          claudeReply(
            'r1',
            words,
            at.add(const Duration(seconds: 8)),
            tokens: 3000,
          ),
          claudeTurnEnd('e2', end),
        ], end: end);
      }

      /// The calls made, each its kind and its chat (mechanics only).
      Future<List<(CallType, int)>> callsMade() async => [
        for (final call in await world.made()) (call.type, call.chatId),
      ];

      test(
        'when tests left running in your message\'s turn end, and their turn ends with "The tests pass.", '
        'then one finished call is made for its chat.',
        () async {
          await leavesTests('Run the tests.');
          await testsEnd(words: 'The tests pass.');

          expect(await callsMade(), [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when tests left running in your message\'s turn end, and their turn says "They pass, as planned.", then `·` alone right after, and ends, '
        'then no call is made.',
        () async {
          await leavesTests('Run the tests.');
          final end = at.add(const Duration(seconds: 10));
          await world.write(agent, transcript, [
            claudeTaskNotice(
              'tests',
              'The tests completed',
              at.add(const Duration(seconds: 7)),
              call: 'toolu_tests',
            ),
            claudeReply(
              'r1',
              'They pass, as planned.',
              at.add(const Duration(seconds: 8)),
              tokens: 3000,
            ),
            claudeReply(
              'r2',
              '·',
              at.add(const Duration(seconds: 9)),
              tokens: 3000,
            ),
            claudeTurnEnd('e2', end),
          ], end: end);

          expect(await callsMade(), isEmpty);
        },
      );

      test(
        'when tests left running in your note\'s turn, before it took a second note of yours, end, and their turn ends with "The tests pass.", '
        'then a finished call is made for each of the two turns.',
        () async {
          final second = typedNote([
            'harbor-review page note n5 on the review · “And the title?”',
          ]);
          final end = at.add(const Duration(seconds: 6));
          await world.write(agent, transcript, [
            claudePrompt(
              'w1',
              typedNote([note]),
              at.add(const Duration(seconds: 1)),
            ),
            claudeBackgroundCall(
              'tests',
              'dart test',
              at.add(const Duration(seconds: 2)),
            ),
            claudeTaskStarted('tests', at.add(const Duration(seconds: 3))),
            claudeEnqueue(second, at.add(const Duration(seconds: 4))),
            claudeRemove(second, at.add(const Duration(seconds: 4))),
            claudeTakenMidTurn(
              'w2',
              second,
              at.add(const Duration(seconds: 4)),
            ),
            claudeReply(
              'r0',
              'Both are in.',
              at.add(const Duration(seconds: 5)),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', end),
          ], end: end);
          await world.made();

          await testsEnd(words: 'The tests pass.');

          expect(await callsMade(), [
            (CallType.finished, agent.chatId),
            (CallType.finished, agent.chatId),
          ]);
        },
      );

      test(
        'when tests left running in your note\'s turn end, and their turn ends with "The tests pass.", '
        'then one finished call is made for its chat.',
        () async {
          await leavesTests(typedNote([note]));
          await testsEnd(words: 'The tests pass.');

          expect(await callsMade(), [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when tests left running in your note\'s turn end while the calls are down, their turn ending with "The tests pass.", and the calls start again, '
        'then one finished call is made for its chat.',
        () async {
          await leavesTests(typedNote([note]));
          await world.stop();
          await testsEnd(words: 'The tests pass.');
          await world.restart();

          expect(await callsMade(), [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when tests left running in a member\'s mail\'s turn end, and their turn ends with "The tests pass.", '
        'then no call is made.',
        () async {
          await leavesTests('<hc from="t12 builder">done: S1.</hc>');
          await testsEnd(words: 'The tests pass.');

          expect(await callsMade(), isEmpty);
        },
      );

      /// Writes the turn that [prompt] begins, 1 s after [at], in which its agent
      /// asks for the wake w3 and says nothing, then w3's, which ends with [words]
      /// 9 s after [at] (mechanics only).
      Future<void> wakesFrom(String prompt, {required String words}) async {
        final asked = at.add(const Duration(seconds: 4));
        await world.write(agent, transcript, [
          claudePrompt('p1', prompt, at.add(const Duration(seconds: 1))),
          claudeCommandCall(
            'c1',
            'ruddr wake at 11:00',
            at.add(const Duration(seconds: 2)),
          ),
          claudeCommandEnded(
            'c1',
            'w3 · wakes you at 11:00',
            at.add(const Duration(seconds: 3)),
          ),
          claudeTurnEnd('e1', asked),
        ], end: asked);
        final end = at.add(const Duration(seconds: 9));
        await world.write(agent, transcript, [
          claudePrompt(
            'w1',
            typedNote(['wake w3 · it\'s 11:00']),
            at.add(const Duration(seconds: 7)),
          ),
          claudeReply(
            'r1',
            words,
            at.add(const Duration(seconds: 8)),
            tokens: 3000,
          ),
          claudeTurnEnd('e2', end),
        ], end: end);
      }

      test(
        'when a wake asked for in your message\'s turn comes, and its turn ends with "It landed.", '
        'then one finished call is made for its chat (S966).',
        () async {
          await wakesFrom(
            'Tell me at 11:00 whether it landed.',
            words: 'It landed.',
          );

          expect(await callsMade(), [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when a wake asked for on a run of your routine comes, and its turn ends with "A third rose.", '
        'then no call is made, as a run makes none (S966).',
        () async {
          await wakesFrom(
            routineNote(
              name: 'The numbers',
              instructions: 'Read the numbers, then again at 11:00.',
            ),
            words: 'A third rose.',
          );

          expect(await callsMade(), isEmpty);
        },
      );

      test(
        'when the turn of a wake you never wrote ends with "The land is in.", '
        'then no call is made.',
        () async {
          final calls = await callsAfter([
            'wake w3 · S1 landed',
          ], words: 'The land is in.');

          expect(calls, isEmpty);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
