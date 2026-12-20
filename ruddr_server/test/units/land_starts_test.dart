import 'dart:io';

import 'package:test/test.dart';

import '../chats/support/noting_git.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// A land's git runs start through the server's spawner (S546; L407 §5,
/// docs/probes/l407-process-starts.md): its patches' applies, its
/// worktrees, its commit and its push, none forking the server.
void main() {
  withServerpod('A land\'s git', (sessionBuilder, _) {
    group(
      'Given a team whose project app lands on main, pushed to its remote, checked that notes.txt holds S80\'s line, '
      'and its land\'s and its reviews\' git noting who started each run, and S80 passed in round 1,',
      () {
        late NotingGit git;
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          git = await NotingGit.make();
          world = await UnitWorld.start(
            sessionBuilder,
            team: quietTeam,
            landGit: git.path,
            reviewGit: git.path,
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
        });

        group('when you land it,', () {
          late String notes;
          late Set<int> parents;

          setUpAll(() async {
            final from = git.started.length;
            await world.units.land(coordinator.token, [
              'S80',
            ], message: 'feat: Add S80\'s line');
            await world.units.lands;
            notes = await world.git(world.repositoryOf(coordinator), [
              'show',
              'main:notes.txt',
            ]);
            parents = {for (final run in git.started.skip(from)) run.parent};
          });

          test('then main holds S80\'s line.', () {
            expect(notes, contains('S80 round 1'));
          });

          test(
            'then each git its land ran started from one spawner, none from the server.',
            () {
              expect(parents, hasLength(1));
              expect(parents, isNot(contains(pid)));
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
