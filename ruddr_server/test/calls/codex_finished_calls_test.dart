import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show codexReply;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

void main() {
  withServerpod('Codex finished calls', (sessions, _) {
    group('Given a Codex chat working on your prompt,', () {
      late CallWorld world;
      late AgentView agent;
      late File transcript;

      setUpAll(() async {
        world = await CallWorld.start(sessions);
        agent = await world.chats.launch(kind: AgentKind.codex);
        await world.statusOf(agent, 'working');
        transcript = await world.transcriptOf(agent);
      });

      group('when Codex records the completed turn, with its answer,', () {
        late List<Call> made;

        setUpAll(() async {
          final at = DateTime.now().toUtc();
          final end = at.add(const Duration(seconds: 2));
          await world.write(agent, transcript, [
            codexPrompt('owner-task', 'Check the parser.', at),
            codexReply(
              'owner-answer',
              'The parser is fine.',
              at.add(const Duration(seconds: 1)),
            ),
            codexEnd(end),
          ], end: end);
          made = await world.made();
        });

        test('then your finished turn calls once.', () {
          expect(
            [for (final call in made) (call.type, call.chatId)],
            [(CallType.finished, agent.chatId)],
          );
        });
      });
    });

    group('Given a Codex member working on its coordinator\'s first task,', () {
      late CallWorld world;
      late Teammate member;
      late File transcript;
      late String typed;

      setUpAll(() async {
        world = await CallWorld.start(sessions, roles: await teamRoles());
        final coordinator = await coordinatorIn(world.chats);
        await world.statusOf(coordinator.agent, 'working');
        member = await startIn(
          world.chats,
          coordinator,
          'reviewer',
          task: 'Review the parser',
        );
        await readyIn(world.chats, member);
        typed =
            sends(
                  world.chats.core,
                ).where((send) => send.$1 == member.agent.id).single.$2
                as String;
        await world.statusOf(member.agent, 'working');
        transcript = await world.transcriptOf(member.agent);
      });

      group('when Codex records the completed review,', () {
        late List<Call> made;

        setUpAll(() async {
          final at = DateTime.now().toUtc();
          final end = at.add(const Duration(seconds: 2));
          await world.write(member.agent, transcript, [
            codexPrompt('review-task', typed, at),
            codexEnd(end),
          ], end: end);
          made = await world.made();
        });

        test('then no call claims that assigned task was yours.', () {
          expect(made, isEmpty);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}

String codexPrompt(String id, String text, DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'UserMessage',
      'id': id,
      'content': [
        {'text': text},
      ],
    },
  },
});

String codexEnd(DateTime at) => jsonEncode({
  'timestamp': at.toUtc().toIso8601String(),
  'type': 'event_msg',
  'payload': {'type': 'task_complete'},
});
