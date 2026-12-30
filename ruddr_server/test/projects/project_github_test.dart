import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/github/github_client.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:serverpod/serverpod.dart' show Uuid;
import 'package:test/test.dart';

import '../github/support/fake_github.dart' show FakeGh, FakeGitHub, clientOf;
import '../github/support/pull_shapes.dart' show issueShape;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/folders.dart';
import 'support/github_projects.dart';

/// A project's repository on GitHub, its flags' fold, and Post as an issue
/// (S150; flags.md; github.md, What Post sends): the project's view names
/// the repository gh would take, opening the fold marks its flags seen, and
/// any note goes to that repository as a new issue, as your gh login, and
/// leaves Notes.
void main() {
  withServerpod('A project on GitHub', (builder, _) {
    group(
      'Given a project whose repository\'s origin is git@github.com:acme/rocket-sled.git,',
      () {
        late String repository;

        setUpAll(() async {
          repository = await gitRepository(name: 'sled-origin');
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
        });

        test(
          'when the app reads the project, '
          'then it names acme/rocket-sled as its repository on GitHub.',
          () async {
            final projects = await projectsOn(builder);
            final view = await projects.view(
              (await projects.projectFor(repository))!,
            );

            expect(view.gitHub, 'acme/rocket-sled');
          },
        );
      },
    );

    group(
      'Given a project whose origin is a fork, me/rocket-sled, and whose upstream is acme/rocket-sled,',
      () {
        late String repository;

        setUpAll(() async {
          repository = await gitRepository(name: 'sled-fork');
          await gitOrigin(repository, 'https://github.com/me/rocket-sled.git');
          await gitIn(repository, [
            'remote',
            'add',
            'upstream',
            'https://github.com/acme/rocket-sled.git',
          ]);
        });

        test(
          'when the app reads the project, '
          'then it names upstream\'s, as gh would take it.',
          () async {
            final projects = await projectsOn(builder);
            final view = await projects.view(
              (await projects.projectFor(repository))!,
            );

            expect(view.gitHub, 'acme/rocket-sled');
          },
        );
      },
    );

    group(
      'Given a project whose origin, the fork me/rocket-sled, is gh repo set-default\'s, beside upstream acme/rocket-sled,',
      () {
        late String repository;

        setUpAll(() async {
          repository = await gitRepository(name: 'sled-default');
          await gitOrigin(repository, 'https://github.com/me/rocket-sled.git');
          await gitIn(repository, [
            'remote',
            'add',
            'upstream',
            'https://github.com/acme/rocket-sled.git',
          ]);
          await gitIn(repository, [
            'config',
            'remote.origin.gh-resolved',
            'base',
          ]);
        });

        test(
          'when the app reads the project, '
          'then it names the one gh repo set-default marked.',
          () async {
            final projects = await projectsOn(builder);
            final view = await projects.view(
              (await projects.projectFor(repository))!,
            );

            expect(view.gitHub, 'me/rocket-sled');
          },
        );
      },
    );

    group(
      'Given a project whose origin, the fork me/rocket-sled, is beside gh repo set-default\'s choice acme/rocket-sled, which no remote is,',
      () {
        late String repository;

        setUpAll(() async {
          repository = await gitRepository(name: 'sled-chosen');
          await gitOrigin(repository, 'https://github.com/me/rocket-sled.git');
          await gitIn(repository, [
            'config',
            'remote.origin.gh-resolved',
            'acme/rocket-sled',
          ]);
        });

        test(
          'when the app reads the project, '
          'then it names the one gh repo set-default chose.',
          () async {
            final projects = await projectsOn(builder);
            final view = await projects.view(
              (await projects.projectFor(repository))!,
            );

            expect(view.gitHub, 'acme/rocket-sled');
          },
        );
      },
    );

    group(
      'Given a project made of a folder in no repository, which then became one with its origin on acme/rocket-sled,',
      () {
        late ProjectService projects;
        late int projectId;

        setUpAll(() async {
          final folder = await scratchFolder('sled-later');
          projects = await projectsOn(builder);
          projectId = (await projects.projectFor(folder))!;
          await gitInit(folder);
          await gitOrigin(folder, 'git@github.com:acme/rocket-sled.git');
        });

        test(
          'when the app reads the project, '
          'then it names acme/rocket-sled as its repository on GitHub.',
          () async {
            final view = await projects.view(projectId);

            expect(view.gitHub, 'acme/rocket-sled');
          },
        );
      },
    );

    group(
      'Given a project whose only remote is on GitLab, and one outside git,',
      () {
        late String onGitLab;
        late String outside;

        setUpAll(() async {
          onGitLab = await gitRepository(name: 'sled-gitlab');
          await gitOrigin(onGitLab, 'git@gitlab.com:acme/rocket-sled.git');
          outside = await scratchFolder('sled-plain');
        });

        test(
          'when the app reads them, '
          'then neither names a repository on GitHub.',
          () async {
            final projects = await projectsOn(builder);
            final views = [
              await projects.view((await projects.projectFor(onGitLab))!),
              await projects.view((await projects.projectFor(outside))!),
            ];

            expect([for (final view in views) view.gitHub], [null, null]);
          },
        );
      },
    );

    group(
      'Given a project made of a repository with no remote, whose origin is on acme/rocket-sled since, and the app following the projects,',
      () {
        late ProjectService projects;
        late String repository;
        late int projectId;
        final told = <ProjectEvent>[];

        /// Whether the app was told this project with [gitHub].
        bool toldWith(String gitHub) => told.any(
          (event) => [
            ...?event.projects,
            ?event.project,
          ].any((view) => view.id == projectId && view.gitHub == gitHub),
        );

        setUpAll(() async {
          repository = await gitRepository(name: 'sled-moved');
          projects = await projectsOn(builder);
          // Known by its first commit, so a remote's new name leaves it the same
          // one with no GitHub to ask (S837).
          projectId = (await projects.projectFor(repository))!;
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
          final watch = projects.watch().listen(told.add);
          addTearDown(watch.cancel);
          await until(
            () => toldWith('acme/rocket-sled'),
            what: 'the project told with its first origin',
          );
        });

        test(
          'when its origin moves to acme/rocket-sled-2 and the app is told, '
          'then it names the new one.',
          () async {
            await gitOrigin(
              repository,
              'git@github.com:acme/rocket-sled-2.git',
            );
            await until(
              () => toldWith('acme/rocket-sled-2'),
              what: 'the project told with its new origin',
            );
            final view = await projects.view(projectId);

            expect(view.gitHub, 'acme/rocket-sled-2');
          },
        );
      },
    );

    group(
      'Given a project made of a folder in no repository, which then became one, its adoption by a read held before it is kept,',
      () {
        late ProjectService projects;
        late int projectId;
        late Future<ProjectView> reading;
        final held = Completer<void>();
        final release = Completer<void>();
        var holding = false;

        setUpAll(() async {
          projects = await projectsOn(
            builder,
            now: () => DateTime.utc(2026, 11, 20, 9),
            projectWrite: () async {
              if (!holding) return;
              holding = false;
              held.complete();
              await release.future;
            },
          );
          final folder = await scratchFolder('sled-held');
          projectId = (await projects.projectFor(folder))!;
          await gitInit(folder);
          await gitOrigin(folder, 'git@github.com:acme/rocket-sled.git');
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          holding = true;
          reading = projects.view(projectId);
          await held.future;
        });

        group(
          'when you open its flags at 09:00, and then the adoption is kept,',
          () {
            late ProjectView view;
            late Project kept;

            setUpAll(() async {
              final opening = projects.openFlags(projectId);
              await until(() async {
                final row = await Project.db.findById(
                  builder.build(),
                  projectId,
                );
                return row!.flagsSeenAt != null;
              }, what: 'its flags kept as seen');
              release.complete();
              await opening;
              await reading;
              view = await projects.view(projectId);
              kept = (await Project.db.findById(builder.build(), projectId))!;
            });

            test(
              'then its view names its repository and its flags seen at 09:00.',
              () {
                expect(
                  (view.gitHub, view.flagsSeenAt),
                  ('acme/rocket-sled', DateTime.utc(2026, 11, 20, 9)),
                );
              },
            );

            test('then the project kept on disk has both.', () {
              expect(
                (kept.gitDir != null, kept.flagsSeenAt),
                (true, DateTime.utc(2026, 11, 20, 9)),
              );
            });
          },
        );
      },
    );

    group('Given a project whose flags\' fold was never opened, watched,', () {
      late ProjectService projects;
      late int projectId;
      late List<ProjectEvent> events;
      late DateTime clock;

      setUpAll(() async {
        clock = DateTime.utc(2026, 11, 20, 8);
        projects = await projectsOn(builder, now: () => clock);
        projectId = (await projects.projectFor(await scratchFolder('folded')))!;
        events = <ProjectEvent>[];
        final watching = projects.watch().listen(events.add);
        addTearDown(watching.cancel);
        await until(() => events.isNotEmpty);
      });

      group('when you open it at 09:00,', () {
        late ProjectView view;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 20, 9);
          await projects.openFlags(projectId);
          await until(
            () => events.any((event) => event.project?.id == projectId),
          );
          view = await projects.view(projectId);
        });

        test('then its view counts its flags seen at 09:00.', () {
          expect(view.flagsSeenAt, DateTime.utc(2026, 11, 20, 9));
        });

        test('then the projects\' stream tells it with that time.', () {
          expect(
            [
              for (final event in events)
                if (event.project?.id == projectId)
                  (event.kind, event.project!.flagsSeenAt),
            ],
            [(ProjectEventKind.changed, DateTime.utc(2026, 11, 20, 9))],
          );
        });
      });
    });

    group(
      'Given a note "Flaky CI" in a project on acme/rocket-sled, and GitHub as your gh login,',
      () {
        const noteId = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a61';
        late FakeGitHub fake;
        late ProjectService projects;
        late int projectId;

        setUpAll(() async {
          fake = await FakeGitHub.start(token: 'gho_yours', login: 'you');
          final gh = await FakeGh.make(token: 'gho_yours');
          final repository = await gitRepository(name: 'sled-posted');
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
          projects = await projectsOn(
            builder,
            gitHub: clientOf(fake, gh, now: DateTime.now, log: []),
          );
          projectId = (await projects.projectFor(repository))!;
          await projects.save(
            NoteView(
              id: noteId,
              projectId: projectId,
              title: 'Flaky CI',
              text: 'Seen on Monday',
            ),
          );
        });

        group(
          'when you post it as an issue titled "CI is flaky" with "Seen on Monday, from a note in Ruddr",',
          () {
            late PostedIssue posted;
            late List<NoteView> notes;

            setUpAll(() async {
              posted = await projects.postIssue(
                noteId,
                'CI is flaky',
                'Seen on Monday, from a note in Ruddr',
              );
              notes = await projects.notes(projectId);
            });

            test(
              'then GitHub gets that one new issue in acme/rocket-sled, by your login\'s token.',
              () {
                expect(
                  [
                    for (final request in fake.requests)
                      [
                        request.method,
                        request.path,
                        request.headers['authorization'],
                        jsonDecode(request.body),
                      ],
                  ],
                  [
                    [
                      'POST',
                      '/repos/acme/rocket-sled/issues',
                      'Bearer gho_yours',
                      {
                        'title': 'CI is flaky',
                        'body': 'Seen on Monday, from a note in Ruddr',
                      },
                    ],
                  ],
                );
              },
            );

            test('then the reply names the issue\'s number and its page.', () {
              expect(
                (posted.number, posted.url),
                (1, 'https://github.com/acme/rocket-sled/issues/1'),
              );
            });

            test('then the note is gone from Notes.', () {
              expect(notes, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given a note "Flaky CI" in a project on acme/rocket-sled, and GitHub as your gh login, for a second Post,',
      () {
        const noteId = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a65';
        late FakeGitHub fake;
        late ProjectService projects;

        setUpAll(() async {
          fake = await FakeGitHub.start(token: 'gho_yours', login: 'you');
          final gh = await FakeGh.make(token: 'gho_yours');
          final repository = await gitRepository(name: 'sled-twice');
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
          projects = await projectsOn(
            builder,
            gitHub: clientOf(fake, gh, now: DateTime.now, log: []),
          );
          await projects.save(
            NoteView(
              id: noteId,
              projectId: (await projects.projectFor(repository))!,
              title: 'Flaky CI',
              text: 'Seen on Monday',
            ),
          );
        });

        group('when you post it twice at once,', () {
          late List<PostedIssue> posted;

          setUpAll(() async {
            posted = await Future.wait([
              projects.postIssue(noteId, 'CI is flaky', 'Seen'),
              projects.postIssue(noteId, 'CI is flaky', 'Seen'),
            ]);
          });

          test('then GitHub gets one issue.', () {
            expect(
              [for (final issue in fake.issues) issue.number],
              [1],
            );
          });

          test('then both answers name it.', () {
            expect(
              [for (final issue in posted) (issue.number, issue.url)],
              [
                (1, 'https://github.com/acme/rocket-sled/issues/1'),
                (1, 'https://github.com/acme/rocket-sled/issues/1'),
              ],
            );
          });
        });
      },
    );

    group(
      'Given a note "Flaky CI" in a project with no repository on GitHub, and GitHub as your gh login,',
      () {
        const noteId = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a62';
        late FakeGitHub fake;
        late ProjectService projects;
        late int projectId;

        setUpAll(() async {
          fake = await FakeGitHub.start(token: 'gho_yours', login: 'you');
          final gh = await FakeGh.make(token: 'gho_yours');
          projects = await projectsOn(
            builder,
            gitHub: clientOf(fake, gh, now: DateTime.now, log: []),
          );
          projectId = (await projects.projectFor(
            await scratchFolder('sled-nowhere'),
          ))!;
          await projects.save(
            NoteView(
              id: noteId,
              projectId: projectId,
              title: 'Flaky CI',
              text: 'Seen on Monday',
            ),
          );
        });

        group('when you post it as an issue,', () {
          late Object? failure;
          late List<NoteView> notes;

          setUpAll(() async {
            failure = await failureOf(
              () => projects.postIssue(noteId, 'CI is flaky', 'Seen'),
            );
            notes = await projects.notes(projectId);
          });

          test('then it is refused as invalid, naming the project.', () {
            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'sled-nowhere has no repository on GitHub',
              ),
            );
          });

          test('then GitHub gets nothing.', () {
            expect(fake.requests, isEmpty);
          });

          test('then the note stays in Notes.', () {
            expect([for (final note in notes) note.id], [noteId]);
          });
        });
      },
    );

    group(
      'Given a note "Flaky CI" in a project on acme/rocket-sled, and GitHub refusing its next issue with 422,',
      () {
        const noteId = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a63';
        late FakeGitHub fake;
        late ProjectService projects;
        late int projectId;

        setUpAll(() async {
          fake = await FakeGitHub.start(token: 'gho_yours', login: 'you');
          final gh = await FakeGh.make(token: 'gho_yours');
          fake.answerNext(
            422,
            path: '/repos/acme/rocket-sled/issues',
            body: {'message': 'Issues are disabled for this repo'},
          );
          final repository = await gitRepository(name: 'sled-refused');
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
          projects = await projectsOn(
            builder,
            gitHub: clientOf(fake, gh, now: DateTime.now, log: []),
          );
          projectId = (await projects.projectFor(repository))!;
          await projects.save(
            NoteView(
              id: noteId,
              projectId: projectId,
              title: 'Flaky CI',
              text: 'Seen on Monday',
            ),
          );
        });

        group('when you post it as an issue,', () {
          late Object? failure;
          late List<NoteView> notes;

          setUpAll(() async {
            failure = await failureOf(
              () => projects.postIssue(noteId, 'CI is flaky', 'Seen'),
            );
            notes = await projects.notes(projectId);
          });

          test('then it fails with GitHub\'s reason.', () {
            expect(
              failure,
              agentError(
                AgentErrorKind.failed,
                'GitHub didn\'t take the issue: GitHub answered 422: '
                'Issues are disabled for this repo',
              ),
            );
          });

          test('then it was sent once.', () {
            expect(fake.requests, hasLength(1));
          });

          test('then the note stays in Notes.', () {
            expect([for (final note in notes) note.id], [noteId]);
          });
        });
      },
    );

    group(
      'Given a note "Flaky CI" in a project on acme/rocket-sled, and GitHub as your gh login,',
      () {
        const noteId = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a64';
        late FakeGitHub fake;
        late ProjectService projects;

        setUpAll(() async {
          fake = await FakeGitHub.start(token: 'gho_yours', login: 'you');
          final gh = await FakeGh.make(token: 'gho_yours');
          final repository = await gitRepository(name: 'sled-untitled');
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
          projects = await projectsOn(
            builder,
            gitHub: clientOf(fake, gh, now: DateTime.now, log: []),
          );
          await projects.save(
            NoteView(
              id: noteId,
              projectId: (await projects.projectFor(repository))!,
              title: 'Flaky CI',
              text: 'Seen on Monday',
            ),
          );
        });

        test(
          'when you post it with a blank title, '
          'then it is refused as invalid before GitHub gets anything.',
          () async {
            final failure = await failureOf(
              () => projects.postIssue(noteId, '  ', 'Seen'),
            );

            expect(
              [failure, fake.requests.length],
              [
                agentError(AgentErrorKind.invalid, 'an issue needs its title'),
                0,
              ],
            );
          },
        );
      },
    );
    group(
      'Given a note "Flaky CI" in a project on acme/rocket-sled, not posted yet, and an issue of yours there from November, "CI is flaky" with "Seen",',
      () {
        const url = 'https://github.com/acme/rocket-sled/issues/1';
        late FakeGitHub fake;
        late GitHubClient client;
        late ProjectService projects;
        late int projectId;
        late String noteId;

        /// "CI is flaky" with "Seen", the note's issue, posted by [projects]
        /// under the app's id [sendId], or its failure.
        Future<Object> post(ProjectService projects, {String? sendId}) async {
          try {
            return await projects.postIssue(
              noteId,
              'CI is flaky',
              'Seen',
              sendId: sendId,
            );
          } on AgentException catch (failure) {
            return failure;
          }
        }

        /// The url each of [answers] names its issue by, a failure its words.
        List<String> said(List<Object> answers) => [
          for (final answer in answers)
            switch (answer) {
              PostedIssue(:final url) => url,
              AgentException(:final message) => message,
              _ => '$answer',
            },
        ];

        setUp(() async {
          (github: fake, :client) = await gitHubAs('you');
          fake.putRepoIssue(
            'acme/rocket-sled',
            issueShape(
              repository: 'acme/rocket-sled',
              number: 40,
              title: 'CI is flaky',
              author: 'you',
              at: DateTime.utc(2026, 11, 2),
              body: 'Seen',
            ),
          );
          final repository = await gitRepository(name: 'sled-once');
          await gitOrigin(repository, 'git@github.com:acme/rocket-sled.git');
          projects = await projectsOn(builder, gitHub: client);
          projectId = (await projects.projectFor(repository))!;
          noteId = const Uuid().v4();
          await projects.save(
            NoteView(
              id: noteId,
              projectId: projectId,
              title: 'Flaky CI',
              text: 'Seen on Monday',
            ),
          );
        });

        group(
          'when you post it under one id, and again under it once the server restarted,',
          () {
            late List<Object> answers;

            setUp(() async {
              final first = await post(projects, sendId: 'post-$noteId');
              final restarted = await projectsOn(builder, gitHub: client);
              answers = [
                first,
                await post(restarted, sendId: 'post-$noteId'),
              ];
            });

            test('then GitHub gets one issue.', () {
              expect(fake.issues, hasLength(1));
            });

            test('then both answers name it.', () {
              expect(said(answers), [url, url]);
            });
          },
        );

        group(
          'when GitHub takes its issue but its answer is lost, and you post it again,',
          () {
            late List<Object> answers;
            late List<NoteView> notes;

            setUp(() async {
              fake.loseNextAnswer(
                '/repos/acme/rocket-sled/issues',
                taken: true,
              );
              answers = [await post(projects), await post(projects)];
              notes = await projects.notes(projectId);
            });

            test(
              'then the first says GitHub may have taken it, and the second names its issue.',
              () {
                expect(said(answers), [
                  'GitHub didn\'t answer, so it may have taken the issue. '
                      'Your next Post looks for it first',
                  url,
                ]);
              },
            );

            test('then GitHub has one issue of it.', () {
              expect(fake.issues, hasLength(1));
            });

            test('then the note is gone.', () {
              expect(notes, isEmpty);
            });
          },
        );

        test(
          'when the connection drops before GitHub takes its issue, and you post it again, '
          'then its issue is a new one, never November\'s.',
          () async {
            fake.loseNextAnswer('/repos/acme/rocket-sled/issues', taken: false);
            await post(projects);
            final again = await post(projects);

            expect((said([again]).single, fake.issues.length), (url, 1));
          },
        );

        test(
          'when GitHub refuses its issue under one id, and you post it again under it, '
          'then its issue is made.',
          () async {
            fake.answerNext(
              HttpStatus.gone,
              body: {'message': 'Issues are disabled for this repo'},
              path: '/repos/acme/rocket-sled/issues',
            );
            final answers = [
              await post(projects, sendId: 'refused-$noteId'),
              await post(projects, sendId: 'refused-$noteId'),
            ];

            expect(said(answers), [
              'GitHub didn\'t take the issue: GitHub answered 410: '
                  'Issues are disabled for this repo',
              url,
            ]);
          },
        );
      },
    );
    // Two Posts at once read the database at once.
  }, rollbackDatabase: RollbackDatabase.disabled);
}
