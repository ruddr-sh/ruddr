import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What Ruddr has for an agent you pause waits until it's back (S685; SPEC
/// §21): a unit's line that comes in its last turn, or its next unit, goes
/// in as you bring it back, waking it no sooner. What comes once it's paused
/// is unit_paused_member_test's, and your own note, which goes in at once,
/// decision_typed_notes_test's.
void main() {
  withServerpod(
    'A unit for a pausing member',
    (sessionBuilder, _) {
      /// [member]'s last turn in [world] begins on what it was typed, hc
      /// saying it works, and you pause it by itself (mechanics only).
      Future<void> pausedInItsTurn(UnitWorld world, Teammate member) async {
        await world.takeTyped(member);
        await world.status(member, 'working');
        await world.chats.agents.ask(member.chatId, const m.Pause());
      }

      /// [member]'s turn in [world] ends, and it pauses, looked at by the
      /// units (mechanics only).
      Future<void> endsAndPauses(UnitWorld world, Teammate member) async {
        await world.endTurn(member);
        await world.chats.agents.until(
          member.chatId,
          (record) => record.stand is m.Paused,
          timeout: hangAfter,
        );
        await world.lookedAt(member);
      }

      /// [member] back in [world] as you resume it, ready (mechanics only).
      Future<Teammate> resumed(UnitWorld world, Teammate member) async {
        await world.chats.agents.resume(member.chatId);
        return (
          agent: await world.chats.readyBack(member.chatId),
          chatId: member.chatId,
          token: member.token,
        );
      }

      group(
        'Given S79 worked on by its server-implementer, which asked on it "May I touch docs/SPEC.md?", and which you pause by itself in its turn,',
        () {
          group(
            'when its coordinator answers "Yes.", its turn ends, and you then resume it,',
            () {
              late int before;
              late m.AgentStand? stood;
              late List<String> line;

              setUpAll(() async {
                final world = await UnitWorld.start(
                  sessionBuilder,
                  team: quietTeam,
                );
                final coordinator = await world.coordinator();
                final implementer = await world.member(
                  coordinator,
                  'implementer',
                  name: 'server-implementer',
                );
                await world.member(
                  coordinator,
                  'reviewer',
                  name: 'server-reviewer',
                );
                await world.units.add(
                  coordinator.token,
                  member: 'server-implementer',
                  brief: briefOf('S79', 'The first'),
                );
                await world.watchWith(implementer, 'unit S79 is yours');
                await world.units.ask(
                  implementer.token,
                  'S79',
                  'May I touch docs/SPEC.md?',
                );
                await pausedInItsTurn(world, implementer);
                final typed = world.typedInto(implementer).length;

                await world.units.answer(coordinator.token, 'S79', 'Yes.');
                await endsAndPauses(world, implementer);
                before = world.typedInto(implementer).length - typed;
                stood = world.chats.agents.recordOf(implementer.chatId)?.stand;
                line = await world.lineIn(
                  await resumed(world, implementer),
                  'unit S79 answer',
                );
              });

              test('then nothing went into it before it paused.', () {
                expect(before, 0);
              });

              test('then it stays paused until you resume it.', () {
                expect(stood, const m.Paused(m.PauseCause.you));
              });

              test('then the answer goes in as it\'s back.', () {
                expect(line, [
                  'unit S79 answer from the coordinator:',
                  'Yes.',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given S79 worked on by its server-implementer, S80 queued after it, and the implementer, which you pause by itself in its turn,',
        () {
          group(
            'when it hands S79 in, its turn ends, and you then resume it,',
            () {
              late List<Object?> stood;
              late List<String> line;

              setUpAll(() async {
                final world = await UnitWorld.start(
                  sessionBuilder,
                  team: quietTeam,
                );
                final coordinator = await world.coordinator();
                final implementer = await world.member(
                  coordinator,
                  'implementer',
                  name: 'server-implementer',
                );
                await world.member(
                  coordinator,
                  'reviewer',
                  name: 'server-reviewer',
                );
                for (final (unit, title) in [
                  ('S79', 'The first'),
                  ('S80', 'The second'),
                ]) {
                  await world.units.add(
                    coordinator.token,
                    member: 'server-implementer',
                    brief: briefOf(unit, title),
                  );
                }
                await world.watchWith(implementer, 'unit S79 is yours');
                await pausedInItsTurn(world, implementer);

                await world.units.done(
                  implementer.token,
                  'S79',
                  await world.patchAdding(coordinator, 'from S79'),
                  '',
                );
                await endsAndPauses(world, implementer);
                stood = [
                  world.chats.agents.recordOf(implementer.chatId)?.stand,
                  (await world.unitOf(coordinator, 'S80')).status,
                ];
                line = await world.watchWith(
                  await resumed(world, implementer),
                  'unit S80 is yours',
                );
              });

              test(
                'then it stays paused, S80 in its queue, until you resume it.',
                () {
                  expect(
                    stood,
                    [const m.Paused(m.PauseCause.you), UnitStatus.queued],
                  );
                },
              );

              test('then S80 is handed to it as it\'s back.', () {
                expect(line, [
                  'unit S80 is yours: The second · ruddr unit next',
                ]);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
