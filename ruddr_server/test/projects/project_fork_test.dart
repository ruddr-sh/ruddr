import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../github/support/fake_github.dart' show FakeGitHub;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/github_projects.dart';

/// Which repository a project reads when its folder holds your fork and
/// its source (S673; github.md, Which repository a project reads; design
/// page 115): the source, as GitHub names the fork's parent, kept so that a
/// restart or GitHub out of reach changes nothing; the door's two, with
/// their open PRs; and your pick of the other one, kept on every device
/// until its remote goes. Made-up repositories on a fake GitHub, signed in
/// as me.
void main() {
  withServerpod('A project with your fork', (builder, _) {
    group(
      'Given a project whose gh default is your fork me/rocket-sled, as gh repo set-default chose, '
      'and whose upstream acme/rocket-sled is its parent on GitHub,',
      () {
        late ProjectService projects;
        late int projectId;

        setUp(() async {
          final (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
            ..putRepository('acme/rocket-sled');
          final repository = await gitRepository(name: 'sled-fork-default');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'upstream': 'acme/rocket-sled',
          });
          await gitIn(repository, [
            'config',
            'remote.origin.gh-resolved',
            'base',
          ]);
          projects = await projectsOn(builder, gitHub: client);
          projectId = (await projects.projectFor(repository))!;
        });

        test(
          'when its PRs ask which repository it reads, '
          'then it reads acme/rocket-sled, the source of your fork.',
          () async {
            final gitHub = await projects.gitHubOf(projectId);

            expect(gitHub, 'acme/rocket-sled');
          },
        );

        test(
          'when GitHub has answered and the app reads the project, '
          'then its door holds acme/rocket-sled as the source and me/rocket-sled as your fork, gh\'s default.',
          () async {
            await projects.gitHubOf(projectId);
            final fork = (await projects.view(projectId)).gitHubFork;

            expect(
              (fork?.source, fork?.fork, fork?.ghDefault),
              ('acme/rocket-sled', 'me/rocket-sled', 'me/rocket-sled'),
            );
          },
        );

        test(
          'when a note of it is posted as an issue, '
          'then GitHub gets it as acme/rocket-sled\'s.',
          () async {
            const noteId = '3f1c2a4e-8b7d-4c6a-9e5f-1a2b3c4d5e6f';
            await projects.save(
              NoteView(
                id: noteId,
                projectId: projectId,
                title: 'Brakes squeal',
                text: 'On the second hill',
              ),
            );

            final posted = await projects.postIssue(
              noteId,
              'Brakes squeal',
              'On the second hill',
            );

            expect(
              posted.url,
              'https://github.com/acme/rocket-sled/issues/1',
            );
          },
        );
      },
    );

    group(
      'Given a project whose gh default is your fork me/rocket-sled, as gh repo set-default chose, '
      'and whose upstream acme/rocket-sled is its parent on GitHub, '
      'and which the server never asked GitHub about, as it was made with no GitHub,',
      () {
        late ProjectService projects;
        late int projectId;

        setUp(() async {
          final (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
            ..putRepository('acme/rocket-sled');
          final repository = await gitRepository(name: 'sled-fork-asked');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'upstream': 'acme/rocket-sled',
          });
          await gitIn(repository, [
            'config',
            'remote.origin.gh-resolved',
            'base',
          ]);
          final made = await projectsOn(builder);
          projectId = (await made.projectFor(repository))!;
          projects = await projectsOn(builder, gitHub: client);
        });

        test(
          'when a device watches the projects as the server starts with GitHub, '
          'then it\'s told the project reads me/rocket-sled, as gh does, '
          'and then acme/rocket-sled once, as GitHub answers.',
          () async {
            final told = <ProjectEvent>[];
            final watching = projects.watch().listen(told.add);
            addTearDown(watching.cancel);
            await until(
              () => told.any((event) => event.kind == ProjectEventKind.changed),
              what: 'the project told again',
            );
            await projects.gitHubOf(projectId);

            expect(
              [
                for (final event in told)
                  for (final project in [...?event.projects, ?event.project])
                    if (project.id == projectId) project.gitHub,
              ],
              ['me/rocket-sled', 'acme/rocket-sled'],
            );
          },
        );
      },
    );

    group(
      'Given a project whose gh default is your fork me/rocket-sled, as gh repo set-default chose, '
      'and whose upstream acme/rocket-sled is its parent on GitHub, '
      'and GitHub out of reach as the server first asks it,',
      () {
        late ProjectService projects;
        late int projectId;

        setUp(() async {
          final (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
            ..putRepository('acme/rocket-sled')
            ..loseNextAnswer('/repos/me/rocket-sled', taken: false);
          final repository = await gitRepository(name: 'sled-fork-away');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'upstream': 'acme/rocket-sled',
          });
          await gitIn(repository, [
            'config',
            'remote.origin.gh-resolved',
            'base',
          ]);
          final made = await projectsOn(builder);
          projectId = (await made.projectFor(repository))!;
          projects = await projectsOn(builder, gitHub: client);
        });

        test(
          'when its PRs ask which repository it reads, and ask again with GitHub back, '
          'then it reads me/rocket-sled first, as gh does, and then acme/rocket-sled.',
          () async {
            final first = await projects.gitHubOf(projectId);
            final again = await projects.gitHubOf(projectId);

            expect([first, again], ['me/rocket-sled', 'acme/rocket-sled']);
          },
        );
      },
    );

    group(
      'Given a project whose gh default is your fork me/rocket-sled, as gh repo set-default chose, '
      'and whose upstream acme/rocket-sled GitHub named its parent once,',
      () {
        late FakeGitHub github;
        late GitHubClient client;
        late int projectId;

        setUp(() async {
          (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
            ..putRepository('acme/rocket-sled');
          final repository = await gitRepository(name: 'sled-fork-kept');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'upstream': 'acme/rocket-sled',
          });
          await gitIn(repository, [
            'config',
            'remote.origin.gh-resolved',
            'base',
          ]);
          final projects = await projectsOn(builder, gitHub: client);
          projectId = (await projects.projectFor(repository))!;
          await projects.gitHubOf(projectId);
        });

        test(
          'when the server starts again with GitHub out of reach, '
          'then the project reads acme/rocket-sled.',
          () async {
            await github.close();
            final again = await projectsOn(builder, gitHub: client);

            expect(await again.gitHubOf(projectId), 'acme/rocket-sled');
          },
        );
      },
    );

    group(
      'Given a project whose gh default is your fork me/rocket-sled, '
      'and whose parent acme/rocket-sled on GitHub is none of its remotes, '
      'and whose other remote is tide-dev/tide,',
      () {
        late ProjectService projects;
        late int projectId;

        setUp(() async {
          final (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
            ..putRepository('tide-dev/tide');
          final repository = await gitRepository(name: 'sled-fork-alone');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'tide': 'tide-dev/tide',
          });
          projects = await projectsOn(builder, gitHub: client);
          projectId = (await projects.projectFor(repository))!;
        });

        test(
          'when GitHub has answered and the app reads the project, '
          'then it reads me/rocket-sled, as gh does, with no door.',
          () async {
            await projects.gitHubOf(projectId);
            final view = await projects.view(projectId);

            expect((view.gitHub, view.gitHubFork), ('me/rocket-sled', null));
          },
        );
      },
    );

    group(
      'Given a project whose gh default is its upstream acme/rocket-sled, which isn\'t a fork, '
      'and whose origin me/rocket-sled is your fork of it on GitHub,',
      () {
        late ProjectService projects;
        late int projectId;

        setUp(() async {
          final (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('acme/rocket-sled')
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled');
          final repository = await gitRepository(name: 'sled-source');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'upstream': 'acme/rocket-sled',
          });
          projects = await projectsOn(builder, gitHub: client);
          projectId = (await projects.projectFor(repository))!;
        });

        test(
          'when GitHub has answered and the app reads the project, '
          'then it reads acme/rocket-sled, its door holding acme/rocket-sled as the source, gh\'s default, and me/rocket-sled as your fork.',
          () async {
            await projects.gitHubOf(projectId);
            final view = await projects.view(projectId);

            expect(
              (
                view.gitHub,
                view.gitHubFork?.source,
                view.gitHubFork?.fork,
                view.gitHubFork?.ghDefault,
              ),
              (
                'acme/rocket-sled',
                'acme/rocket-sled',
                'me/rocket-sled',
                'acme/rocket-sled',
              ),
            );
          },
        );
      },
    );

    test(
      'Given a project whose only remote is acme/rocket-sled, which isn\'t a fork, '
      'when the app reads the project, '
      'then it reads acme/rocket-sled, with no door.',
      () async {
        final (:github, :client) = await gitHubAs('me');
        github.putRepository('acme/rocket-sled');
        final repository = await gitRepository(name: 'sled-one');
        await addRemotes(repository, {'origin': 'acme/rocket-sled'});
        final projects = await projectsOn(builder, gitHub: client);
        final projectId = (await projects.projectFor(repository))!;

        await projects.gitHubOf(projectId);
        final view = await projects.view(projectId);

        expect((view.gitHub, view.gitHubFork), ('acme/rocket-sled', null));
      },
    );

    test(
      'Given a project with 17 remotes: its upstream acme/rocket-sled, gh\'s default, '
      'and its origin me/rocket-sled, your fork of it, '
      'and 15 other people\'s forks of it, from alice/rocket-sled to omar/rocket-sled, '
      'when GitHub has answered and the app reads the project, '
      'then its door holds acme/rocket-sled and me/rocket-sled alone.',
      () async {
        final (:github, :client) = await gitHubAs('me');
        const others = [
          'alice',
          'bruno',
          'chen',
          'dana',
          'emil',
          'femi',
          'gita',
          'hugo',
          'ines',
          'jun',
          'kofi',
          'lena',
          'milo',
          'nora',
          'omar',
        ];
        github
          ..putRepository('acme/rocket-sled')
          ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled');
        for (final login in others) {
          github.putRepository(
            '$login/rocket-sled',
            parent: 'acme/rocket-sled',
          );
        }
        final repository = await gitRepository(name: 'sled-many');
        await addRemotes(repository, {
          'upstream': 'acme/rocket-sled',
          'origin': 'me/rocket-sled',
          for (final login in others) login: '$login/rocket-sled',
        });
        final projects = await projectsOn(builder, gitHub: client);
        final projectId = (await projects.projectFor(repository))!;

        await projects.gitHubOf(projectId);
        final fork = (await projects.view(projectId)).gitHubFork;

        expect(
          (fork?.source, fork?.fork),
          ('acme/rocket-sled', 'me/rocket-sled'),
        );
      },
    );

    test(
      'Given a project whose gh default is its upstream acme/rocket-sled, with 74 open PRs, '
      'and whose origin me/rocket-sled is your fork of it, with none, '
      'when its door opens, '
      'then it reads 74 open PRs on acme/rocket-sled, and none on me/rocket-sled.',
      () async {
        final (:github, :client) = await gitHubAs('me');
        github
          ..putRepository('acme/rocket-sled')
          ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
          ..openPulls.addAll({'acme/rocket-sled': 74, 'me/rocket-sled': 0});
        final repository = await gitRepository(name: 'sled-door');
        await addRemotes(repository, {
          'origin': 'me/rocket-sled',
          'upstream': 'acme/rocket-sled',
        });
        final projects = await projectsOn(builder, gitHub: client);
        final projectId = (await projects.projectFor(repository))!;

        final pulls = await projects.openPulls(projectId);

        expect(
          [for (final each in pulls) (each.repository, each.open)],
          [('acme/rocket-sled', 74), ('me/rocket-sled', 0)],
        );
      },
    );

    test(
      'Given a project whose gh default is its upstream acme/rocket-sled, with 74 open PRs, '
      'and whose origin me/rocket-sled is your fork of it, whose PRs GitHub finds no more, '
      'when its door opens, '
      'then it reads 74 open PRs on acme/rocket-sled, and no count on me/rocket-sled.',
      () async {
        final (:github, :client) = await gitHubAs('me');
        github
          ..putRepository('acme/rocket-sled')
          ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
          ..openPulls['acme/rocket-sled'] = 74;
        final repository = await gitRepository(name: 'sled-gone');
        await addRemotes(repository, {
          'origin': 'me/rocket-sled',
          'upstream': 'acme/rocket-sled',
        });
        final projects = await projectsOn(builder, gitHub: client);
        final projectId = (await projects.projectFor(repository))!;

        final pulls = await projects.openPulls(projectId);

        expect(
          [for (final each in pulls) (each.repository, each.open)],
          [('acme/rocket-sled', 74), ('me/rocket-sled', null)],
        );
      },
    );

    test(
      'Given a project whose gh default is its upstream acme/rocket-sled, whose organization asks for its SSO, '
      'and whose origin me/rocket-sled is your fork of it, with 2 open PRs, '
      'when its door opens, '
      'then it reads no count on acme/rocket-sled, and 2 open PRs on me/rocket-sled.',
      () async {
        final (:github, :client) = await gitHubAs('me');
        github
          ..putRepository('acme/rocket-sled')
          ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled')
          ..ssoRepositories.add('acme/rocket-sled')
          ..openPulls['me/rocket-sled'] = 2;
        final repository = await gitRepository(name: 'sled-sso');
        await addRemotes(repository, {
          'origin': 'me/rocket-sled',
          'upstream': 'acme/rocket-sled',
        });
        final projects = await projectsOn(builder, gitHub: client);
        final projectId = (await projects.projectFor(repository))!;

        final pulls = await projects.openPulls(projectId);

        expect(
          [for (final each in pulls) (each.repository, each.open)],
          [('acme/rocket-sled', null), ('me/rocket-sled', 2)],
        );
      },
    );

    group(
      'Given a project whose door holds acme/rocket-sled, the source it reads, gh\'s default, '
      'and me/rocket-sled, your fork, its origin,',
      () {
        late GitHubClient client;
        late String repository;
        late ProjectService projects;
        late int projectId;

        setUp(() async {
          final FakeGitHub github;
          (:github, :client) = await gitHubAs('me');
          github
            ..putRepository('acme/rocket-sled')
            ..putRepository('me/rocket-sled', parent: 'acme/rocket-sled');
          repository = await gitRepository(name: 'sled-picked');
          await addRemotes(repository, {
            'origin': 'me/rocket-sled',
            'upstream': 'acme/rocket-sled',
          });
          projects = await projectsOn(builder, gitHub: client);
          projectId = (await projects.projectFor(repository))!;
          await projects.gitHubOf(projectId);
        });

        test(
          'when you pick me/rocket-sled, and the server starts again, '
          'then the project reads me/rocket-sled.',
          () async {
            await projects.pickGitHub(projectId, 'me/rocket-sled');
            final again = await projectsOn(builder, gitHub: client);

            expect(await again.gitHubOf(projectId), 'me/rocket-sled');
          },
        );

        test(
          'when you pick me/rocket-sled on one device, '
          'then a second device that watches the projects is told the project reads me/rocket-sled.',
          () async {
            final told = <ProjectEvent>[];
            final watching = projects.watch().listen(told.add);
            addTearDown(watching.cancel);
            await until(() => told.isNotEmpty, what: 'the projects told');

            await projects.pickGitHub(projectId, 'me/rocket-sled');
            await until(
              () => told.any((event) => event.project?.id == projectId),
              what: 'the project told again',
            );

            expect(
              [
                for (final event in told)
                  if (event.project case final project?
                      when project.id == projectId)
                    project.gitHub,
              ],
              ['me/rocket-sled'],
            );
          },
        );

        test(
          'when you pick me/rocket-sled, '
          'and its folder loses its origin as the app reads the project, '
          'and gets origin back, '
          'then the project reads acme/rocket-sled, your pick dropped.',
          () async {
            await projects.pickGitHub(projectId, 'me/rocket-sled');
            await gitIn(repository, ['remote', 'remove', 'origin']);
            await until(
              () async => (await projects.view(projectId)).gitHubFork == null,
              what: 'the app to read it with no door',
            );
            await addRemotes(repository, {'origin': 'me/rocket-sled'});
            await until(
              () async => (await projects.view(projectId)).gitHubFork != null,
              what: 'the app to read its door again',
            );

            final view = await projects.view(projectId);

            expect(view.gitHub, 'acme/rocket-sled');
          },
        );

        test(
          'when you pick me/rocket-sled, '
          'and its folder is renamed away as the app reads the project, '
          'and renamed back, '
          'then the project reads me/rocket-sled still.',
          () async {
            await projects.pickGitHub(projectId, 'me/rocket-sled');
            await Directory(repository).rename('$repository-away');
            await projects.view(projectId);
            await Directory('$repository-away').rename(repository);

            final view = await projects.view(projectId);

            expect(view.gitHub, 'me/rocket-sled');
          },
        );

        test(
          'when you pick me/rocket-sled, '
          'then the folder\'s git config is as it was, gh keeping its own default.',
          () async {
            final config = File('$repository/.git/config');
            final before = await config.readAsString();

            await projects.pickGitHub(projectId, 'me/rocket-sled');

            expect(await config.readAsString(), before);
          },
        );

        test(
          'when you pick tide-dev/tide, which isn\'t one of the two, '
          'then the pick is refused as invalid.',
          () async {
            AgentErrorKind? refused;
            try {
              await projects.pickGitHub(projectId, 'tide-dev/tide');
            } on AgentException catch (error) {
              refused = error.kind;
            }

            expect(refused, AgentErrorKind.invalid);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
