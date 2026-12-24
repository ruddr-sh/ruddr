import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show rowsTold;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// What a member's row says it's on (A480; shell.md, *A project's
/// Overview*): the unit it has in hand, by its name and title, and whether
/// it reviews it, as the unit's steps move it.
void main() {
  withServerpod('What a member is on', (sessionBuilder, _) {
    group(
      'Given a team whose member server-implementer is handed S80 "The picker follows the pointer", server-reviewer its reviewer,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;

        ChatUnit? onRowOf(Teammate teammate) =>
            world.chats.list.rowOf(teammate.chatId)!.unit;

        setUp(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          implementer = await world.member(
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
            brief: briefOf('S80', 'The picker follows the pointer'),
          );
          await world.watchWith(implementer, 'unit S80 is yours');
          await until(
            () => onRowOf(implementer) != null,
            what: 'the row to name S80',
          );
        });

        test(
          'when the rows are read, '
          "then the implementer's says S80, which it builds, and the reviewer's and the coordinator's none.",
          () {
            final rows = [implementer, reviewer, coordinator].map(onRowOf);

            expect(
              [for (final unit in rows) unit?.toJson()],
              [
                ChatUnit(
                  name: 'S80',
                  title: 'The picker follows the pointer',
                  reviews: false,
                ).toJson(),
                null,
                null,
              ],
            );
          },
        );

        test(
          'when the implementer hands S80 in and its reviewer is handed it, '
          "then the reviewer's row says S80, which it reviews, and the implementer's none.",
          () async {
            await world.units.done(
              implementer.token,
              'S80',
              await world.patchAdding(coordinator, 'S80'),
              '',
            );
            await world.endTurn(implementer);
            await world.watchWith(reviewer, 'unit S80 to review, round 1');
            await until(
              () => onRowOf(reviewer) != null,
              what: "the reviewer's row to name S80",
            );

            expect(
              [
                for (final each in [implementer, reviewer])
                  onRowOf(each)?.toJson(),
              ],
              [
                null,
                ChatUnit(
                  name: 'S80',
                  title: 'The picker follows the pointer',
                  reviews: true,
                ).toJson(),
              ],
            );
          },
        );

        test(
          'when S81 is queued for the implementer after it, '
          "then the implementer's row isn't told again.",
          () async {
            final told = rowsTold(world.chats.list, implementer.chatId);
            final queued = world.units.changes
                .firstWhere((unit) => unit.name == 'S81')
                .timeout(const Duration(seconds: 10));
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S81', 'The picker has a tip'),
            );
            await queued;
            await pumpEventQueue();

            expect(told, isEmpty);
          },
        );

        test(
          'when the server starts again, '
          "then the implementer's row says S80 still.",
          () async {
            await world.restartServer();

            expect(onRowOf(implementer)?.name, 'S80');
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
