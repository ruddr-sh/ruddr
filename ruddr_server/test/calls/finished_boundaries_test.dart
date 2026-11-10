import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

void main() {
  withServerpod('Finished call boundaries', (sessionBuilder, _) {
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

      group('when the member finishes that first task,', () {
        late List<Call> made;

        setUpAll(() async {
          final at = DateTime.now().toUtc();
          final end = at.add(const Duration(seconds: 2));
          await world.write(member.agent, transcript, [
            claudePrompt('member-task', typed, at),
            claudeReply(
              'member-answer',
              'The parser is fixed.',
              at.add(const Duration(seconds: 1)),
              tokens: 3000,
            ),
            claudeTurnEnd('member-end', end),
          ], end: end);
          made = await world.made();
        });

        test(
          'then no finished call claims the coordinator\'s task was yours.',
          () {
            expect(made, isEmpty);
          },
        );
      });
    });

    group(
      'Given your coding turn with five MiB of output since your prompt,',
      () {
        late CallWorld world;
        late AgentView agent;
        late File transcript;
        late DateTime end;

        setUpAll(() async {
          world = await CallWorld.start(sessionBuilder);
          agent = await world.launch();
          transcript = await world.transcriptOf(agent);
          final at = DateTime.now().toUtc();
          final output = 'build output ' * 2100;
          end = at.add(const Duration(seconds: 250));
          final lines = [
            claudePrompt(
              'long-task',
              'Fix the build and check every target.',
              at,
            ),
            for (var i = 0; i < 210; i++)
              claudeReply(
                'build-$i',
                output,
                at.add(Duration(seconds: i + 1)),
                tokens: 3000,
              ),
          ];
          await transcript.writeAsString('${lines.join('\n')}\n');
        });

        group('when the coding turn ends,', () {
          late List<Call> made;

          setUpAll(() async {
            await world.write(agent, transcript, [
              claudeTurnEnd('long-end', end),
            ], end: end);
            made = await world.made();
          });

          test('then its output calls once for you.', () {
            expect(
              [for (final call in made) (call.type, call.chatId)],
              [(CallType.finished, agent.chatId)],
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
