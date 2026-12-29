import 'dart:io';

import 'package:ruddr_client/asks.dart';
import 'package:ruddr_server/src/decisions/ask_sent.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// The turn of an ask you sent from a review's or an issue's sheet is yours,
/// with the words its box came with too, which draw nothing in the chat (S900):
/// its end calls you once, and puts the dot on its row. What Ruddr types with
/// nothing pressed calls no one.
void main() {
  withServerpod('Calls for an ask of yours', (sessionBuilder, _) {
    group('Given a working chat with its transcript,', () {
      const pull = 'https://github.com/acme/harbor/pull/11';
      const issue = 'https://github.com/acme/harbor/issues/5';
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

      /// The calls made once the turn that [text], typed into the agent, starts
      /// has ended, with its answer, 3 s after [at] (mechanics only).
      Future<List<(CallType, int)>> callsAfter(String text) async {
        final end = at.add(const Duration(seconds: 3));
        await world.write(agent, transcript, [
          claudePrompt('u1', text, at.add(const Duration(seconds: 1))),
          claudeReply(
            'r1',
            "Here's my plan.",
            at.add(const Duration(seconds: 2)),
            tokens: 3000,
          ),
          claudeTurnEnd('e1', end),
        ], end: end);
        return [
          for (final call in await world.made()) (call.type, call.chatId),
        ];
      }

      /// [ask], as a box that came with [box] held it, sent with [address]
      /// (mechanics only).
      String sent(String ask, {required String box, required String address}) {
        final (:yours, :after) = askSent(ask, boxes: {box}, rest: [address]);
        return '$yours$after';
      }

      test(
        'when the turn of a review\'s ask, as its box came, ends, '
        'then one finished call is made for its chat.',
        () async {
          final calls = await callsAfter(
            sent(reviewAsk(11), box: reviewAsk(11), address: pull),
          );

          expect(calls, [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when the turn of a review\'s ask, as its box came, ends, '
        'then its row says it answered you then.',
        () async {
          await callsAfter(
            sent(reviewAsk(11), box: reviewAsk(11), address: pull),
          );

          expect(
            world.chats.list.rowOf(agent.chatId)!.answeredAt,
            at.add(const Duration(seconds: 3)),
          );
        },
      );

      test(
        'when the turn of a review\'s ask in your own words, "Look at the moorings", ends, '
        'then one finished call is made for its chat.',
        () async {
          final calls = await callsAfter(
            sent('Look at the moorings', box: reviewAsk(11), address: pull),
          );

          expect(calls, [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when the turn of an issue\'s ask, as its box came, ends, '
        'then one finished call is made for its chat.',
        () async {
          final calls = await callsAfter(
            sent(issueAsk(5), box: issueAsk(5), address: issue),
          );

          expect(calls, [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when the turn of an issue\'s ask in your own words, "Start with the bookings", ends, '
        'then one finished call is made for its chat.',
        () async {
          final calls = await callsAfter(
            sent('Start with the bookings', box: issueAsk(5), address: issue),
          );

          expect(calls, [(CallType.finished, agent.chatId)]);
        },
      );

      test(
        'when the turn of a unit\'s step, which Ruddr types with nothing pressed, ends, '
        'then no call is made.',
        () async {
          final calls = await callsAfter(typedNote(['unit S1 passed']));

          expect(calls, isEmpty);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
