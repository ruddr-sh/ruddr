import 'dart:io';

import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'unit_world.dart';

/// A test file for land_left_going_test.dart to run (L472), never one of
/// the part's own, as its name ends in no `_test`: its world lands S80
/// with a check that waits at the gate in the folder `GATE` names, which
/// it never opens, and its one test passes once that check waits.
void main() {
  withServerpod('A land left going', (sessionBuilder, _) {
    late UnitWorld world;

    setUpAll(() async {
      final gate = Platform.environment['GATE']!;
      world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
      await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    check: touch $gate/waits; read go < $gate/gate
''');
      await world.inReview(coordinator, implementer, reviewer, 'S80', round: 1);
      await world.units.pass(reviewer.token, 'S80');
      await world.units.land(coordinator.token, [
        'S80',
      ], message: 'feat: Add S80\'s line');
      await until(() => File('$gate/waits').existsSync(), what: 'its check');
    });

    test('its check waits at its gate', () {});
  }, rollbackDatabase: RollbackDatabase.disabled);
}
