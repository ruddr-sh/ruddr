import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// An @ is yours only (SPEC §21): every paused member it names resumes, the
/// message waiting for the first of them only; and a member that ends is
/// waited for no more. A file you picked names no member, though Claude
/// takes it after an @ (S230).
void main() {
  withServerpod('Members an @ names', (builder, _) {
    group(
      'Given a coordinator, idle, and its members "implementer" and "reviewer" paused to resume sessions "m-impl" and "m-rev",',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat implementer;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          implementer = await pausedMember(
            world,
            coordinator,
            'implementer',
            'm-impl',
          );
          reviewer = await pausedMember(
            world,
            coordinator,
            'reviewer',
            'm-rev',
          );
        });

        group(
          'when you send "Ask @implementer, then @reviewer" to the coordinator,',
          () {
            late List<List<String>> reviewerRuns;
            late List<ChatItem> waiting;

            setUpAll(() async {
              await world.agents.sendToChat(
                coordinator.chatId,
                'Ask @implementer, then @reviewer',
              );
              await until(() => world.runsOf(implementer.id!).length == 2);
              await until(() => world.runsOf(reviewer.id!).length == 2);
              reviewerRuns = world.runsOf(reviewer.id!);
              waiting = world.agents.heldOf(coordinator.chatId);
            });

            test('then the reviewer resumes its session too.', () {
              expect(
                reviewerRuns.last,
                containsAllInOrder(['--resume', 'm-rev']),
              );
            });

            test('then the message waits for the implementer only.', () {
              expect(
                [for (final item in waiting) (item.text, item.toName)],
                [('Ask @implementer, then @reviewer', 'implementer')],
              );
            });
          },
        );
      },
    );

    group(
      'Given a coordinator, idle, and "Ask @reviewer for a second pass" waiting in its chat for its member "reviewer", resumed from session "m-ends", not yet ready,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          reviewer = await pausedMember(
            world,
            coordinator,
            'reviewer',
            'm-ends',
          );
          await world.agents.sendToChat(
            coordinator.chatId,
            'Ask @reviewer for a second pass',
          );
          await until(() => world.agentOf(reviewer.id!)?.live ?? false);
        });

        group('when the reviewer\'s resumed agent ends,', () {
          late List<String> typed;

          setUpAll(() async {
            await world.agents.gateway.kill(world.agentOf(reviewer.id!)!.id);
            await until(() => world.typedInto(coordinator.id).isNotEmpty);
            await world.agents.gateway.get(coordinator.id);
            typed = world.typedInto(coordinator.id);
          });

          test('then the message goes into the coordinator at once.', () {
            expect(typed, ['Ask @reviewer for a second pass']);
          });
        });
      },
    );

    group(
      'Given a Claude coordinator, idle, and its member "reviewer" paused to resume session "m-file",',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch(kind: AgentKind.claude);
          await world.status(coordinator.id, 'idle');
          reviewer = await pausedMember(
            world,
            coordinator,
            'reviewer',
            'm-file',
          );
        });

        group(
          'when you send "Read reviewer/notes.md" to the coordinator, the file reviewer/notes.md picked,',
          () {
            late bool waits;
            late List<String> typed;
            late int reviewerRuns;

            setUpAll(() async {
              const text = 'Read reviewer/notes.md';
              waits = await world.agents.sendToChat(
                coordinator.chatId,
                text,
                chips: [
                  MessageChip(
                    kind: MessageChipKind.file,
                    start: 5,
                    end: text.length,
                    value: 'reviewer/notes.md',
                  ),
                ],
              );
              await until(() => world.typedInto(coordinator.id).isNotEmpty);
              typed = world.typedInto(coordinator.id);
              reviewerRuns = world.runsOf(reviewer.id!).length;
            });

            test(
              'then it goes into the coordinator at once, the file after Claude\'s @.',
              () {
                expect(waits, isFalse);
                expect(typed, ['Read @reviewer/notes.md']);
              },
            );

            test('then the reviewer stays paused.', () {
              expect(reviewerRuns, 1);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
