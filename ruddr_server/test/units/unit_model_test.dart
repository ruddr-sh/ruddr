import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/model_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A coordinator's units reach its chat's model as they move (S350;
/// state.md, Today and Next): the model a device's stream built holds its
/// team's units, and the same stream then tells each unit's change as a
/// change of the chat's state, as it tells the state's others, whether or
/// not anything follows `state.watch`.
void main() {
  withServerpod(
    'A coordinator\'s units in its chat\'s model',
    (sessionBuilder, _) {
      group(
        'Given the coordinator\'s S79 in its first review with its server-reviewer, '
        'and a device\'s stream of the chats\' models, which built the coordinator\'s model with S79 in review, '
        'and nothing following `state.watch`,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate reviewer;
          late ModelStream stream;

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
            await world.inReview(
              coordinator,
              implementer,
              reviewer,
              'S79',
              round: 1,
            );
            stream = world.models();
            await stream.until(
              (events) => events.any(
                (event) =>
                    event.model?.chatId == coordinator.chatId &&
                    _statusIn(event.model!.state.units, 'S79') ==
                        UnitStatus.review,
              ),
              what: 'the coordinator\'s model with S79 in review',
            );
          });

          group('when the reviewer passes S79,', () {
            setUpAll(() async {
              await world.units.pass(reviewer.token, 'S79');
              await stream.until(
                (_) => _unitsToldAfterModel(stream, coordinator.chatId).any(
                  (unit) =>
                      unit.name == 'S79' && unit.status == UnitStatus.passed,
                ),
                what: 'S79 passed, told after the coordinator\'s model',
              );
            });

            test(
              'then the coordinator\'s model, with the changes its stream told after it, shows S79 passed.',
              () {
                final model = stream.events
                    .lastWhere(
                      (event) => event.model?.chatId == coordinator.chatId,
                    )
                    .model!;
                // The units as the app holds them: each change in place of
                // the unit of its name.
                final units = {
                  for (final unit in model.state.units) unit.name: unit,
                  for (final unit in _unitsToldAfterModel(
                    stream,
                    coordinator.chatId,
                  ))
                    unit.name: unit,
                };

                expect(units['S79']?.status, UnitStatus.passed);
              },
            );

            test(
              'then the stream told the coordinator\'s model once, none built again.',
              () {
                expect(
                  stream.events
                      .where(
                        (event) => event.model?.chatId == coordinator.chatId,
                      )
                      .length,
                  1,
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Unit [name]'s status in [units]; null for none of that name.
UnitStatus? _statusIn(List<StateUnit> units, String name) =>
    units.where((unit) => unit.name == name).firstOrNull?.status;

/// The units [stream] told chat [chatId] as changes of its state after its
/// latest model, in order.
List<StateUnit> _unitsToldAfterModel(ModelStream stream, int chatId) => [
  for (final event in stream.after(chatId))
    if (event.kind == ChatModelEventKind.state) ?event.stateChange?.unit,
];
