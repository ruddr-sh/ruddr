import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';

/// Where a page's file is (S845): in the folder it was opened from, kept with
/// it, whichever of the project's worktrees the chat that takes it works in.
void main() {
  withServerpod('A page of a worktree', (sessionBuilder, _) {
    /// What [asked] was refused with, in words; null when it wasn't.
    Future<String?> refusalOf(Future<Object?> asked) => asked.then<String?>(
      (_) => null,
      onError: (Object error) => (error as AgentException).message,
    );

    group(
      'Given worktrees one and two of the repository "app", each with a plan.md of its own, and the page on "plan" that one\'s coordinator opened of its own,',
      () {
        late DecisionWorld world;
        late String repository;
        late String one;
        late String two;
        late Teammate ones;
        late Teammate twos;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          final beside = Directory(repository).parent.path;
          one = '$beside/one';
          two = '$beside/two';
          await gitIn(repository, ['worktree', 'add', '--detach', one]);
          await gitIn(repository, ['worktree', 'add', '--detach', two]);
          await writeIn(one, 'plan.md', '# One\n');
          await writeIn(two, 'plan.md', '# Two\n');
          ones = await world.coordinatorInRepository(one);
          twos = await world.coordinatorInRepository(two);
          await world.pages.open(
            ones.token,
            file: '$one/plan.md',
            topic: 'plan',
          );
        });

        test('when two\'s coordinator opens its own plan.md on "plan", '
            'then it\'s refused, naming the page\'s file.', () async {
          final refused = await refusalOf(
            world.pages.open(twos.token, file: '$two/plan.md', topic: 'plan'),
          );

          expect(
            refused,
            'plan\'s page is $one/plan.md: one topic has one page',
          );
        });

        test(
          'when two\'s coordinator opens one\'s plan.md on "plan", and publishes it, '
          'then its v2 holds one\'s file.',
          () async {
            await world.pages.open(
              twos.token,
              file: '$one/plan.md',
              topic: 'plan',
            );
            await world.pages.publish(twos.token, topic: 'plan');

            expect(
              await File(
                '${world.pageFolderOf(twos, 'plan')}/v2/files/plan.md',
              ).readAsString(),
              '# One\n',
            );
          },
        );

        test(
          'when two\'s coordinator opens one\'s plan.md on "plan", one is removed, and it publishes the page, '
          'then it\'s refused, naming the folder that went.',
          () async {
            await world.pages.open(
              twos.token,
              file: '$one/plan.md',
              topic: 'plan',
            );
            await gitIn(repository, ['worktree', 'remove', '--force', one]);

            final refused = await refusalOf(
              world.pages.publish(twos.token, topic: 'plan'),
            );

            expect(
              refused,
              'the folder plan.md was in is gone: $one. `ruddr page open` of the '
              'file where it is now goes on with the page',
            );
          },
        );

        test(
          'when two\'s coordinator opens one\'s plan.md on "plan", one is removed, and you save a change to the page, '
          'then two\'s own plan.md stays as it was.',
          () async {
            await world.pages.open(
              twos.token,
              file: '$one/plan.md',
              topic: 'plan',
            );
            await gitIn(repository, ['worktree', 'remove', '--force', one]);
            final page = (await world.pageRowsOf(twos)).single;

            final refused = await refusalOf(
              world.pages.save(
                page.id!,
                version: 1,
                changes: [
                  MarkdownChange(from: 1, to: 1, lines: ['# Yours']),
                ],
              ),
            );

            expect(
              (refused != null, await File('$two/plan.md').readAsString()),
              (true, '# Two\n'),
            );
          },
        );

        test(
          'when both coordinators open their own plan.md on "later" at once, '
          'then one is refused, naming the other\'s file.',
          () async {
            final refused = await Future.wait([
              refusalOf(
                world.pages.open(
                  ones.token,
                  file: '$one/plan.md',
                  topic: 'later',
                ),
              ),
              refusalOf(
                world.pages.open(
                  twos.token,
                  file: '$two/plan.md',
                  topic: 'later',
                ),
              ),
            ]);

            expect(
              refused.nonNulls.single,
              anyOf(
                'later\'s page is $one/plan.md: one topic has one page',
                'later\'s page is $two/plan.md: one topic has one page',
              ),
            );
          },
        );

        test(
          'when one is removed, and two\'s coordinator opens its own plan.md on "plan" and publishes it, '
          'then its v2 holds two\'s file.',
          () async {
            await gitIn(repository, ['worktree', 'remove', '--force', one]);
            await world.pages.open(
              twos.token,
              file: '$two/plan.md',
              topic: 'plan',
            );
            await world.pages.publish(twos.token, topic: 'plan');

            expect(
              await File(
                '${world.pageFolderOf(twos, 'plan')}/v2/files/plan.md',
              ).readAsString(),
              '# Two\n',
            );
          },
        );
      },
    );

    test(
      'Given worktrees one and two of the repository "app", design a link in each to one folder outside it, and the page on "lands" that one\'s coordinator opened of design/lands.md, '
      'when two\'s coordinator opens design/lands.md on "lands" through its own link, '
      'then it\'s the same page, moved to its chat.',
      () async {
        final world = await DecisionWorld.start(sessionBuilder);
        final repository = await gitRepository(name: 'app');
        final beside = Directory(repository).parent.path;
        await writeIn(beside, 'drawings/lands.md', '# Lands\n');
        for (final tree in ['one', 'two']) {
          await gitIn(repository, [
            'worktree',
            'add',
            '--detach',
            '$beside/$tree',
          ]);
          await Link('$beside/$tree/design').create('$beside/drawings');
        }
        final ones = await world.coordinatorInRepository('$beside/one');
        final twos = await world.coordinatorInRepository('$beside/two');
        await world.pages.open(
          ones.token,
          file: '$beside/one/design/lands.md',
          topic: 'lands',
        );

        final opened = await world.pages.open(
          twos.token,
          file: '$beside/two/design/lands.md',
          topic: 'lands',
        );

        expect(opened, 'lands · page · v1 · moved here');
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
