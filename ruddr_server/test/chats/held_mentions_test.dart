import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudeCompaction, claudeReply, claudeTurnEnd;
import 'support/pause_chats.dart';
import 'support/pause_world.dart';

/// An @ is yours only (SPEC §21): every paused member it names resumes, the
/// message waiting for the first of them only; and a member that ends is
/// waited for no more. A file you picked names no member, though Claude
/// takes it after an @ (S230). What an @ held goes in as its record types
/// what's held, never past a compaction that holds it (S296).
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
      'Given a coordinator named Payments reporting session "c-asks", paused, and its member "implementer" idle, reporting session "m-asks",',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat implementer;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          (coordinator, _) = await idleChat(world, 'c-asks');
          await world.agents.rename(coordinator.chatId, 'Payments');
          implementer = await idleMember(
            world,
            coordinator,
            'implementer',
            'm-asks',
          );
          await world.pauses.pause(coordinator.chatId);
        });

        group(
          'when you send "Ask @coordinator for the plan" to the implementer,',
          () {
            late List<ChatItem> waiting;

            setUpAll(() async {
              await world.agents.sendToChat(
                implementer.id!,
                'Ask @coordinator for the plan',
              );
              await until(
                () => world.runsOf(coordinator.chatId).length == 2,
                what: 'the coordinator to resume',
              );
              waiting = world.agents.heldOf(implementer.id!);
            });

            test(
              'then the message waits for the coordinator, named Payments, by its chat\'s name, as the app names every chat (L539).',
              () {
                expect(
                  [for (final item in waiting) (item.text, item.toName)],
                  [('Ask @coordinator for the plan', 'Payments')],
                );
              },
            );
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

    test(
      'Given a coordinator, idle, and "Ask @reviewer for a second pass" waiting in its chat for its member "reviewer", resumed from session "m-crashes", not yet ready, '
      'when the reviewer\'s program ends by itself, so it can\'t come back, '
      'then the message goes into the coordinator.',
      () async {
        final world = await PauseWorld.start(builder, roles: await teamRoles());
        final coordinator = await world.launch();
        await world.status(coordinator.id, 'idle');
        final reviewer = await pausedMember(
          world,
          coordinator,
          'reviewer',
          'm-crashes',
        );
        await world.agents.sendToChat(
          coordinator.chatId,
          'Ask @reviewer for a second pass',
        );
        await until(
          () => world.agentOf(reviewer.id!)?.live ?? false,
          what: 'its agent started',
        );

        world.terminals.exit(world.agentOf(reviewer.id!)!.id, exitCode: 1);
        await until(
          () => world.typedInto(coordinator.id).isNotEmpty,
          what: 'the message typed',
        );

        expect(world.typedInto(coordinator.id), [
          'Ask @reviewer for a second pass',
        ]);
      },
    );

    test(
      'Given a coordinator that asks you something, "Ask @reviewer for a second pass" waiting in its chat, and its member "reviewer", resumed for it from session "m-gone", whose program ended by itself, '
      'when the server starts again, and the coordinator rests, '
      'then the message goes in, the reviewer not started again.',
      () async {
        final roles = await teamRoles();
        final world = await PauseWorld.start(builder, roles: roles);
        final coordinator = await world.launch();
        await world.status(coordinator.id, 'idle');
        final reviewer = await pausedMember(
          world,
          coordinator,
          'reviewer',
          'm-gone',
        );
        world.terminals.status(coordinator.id, 'blocked', kind: 'question');
        await world.agents.until(
          coordinator.chatId,
          (record) => record.liveTerminal?.blockedOnYou ?? false,
          timeout: hangAfter,
        );
        await world.agents.sendToChat(
          coordinator.chatId,
          'Ask @reviewer for a second pass',
        );
        await until(
          () => world.agentOf(reviewer.id!)?.live ?? false,
          what: 'its agent started',
        );
        world.terminals.exit(world.agentOf(reviewer.id!)!.id, exitCode: 1);
        await until(
          () => world.agents.endedComingBack(reviewer.id!),
          what: 'its end',
        );
        final runs = world.runsOf(reviewer.id!).length;

        await world.close();
        final after = await PauseWorld.start(
          builder,
          core: world.core,
          terminals: world.terminals,
          roles: roles,
        );
        await after.pauses.start();
        await after.status(coordinator.id, 'idle');
        await until(
          () => after.typedInto(coordinator.id).isNotEmpty,
          what: 'the message typed',
        );

        expect(
          [after.typedInto(coordinator.id), after.runsOf(reviewer.id!).length],
          [
            ['Ask @reviewer for a second pass'],
            runs,
          ],
        );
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
    group(
      'Given a Claude coordinator at 40,000 tokens reporting session "s296-mention", its member "reviewer" paused to resume session "m-compact", and the coordinator\'s compaction gone in, its /compact typed and at work,',
      () {
        const message = 'Ask @reviewer for a second pass';
        late PauseWorld world;
        late AgentView coordinator;
        late Chat reviewer;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch(kind: AgentKind.claude);
          final at = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          path = '${(await scratchFolder()).path}/chat.jsonl';
          await writeLines(path, [
            claudeReply('reply', 'Ready.', at, tokens: 40000),
            claudeTurnEnd('end', at),
          ]);
          await world.labelSession(
            coordinator.id,
            sessionId: 's296-mention',
            path: path,
          );
          await rowRead(
            world.list,
            coordinator.chatId,
            (row) => row.lastTurnEndedAt == at,
          );
          await world.status(coordinator.id, 'idle');
          reviewer = await pausedMember(
            world,
            coordinator,
            'reviewer',
            'm-compact',
          );
          await world.compactor.compactMember(coordinator.chatId);
          await until(
            () => world.typedInto(coordinator.id).contains('/compact'),
            what: 'the coordinator\'s /compact to go in',
          );
          await world.status(coordinator.id, 'working');
        });

        group(
          'when you send "Ask @reviewer for a second pass" to the coordinator, the reviewer\'s resumed agent ends, and then the coordinator\'s compaction line comes and it rests,',
          () {
            late List<String> whileItCompacts;
            late List<String> typed;

            setUpAll(() async {
              await world.agents.sendToChat(coordinator.chatId, message);
              await until(() => world.agentOf(reviewer.id!)?.live ?? false);
              int newest(m.AgentRecord record) => [
                0,
                for (final batch in record.batches)
                  if (batch.open) batch.id,
              ].reduce((a, b) => a > b ? a : b);
              final before = newest(
                world.agents.recordOf(coordinator.chatId)!,
              );
              await world.agents.gateway.kill(world.agentOf(reviewer.id!)!.id);
              // What waited for it is held again, for its record's next
              // held typing.
              await world.agents.until(
                coordinator.chatId,
                (record) => newest(record) > before,
                timeout: hangAfter,
              );
              await world.agents.gateway.get(coordinator.id);
              whileItCompacts = world.typedInto(coordinator.id);
              await appendLines(path, [
                claudeCompaction(
                  'compacted',
                  DateTime.now().toUtc(),
                  trigger: 'manual',
                  before: 40000,
                  after: 8000,
                ),
              ]);
              await world.status(coordinator.id, 'idle');
              await until(
                () => world.typedInto(coordinator.id).contains(message),
              );
              typed = world.typedInto(coordinator.id);
            });

            test(
              'then the message waits while the coordinator compacts: what an @ held goes in as its record types it, never past a compaction that holds it (S296, R2).',
              () {
                expect(whileItCompacts, ['/compact']);
              },
            );

            test('then it goes in once the coordinator compacted.', () {
              expect(typed, ['/compact', message]);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
