import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's file's blame at its head, and its commits whole (S199;
/// review.md, Round 4, Blame on the cursor's line and Commits): each line
/// names its commit, who wrote it, when, and its subject, a line not
/// committed yet as such; each commit comes with its parents and its whole
/// message. The repositories are made up, each commit by "Test".
void main() {
  withServerpod('A review\'s blame', (sessionBuilder, _) {
    /// lib/sled.sled on main: brake, from line 1 to 3.
    const sledOnMain =
        'fn brake(speed) {\n'
        '  return 0\n'
        '}\n';

    /// lib/sled.sled on stop: [sledOnMain], then stop, from line 4 to 6.
    const sledOnStop =
        '${sledOnMain}fn stop() {\n'
        '  return 1\n'
        '}\n';

    /// [blame]'s lines as the tests read them: each one's commit's sha,
    /// whether it's committed, its author, its date and its subject.
    List<(String, bool, String?, DateTime?, String?)> linesOf(
      ReviewBlame blame,
    ) => [
      for (final place in blame.lines)
        (
          blame.commits[place].sha,
          blame.commits[place].uncommitted,
          blame.commits[place].author,
          blame.commits[place].at,
          blame.commits[place].subject,
        ),
    ];

    group(
      'Given the review of the branch "stop", lib/sled.sled\'s lines 1 to 3 written on main by "chore: Lay the sled out" at 8:00, '
      'and its lines 4 to 6 by stop\'s commit "feat: Stop the sled" at 9:00, whose body says "It stops at the foot.",',
      () {
        late DecisionWorld world;
        late int pageId;
        late String laid;
        late String stopped;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          laid = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/sled.sled': sledOnMain},
          );
          stopped = await commitChanges(
            repository,
            'feat: Stop the sled\n\nIt stops at the foot.\n',
            branch: 'stop',
            at: '2026-11-25T09:00:00Z',
            files: {'lib/sled.sled': sledOnStop},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
        });

        test(
          'when a device asks for lib/sled.sled\'s blame, '
          'then its lines 1 to 3 name main\'s commit, by Test at 8:00, and its lines 4 to 6 stop\'s, by Test at 9:00, each with its subject.',
          () async {
            final blame = await world.reviews.blame(pageId, 'lib/sled.sled');

            final eight = DateTime.utc(2026, 11, 25, 8);
            final nine = DateTime.utc(2026, 11, 25, 9);
            expect(linesOf(blame!), [
              for (var line = 1; line <= 3; line++)
                (laid, false, 'Test', eight, 'chore: Lay the sled out'),
              for (var line = 4; line <= 6; line++)
                (stopped, false, 'Test', nine, 'feat: Stop the sled'),
            ]);
          },
        );

        test(
          'when a device follows it, '
          'then its one commit, stop\'s, comes with its parent, main\'s commit, and its whole message, its body after its subject.',
          () async {
            final view = (await world.reviewViewing(pageId)).first.view!;

            expect(
              [
                for (final commit in view.commits)
                  [commit.sha, commit.parents, commit.message],
              ],
              [
                [
                  stopped,
                  [laid],
                  'feat: Stop the sled\n\nIt stops at the foot.',
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop", whose commit adds stop to lib/sled.sled, its line 5 written over in the chat\'s folder and not committed,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String laid;
        late String stopped;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          laid = await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/sled.sled': sledOnMain},
          );
          stopped = await commitChanges(
            repository,
            'feat: Stop the sled',
            branch: 'stop',
            at: '2026-11-25T09:00:00Z',
            files: {'lib/sled.sled': sledOnStop},
          );
          await File('$repository/lib/sled.sled').writeAsString(
            '${sledOnMain}fn stop() {\n'
            '  return 2\n'
            '}\n',
          );
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
        });

        test(
          'when a device asks for lib/sled.sled\'s blame, '
          'then its line 5 is not committed yet, with no author, date or subject, and the others name their commits.',
          () async {
            final blame = await world.reviews.blame(pageId, 'lib/sled.sled');

            expect(
              [
                for (final (sha, uncommitted, author, at, subject) in linesOf(
                  blame!,
                ))
                  uncommitted
                      ? (null, true, author, at, subject)
                      : (sha, false, null, null, null),
              ],
              [
                for (var line = 1; line <= 3; line++)
                  (laid, false, null, null, null),
                (stopped, false, null, null, null),
                (null, true, null, null, null),
                (stopped, false, null, null, null),
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "stop", whose one commit changes lib/sled.sled with a message kept verbatim, "    Stop the sled" then "    It stops at the foot.", each line starting with four spaces,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'sled');
          await commitChanges(
            repository,
            'chore: Lay the sled out',
            branch: 'main',
            at: '2026-11-25T08:00:00Z',
            files: {'lib/sled.sled': sledOnMain},
          );
          await gitIn(repository, ['checkout', '-q', '-b', 'stop']);
          await File('$repository/lib/sled.sled').writeAsString(sledOnStop);
          await gitIn(repository, ['add', 'lib/sled.sled']);
          await gitIn(repository, [
            'commit',
            '-q',
            '--cleanup=verbatim',
            '-m',
            '    Stop the sled\n\n    It stops at the foot.',
          ], at: '2026-11-25T09:00:00Z');
          final coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
        });

        test(
          'when a device follows it, '
          'then its commit\'s whole message keeps those spaces.',
          () async {
            final view = (await world.reviewViewing(pageId)).first.view!;

            expect(
              [for (final commit in view.commits) commit.message],
              ['    Stop the sled\n\n    It stops at the foot.'],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
