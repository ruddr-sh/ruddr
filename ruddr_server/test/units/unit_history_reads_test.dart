import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A unit's show and the team's review read what landed by an index of the
/// lands' entries, never the lands' rows, whatever the team's history holds
/// (S597; docs/probes/s597-slow-calls.md): the owner's team had 1,910 of
/// those, each with its place's parts and its checks, and a read of them all
/// held up every call. So a show rests on what it's asked, not on the
/// history's length nor the machine's speed (S957).
void main() {
  withServerpod('A team\'s history in its reads', (sessionBuilder, _) {
    /// The rows of [count] lands of [coordinator]'s team that landed, each
    /// its coordinator's commit of one entry (mechanics only).
    List<UnitLand> landsOf(Teammate coordinator, int count) => [
      for (var at = 0; at < count; at++)
        UnitLand(
          key: 'history${at.toString().padLeft(9, '0')}',
          coordinatorChatId: coordinator.chatId,
          units: const [],
          patches: const [],
          shas: const [],
          message: 'feat: The history\'s land $at',
          entries: [
            LandEntry(
              patch: '/history/$at.patch',
              sha: at.toRadixString(16).padLeft(64, '0'),
              message: 'feat: The history\'s land $at',
              flags: const [],
              readyAt: DateTime.utc(2026, 12, 1),
              commit: at.toRadixString(16).padLeft(40, '0'),
            ),
          ],
          checks: const ['All tests passed!'],
          place: LandPlace(
            project: 'app',
            folder: '/home/you/app',
            branch: 'main',
            push: const ['origin'],
            guard: 'GUARD_PROFILE=suite',
            parts: const [],
          ),
          phase: LandPhase.landed,
          queuedAt: DateTime.utc(2026, 12, 1),
          endedAt: DateTime.utc(2026, 12, 1),
          commit: at.toRadixString(16).padLeft(40, '0'),
        ),
    ];

    group(
      'Given Payments\'s team, whose history holds three lands, written as the units were down, '
      'and S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", '
      'and their review opened from Payments\'s chat, a device following it,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late List<ReviewEvent> events;
        // Each query of the units' and of what reads them.
        final asked = <String>[];

        setUpAll(() async {
          final Teammate reviewer;
          (:world, :coordinator, :implementer, :reviewer) = await teamNamed(
            sessionBuilder,
            'Payments',
            settings: quietTeam,
          );
          for (final (unit, title) in [('S1', 'Write a'), ('S2', 'Write b')]) {
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf(unit, title),
            );
          }
          await world.watchWith(implementer, 'unit S1 is yours');
          await handIn(
            world,
            implementer,
            'S1',
            await world.patchWriting(coordinator, {'a.txt': 'a\n'}),
          );
          await world.watchWith(implementer, 'unit S2 is yours');
          await handIn(
            world,
            implementer,
            'S2',
            await world.patchWriting(coordinator, {'b.txt': 'b\n'}),
          );
          await world.watchWith(reviewer, 'unit S1 to review, round 1');
          await world.units.findings(
            reviewer.token,
            'S1',
            'fix: a.txt:1 — say more.',
          );
          await world.endTurn(reviewer);
          await world.restart(
            whileDown: () => UnitLand.db.insert(
              sessionBuilder.build(),
              landsOf(coordinator, 3),
            ),
            told: asked.add,
          );
          final pageId = (await world.decisions.reviews.openForChat(
            coordinator.chatId,
          )).id!;
          events = await following(world, pageId);
          await until(
            () => unitsOf(events).length == 2,
            what: 'both units read',
          );
        });

        group(
          'when S1\'s round 2 is handed in, the device told it, and its coordinator shows S2,',
          () {
            late List<String> meanwhile;

            setUpAll(() async {
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              final patch = await world.patchWriting(coordinator, {
                'a.txt': 'a2\n',
              });
              asked.clear();
              await handIn(world, implementer, 'S1', patch);
              await until(
                () => unitsOf(events).contains(('S1', 2)),
                what: 'the device told S1\'s round 2',
              );
              await world.units.show(coordinator.token, 'S2');
              meanwhile = [...asked];
            });

            test(
              'then the lands are read by the index of their entries alone, never their rows (S597).',
              () {
                expect(
                  {
                    for (final query in meanwhile) ?_landsReadBy(query),
                  },
                  {'land_entry_index'},
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Which of the lands' tables [query] reads: their rows', or the index of
/// their entries; null for one that reads neither.
String? _landsReadBy(String query) => RegExp(
  'FROM "(unit_land|land_entry_index)"',
).firstMatch(query)?[1];
