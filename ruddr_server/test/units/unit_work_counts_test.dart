import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/fake_clock.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/work_events.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A team's row in Code's Work counts its units in flight and those landed
/// today (S374; review.md, Round 3: "a team · 4 units in flight, 3 landed
/// today"): in flight, started and neither landed nor dropped; landed
/// today by the server's clock in your time zone, read again as a unit
/// steps and as your day turns.
void main() {
  withServerpod('A team row\'s counts', (sessionBuilder, _) {
    /// The counts of [coordinator]'s team's row in each of [events] that
    /// holds it, in order, as (in flight, landed today), a repeat folded.
    List<(int?, int?)> countsTold(
      List<WorkEvent> events,
      Teammate coordinator,
    ) {
      final told = <(int?, int?)>[];
      for (final (at, _) in events.indexed) {
        final row = rowsHeld(events.take(at + 1))['team:${coordinator.chatId}'];
        if (row == null) continue;
        final counts = (row.inFlight, row.landedToday);
        if (told.lastOrNull != counts) told.add(counts);
      }
      return told;
    }

    /// [coordinator]'s team's row's counts as [events] last told them.
    (int?, int?)? countsNow(List<WorkEvent> events, Teammate coordinator) =>
        switch (rowsHeld(events)['team:${coordinator.chatId}']) {
          final row? => (row.inFlight, row.landedToday),
          null => null,
        };

    /// The work of [coordinator]'s project, followed as the app follows it
    /// until the test or group ends, its first read waited for.
    Future<List<WorkEvent>> workOf(UnitWorld world, Teammate coordinator) =>
        followingWork(
          world.decisions.reviews.work(
            world.chats.agents.chat(coordinator.chatId)!.projectId!,
          ),
        );

    group(
      'Given a team whose server-implementer rests, with no unit, its project\'s work followed,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late List<WorkEvent> events;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(coordinator, 'reviewer', name: 'server-reviewer');
          events = await workOf(world, coordinator);
        });

        group(
          'when S1, "Write a", is added for server-implementer, who is handed it and starts it,',
          () {
            setUpAll(() async {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S1', 'Write a'),
              );
              await world.watchWith(implementer, 'unit S1 is yours');
              await until(
                () => countsNow(events, coordinator) == (1, 0),
                what: 'the team\'s row counting S1 in flight',
              );
            });

            test(
              'then its team\'s row, first counting no unit in flight and none landed today, is told again counting one in flight and none landed today.',
              () {
                expect(countsTold(events, coordinator), [(0, 0), (1, 0)]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a team whose server-implementer started S1, "Write a", its project\'s work followed,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          final implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          await world.member(coordinator, 'reviewer', name: 'server-reviewer');
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Write a'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          events = await workOf(world, coordinator);
          await until(
            () => countsNow(events, coordinator) == (1, 0),
            what: 'the team\'s row counting S1 in flight',
          );
        });

        group('when its coordinator drops S1,', () {
          setUpAll(() async {
            await world.units.drop(coordinator.token, 'S1');
            await until(
              () => countsNow(events, coordinator) == (0, 0),
              what: 'the team\'s row counting S1 out of flight',
            );
          });

          test(
            'then its team\'s row, first counting one in flight and none landed today, is told again counting none in flight and none landed today.',
            () {
              expect(countsTold(events, coordinator), [(1, 0), (0, 0)]);
            },
          );
        });
      },
    );

    group(
      'Given a team on its clock at 15:00 on December 7, whose project app lands on the branch "stop", its coordinator\'s folder on stop, S1, "Write a", built by server-implementer, writing a.txt, passed, its project\'s work followed,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUpAll(() async {
          world = await UnitWorld.start(
            sessionBuilder,
            team: quietTeam,
            now: () => DateTime(2026, 12, 7, 15),
          );
          coordinator = await world.coordinator();
          final implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          final reviewer = await world.member(
            coordinator,
            'reviewer',
            name: 'server-reviewer',
          );
          final repository = world.repositoryOf(coordinator);
          await world.git(repository, ['checkout', '-q', '-b', 'stop']);
          await File(
            world.teamYaml,
          ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
          await world.passedWith(
            coordinator,
            implementer,
            reviewer,
            'S1',
            await world.patchWriting(coordinator, {'a.txt': 'a\n'}),
            title: 'Write a',
          );
          events = await workOf(world, coordinator);
        });

        group('when S1 lands,', () {
          setUpAll(() async {
            await world.units.land(coordinator.token, [
              'S1',
            ], message: 'feat: Write a');
            await world.units.lands;
            await until(
              () => countsNow(events, coordinator) == (0, 1),
              what: 'the team\'s row counting S1 landed',
            );
          });

          test(
            'then its team\'s row, first counting S1 in flight and none landed today, is told again counting none in flight and one landed today.',
            () {
              expect(countsTold(events, coordinator), [(1, 0), (0, 1)]);
            },
          );
        });
      },
    );

    group(
      'Given a team whose server-implementer handed S1, "Read a", in with a report, which its reviewer reads, its project\'s work followed,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate reviewer;
        late List<WorkEvent> events;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          final implementer = await world.member(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
          reviewer = await world.member(
            coordinator,
            'reviewer',
            name: 'server-reviewer',
          );
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S1', 'Read a'),
          );
          await world.watchWith(implementer, 'unit S1 is yours');
          await world.units.done(
            implementer.token,
            'S1',
            null,
            '',
            report: await world.reportSaying('# a\n'),
          );
          await world.endTurn(implementer);
          await world.watchWith(reviewer, 'unit S1 to review');
          events = await workOf(world, coordinator);
          await until(
            () => countsNow(events, coordinator) == (1, 0),
            what: 'the team\'s row counting S1 in flight',
          );
        });

        group('when its reviewer passes it,', () {
          setUpAll(() async {
            await world.units.pass(reviewer.token, 'S1');
            await until(
              () => countsNow(events, coordinator)?.$1 == 0,
              what: 'the team\'s row counting S1 out of flight',
            );
          });

          test(
            'then its team\'s row, first counting one in flight, is told again counting none in flight and none landed today (S794).',
            () {
              expect(countsTold(events, coordinator), [(1, 0), (0, 0)]);
            },
          );
        });
      },
    );

    /// A team on [now]'s clock, its timers [timers]'s, or the server's own
    /// where none is given, whose project app lands on the branch "stop", with
    /// S1, "Write a", landed there and the project's work followed (mechanics
    /// only).
    Future<({Teammate coordinator, List<WorkEvent> events})> landedS1({
      required DateTime Function() now,
      required HeldTimers? timers,
    }) async {
      final world = await UnitWorld.start(
        sessionBuilder,
        team: quietTeam,
        now: now,
        timers: timers,
      );
      final coordinator = await world.coordinator();
      final implementer = await world.member(
        coordinator,
        'implementer',
        name: 'server-implementer',
      );
      final reviewer = await world.member(
        coordinator,
        'reviewer',
        name: 'server-reviewer',
      );
      final repository = world.repositoryOf(coordinator);
      await world.git(repository, ['checkout', '-q', '-b', 'stop']);
      await File(
        world.teamYaml,
      ).writeAsString('$quietTeam\nprojects:\n  app:\n    branch: stop\n');
      await world.passedWith(
        coordinator,
        implementer,
        reviewer,
        'S1',
        await world.patchWriting(coordinator, {'a.txt': 'a\n'}),
        title: 'Write a',
      );
      await world.units.land(coordinator.token, [
        'S1',
      ], message: 'feat: Write a');
      await world.units.lands;
      return (
        coordinator: coordinator,
        events: await workOf(world, coordinator),
      );
    }

    group(
      'Given a team on its clock at 23:30 on December 7, its timers held, whose project app lands on the branch "stop", with S1, "Write a", landed there then, its project\'s work followed,',
      () {
        late Teammate coordinator;
        late HeldTimers timers;
        late List<WorkEvent> events;
        var clock = DateTime(2026, 12, 7, 23, 30);

        setUpAll(() async {
          timers = HeldTimers();
          (:coordinator, :events) = await landedS1(
            now: () => clock,
            timers: timers,
          );
        });

        group(
          'when its clock reaches midnight, and the timer set for the half hour till then fires,',
          () {
            setUpAll(() async {
              clock = DateTime(2026, 12, 8);
              timers.fireFor(const Duration(minutes: 30));
              await until(
                () => countsNow(events, coordinator) == (0, 0),
                what: 'the team\'s row counting no unit landed today',
              );
            });

            test(
              'then its team\'s row, first counting S1 landed today, is told again counting none landed today.',
              () {
                expect(countsTold(events, coordinator), [(0, 1), (0, 0)]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a team on Linux at 23:30 on December 7, whose project app lands on the branch "stop", with S1, "Write a", landed there then, its project\'s work followed,',
      () {
        late SleepingClock clock;
        late Teammate coordinator;
        late List<WorkEvent> events;

        setUp(() async {
          clock = SleepingClock.linux(DateTime(2026, 12, 7, 23, 30))
            ..isTheServers();
          (:coordinator, :events) = await landedS1(
            now: clock.now,
            timers: null,
          );
        });

        test(
          'when the computer sleeps from 23:40 to 08:02, and runs a minute, '
          'then its team\'s row, first counting S1 landed today, is told again counting none landed today (S866).',
          () async {
            await clock.runsFor(const Duration(minutes: 10));
            await clock.sleepsFor(const Duration(hours: 8, minutes: 22));
            await clock.runsFor(const Duration(minutes: 1));
            await until(
              () => countsNow(events, coordinator) == (0, 0),
              what: 'the team\'s row counting no unit landed today',
            );

            expect(countsTold(events, coordinator), [(0, 1), (0, 0)]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
