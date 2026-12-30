import 'package:test/test.dart';

import '../chats/support/noting_git.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// The places on main of a decision's linked commits (L611) cost what main
/// gained since they were last read, however long its history (S859), and
/// are those a read of all of it gives.
void main() {
  withServerpod('Main read as it grows', (sessionBuilder, _) {
    const window =
        "# Where does the live app's window go?\n"
        '## A. Docked, with Pop out {rec}\n'
        '## B. Always its own window';

    /// The subjects of [chat]'s one decision's commits as the app opening it
    /// gets them (mechanics only).
    Future<List<String?>> commitsOf(DecisionWorld world, Teammate chat) async {
      final row = (await world.rowsOf(chat)).single;
      final version = (await world.viewing(row.id!)).first.version!;
      return [for (final commit in version.commits!) commit.subject];
    }

    group(
      'Given shell/p1 in the git repository "app", settled on A and linked to "Dock it", committed on main after "Start it",',
      () {
        late NotingGit git;
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;
        late String started;
        late String docked;

        /// What git was asked of main's history since the first [before] of
        /// its calls, each from the commits it names on (mechanics only).
        List<String> historiesSince(int before) => [
          for (final call in git.noted.skip(before))
            if (call.contains(' rev-list --parents '))
              call.split(' rev-list --parents ').last,
        ];

        /// Merges [branch] into the branch checked out, by a commit of its
        /// own (mechanics only).
        Future<void> mergeIn(String branch) => gitIn(repository, [
          'merge',
          '-q',
          '--no-ff',
          '-m',
          'Merge $branch',
          branch,
        ]);

        setUp(() async {
          git = await NotingGit.make();
          world = await DecisionWorld.start(sessionBuilder, git: git.path);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await world.settledOnA(
            coordinator,
            'shell',
            window,
          );
          started = await commitIn(repository, 'Start it', branch: 'main');
          docked = await commitIn(repository, 'Dock it', branch: 'main');
          await world.decisions.link(coordinator.token, 'shell/p1', [docked]);
        });

        group(
          'when "Float it" then "Snap it" are committed on main, and its coordinator links them newest first,',
          () {
            late String snapped;
            late List<String?> got;
            late List<String> asked;

            setUp(() async {
              final floated = await commitIn(
                repository,
                'Float it',
                branch: 'main',
              );
              snapped = await commitIn(repository, 'Snap it', branch: 'main');
              final before = git.noted.length;
              await world.decisions.link(coordinator.token, 'shell/p1', [
                snapped,
                floated,
              ]);
              got = await commitsOf(world, coordinator);
              asked = historiesSince(before);
            });

            test('then the app gets "Snap it" as the newest.', () {
              expect(got, ['Dock it', 'Float it', 'Snap it']);
            });

            test(
              'then git was asked once for what main gained past "Dock it", never for all of it.',
              () {
                expect(asked, ['$snapped ^$docked --']);
              },
            );
          },
        );

        group(
          'when "Snap it", on a branch from before "Dock it", is merged into main, and its coordinator links it,',
          () {
            late String merged;
            late List<String?> got;
            late List<String> asked;

            setUp(() async {
              await gitIn(repository, ['checkout', '-q', started]);
              final snapped = await commitIn(
                repository,
                'Snap it',
                branch: 'snap',
              );
              await gitIn(repository, ['checkout', '-q', 'main']);
              await mergeIn('snap');
              merged = await gitIn(repository, ['rev-parse', 'main']);
              final before = git.noted.length;
              await world.decisions.link(coordinator.token, 'shell/p1', [
                snapped,
              ]);
              got = await commitsOf(world, coordinator);
              asked = historiesSince(before);
            });

            test('then the app gets "Snap it" as the newest.', () {
              expect(got, ['Dock it', 'Snap it']);
            });

            test(
              'then git was asked once for what main gained past "Dock it", never for all of it.',
              () {
                expect(asked, ['$merged ^$docked --']);
              },
            );

            test(
              'then a server started anew gives the same order.',
              () async {
                await world.restart();

                expect(await commitsOf(world, coordinator), got);
              },
            );
          },
        );

        test(
          'when main is merged into "snap", a branch from before "Dock it" with "Snap it", and goes on as that branch, and its coordinator links "Snap it", '
          'then the app gets "Dock it", now brought in by a merge, as the newest.',
          () async {
            await gitIn(repository, ['checkout', '-q', started]);
            final snapped = await commitIn(
              repository,
              'Snap it',
              branch: 'snap',
            );
            await mergeIn('main');
            await landIn(repository, 'snap');
            await world.decisions.link(coordinator.token, 'shell/p1', [
              snapped,
            ]);

            expect(await commitsOf(world, coordinator), ['Snap it', 'Dock it']);
          },
        );

        test(
          'when main is written anew without "Dock it", and its coordinator links "Snap it", new on it, and "Start it", under both, '
          'then the app gets "Dock it", on main no more, before "Start it" and "Snap it".',
          () async {
            await gitIn(repository, ['reset', '-q', '--hard', started]);
            final snapped = await commitIn(
              repository,
              'Snap it',
              branch: 'main',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              snapped,
              started,
            ]);

            expect(await commitsOf(world, coordinator), [
              'Dock it',
              'Start it',
              'Snap it',
            ]);
          },
        );
      },
    );

    test(
      'Given shell/p1 in the repository "app", a clone cut to its last commit, "Snap it", settled on A and linked to that one, '
      'when the clone is deepened, and its coordinator links "Dock it" and "Start it", the ones before it, newest first, '
      'then the app gets the three in main\'s order.',
      () async {
        final whole = await gitRepository(name: 'whole');
        final started = await commitIn(whole, 'Start it', branch: 'main');
        final docked = await commitIn(whole, 'Dock it', branch: 'main');
        final snapped = await commitIn(whole, 'Snap it', branch: 'main');
        final repository = await gitClone(whole, name: 'app', depth: 1);
        final world = await DecisionWorld.start(sessionBuilder);
        final coordinator = await world.coordinatorInRepository(repository);
        await world.settledOnA(coordinator, 'shell', window);
        await world.decisions.link(coordinator.token, 'shell/p1', [snapped]);

        await gitIn(repository, ['fetch', '-q', '--unshallow']);
        await world.decisions.link(coordinator.token, 'shell/p1', [
          docked,
          started,
        ]);

        expect(await commitsOf(world, coordinator), [
          'Start it',
          'Dock it',
          'Snap it',
        ]);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
