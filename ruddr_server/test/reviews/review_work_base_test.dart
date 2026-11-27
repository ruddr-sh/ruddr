import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate, gitRepository;
import 'support/review_repos.dart';

/// A chat's work is read from where its branch left the default branch
/// (L240; review.md, A group holds its branch's commits beyond its base),
/// in any copy the repository holds: its own main, `origin`'s, and every
/// other remote's default branch, the merge base nearest its head. As a
/// fork's branch made from its upstream's main, however far behind your
/// own main and `origin`'s stand.
void main() {
  withServerpod('A chat\'s work\'s base', (sessionBuilder, _) {
    group(
      'Given a chat in a repository whose upstream\'s main holds "feat: Upstream grip" beyond its own main and origin\'s, '
      'and its branch "shift", made from upstream\'s main, holding "feat: Shift the grip",',
      () {
        late DecisionWorld world;
        late String upstream;
        late Teammate chat;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          await gitIn(repository, [
            'update-ref',
            'refs/remotes/origin/main',
            'main',
          ]);
          upstream = await commitChanges(
            repository,
            'feat: Upstream grip',
            branch: 'upstream-main',
            at: '2026-11-27T08:00:00Z',
            files: {'lib/grip.sled': 'fn grip() {\n  return 1\n}\n'},
          );
          await gitIn(repository, [
            'update-ref',
            'refs/remotes/upstream/main',
            upstream,
          ]);
          await commitChanges(
            repository,
            'feat: Shift the grip',
            branch: 'shift',
            at: '2026-11-27T09:00:00Z',
            files: {'lib/shift.sled': 'fn shift() {\n  return 2\n}\n'},
          );
          await gitIn(repository, ['branch', '-q', '-D', 'upstream-main']);
          chat = await world.coordinatorInRepository(repository);
        });

        group('when the app opens its review and reads it,', () {
          late ReviewView view;

          setUpAll(() async {
            final opened = await world.reviews.openForChat(chat.chatId);
            view = (await world.reviewViewing(opened.id!)).first.view!;
          });

          test('then its base is upstream\'s main.', () {
            expect(view.base, upstream);
          });

          test(
            'then it holds the branch\'s own commit and file alone, "feat: Shift the grip" and lib/shift.sled.',
            () {
              expect(
                [
                  [for (final commit in view.commits) commit.subject],
                  [for (final file in view.files) file.path],
                ],
                [
                  ['feat: Shift the grip'],
                  ['lib/shift.sled'],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given a chat in a repository whose own main holds "feat: Local grip" beyond origin\'s main and upstream\'s, '
      'and its branch "shift", made from its own main, holding "feat: Shift the grip",',
      () {
        late DecisionWorld world;
        late String local;
        late Teammate chat;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          for (final remote in ['origin', 'upstream']) {
            await gitIn(repository, [
              'update-ref',
              'refs/remotes/$remote/main',
              'main',
            ]);
          }
          local = await commitChanges(
            repository,
            'feat: Local grip',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {'lib/grip.sled': 'fn grip() {\n  return 1\n}\n'},
          );
          await commitChanges(
            repository,
            'feat: Shift the grip',
            branch: 'shift',
            at: '2026-11-27T09:00:00Z',
            files: {'lib/shift.sled': 'fn shift() {\n  return 2\n}\n'},
          );
          chat = await world.coordinatorInRepository(repository);
        });

        group('when the app opens its review and reads it,', () {
          late ReviewView view;

          setUpAll(() async {
            final opened = await world.reviews.openForChat(chat.chatId);
            view = (await world.reviewViewing(opened.id!)).first.view!;
          });

          test('then its base is its own main\'s, "feat: Local grip".', () {
            expect(view.base, local);
          });

          test('then it holds "feat: Shift the grip" alone.', () {
            expect(
              [for (final commit in view.commits) commit.subject],
              ['feat: Shift the grip'],
            );
          });
        });
      },
    );

    group(
      'Given a chat in a repository whose one remote is origin, its HEAD naming its main, where its own main is, '
      'and its branch "shift", made from its main, holding "feat: Shift the grip",',
      () {
        late DecisionWorld world;
        late String main;
        late Teammate chat;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          main = await gitIn(repository, ['rev-parse', 'main']);
          await gitIn(repository, [
            'update-ref',
            'refs/remotes/origin/main',
            'main',
          ]);
          await gitIn(repository, [
            'symbolic-ref',
            'refs/remotes/origin/HEAD',
            'refs/remotes/origin/main',
          ]);
          await commitChanges(
            repository,
            'feat: Shift the grip',
            branch: 'shift',
            at: '2026-11-27T09:00:00Z',
            files: {'lib/shift.sled': 'fn shift() {\n  return 2\n}\n'},
          );
          chat = await world.coordinatorInRepository(repository);
        });

        group('when the app opens its review and reads it,', () {
          late ReviewView view;

          setUpAll(() async {
            final opened = await world.reviews.openForChat(chat.chatId);
            view = (await world.reviewViewing(opened.id!)).first.view!;
          });

          test('then its base is main, against main.', () {
            expect((view.base, view.baseBranch), (main, 'main'));
          });

          test('then it holds "feat: Shift the grip" alone.', () {
            expect(
              [for (final commit in view.commits) commit.subject],
              ['feat: Shift the grip'],
            );
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
