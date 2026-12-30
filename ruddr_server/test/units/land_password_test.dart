import 'dart:io';

import 'package:ruddr_server/src/git_runs.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A land whose remote's password nobody gave asks for it no more by itself; a
/// new one asks once more (S895).
void main() {
  withServerpod('A new land', (sessionBuilder, _) {
    group(
      'Given a team whose project app lands on main, pushed to its remote, whose password nobody gave as the last land asked for it, and S80 passed in round 1,',
      () {
        late UnitWorld world;
        late Teammate coordinator;
        late String remote;

        setUp(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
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
          remote = await world.remoteOf(coordinator);
          await File(world.teamYaml).writeAsString('''
$quietTeam
projects:
  app:
    branch: main
    push: [main]
    check: grep -q "S80 round 1" notes.txt
''');
          await world.inReview(
            coordinator,
            implementer,
            reviewer,
            'S80',
            round: 1,
          );
          await world.units.pass(reviewer.token, 'S80');
          UnansweredRemotes.here.add(UnansweredRemotes.hostOf(remote));
          addTearDown(UnansweredRemotes.here.askAgain);
        });

        test(
          'when you land S80, '
          'then it\'s asked for once more, and main there holds S80\'s line.',
          () async {
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;

            expect(
              await world.git(remote, ['show', 'main:notes.txt']),
              contains('S80 round 1'),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
