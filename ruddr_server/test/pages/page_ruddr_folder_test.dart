import 'dart:io';

import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';

/// A page's file goes in `.ruddr/pages/` at the top of its worktree
/// (S305; machine.md, Ruddr leaves one folder in a repository): `ruddr page
/// open` of a file under `.ruddr/` keeps that folder out of the
/// repository's status, in its `info/exclude`, as reviews keep their
/// worktrees, once, as git reads its lines; `ruddr page new` from
/// a linked worktree's subfolder writes at that worktree's top; a file
/// elsewhere opens as it did.
void main() {
  withServerpod('A page\'s file in .ruddr/pages/', (sessionBuilder, _) {
    group(
      'Given a coordinator in the git repository "app", whose info/exclude names /build/ alone, with .ruddr/pages/notes.md and .ruddr/pages/plan.md,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, '.git/info/exclude', '/build/\n');
          await writeIn(repository, '.ruddr/pages/notes.md', '# Notes\n');
          await writeIn(repository, '.ruddr/pages/plan.md', '# Plan\n');
        });

        group(
          'when its coordinator opens .ruddr/pages/notes.md on "notes",',
          () {
            late String line;
            late String status;
            late String exclude;

            setUpAll(() async {
              line = await world.pages.open(
                coordinator.token,
                file: '$repository/.ruddr/pages/notes.md',
                topic: 'notes',
              );
              status = await gitIn(repository, [
                'status',
                '--porcelain',
                '--untracked-files=all',
              ]);
              exclude = await File(
                '$repository/.git/info/exclude',
              ).readAsString();
            });

            test('then it prints "notes · page · v1".', () {
              expect(line, 'notes · page · v1');
            });

            test(
              'then the repository\'s git status lists nothing, plan.md\'s folder with notes.md\'s.',
              () {
                expect(status, '');
              },
            );

            test('then its info/exclude names /.ruddr/ after /build/.', () {
              expect(exclude, '/build/\n/.ruddr/\n');
            });

            group('and then opens .ruddr/pages/plan.md on "plan",', () {
              late String line;
              late String exclude;

              setUpAll(() async {
                line = await world.pages.open(
                  coordinator.token,
                  file: '$repository/.ruddr/pages/plan.md',
                  topic: 'plan',
                );
                exclude = await File(
                  '$repository/.git/info/exclude',
                ).readAsString();
              });

              test('then it prints "plan · page · v1".', () {
                expect(line, 'plan · page · v1');
              });

              test(
                'then its info/exclude still names /.ruddr/ once, after /build/.',
                () {
                  expect(exclude, '/build/\n/.ruddr/\n');
                },
              );
            });
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app", whose info/exclude names /build/ and /.ruddr/ with Windows line endings, with .ruddr/pages/notes.md,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            '.git/info/exclude',
            '/build/\r\n/.ruddr/\r\n',
          );
          await writeIn(repository, '.ruddr/pages/notes.md', '# Notes\n');
        });

        test(
          'when its coordinator opens .ruddr/pages/notes.md on "notes", '
          'then its info/exclude stays as it was, /.ruddr/ named once.',
          () async {
            await world.pages.open(
              coordinator.token,
              file: '$repository/.ruddr/pages/notes.md',
              topic: 'notes',
            );
            final exclude = await File(
              '$repository/.git/info/exclude',
            ).readAsString();

            expect(exclude, '/build/\r\n/.ruddr/\r\n');
          },
        );
      },
    );

    group(
      'Given a coordinator in the git repository "app", whose info/exclude names /build/, then /.ruddr/ and a tab, another pattern to git, with Windows line endings, and .ruddr/pages/notes.md,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(
            repository,
            '.git/info/exclude',
            '/build/\r\n/.ruddr/\t\r\n',
          );
          await writeIn(repository, '.ruddr/pages/notes.md', '# Notes\n');
        });

        group(
          'when its coordinator opens .ruddr/pages/notes.md on "notes",',
          () {
            late String status;
            late String exclude;

            setUpAll(() async {
              await world.pages.open(
                coordinator.token,
                file: '$repository/.ruddr/pages/notes.md',
                topic: 'notes',
              );
              status = await gitIn(repository, [
                'status',
                '--porcelain',
                '--untracked-files=all',
              ]);
              exclude = await File(
                '$repository/.git/info/exclude',
              ).readAsString();
            });

            test('then the repository\'s git status lists nothing.', () {
              expect(status, '');
            });

            test('then its info/exclude names /.ruddr/ after its lines.', () {
              expect(exclude, '/build/\r\n/.ruddr/\t\r\n/.ruddr/\n');
            });
          },
        );
      },
    );

    group(
      'Given a coordinator in src of "linked", a linked worktree of the git repository "app", whose info/exclude names /build/ alone,',
      () {
        late DecisionWorld world;
        late String repository;
        late String linked;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          linked = '${Directory(repository).parent.path}/linked';
          await gitIn(repository, ['worktree', 'add', '--detach', linked]);
          await Directory('$linked/src').create();
          coordinator = await world.coordinatorInRepository('$linked/src');
          await writeIn(repository, '.git/info/exclude', '/build/\n');
        });

        group('when it starts a page on "lands" with page new,', () {
          late String path;
          late String status;
          late String exclude;

          setUpAll(() async {
            path = await world.pages.create(coordinator.token, topic: 'lands');
            status = await gitIn(linked, [
              'status',
              '--porcelain',
              '--untracked-files=all',
            ]);
            exclude = await File(
              '$repository/.git/info/exclude',
            ).readAsString();
          });

          test(
            'then it writes lands.html in .ruddr/pages/ at the top of linked, not of src.',
            () {
              expect(path, '$linked/.ruddr/pages/lands.html');
            },
          );

          test('then linked\'s git status lists nothing.', () {
            expect(status, '');
          });

          test(
            'then app\'s info/exclude, which every worktree reads, names /.ruddr/ after /build/.',
            () {
              expect(exclude, '/build/\n/.ruddr/\n');
            },
          );
        });
      },
    );

    group(
      'Given a coordinator in the git repository "app", whose info/exclude names /build/ alone, with notes.md at its top,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, '.git/info/exclude', '/build/\n');
          await writeIn(repository, 'notes.md', '# Notes\n');
        });

        group('when its coordinator opens notes.md on "notes",', () {
          late String line;
          late String status;
          late String exclude;

          setUpAll(() async {
            line = await world.pages.open(
              coordinator.token,
              file: '$repository/notes.md',
              topic: 'notes',
            );
            status = await gitIn(repository, [
              'status',
              '--porcelain',
              '--untracked-files=all',
            ]);
            exclude = await File(
              '$repository/.git/info/exclude',
            ).readAsString();
          });

          test('then it prints "notes · page · v1".', () {
            expect(line, 'notes · page · v1');
          });

          test(
            'then the repository\'s git status lists notes.md, as before.',
            () {
              expect(status, '?? notes.md');
            },
          );

          test('then its info/exclude still names /build/ alone.', () {
            expect(exclude, '/build/\n');
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
