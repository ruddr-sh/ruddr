import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../grok/support/grok_lines.dart' show grokReply, grokTurn, grokUser;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// Whose turn ended (S51's rule, 5): a member's is yours once you write in
/// its chat, as the server sends your words; a turn that ended while the
/// server was down is read back when it starts.
void main() {
  withServerpod('Your words in a finished turn', (sessionBuilder, _) {
    group('Given a member working on the task its coordinator started,', () {
      late CallWorld world;
      late Teammate member;
      late File transcript;
      late String typed;

      setUpAll(() async {
        world = await CallWorld.start(sessionBuilder, roles: await teamRoles());
        final coordinator = await coordinatorIn(world.chats);
        await world.statusOf(coordinator.agent, 'working');
        member = await startIn(
          world.chats,
          coordinator,
          'implementer',
          task: 'Fix the parser',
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

      group(
        'when you write "Also add a test" in its chat, and its turn ends, ',
        () {
          late List<Call> made;

          setUpAll(() async {
            await world.chats.agents.sendToChat(
              member.chatId,
              'Also add a test',
            );
            final at = DateTime.now().toUtc();
            final end = at.add(const Duration(seconds: 3));
            await world.write(member.agent, transcript, [
              claudePrompt('member-task', typed, at),
              claudePrompt(
                'your-words',
                'Also add a test',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'member-answer',
                'The parser is fixed, with a test.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('member-end', end),
            ], end: end);
            made = await world.made();
          });

          test('then one finished call is made for the member\'s chat.', () {
            expect(
              [for (final call in made) (call.type, call.chatId)],
              [(CallType.finished, member.chatId)],
            );
          });
        },
      );
    });

    group('Given a working chat with its transcript, and the server down,', () {
      late CallWorld world;
      late AgentView agent;
      late File transcript;

      setUpAll(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        transcript = await world.transcriptOf(agent);
        await world.stop();
      });

      group(
        'when the turn of your prompt "Fix the parser" ends, '
        'and the server starts again,',
        () {
          late List<Call> made;

          setUpAll(() async {
            final at = DateTime.now().toUtc();
            final end = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                'Fix the parser',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'Fixed.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            await world.restart();
            made = await world.made();
          });

          test('then one finished call is made for its chat.', () {
            expect(
              [for (final call in made) (call.type, call.chatId)],
              [(CallType.finished, agent.chatId)],
            );
          });
        },
      );
    });

    group(
      'Given a Grok chat at work on your "Look at the tests.", its turn on your message before answered and its end not read yet,',
      () {
        late CallWorld world;
        late AgentView agent;
        late File transcript;
        late DateTime at;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.chats.launch(kind: AgentKind.grok);
          await world.statusOf(agent, 'working');
          transcript = await world.transcriptOf(agent);
          at = DateTime.now().toUtc();
          await transcript.writeAsString(
            [
              grokUser('g-1', 1, 'Look at the parser.', at),
              grokReply(
                'g-1',
                2,
                'It holds.',
                at.add(const Duration(seconds: 1)),
              ),
              grokUser(
                'g-1',
                3,
                'Look at the tests.',
                at.add(const Duration(seconds: 2)),
              ),
            ].map((line) => '$line\n').join(),
            mode: FileMode.append,
          );
        });

        test(
          'when the end of the turn before comes, then its answer and its own end, '
          'then each turn calls once, at its own end (S873).',
          () async {
            final before = at.add(const Duration(seconds: 1));
            final end = at.add(const Duration(seconds: 4));
            await world.write(agent, transcript, [
              jsonEncode({
                ...jsonDecode(grokTurn('g-1', 1, before))
                    as Map<String, Object?>,
                'before': 1,
              }),
            ], end: before);
            await world.write(agent, transcript, [
              grokReply(
                'g-1',
                4,
                'They pass.',
                at.add(const Duration(seconds: 3)),
              ),
              grokTurn('g-1', 2, end),
            ], end: end);

            final made = await world.made();

            expect(
              [for (final call in made) (call.type, call.item)],
              [
                (
                  CallType.finished,
                  '${agent.chatId}:${before.microsecondsSinceEpoch}',
                ),
                (
                  CallType.finished,
                  '${agent.chatId}:${end.microsecondsSinceEpoch}',
                ),
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
