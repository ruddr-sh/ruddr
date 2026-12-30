import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show commitChanges;
import '../team/support/team_support.dart' show Teammate, gitInit;
import 'support/folders.dart';
import 'support/no_projects.dart';

/// Your home holds itself alone, a repository for your dotfiles too (S831,
/// S845): what a chat works on, its page and its worktree are its own
/// project's, never your dotfiles'. A repository in your home is one like any
/// other.
void main() {
  withServerpod(
    'A home that\'s a repository for your dotfiles',
    (builder, _) {
      /// What [asked] was refused with, in words; null when it wasn't.
      Future<String?> refusalOf(Future<Object?> asked) => asked.then<String?>(
        (_) => null,
        onError: (Object error) => switch (error) {
          AgentException(:final message) => message,
          ReviewWorktreeException(:final message) => message,
          _ => throw error,
        },
      );

      setUp(() => noProjects(builder));

      /// Stops [before], a server told no home, which held a folder in yours
      /// as it did before one stood apart, and starts one told [home] on what
      /// it kept (mechanics only).
      Future<DecisionWorld> toldHome(DecisionWorld before, String home) async {
        await before.stopDecisions();
        await before.chats.close();
        return DecisionWorld.start(
          builder,
          core: before.chats.core,
          terminals: before.chats.terminals,
          directory: before.directory,
          home: home,
        );
      }

      group(
        'Given your home a repository, its branch dotfiles holding a change,',
        () {
          late String home;

          setUp(() async {
            home = await scratchFolder('ana');
            await gitInit(home);
            await commitChanges(
              home,
              'Plainer prompt',
              branch: 'dotfiles',
              at: '2026-12-27T09:00:00Z',
              files: {'.shellrc': 'export PROMPT_STYLE=plain\n'},
            );
          });

          group(
            'with project Notes in its folder "~/notes" and a coordinator, '
            'and harbor, a repository of its own in "~/harbor", its branch pier holding a change, with another,',
            () {
              late DecisionWorld world;
              late Teammate notes;
              late Teammate harbor;

              setUp(() async {
                await Directory('$home/notes').create();
                await Directory('$home/harbor').create();
                await gitInit('$home/harbor');
                await commitChanges(
                  '$home/harbor',
                  'A longer pier',
                  branch: 'pier',
                  at: '2026-12-27T10:00:00Z',
                  files: {'pier.md': 'Forty metres.\n'},
                );
                world = await DecisionWorld.start(builder, home: home);
                await world.projects.make('~/notes', name: 'Notes');
                notes = await world.coordinatorInRepository('$home/notes');
                harbor = await world.coordinatorInRepository('$home/harbor');
              });

              test('when you open the review of the Notes chat\'s work, '
                  'then none opens, as no folder holds any.', () async {
                expect(
                  await refusalOf(world.reviews.openForChat(notes.chatId)),
                  startsWith('no folder holds your work yet'),
                );
              });

              test('when you open the review of the harbor chat\'s work, '
                  'then it\'s of its branch pier.', () async {
                final review = await world.reviews.openForChat(harbor.chatId);

                expect(review.topic, 'review-pier');
              });

              test(
                'when Notes\' agent reviews the branch it\'s on, '
                'then it\'s refused, as its folder is in no repository.',
                () async {
                  expect(
                    await refusalOf(
                      world.reviews.openFor(
                        notes.token,
                        null,
                        branch: 'dotfiles',
                        cwd: '$home/notes',
                      ),
                    ),
                    '$home/notes is in no git repository',
                  );
                },
              );

              test(
                'when Notes\' agent asks for a worktree on "draft", '
                'then it\'s refused, as its folder is in no repository.',
                () async {
                  expect(
                    await refusalOf(
                      world.chats.team.addWorktree(notes.token, 'draft'),
                    ),
                    '$home/notes is in no git repository',
                  );
                },
              );

              test('when harbor\'s agent asks for a worktree on "draft", '
                  'then it\'s made beside harbor.', () async {
                expect(
                  await world.chats.team.addWorktree(harbor.token, 'draft'),
                  '$home/harbor-draft',
                );
              });

              test('when Notes\' agent starts a page on "plan", '
                  'then its file is in Notes\' folder.', () async {
                expect(
                  await world.pages.create(notes.token, topic: 'plan'),
                  '$home/notes/.ruddr/pages/plan.html',
                );
              });

              test('when harbor\'s agent starts a page on "plan", '
                  'then its file is in harbor.', () async {
                expect(
                  await world.pages.create(harbor.token, topic: 'plan'),
                  '$home/harbor/.ruddr/pages/plan.html',
                );
              });

              test(
                'when a unit of Notes\' team goes to its review, '
                'then it\'s refused, as its folder is in no repository.',
                () async {
                  final worktrees = ReviewWorktrees(
                    environment: scratchGit,
                    repositoryIn: world.projects.repositoryIn,
                  );

                  expect(
                    await refusalOf(
                      worktrees.prepare('$home/notes', 'S1', const []),
                    ),
                    '$home/notes is in no git repository',
                  );
                },
              );
            },
          );

          test(
            'with a coordinator in that repository, '
            'when you open the review of its work, '
            'then it\'s of your dotfiles\' branch.',
            () async {
              final world = await DecisionWorld.start(builder, home: home);
              final yours = await world.coordinatorInRepository(home);

              final review = await world.reviews.openForChat(yours.chatId);

              expect(review.topic, 'review-dotfiles');
            },
          );

          group(
            'with a coordinator in "~/notes" and a page on "plan" opened before Notes stood apart,',
            () {
              late DecisionWorld world;
              late Teammate notes;

              setUp(() async {
                await File('$home/notes/plan.md').create(recursive: true);
                await File('$home/notes/plan.md').writeAsString('# One\n');
                // Told no home, the server holds a folder in it as it did.
                final before = await DecisionWorld.start(builder);
                notes = await before.coordinatorInRepository('$home/notes');
                await before.pages.open(
                  notes.token,
                  file: '$home/notes/plan.md',
                  topic: 'plan',
                );
                world = await toldHome(before, home);
              });

              test(
                'when its agent asks for a worktree on "draft", '
                'then it\'s of your home, whose project it\'s in still.',
                () async {
                  expect(
                    await world.chats.team.addWorktree(notes.token, 'draft'),
                    '$home-draft',
                  );
                },
              );

              test(
                'when New project makes a project of "~/notes", and its agent publishes the page, '
                'then it\'s the page\'s v2.',
                () async {
                  await world.projects.make('~/notes', name: 'Notes');
                  await File('$home/notes/plan.md').writeAsString('# Two\n');

                  expect(
                    await world.pages.publish(notes.token, topic: 'plan'),
                    contains('v2'),
                  );
                },
              );

              test(
                'when New project makes a project of "~/notes", and its agent opens the page again, '
                'then it\'s the same page.',
                () async {
                  await world.projects.make('~/notes', name: 'Notes');

                  expect(
                    await world.pages.open(
                      notes.token,
                      file: '$home/notes/plan.md',
                      topic: 'plan',
                    ),
                    startsWith('plan · page · v1'),
                  );
                },
              );

              test(
                'when New project makes a project of "~/notes", another file is written there at the page\'s path, "notes/plan.md", and its agent opens the page again, '
                'then it\'s the same page.',
                () async {
                  await world.projects.make('~/notes', name: 'Notes');
                  await File(
                    '$home/notes/notes/plan.md',
                  ).create(recursive: true);

                  expect(
                    await world.pages.open(
                      notes.token,
                      file: '$home/notes/plan.md',
                      topic: 'plan',
                    ),
                    startsWith('plan · page · v1'),
                  );
                },
              );

              test(
                'when New project makes a project of "~/notes", a repository is made of it, and its agent publishes the page, '
                'then it\'s the page\'s v2.',
                () async {
                  await world.projects.make('~/notes', name: 'Notes');
                  await gitInit('$home/notes');
                  await File('$home/notes/plan.md').writeAsString('# Two\n');

                  expect(
                    await world.pages.publish(notes.token, topic: 'plan'),
                    contains('v2'),
                  );
                },
              );

              test(
                'when New project makes a project of "~/notes", a repository is made of it, and its agent opens the page again, '
                'then it\'s the same page.',
                () async {
                  await world.projects.make('~/notes', name: 'Notes');
                  await gitInit('$home/notes');

                  expect(
                    await world.pages.open(
                      notes.token,
                      file: '$home/notes/plan.md',
                      topic: 'plan',
                    ),
                    startsWith('plan · page · v1'),
                  );
                },
              );

              test(
                'when a repository is made of "~/notes", and its agent opens a page on "later", '
                'then its file is from Notes\' own top.',
                () async {
                  await gitInit('$home/notes');
                  final later = File('$home/notes/later.md');
                  await later.writeAsString('# Later\n');

                  await world.pages.open(
                    notes.token,
                    file: later.path,
                    topic: 'later',
                  );

                  expect(
                    [
                      for (final page in await world.pageRowsOf(notes))
                        (page.topic, page.file),
                    ],
                    [('plan', 'notes/plan.md'), ('later', 'later.md')],
                  );
                },
              );

              test(
                'when its agent opens a page on "later", New project makes a project of "~/notes", and it publishes that page, '
                'then it\'s the page\'s v2.',
                () async {
                  final later = File('$home/notes/later.md');
                  await later.writeAsString('# One\n');
                  await world.pages.open(
                    notes.token,
                    file: later.path,
                    topic: 'later',
                  );
                  await world.projects.make('~/notes', name: 'Notes');
                  await later.writeAsString('# Two\n');

                  expect(
                    await world.pages.publish(notes.token, topic: 'later'),
                    contains('v2'),
                  );
                },
              );
            },
          );

          test(
            'with a coordinator in "~/notes" and a page on "plan" opened by a server from before pages kept the folder their file is from, '
            'when this server starts, a repository is made of "~/notes", and its agent publishes the page, '
            'then it\'s the page\'s v2.',
            () async {
              final plan = File('$home/notes/plan.md');
              await plan.create(recursive: true);
              final before = await DecisionWorld.start(builder);
              final notes = await before.coordinatorInRepository('$home/notes');
              await before.pages.open(
                notes.token,
                file: plan.path,
                topic: 'plan',
              );
              await Page.db.updateWhere(
                builder.build(),
                where: (t) => t.topic.equals('plan'),
                columnValues: (t) => [t.fileRoot(null)],
              );
              final world = await toldHome(before, home);
              await gitInit('$home/notes');

              expect(
                await world.pages.publish(notes.token, topic: 'plan'),
                contains('v2'),
              );
            },
          );

          test(
            'with a coordinator in "~/notes" and a page on "plan" started from the kit before Notes stood apart, '
            'when New project makes a project of "~/notes", and its agent starts a page on "plan" again, '
            'then it\'s refused, naming the page\'s file.',
            () async {
              await Directory('$home/notes').create();
              final before = await DecisionWorld.start(builder);
              final notes = await before.coordinatorInRepository('$home/notes');
              await before.pages.open(
                notes.token,
                file: await before.pages.create(notes.token, topic: 'plan'),
                topic: 'plan',
              );
              final world = await toldHome(before, home);
              await world.projects.make('~/notes', name: 'Notes');

              expect(
                await refusalOf(world.pages.create(notes.token, topic: 'plan')),
                startsWith('$home/.ruddr/pages/plan.html is there already'),
              );
            },
          );

          group(
            'with project Notes in "~/notes", a repository of its own, and its branch draft reviewed there,',
            () {
              late DecisionWorld world;
              late Teammate notes;

              setUp(() async {
                await Directory('$home/notes').create();
                await gitInit('$home/notes');
                await commitChanges(
                  '$home/notes',
                  'A plan',
                  branch: 'draft',
                  at: '2026-12-27T10:00:00Z',
                  files: {'plan.md': '# Draft\n'},
                );
                world = await DecisionWorld.start(builder, home: home);
                await world.projects.make('~/notes', name: 'Notes');
                notes = await world.coordinatorInRepository('$home/notes');
                await world.reviews.openFor(
                  notes.token,
                  null,
                  branch: 'draft',
                  cwd: '$home/notes',
                );
              });

              test(
                'when its repository is moved away, and its agent reviews your dotfiles\' branch, '
                'then it\'s refused, as its folder is in no repository.',
                () async {
                  await Directory(
                    '$home/notes/.git',
                  ).rename('$home/notes-git');

                  expect(
                    await refusalOf(
                      world.reviews.openFor(
                        notes.token,
                        null,
                        branch: 'dotfiles',
                        cwd: '$home/notes',
                      ),
                    ),
                    '$home/notes is in no git repository',
                  );
                },
              );
            },
          );

          test(
            'with project Notes in "~/notes", its agent refused a review as it\'s in no repository, '
            'when one is made of its folder, and it reviews that one\'s branch draft, '
            'then the review opens.',
            () async {
              await Directory('$home/notes').create();
              final world = await DecisionWorld.start(builder, home: home);
              await world.projects.make('~/notes', name: 'Notes');
              final notes = await world.coordinatorInRepository('$home/notes');
              Future<String> reviewed() => world.reviews.openFor(
                notes.token,
                null,
                branch: 'draft',
                cwd: '$home/notes',
              );
              await refusalOf(reviewed());
              await gitInit('$home/notes');
              await commitChanges(
                '$home/notes',
                'A plan',
                branch: 'draft',
                at: '2026-12-27T10:00:00Z',
                files: {'plan.md': '# Draft\n'},
              );

              expect(await reviewed(), startsWith('review-draft'));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
