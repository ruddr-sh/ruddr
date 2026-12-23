import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/team_reviews.dart';
import 'support/unit_world.dart';

/// A unit's show answers within a second while the team's review reads a
/// hand-in, whatever the team's history holds (S597;
/// docs/probes/s597-slow-calls.md): what landed of the review's commits,
/// and the patch a unit's last land made again, are read by an index of
/// the lands' entries, never the team's lands' rows, which the owner's
/// team had 1,910 of, each with its place's parts and its checks.
void main() {
  withServerpod('A team\'s history in its reads', (sessionBuilder, _) {
    /// The rows of [count] lands of [coordinator]'s team that landed, as
    /// the owner's team's are: each its coordinator's commit of one entry,
    /// with its place's 12 parts and 4 checks of 2 KB (mechanics only).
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
          checks: [for (var check = 0; check < 4; check++) 'x' * 2048],
          place: LandPlace(
            project: 'app',
            folder: '/home/you/app',
            branch: 'main',
            push: const ['origin'],
            guard: 'GUARD_PROFILE=suite',
            parts: [
              for (var part = 0; part < 12; part++)
                LandPart(
                  name: 'part$part',
                  paths: ['lib/part$part/', 'test/part$part/'],
                  check: 'dart test test/part$part',
                  tests: 'test/part$part',
                  reads: ['lib/shared/'],
                ),
            ],
          ),
          phase: LandPhase.landed,
          queuedAt: DateTime.utc(2026, 12, 1),
          endedAt: DateTime.utc(2026, 12, 1),
          commit: at.toRadixString(16).padLeft(40, '0'),
        ),
    ];

    group(
      'Given Payments\'s team, whose history holds 1,910 lands of the owner\'s size, written as the units were down, '
      'and S1 handed in with a patch writing a.txt as "a" and given findings back, S2 with one writing b.txt as "b", '
      'and their review opened from Payments\'s chat, a device following it,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late List<ReviewEvent> events;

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
              landsOf(coordinator, 1910),
            ),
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
          'when its coordinator shows S2 again and again, from before S1\'s round 2 is handed in until the device is told S1\'s round 2,',
          () {
            final shows = <Duration>[];

            setUpAll(() async {
              await world.watchWith(implementer, 'unit S1 findings, round 1');
              final patch = await world.patchWriting(coordinator, {
                'a.txt': 'a2\n',
              });
              // Each show after the one before, from before the hand-in,
              // so the review's read of it runs while one is asked.
              final showing = Future(() async {
                do {
                  final watch = Stopwatch()..start();
                  await world.units.show(coordinator.token, 'S2');
                  shows.add(watch.elapsed);
                } while (!unitsOf(events).contains(('S1', 2)));
              });
              await handIn(world, implementer, 'S1', patch);
              await untilDone(showing, 'the device told S1\'s round 2');
            });

            test(
              'then each show answered within a second, as the brief asks (S597).',
              () {
                expect(shows, everyElement(lessThan(_withinASecond)));
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What S597's brief asks of a unit's show while the team works: "a unit
/// shows within a second".
const _withinASecond = Duration(seconds: 1);
