import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/projects/project_places.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../github/support/fake_github.dart' show FakeGitHub;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/folders.dart';
import 'support/github_projects.dart' show addRemotes, gitHubAs;
import 'support/no_projects.dart';
import 'support/places_beside.dart';
import 'support/rename_world.dart' show RenameWorld;

/// Which repository is a project's (S837; agents.md, A project whose folder is
/// gone): the one it's known by on GitHub, under any name GitHub gave it since,
/// or with none there, the one with its first commit. What else stands in its
/// place changes nothing of that, and any folder you name takes your yes.
void main() {
  withServerpod('A project\'s repository', rollbackDatabase: RollbackDatabase.disabled, (
    builder,
    _,
  ) {
    late String parent;

    /// Makes a repository at [folder] with one commit, [message], its origin at
    /// [origin].
    Future<void> repositoryAt(
      String folder, {
      required String message,
      String? origin,
    }) async {
      await Directory(folder).create(recursive: true);
      await RenameWorld.git(folder, ['init', '-q']);
      await RenameWorld.git(folder, [
        'commit',
        '-q',
        '--allow-empty',
        '-m',
        message,
      ]);
      if (origin != null) {
        await RenameWorld.git(folder, ['remote', 'add', 'origin', origin]);
      }
    }

    /// Clones the repository at [from] to [folder], its origin at [origin].
    Future<void> cloneAt(
      String folder, {
      required String from,
      required String origin,
    }) async {
      await RenameWorld.git(parent, ['clone', '-q', from, folder]);
      await RenameWorld.git(folder, ['remote', 'set-url', 'origin', origin]);
    }

    /// Adds acme/atlas to the clone at [folder] as its upstream, as one that pulls
    /// its updates has it.
    Future<void> pullsFromAcme(String folder) => RenameWorld.git(folder, [
      'remote',
      'add',
      'upstream',
      'https://github.com/acme/atlas.git',
    ]);

    /// What [places] say that [folder] holds, named for project [id], and what a
    /// yes to it is.
    Future<({String? asks, String? holds})> seen(
      ProjectPlaces places,
      int id,
      String folder,
    ) async {
      final fit = await places.fits(id, folder);
      return (asks: fit.asks, holds: fit.holds);
    }

    /// What [asked] was refused with, in words; null when it wasn't.
    Future<String?> refusalOf(Future<Object?> asked) => asked.then<String?>(
      (_) => null,
      onError: (Object error) => (error as AgentException).message,
    );

    /// Starts the projects, which look for a moved one's repository among the
    /// folders beside it and ask [gitHub], when given, on the clock [now], until
    /// the test ends.
    Future<({ProjectService projects, ProjectPlaces places})> started({
      GitHubClient? gitHub,
      DateTime Function()? now,
    }) async {
      final projects = ProjectService(
        withSession: <T>(action) => action(builder.build()),
        environment: scratchGit,
        gitHub: gitHub,
        now: now,
      );
      await projects.start();
      addTearDown(projects.close);
      return (projects: projects, places: placesBeside(projects, parent));
    }

    setUp(() async {
      await noProjects(builder);
      parent = await scratchFolder('code');
    });

    group(
      'Given project atlas, its repository moved to atlas-moved beside it, and another repository made in its place, neither with a remote,',
      () {
        late ProjectService projects;
        late ProjectPlaces places;
        late int atlas;

        setUp(() async {
          await repositoryAt('$parent/atlas', message: 'Atlas');
          (:projects, :places) = await started();
          atlas = (await projects.make('$parent/atlas', name: 'atlas')).id;
          await projects.lookAtFolders();
          await Directory('$parent/atlas').rename('$parent/atlas-moved');
          await repositoryAt('$parent/atlas', message: 'Another');
        });

        test('when the server looks at its folder, '
            'then it\'s gone, found at atlas-moved.', () async {
          await projects.lookAtFolders();

          final gone = (await projects.view(atlas)).gone;
          expect(
            (gone?.foundAt, gone?.leavesLink),
            ('$parent/atlas-moved', false),
          );
        });

        test('when atlas-moved goes to GitHub since, its origin me/atlas, '
            'then it\'s gone, found at atlas-moved.', () async {
          await RenameWorld.git('$parent/atlas-moved', [
            'remote',
            'add',
            'origin',
            'https://github.com/me/atlas.git',
          ]);
          await projects.lookAtFolders();

          expect(
            (await projects.view(atlas)).gone?.foundAt,
            '$parent/atlas-moved',
          );
        });

        test('when the server starts again and looks at its folder, '
            'then it\'s gone, found at atlas-moved.', () async {
          await projects.close();
          final again = await started();
          await again.projects.lookAtFolders();

          expect(
            (await again.projects.view(atlas)).gone?.foundAt,
            '$parent/atlas-moved',
          );
        });

        test('when you name atlas-moved, '
            'then it fits, as the same repository.', () async {
          final fit = await places.fits(atlas, '$parent/atlas-moved');

          expect((fit.there, fit.same, fit.refusal), (true, true, null));
        });

        test(
          'when an unrelated repository fetched its commits, on none of them, and you name that one, '
          'then it asks you first, saying it\'s another.',
          () async {
            await repositoryAt('$parent/other', message: 'Other');
            await RenameWorld.git('$parent/other', [
              'fetch',
              '-q',
              '$parent/atlas-moved',
            ]);

            final fit = await places.fits(atlas, '$parent/other');

            expect(
              (fit.there, fit.same, fit.asks),
              (
                true,
                false,
                '$parent/other is another repository, with nothing on GitHub.',
              ),
            );
          },
        );

        test(
          'when you say yes to a folder in no repository, and name another such folder with that yes, '
          'then it\'s refused: the yes was for the first.',
          () async {
            await Directory('$parent/plain').create();
            await Directory('$parent/other').create();
            final (:holds, asks: _) = await seen(
              places,
              atlas,
              '$parent/plain',
            );

            final refused = await refusalOf(
              places.placeFor(atlas, '$parent/other', yes: holds),
            );

            expect(refused, '$parent/other holds no repository.');
          },
        );

        test('when it\'s told as gone, the other goes and its own is put back, '
            'then it stands in its place.', () async {
          await projects.lookAtFolders();
          await Directory('$parent/atlas').rename('$parent/another');
          await Directory('$parent/atlas-moved').rename('$parent/atlas');
          await projects.lookAtFolders();

          expect((await projects.view(atlas)).gone, isNull);
        });
      },
    );

    test(
      'Given project atlas, made of a local repository that went to GitHub since, its origin me/atlas your fork of its upstream acme/atlas, and moved where New project doesn\'t look, '
      'when you name a clone of me/atlas without its first commit, '
      'then it asks you first, saying it\'s another.',
      () async {
        final (:github, :client) = await gitHubAs('me');
        github
          ..putRepository('me/atlas', parent: 'acme/atlas')
          ..putRepository('acme/atlas');
        await repositoryAt('$parent/atlas', message: 'Atlas');
        final (:projects, :places) = await started(gitHub: client);
        final atlas = (await projects.make('$parent/atlas', name: 'atlas')).id;
        await projects.lookAtFolders();
        await addRemotes('$parent/atlas', {
          'origin': 'me/atlas',
          'upstream': 'acme/atlas',
        });
        // Read once, its row has the source and your fork.
        await projects.gitHubOf(atlas);
        await Directory('$parent/dart').create();
        await Directory('$parent/atlas').rename('$parent/dart/atlas');
        await repositoryAt(
          '$parent/mine',
          message: 'Elsewhere',
          origin: 'https://github.com/me/atlas.git',
        );

        final fit = await places.fits(atlas, '$parent/mine');

        expect(
          (fit.there, fit.same, fit.asks),
          (true, false, '$parent/mine is me/atlas, another repository.'),
        );
      },
    );

    group(
      'Given project atlas, a repository with its origin at acme/atlas, moved where New project doesn\'t look,',
      () {
        late ProjectService projects;
        late ProjectPlaces places;
        late int atlas;
        late DateTime now;

        setUp(() async {
          now = DateTime.utc(2026, 12, 28, 9);
          await repositoryAt(
            '$parent/atlas',
            message: 'Atlas',
            origin: 'git@github.com:acme/atlas.git',
          );
          final (github: _, :client) = await gitHubAs('me');
          (:projects, :places) = await started(
            gitHub: client,
            now: () => now,
          );
          atlas = (await projects.make('$parent/atlas', name: 'atlas')).id;
          await projects.lookAtFolders();
          await Directory('$parent/dart').create();
          await Directory('$parent/atlas').rename('$parent/dart/atlas');
        });

        test('when a repository of acme/tide is made in its place, '
            'then it\'s gone, with no place found.', () async {
          await repositoryAt(
            '$parent/atlas',
            message: 'Tide',
            origin: 'git@github.com:acme/tide.git',
          );
          await projects.lookAtFolders();

          final gone = (await projects.view(atlas)).gone;
          expect([gone != null, gone?.foundAt], [true, null]);
        });

        test(
          'when a repository with no remote is made in its place, and you name where it is, '
          'then it fits, as the same repository.',
          () async {
            await repositoryAt('$parent/atlas', message: 'Another');

            final fit = await places.fits(atlas, '$parent/dart/atlas');

            expect((fit.there, fit.same, fit.refusal), (true, true, null));
          },
        );

        test('when a repository with no remote is made in its place, '
            'then it\'s gone, with no place found.', () async {
          await repositoryAt('$parent/atlas', message: 'Another');
          await projects.lookAtFolders();

          final gone = (await projects.view(atlas)).gone;
          expect([gone != null, gone?.foundAt], [true, null]);
        });

        test(
          'when a repository with no remote is made in its place, the server looks at it twice, a minute apart, and you name where it is, '
          'then it fits, as the same repository.',
          () async {
            await repositoryAt('$parent/atlas', message: 'Another');
            await projects.lookAtFolders();
            now = now.add(const Duration(minutes: 1));
            await projects.lookAtFolders();

            final fit = await places.fits(atlas, '$parent/dart/atlas');

            expect((fit.there, fit.same, fit.refusal), (true, true, null));
          },
        );

        test(
          'when a clone of sam/atlas, a fork of it, stands beside its place, '
          'then no place is found.',
          () async {
            await cloneAt(
              '$parent/sams',
              from: '$parent/dart/atlas',
              origin: 'https://github.com/sam/atlas.git',
            );
            await projects.lookAtFolders();

            final gone = (await projects.view(atlas)).gone;
            expect([gone != null, gone?.foundAt], [true, null]);
          },
        );

        test('when you name a clone of sam/atlas, a fork of it, '
            'then it asks you first, naming both.', () async {
          await cloneAt(
            '$parent/sams',
            from: '$parent/dart/atlas',
            origin: 'https://github.com/sam/atlas.git',
          );

          final fit = await places.fits(atlas, '$parent/sams');

          expect(
            (fit.there, fit.same, fit.asks, fit.refusal),
            (
              true,
              false,
              '$parent/sams is sam/atlas, not acme/atlas.',
              null,
            ),
          );
        });

        test(
          'when a clone of sam/atlas, a fork of it, its upstream acme/atlas, stands beside its place, '
          'then no place is found.',
          () async {
            await cloneAt(
              '$parent/sams',
              from: '$parent/dart/atlas',
              origin: 'https://github.com/sam/atlas.git',
            );
            await pullsFromAcme('$parent/sams');
            await projects.lookAtFolders();

            final gone = (await projects.view(atlas)).gone;
            expect([gone != null, gone?.foundAt], [true, null]);
          },
        );

        test(
          'when you name a clone of sam/atlas, a fork of it, its upstream acme/atlas, '
          'then it asks you first, naming both.',
          () async {
            await cloneAt(
              '$parent/sams',
              from: '$parent/dart/atlas',
              origin: 'https://github.com/sam/atlas.git',
            );
            await pullsFromAcme('$parent/sams');

            final fit = await places.fits(atlas, '$parent/sams');

            expect(
              (fit.there, fit.same, fit.asks),
              (true, false, '$parent/sams is sam/atlas, not acme/atlas.'),
            );
          },
        );

        test(
          'when you name a clone of me/atlas, a fork the project never held, its upstream acme/atlas, '
          'then it asks you first, naming both.',
          () async {
            await cloneAt(
              '$parent/mine',
              from: '$parent/dart/atlas',
              origin: 'https://github.com/me/atlas.git',
            );
            await pullsFromAcme('$parent/mine');

            final fit = await places.fits(atlas, '$parent/mine');

            expect(
              (fit.there, fit.same, fit.asks),
              (true, false, '$parent/mine is me/atlas, not acme/atlas.'),
            );
          },
        );

        test('when you name a folder in no repository, '
            'then it asks you first, saying so.', () async {
          await Directory('$parent/plain').create();

          final fit = await places.fits(atlas, '$parent/plain');

          expect(
            (fit.there, fit.same, fit.asks, fit.refusal),
            (true, false, '$parent/plain holds no repository.', null),
          );
        });

        test('when you name a repository with no commit yet, '
            'then it asks you first, saying so.', () async {
          await Directory('$parent/begun').create();
          await RenameWorld.git('$parent/begun', ['init', '-q']);

          final fit = await places.fits(atlas, '$parent/begun');

          expect(
            (fit.there, fit.same, fit.asks, fit.refusal),
            (
              true,
              false,
              '$parent/begun is a repository with no commit yet.',
              null,
            ),
          );
        });

        test(
          'when acme/atlas is cloned anew in its place, without the commit it was at, '
          'then it stands there.',
          () async {
            // Its own beside it, as one you keep a while.
            await Directory('$parent/dart/atlas').rename('$parent/atlas-old');
            await projects.lookAtFolders();
            await repositoryAt(
              '$parent/atlas',
              message: 'Atlas, as it was pushed',
              origin: 'https://github.com/Acme/atlas',
            );
            await projects.lookAtFolders();

            expect((await projects.view(atlas)).gone, isNull);
          },
        );
      },
    );

    group(
      'Given project atlas, known on GitHub as acme/atlas, its folder gone before the server kept its commit,',
      () {
        late ProjectPlaces places;
        late int atlas;

        setUp(() async {
          final row = await Project.db.insertRow(
            builder.build(),
            Project(
              name: 'atlas',
              folder: '$parent/atlas',
              gitDir: '$parent/atlas/.git',
              sourceRepository: 'acme/atlas',
              palette: ProjectPalette.blue,
              createdAt: DateTime.utc(2026, 12, 27),
            ),
          );
          atlas = row.id!;
          (projects: _, :places) = await started();
        });

        test('when you name a repository of team-acme/atlas, '
            'then it asks you first, naming both.', () async {
          await repositoryAt(
            '$parent/other',
            message: 'Other',
            origin: 'git@github.com:team-acme/atlas.git',
          );

          final fit = await places.fits(atlas, '$parent/other');

          expect(
            (fit.there, fit.same, fit.asks, fit.refusal),
            (
              true,
              false,
              '$parent/other is team-acme/atlas, not acme/atlas.',
              null,
            ),
          );
        });

        test('when you name a repository of Acme/Atlas, '
            'then it fits, as the same one.', () async {
          await repositoryAt(
            '$parent/other',
            message: 'Atlas',
            origin: 'https://github.com/Acme/Atlas.git',
          );

          final fit = await places.fits(atlas, '$parent/other');

          expect((fit.there, fit.same, fit.refusal), (true, true, null));
        });

        test('when you name a repository with no remote, '
            'then it asks you first, saying it\'s another.', () async {
          await repositoryAt('$parent/other', message: 'Atlas');

          final fit = await places.fits(atlas, '$parent/other');

          expect(
            (fit.there, fit.same, fit.asks, fit.refusal),
            (
              true,
              false,
              '$parent/other is another repository, with nothing on GitHub.',
              null,
            ),
          );
        });
      },
    );

    group(
      'Given project atlas, which a server from before knew on GitHub as acme/atlas, with your fork of it me/atlas, moved to atlas-moved beside it, and a repository of me/tide, its upstream acme/tide, in its place,',
      () {
        late FakeGitHub github;
        late GitHubClient client;
        late int atlas;

        setUp(() async {
          (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('me/tide', parent: 'acme/tide')
            ..putRepository('acme/tide');
          await repositoryAt(
            '$parent/atlas-moved',
            message: 'Atlas',
            origin: 'https://github.com/acme/atlas.git',
          );
          await repositoryAt(
            '$parent/atlas',
            message: 'Tide',
            origin: 'https://github.com/me/tide.git',
          );
          await RenameWorld.git('$parent/atlas', [
            'remote',
            'add',
            'upstream',
            'https://github.com/acme/tide.git',
          ]);
          final row = await Project.db.insertRow(
            builder.build(),
            Project(
              name: 'atlas',
              folder: '$parent/atlas',
              gitDir: '$parent/atlas/.git',
              sourceRepository: 'acme/atlas',
              forkRepository: 'me/atlas',
              pickedRepository: 'me/atlas',
              palette: ProjectPalette.blue,
              createdAt: DateTime.utc(2026, 12, 27),
            ),
          );
          atlas = row.id!;
        });

        test('when the server first looks at its folder, '
            'then it\'s gone, found at atlas-moved.', () async {
          final (:projects, places: _) = await started();
          await projects.lookAtFolders();

          expect(
            (await projects.view(atlas)).gone?.foundAt,
            '$parent/atlas-moved',
          );
        });

        test(
          'when what it reads on GitHub is asked, '
          'then it\'s nothing, and its source, your fork and your pick stay as they were.',
          () async {
            final (:projects, places: _) = await started(gitHub: client);

            final reads = await projects.gitHubOf(atlas);

            final kept = await Project.db.findById(builder.build(), atlas);
            expect(
              (
                reads,
                kept?.sourceRepository,
                kept?.forkRepository,
                kept?.pickedRepository,
              ),
              (null, 'acme/atlas', 'me/atlas', 'me/atlas'),
            );
          },
        );

        test(
          'when you name an ordinary clone of me/atlas, its origin alone, '
          'then it fits, as the same repository.',
          () async {
            await cloneAt(
              '$parent/mine',
              from: '$parent/atlas-moved',
              origin: 'https://github.com/me/atlas.git',
            );
            final (projects: _, :places) = await started(gitHub: client);

            final fit = await places.fits(atlas, '$parent/mine');

            expect((fit.there, fit.same, fit.refusal), (true, true, null));
          },
        );

        test(
          'when what it reads on GitHub is asked, the server starts again and you name atlas-moved, '
          'then it fits, as the same repository.',
          () async {
            final before = await started(gitHub: client);
            await before.projects.gitHubOf(atlas);
            await before.projects.close();
            final (projects: _, :places) = await started(gitHub: client);

            final fit = await places.fits(atlas, '$parent/atlas-moved');

            expect((fit.there, fit.same, fit.refusal), (true, true, null));
          },
        );
      },
    );

    group(
      'Given project atlas, a repository of acme/atlas in its place, which GitHub calls acme/atlas-engine since,',
      () {
        late FakeGitHub github;
        late GitHubClient client;
        late ProjectService projects;
        late int atlas;
        late DateTime now;

        /// Points its origin at [repository] on GitHub, as you or gh would.
        Future<void> originAt(String repository) => RenameWorld.git(
          '$parent/atlas',
          ['remote', 'set-url', 'origin', 'https://github.com/$repository.git'],
        );

        setUp(() async {
          (:github, :client) = await gitHubAs('me');
          await repositoryAt(
            '$parent/atlas',
            message: 'Atlas',
            origin: 'https://github.com/acme/atlas.git',
          );
          now = DateTime.utc(2026, 12, 28, 9);
          (:projects, places: _) = await started(
            gitHub: client,
            now: () => now,
          );
          atlas = (await projects.make('$parent/atlas', name: 'atlas')).id;
          await projects.lookAtFolders();
          // As its old address answers, sent on to the new one.
          github.put('/repos/acme/atlas', {
            'full_name': 'acme/atlas-engine',
            'fork': false,
          }, modified: DateTime.utc(2026, 12, 28));
        });

        test('when its origin takes the new name, '
            'then it stands in its place.', () async {
          await originAt('acme/atlas-engine');
          await projects.lookAtFolders();

          expect((await projects.view(atlas)).gone, isNull);
        });

        test(
          'when its origin takes the new name and then it\'s moved beside it, '
          'then it\'s found there.',
          () async {
            await originAt('acme/atlas-engine');
            await projects.lookAtFolders();
            await Directory('$parent/atlas').rename('$parent/atlas-moved');
            await projects.lookAtFolders();

            expect(
              (await projects.view(atlas)).gone?.foundAt,
              '$parent/atlas-moved',
            );
          },
        );

        test('when its origin takes the new name with GitHub out of reach, '
            'then nothing is said of it.', () async {
          await github.close();
          await originAt('acme/atlas-engine');
          await projects.lookAtFolders();

          expect((await projects.view(atlas)).gone, isNull);
        });

        test(
          'when its origin takes the new name, and you open the projects while GitHub doesn\'t answer, '
          'then they show at once, atlas on acme/atlas still.',
          () async {
            final answers = Completer<void>();
            addTearDown(answers.complete);
            github.holdsAnswers = answers.future;
            await originAt('acme/atlas-engine');

            final shown = await projects.watch().first.timeout(
              const Duration(seconds: 30),
            );

            expect(
              [for (final it in shown.projects!) (it.name, it.gitHub)],
              [('atlas', 'acme/atlas')],
            );
          },
        );

        test(
          'when its origin takes the new name, you open the projects, and the server looks at its folder, '
          'then it\'s told again, reading acme/atlas-engine.',
          () async {
            await originAt('acme/atlas-engine');
            final told = <ProjectEvent>[];
            final watch = projects.watch().listen(told.add);
            addTearDown(watch.cancel);
            await until(() => told.isNotEmpty, what: 'the projects shown');

            await projects.lookAtFolders();
            await until(() => told.length > 1, what: 'the project told again');

            expect(told.last.project?.gitHub, 'acme/atlas-engine');
          },
        );

        test(
          'when its origin takes the new name, you open the projects, GitHub fails to answer the next look, and answers one two minutes later, '
          'then it\'s told again, reading acme/atlas-engine.',
          () async {
            await originAt('acme/atlas-engine');
            final told = <ProjectEvent>[];
            final watch = projects.watch().listen(told.add);
            addTearDown(watch.cancel);
            await until(() => told.isNotEmpty, what: 'the projects shown');

            github.answerNext(502, path: '/repos/acme/atlas');
            await projects.lookAtFolders();
            now = now.add(const Duration(minutes: 2));
            await projects.lookAtFolders();
            await until(() => told.length > 1, what: 'the project told again');

            expect(told.last.project?.gitHub, 'acme/atlas-engine');
          },
        );

        test(
          'when its origin becomes acme/tide, you open the projects, and the server looks at its folder, '
          'then it\'s told as gone, reading no repository.',
          () async {
            await originAt('acme/tide');
            final told = <ProjectEvent>[];
            final watch = projects.watch().listen(told.add);
            addTearDown(watch.cancel);
            await until(() => told.isNotEmpty, what: 'the projects shown');

            await projects.lookAtFolders();
            await until(
              () => told.any((event) => event.project?.gone != null),
              what: 'it told as gone',
            );

            expect(told.last.project?.gitHub, isNull);
          },
        );

        test(
          'when git can\'t read its config any more, and you open the projects, '
          'then atlas reads no repository.',
          () async {
            await File('$parent/atlas/.git/config').writeAsString(
              '[remote',
            );
            await until(
              () async => (await projects.view(atlas)).gitHub == null,
              what: 'its config read again',
            );

            final shown = await projects.watch().first.timeout(
              const Duration(seconds: 30),
            );

            expect(
              [for (final it in shown.projects!) (it.name, it.gitHub)],
              [('atlas', null)],
            );
          },
        );

        group(
          'when its origin takes the new name, GitHub fails to say whose it is, and you post a note as an issue,',
          () {
            late Object? refused;

            setUp(() async {
              const note = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f9641';
              await projects.save(
                NoteView(
                  id: note,
                  projectId: atlas,
                  title: 'Chip',
                  text: 'Red',
                ),
              );
              await originAt('acme/atlas-engine');
              github.answerNext(502, path: '/repos/acme/atlas');
              refused = await refusalOf(
                projects.postIssue(note, 'Chip', 'Red'),
              );
            });

            test('then it\'s refused, saying that Ruddr is still asking.', () {
              expect(
                refused,
                contains('Ruddr is still asking GitHub'),
              );
            });

            test('then no issue is made.', () {
              expect(github.issues, isEmpty);
            });

            test('then atlas shows on acme/atlas still.', () async {
              expect((await projects.view(atlas)).gitHub, 'acme/atlas');
            });
          },
        );

        test('when its origin becomes acme/tide, '
            'then it\'s gone.', () async {
          await originAt('acme/tide');
          await projects.lookAtFolders();

          expect((await projects.view(atlas)).gone, isNotNull);
        });
      },
    );

    group(
      'Given project atlas in its place, which a server from before knew by nothing, a repository with no remote,',
      () {
        late ProjectService projects;
        late int atlas;

        setUp(() async {
          await repositoryAt('$parent/atlas', message: 'Atlas');
          final row = await Project.db.insertRow(
            builder.build(),
            Project(
              name: 'atlas',
              folder: '$parent/atlas',
              gitDir: '$parent/atlas/.git',
              palette: ProjectPalette.blue,
              createdAt: DateTime.utc(2026, 12, 27),
            ),
          );
          atlas = row.id!;
          (:projects, places: _) = await started();
        });

        test('when you open the projects before the server looked at it, '
            'then it shows.', () async {
          final shown = await projects.watch().first.timeout(
            const Duration(seconds: 30),
          );

          expect([for (final it in shown.projects!) it.id], [atlas]);
        });

        test(
          'when you open the projects before the server looked at it, and pick a colour for it, '
          'then it has that colour.',
          () async {
            await projects.watch().first.timeout(const Duration(seconds: 30));

            await projects.setColor(atlas, '#3f7d58');

            expect((await projects.view(atlas)).color, '#3f7d58');
          },
        );

        test('when the server looks at it, and then it\'s moved beside it, '
            'then it\'s found there.', () async {
          await projects.lookAtFolders();
          await Directory('$parent/atlas').rename('$parent/atlas-moved');
          await projects.lookAtFolders();

          expect(
            (await projects.view(atlas)).gone?.foundAt,
            '$parent/atlas-moved',
          );
        });
      },
    );
  });
}
