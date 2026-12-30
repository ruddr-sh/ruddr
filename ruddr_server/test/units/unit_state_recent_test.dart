import 'package:ruddr_server/src/chats/chat_models.dart' show ChatModels;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/model_world.dart' show ModelStream;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// An app that takes a coordinator's recent units alone (S924; state.md,
/// Today and Next) gets with its state those open and those landed or
/// dropped in the last day, the most Today shows at once, and reads the
/// week's others as its State panel opens. An app from before names nothing,
/// and gets them all.
void main() {
  withServerpod(
    'A coordinator\'s recent units on its state',
    (sessionBuilder, _) {
      /// The wall clock two hours ago, in whole seconds: the units' clock
      /// runs behind the chats' (mechanics only).
      DateTime twoHoursAgo() => DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch ~/ 1000 * 1000,
        isUtc: true,
      ).subtract(const Duration(hours: 2));

      /// A coordinator with a server-implementer, at work on something else, so
      /// that it takes none of the units added for it, and a server-reviewer, on
      /// the clock [now] (mechanics only).
      Future<({UnitWorld world, Teammate coordinator})> team(
        DateTime Function() now,
      ) async {
        final world = await UnitWorld.start(
          sessionBuilder,
          team: quietTeam,
          now: now,
        );
        final coordinator = await world.coordinator();
        final implementer = await world.member(
          coordinator,
          'implementer',
          name: 'server-implementer',
        );
        await world.status(implementer, 'working');
        await world.member(coordinator, 'reviewer', name: 'server-reviewer');
        return (world: world, coordinator: coordinator);
      }

      /// The kinds and the times of [unit]'s steps, in their order.
      List<(UnitStepKind, DateTime)> stepsOf(StateUnit unit) => [
        for (final step in unit.steps) (step.kind, step.at),
      ];

      group(
        'Given the coordinator\'s S100, S101, S102 and S103, added a fortnight ago for its server-implementer, at work on something else, S101 under its item grok, S100 dropped eight days ago, S101 six days ago and S102 23 hours ago,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late DateTime added;
          late DateTime droppedS101;
          late DateTime droppedS102;

          setUpAll(() async {
            final now = twoHoursAgo();
            added = now.subtract(const Duration(days: 14));
            droppedS101 = now.subtract(const Duration(days: 6));
            droppedS102 = now.subtract(const Duration(hours: 23));
            var clock = added;
            (:world, :coordinator) = await team(() => clock);
            for (final (name, title, item) in [
              ('S100', 'Long gone', null),
              ('S101', 'Gone this week', 'grok'),
              ('S102', 'Gone today', null),
              ('S103', 'Still to do', null),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
                item: item,
              );
            }
            clock = now.subtract(const Duration(days: 8));
            await world.units.drop(coordinator.token, 'S100');
            clock = droppedS101;
            await world.units.drop(coordinator.token, 'S101');
            clock = droppedS102;
            await world.units.drop(coordinator.token, 'S102');
            clock = now;
          });

          group(
            'when an app that takes the recent units alone opens the coordinator\'s model, and reads the earlier ones,',
            () {
              late ChatState state;
              late List<StateUnit> earlier;

              setUpAll(() async {
                final stream = world.models(recentUnits: true);
                state = (await stream.modelOf(coordinator.chatId)).state;
                earlier = await world.state.earlierUnits(coordinator.chatId);
              });

              test(
                'then its state holds S102, dropped in the last day, and S103, still open.',
                () {
                  expect(
                    [for (final unit in state.units) (unit.name, unit.status)],
                    [
                      ('S102', UnitStatus.dropped),
                      ('S103', UnitStatus.queued),
                    ],
                  );
                },
              );

              test(
                'then S102 comes with its steps, added a fortnight ago and dropped 23 hours ago.',
                () {
                  expect(stepsOf(state.units.first), [
                    (UnitStepKind.added, added),
                    (UnitStepKind.dropped, droppedS102),
                  ]);
                },
              );

              test(
                'then its state says the week\'s others start a fortnight ago, and are under grok.',
                () {
                  expect(state.earlierUnits?.since, added);
                  expect(state.earlierUnits?.items, ['grok']);
                },
              );

              test(
                'then the earlier ones are S101 alone, with its steps: S100 was dropped more than a week ago.',
                () {
                  expect([for (final unit in earlier) unit.name], ['S101']);
                  expect(stepsOf(earlier.single), [
                    (UnitStepKind.added, added),
                    (UnitStepKind.dropped, droppedS101),
                  ]);
                },
              );

              test(
                'then each unit has its turn as all four were added, S101 the second, S102 the third and S103 the fourth.',
                () {
                  expect(
                    {
                      for (final unit in [...earlier, ...state.units])
                        unit.name: unit.turn,
                    },
                    {'S101': 1, 'S102': 2, 'S103': 3},
                  );
                },
              );
            },
          );

          group(
            'when an app from before, which names nothing, opens the coordinator\'s model,',
            () {
              late ChatState state;

              setUpAll(() async {
                final stream = world.models();
                state = (await stream.modelOf(coordinator.chatId)).state;
              });

              test(
                'then its state holds all the week\'s units, S101, S102 and S103, each with its steps.',
                () {
                  expect(
                    {for (final unit in state.units) unit.name: stepsOf(unit)},
                    {
                      'S101': [
                        (UnitStepKind.added, added),
                        (UnitStepKind.dropped, droppedS101),
                      ],
                      'S102': [
                        (UnitStepKind.added, added),
                        (UnitStepKind.dropped, droppedS102),
                      ],
                      'S103': [(UnitStepKind.added, added)],
                    },
                  );
                },
              );

              test('then its state says of no others.', () {
                expect(state.earlierUnits, isNull);
              });
            },
          );
        },
      );

      group(
        'Given an app that takes the recent units alone, holding the coordinator\'s model with its S101 still to do, its server-implementer at work on something else,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late ModelStream stream;
          late DateTime clock;

          setUp(() async {
            clock = twoHoursAgo().subtract(const Duration(days: 2));
            (:world, :coordinator) = await team(() => clock);
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S101', 'The panel'),
            );
            stream = world.models(recentUnits: true);
            await stream.modelOf(coordinator.chatId);
          });

          test(
            'when S101 is dropped, '
            'then the app is told S101 as it is now, with every step.',
            () async {
              final added = clock;
              clock = clock.add(const Duration(hours: 1));
              await world.units.drop(coordinator.token, 'S101');
              StateUnit? told() => stream
                  .after(coordinator.chatId)
                  .map((event) => event.stateChange?.unit)
                  .nonNulls
                  .where((unit) => unit.status == UnitStatus.dropped)
                  .lastOrNull;
              await stream.until(
                (_) => told() != null,
                what: 'S101, dropped, told to the app',
              );

              expect(stepsOf(told()!), [
                (UnitStepKind.added, added),
                (UnitStepKind.dropped, clock),
              ]);
            },
          );

          test(
            'when S101 is dropped and the app opens again 23 hours later, '
            'then its state still holds S101, with no others left out.',
            () async {
              await world.units.drop(coordinator.token, 'S101');
              clock = clock.add(const Duration(hours: 23));
              final again = world.models(recentUnits: true);
              final state = (await again.modelOf(coordinator.chatId)).state;

              expect([for (final unit in state.units) unit.name], ['S101']);
              expect(state.earlierUnits, isNull);
            },
          );

          test(
            'when S101 is dropped and the app opens again 25 hours later, '
            'then S101 is out of its state, and among the earlier ones it reads.',
            () async {
              await world.units.drop(coordinator.token, 'S101');
              clock = clock.add(const Duration(hours: 25));
              final again = world.models(recentUnits: true);
              final state = (await again.modelOf(coordinator.chatId)).state;
              final earlier = await world.state.earlierUnits(
                coordinator.chatId,
              );

              expect(state.units, isEmpty);
              expect(state.earlierUnits, isNotNull);
              expect([for (final unit in earlier) unit.name], ['S101']);
            },
          );
        },
      );

      /// The app that takes the recent units alone opens [models], holds
      /// [coordinator]'s state and goes away: that state, and the mark it
      /// came with (mechanics only).
      Future<({ChatState state, String mark})> heldAway(
        ChatModels models,
        Teammate coordinator,
      ) async {
        final stream = ModelStream(
          models.watch(recentUnits: true, holds: const []),
        );
        final model = await stream.modelOf(coordinator.chatId);
        await stream.cancel();
        return (
          state: model.state,
          mark: [
            for (final event in stream.events)
              if (event.chatId == coordinator.chatId) ?event.mark,
          ].last,
        );
      }

      /// The state of [coordinator]'s that app is sent anew as it comes back
      /// on [models] with [mark], waited for (mechanics only).
      Future<ChatState> sentAnew(
        ChatModels models,
        Teammate coordinator,
        String mark,
      ) async {
        final stream = ModelStream(
          models.watch(
            recentUnits: true,
            holds: [HeldChat(chatId: coordinator.chatId, mark: mark)],
          ),
        );
        StateEvent? anew() => stream.events
            .where((event) => event.chatId == coordinator.chatId)
            .map((event) => event.stateChange)
            .nonNulls
            .where((change) => change.kind == StateEventKind.snapshot)
            .lastOrNull;
        await stream.until((_) => anew() != null, what: 'its state, anew');
        return ChatState(
          blocks: anew()!.blocks!,
          units: anew()!.units!,
          earlierUnits: anew()!.earlierUnits,
        );
      }

      test(
        'Given an app that takes the recent units alone, away since it held the coordinator\'s state by its mark, its S101 dropped 23 hours before, '
        'when it comes back two hours later with nothing else changed, '
        'then its state comes anew, without S101, saying there are others to read.',
        () async {
          var clock = twoHoursAgo().subtract(const Duration(days: 2));
          final (:world, :coordinator) = await team(() => clock);
          await world.units.add(
            coordinator.token,
            member: 'server-implementer',
            brief: briefOf('S101', 'The panel'),
          );
          await world.units.drop(coordinator.token, 'S101');
          clock = clock.add(const Duration(hours: 23));
          final models = world.chatModels();
          final (:state, :mark) = await heldAway(models, coordinator);

          clock = clock.add(const Duration(hours: 2));
          final anew = await sentAnew(models, coordinator, mark);

          expect([for (final unit in state.units) unit.name], ['S101']);
          expect(anew.units, isEmpty);
          expect(anew.earlierUnits, isNotNull);
        },
      );

      group(
        'Given an app that takes the recent units alone, away since it held the coordinator\'s state by its mark, its S101 dropped four days before and its S102, added after it, six days and 23 hours before,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late ChatModels models;
          late DateTime left;
          late DateTime clock;
          late ChatState held;
          late String mark;

          setUp(() async {
            left = twoHoursAgo().subtract(const Duration(days: 2));
            clock = left.subtract(const Duration(days: 8));
            (:world, :coordinator) = await team(() => clock);
            for (final (name, title) in [
              ('S101', 'The panel'),
              ('S102', 'The strip'),
            ]) {
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf(name, title),
              );
            }
            clock = left.subtract(const Duration(days: 6, hours: 23));
            await world.units.drop(coordinator.token, 'S102');
            clock = left.subtract(const Duration(days: 4));
            await world.units.drop(coordinator.token, 'S101');
            clock = left;
            models = world.chatModels();
            (state: held, :mark) = await heldAway(models, coordinator);
          });

          test(
            'when it comes back two hours later with nothing else changed, '
            'then its state comes anew, and the earlier units, marked as others than it held, are S101 alone.',
            () async {
              clock = left.add(const Duration(hours: 2));
              final anew = await sentAnew(models, coordinator, mark);
              final earlier = await world.state.earlierUnits(
                coordinator.chatId,
              );

              expect(
                anew.earlierUnits!.mark,
                isNot(held.earlierUnits!.mark),
              );
              expect([for (final unit in earlier) unit.name], ['S101']);
            },
          );

          test(
            'when S103 is added and dropped an hour after it left, and it comes back two days later, '
            'then its state comes anew, with no recent units as before, and the earlier ones, marked as others than it held, are S101 and S103.',
            () async {
              clock = left.add(const Duration(hours: 1));
              await world.units.add(
                coordinator.token,
                member: 'server-implementer',
                brief: briefOf('S103', 'The wheel'),
              );
              await world.units.drop(coordinator.token, 'S103');
              clock = left.add(const Duration(days: 2));
              final anew = await sentAnew(models, coordinator, mark);
              final earlier = await world.state.earlierUnits(
                coordinator.chatId,
              );

              expect(held.units, isEmpty);
              expect(anew.units, isEmpty);
              expect(
                anew.earlierUnits!.mark,
                isNot(held.earlierUnits!.mark),
              );
              expect(
                [for (final unit in earlier) unit.name],
                ['S101', 'S103'],
              );
            },
          );

          test(
            'when it opens the coordinator\'s model anew a minute later with nothing changed, '
            'then the earlier units are marked as those it held.',
            () async {
              clock = left.add(const Duration(minutes: 1));
              final again = await heldAway(models, coordinator);

              expect(
                again.state.earlierUnits!.mark,
                held.earlierUnits!.mark,
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
