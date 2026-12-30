import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/git_runs.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';

/// A PR's review opens once GitHub says what the PR is (S712): its code is
/// fetched after, and until it's in the review reads as a local one does
/// while it's read. One open already answers before GitHub is asked. What
/// only the fetch finds is said on the review, and once to the agent that
/// opened it; code that never came in is read as the server starts.
void main() {
  withServerpod(
    'A PR\'s review opens before its code',
    (sessionBuilder, _) {
      /// How long an open may take before it's taken as waiting for what is
      /// held: far longer than one that doesn't.
      const answersWithin = Duration(seconds: 30);

      /// PR acme/rocket-sled#7 of two commits, "feat: Tune the brakes" and
      /// "fix: Bleed the brakes", to lib/sled.dart, the server's git [git],
      /// read again every [pullEvery] when given, the lines the server
      /// writes for its agent typed in with [told].
      Future<PullOnGitHub> brakesPull(
        HeldGit git, {
        Duration? pullEvery,
        bool told = false,
      }) => pullOnGitHub(
        sessionBuilder,
        author: 'maker',
        description: null,
        commits: const [
          (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          (message: 'fix: Bleed the brakes', lines: {4: 'bled 4'}),
        ],
        pullEvery: pullEvery,
        git: git,
        typesNotes: told,
        wakes: told,
      );

      /// Waits until git's fetch of the PR's code is held.
      Future<void> fetchHeld(HeldGit git) =>
          until(() => git.held, what: 'git\'s fetch of the PR\'s code held');

      /// The commits' subjects and the files' paths of [view].
      List<List<String>> codeOf(ReviewView view) => [
        [for (final commit in view.commits) commit.subject],
        [for (final file in view.files) file.path],
      ];

      /// The server's refusal of [call].
      Future<AgentException> refusalOf(Future<Object?> call) async {
        try {
          await call;
        } on AgentException catch (refusal) {
          return refusal;
        }
        throw StateError('the server refused nothing');
      }

      /// Pushes a commit that shares none with main as [pull]'s head, "feat:
      /// Start the sled over".
      Future<void> startOver(PullOnGitHub pull) async {
        final apart = await gitIn(pull.checkout, [
          'commit-tree',
          '${pull.head}^{tree}',
          '-m',
          'feat: Start the sled over',
        ], at: '2026-11-29T12:00:00Z');
        await pushTo(pull.checkout, pull.bare, apart, 'refs/pull/7/head');
      }

      /// Waits until git was asked for the PR's code [times] more times.
      Future<void> fetchedAgain(HeldGit git, int times) async {
        Future<int> fetches() async => (await git.calls())
            .where((call) => call.endsWith(PullOnGitHub.fetch))
            .length;
        final before = await fetches();
        await until(
          () async => await fetches() >= before + times,
          what: 'git asked for the PR\'s code $times times',
        );
      }

      /// What the server typed into [pull]'s agent of a review it can't read,
      /// a line each.
      List<String> toldUnread(PullOnGitHub pull) => [
        for (final text in pull.world.typedInto(pull.first.agent.id))
          for (final line in text.split('\n'))
            if (line.contains('can\'t be read')) line,
      ];

      /// How many times gh read [pull]'s PR and was answered.
      int readsOf(PullOnGitHub pull) => pull.github.answered
          .where((answer) => answer.path == '${PullOnGitHub.api}/pulls/7')
          .length;

      group(
        'Given PR acme/rocket-sled#7, "Tune the sled\'s brakes", of the commits "feat: Tune the brakes" and "fix: Bleed the brakes" to lib/sled.dart, '
        'and git\'s fetch of its code held,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;

          setUpAll(() async {
            git = await HeldGit.make();
            pull = await brakesPull(git);
            await git.holdLast(PullOnGitHub.fetch);
          });

          group('when its agent runs `ruddr review open` with its URL,', () {
            late String line;
            late ChatReview? card;
            late ReviewView view;

            setUpAll(() async {
              line = await pull.world.reviews
                  .openFor(pull.first.token, PullOnGitHub.url)
                  .timeout(answersWithin);
              await fetchHeld(git);
              final page = (await pull.world.pageRowsOf(pull.first)).single;
              final held = await pull.world.pages
                  .standing(page.id!)
                  .timeout(answersWithin);
              card = held!.review;
              await git.release();
              view = (await pull.world.reviewViewing(page.id!)).first.view!;
            });

            test(
              'then it prints pr-rocket-sled-7\'s line while git\'s fetch still waits.',
              () {
                expect(line, 'pr-rocket-sled-7 · review');
              },
            );

            test(
              'then its card in the chat says its title, its head and its two commits while git\'s fetch still waits.',
              () {
                expect(
                  (card?.title, card?.head, card?.commits),
                  ('Tune the sled\'s brakes', pull.head, 2),
                );
              },
            );

            test(
              'then the review, read once git answers, holds both commits and lib/sled.dart.',
              () {
                expect(codeOf(view), [
                  ['feat: Tune the brakes', 'fix: Bleed the brakes'],
                  ['lib/sled.dart'],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given PR acme/rocket-sled#7, and GitHub holding its answers of it until both of two opens asked,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await brakesPull(await HeldGit.make());
          });

          group(
            'when its agent runs `ruddr review open` with its URL twice at once,',
            () {
              late List<String> lines;
              late List<Page> pages;

              setUpAll(() async {
                final both = Completer<void>();
                pull.github.holdsAnswers = both.future;
                final opens = [
                  for (var open = 0; open < 2; open++)
                    pull.world.reviews.openFor(
                      pull.first.token,
                      PullOnGitHub.url,
                    ),
                ];
                await until(
                  () =>
                      pull.github
                          .requestsOf('${PullOnGitHub.api}/pulls/7')
                          .length ==
                      2,
                  what: 'both opens to ask GitHub',
                );
                both.complete();
                lines = await Future.wait(opens);
                pages = await pull.world.pageRowsOf(pull.first);
              });

              test('then each prints pr-rocket-sled-7\'s line.', () {
                expect(lines, [
                  'pr-rocket-sled-7 · review',
                  'pr-rocket-sled-7 · review',
                ]);
              });

              test('then its chat holds one review.', () {
                expect(
                  [for (final page in pages) page.topic],
                  ['pr-rocket-sled-7'],
                );
              });
            },
          );
        },
      );

      group(
        'Given PR acme/rocket-sled#7\'s review, opened by its agent, and git\'s fetch of its code held,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;

          setUp(() async {
            git = await HeldGit.make();
            pull = await brakesPull(git);
            await git.holdLast(PullOnGitHub.fetch);
            await pull.open();
            await fetchHeld(git);
          });

          test(
            'when its agent runs `ruddr review open` with its URL again, '
            'then it prints pr-rocket-sled-7\'s line while git\'s fetch still waits.',
            () async {
              final line = await pull.world.reviews
                  .openFor(pull.first.token, PullOnGitHub.url)
                  .timeout(answersWithin);
              await git.release();

              expect(line, 'pr-rocket-sled-7 · review');
            },
          );

          test(
            'when its agent notes lib/sled.dart:2 with `ruddr note open`, and git answers, '
            'then the note stands on that line, "brakes 2", at the PR\'s head.',
            () async {
              final noting = pull.world.pages.openNote(
                pull.first.token,
                PullOnGitHub.topic,
                on: 'lib/sled.dart:2',
                markdown: 'Softer still?',
              );
              await git.release();
              await noting;
              final note = pull.world
                  .pageThreadOf(pull.first, PullOnGitHub.topic)
                  .singleWhere((entry) => entry['kind'] == 'agentNote');

              expect(
                [note['path'], note['element'], note['address']],
                ['lib/sled.dart:2', 'brakes 2', pull.head],
              );
            },
          );

          group(
            'when "feat: Wax the runners" is pushed to the PR, and git answers,',
            () {
              late String waxed;
              late ChatReview card;
              late List<Map<String, Object?>> thread;

              setUp(() async {
                waxed = await commitChanges(
                  pull.checkout,
                  'feat: Wax the runners',
                  branch: 'brakes',
                  at: '2026-11-29T12:00:00Z',
                  files: {
                    'lib/sled.dart': numberedLines(5, replaced: {5: 'wax 5'}),
                  },
                );
                await pushTo(
                  pull.checkout,
                  pull.bare,
                  waxed,
                  'refs/pull/7/head',
                );
                await git.release();
                await pull.world.reviewViewing(pull.pageId);
                card = (await pull.world.pages.standing(pull.pageId))!.review!;
                thread = pull.world.pageThreadOf(
                  pull.first,
                  PullOnGitHub.topic,
                );
              });

              test(
                'then its card says that commit as its head, and three commits.',
                () {
                  expect((card.head, card.commits), (waxed, 3));
                },
              );

              test(
                'then its chat holds no commit\'s line, as none came since the review was read.',
                () {
                  expect(
                    [
                      for (final entry in thread)
                        if (entry['kind'] == 'commit') entry,
                    ],
                    isEmpty,
                  );
                },
              );
            },
          );

          group('when the app follows its project\'s Work, and git answers,', () {
            late Map<String, WorkRow> before;
            late WorkRow row;

            setUp(() async {
              final work = await followingWork(
                pull.world.reviews.work(pull.world.projectOf(pull.first)),
              );
              before = rowsHeld(work);
              await git.release();
              await until(
                () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
                what: 'the review\'s row in Work',
              );
              row = rowsHeld(work)['pr:${pull.pageId}']!;
            });

            test(
              'then Work was read whole, with no row of the review, while git\'s fetch still waited.',
              () {
                expect(before.keys, isNot(contains('pr:${pull.pageId}')));
              },
            );

            test(
              'then the review\'s row comes with its code, counting its file.',
              () {
                expect((row.title, row.files), ('Tune the sled\'s brakes', 1));
              },
            );
          });
        },
      );

      group(
        'Given PR acme/rocket-sled#7\'s review, opened by its agent and read, and GitHub holding each of its answers since,',
        () {
          late PullOnGitHub pull;
          late Completer<void> answers;

          setUp(() async {
            pull = await brakesPull(await HeldGit.make());
            await pull.open();
            await pull.readByDevice();
            answers = Completer<void>();
            addTearDown(() {
              if (!answers.isCompleted) answers.complete();
            });
          });

          test(
            'when its agent runs `ruddr review open` with its URL again, '
            'then it prints pr-rocket-sled-7\'s line, no answer of GitHub\'s given.',
            () async {
              pull.github.holdsAnswers = answers.future;

              final line = await pull.world.reviews
                  .openFor(pull.first.token, PullOnGitHub.url)
                  .timeout(answersWithin);
              answers.complete();

              expect(line, 'pr-rocket-sled-7 · review');
            },
          );

          test(
            'when its agent drops it with `ruddr page drop`, then opens it again with its URL, '
            'then it prints pr-rocket-sled-7\'s line, brought back, no answer of GitHub\'s given.',
            () async {
              pull.github.holdsAnswers = answers.future;
              await pull.world.pages.drop(
                pull.first.token,
                topic: PullOnGitHub.topic,
              );

              final line = await pull.world.reviews
                  .openFor(pull.first.token, PullOnGitHub.url)
                  .timeout(answersWithin);
              answers.complete();

              expect(line, 'pr-rocket-sled-7 · review · back');
            },
          );
        },
      );

      group('Given a repository whose PR #8 isn\'t there,', () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull(await HeldGit.make());
        });

        group('when its agent runs `ruddr review open` with #8\'s URL,', () {
          late AgentException refusal;
          late List<Page> pages;

          setUpAll(() async {
            refusal = await refusalOf(
              pull.world.reviews.openFor(
                pull.first.token,
                'https://github.com/acme/rocket-sled/pull/8',
              ),
            );
            pages = await pull.world.pageRowsOf(pull.first);
          });

          test('then it\'s refused, in GitHub\'s words.', () {
            expect(
              (refusal.kind, refusal.message),
              (
                AgentErrorKind.invalid,
                'GitHub can\'t read https://github.com/acme/rocket-sled/pull/8: '
                    'GitHub answered 404: Not Found',
              ),
            );
          });

          test('then its chat holds no review.', () {
            expect(pages, isEmpty);
          });
        });
      });

      test(
        'Given PR acme/rocket-sled#7, which GitHub answers 503 for now, '
        'when its agent runs `ruddr review open` with its URL, '
        'then it\'s refused, as what another go may change.',
        () async {
          final pull = await brakesPull(await HeldGit.make());
          pull.github.answerNext(503, path: '${PullOnGitHub.api}/pulls/7');

          final refusal = await refusalOf(
            pull.world.reviews.openFor(pull.first.token, PullOnGitHub.url),
          );

          expect(refusal.kind, AgentErrorKind.unavailable);
        },
      );

      group(
        'Given PR acme/rocket-sled#7, whose head shares no commit with main, read again every 50 ms,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await brakesPull(
              await HeldGit.make(),
              pullEvery: const Duration(milliseconds: 50),
              told: true,
            );
            await startOver(pull);
          });

          group(
            'when its agent runs `ruddr review open` with its URL, the app opens the review, and gh reads the PR five times since,',
            () {
              late String line;
              late AgentException shown;
              late List<String> told;

              setUpAll(() async {
                line = await pull.world.reviews.openFor(
                  pull.first.token,
                  PullOnGitHub.url,
                );
                final page = (await pull.world.pageRowsOf(pull.first)).single;
                shown = await refusalOf(
                  pull.world.reviews.get(page.id!).first,
                );
                await pull.world.nextWatch(pull.first);
                final before = readsOf(pull);
                await until(
                  () => readsOf(pull) > before + 5,
                  what: 'gh to read the PR five times',
                );
                told = toldUnread(pull);
              });

              test('then it prints pr-rocket-sled-7\'s line.', () {
                expect(line, 'pr-rocket-sled-7 · review');
              });

              test(
                'then the review says it shares no commit with main, which no other read can change.',
                () {
                  expect(
                    (shown.kind, shown.message),
                    (
                      AgentErrorKind.invalid,
                      '${PullOnGitHub.url} shares no commit with main',
                    ),
                  );
                },
              );

              test('then its agent is told so, once.', () {
                expect(told, [
                  'review pr-rocket-sled-7 can\'t be read: '
                      '${PullOnGitHub.url} shares no commit with main',
                ]);
              });
            },
          );
        },
      );

      group(
        'Given PR acme/rocket-sled#7\'s review, whose head shares no commit with main, as its agent was told,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;

          setUpAll(() async {
            git = await HeldGit.make();
            pull = await brakesPull(
              git,
              pullEvery: const Duration(milliseconds: 50),
              told: true,
            );
            await startOver(pull);
            await pull.open();
            await pull.world.nextWatch(pull.first);
          });

          group(
            'when the server starts again, tries to read it five times, and then can\'t fetch its code,',
            () {
              late List<String> told;

              setUpAll(() async {
                final before = toldUnread(pull).length;
                await pull.world.restart();
                await fetchedAgain(git, 5);
                await git.fail(PullOnGitHub.fetch);
                await until(
                  () => toldUnread(pull).length > before,
                  what: 'its agent told',
                );
                told = toldUnread(pull).sublist(before);
              });

              test(
                'then its agent is told that git can\'t fetch it, and nothing of its commits again.',
                () {
                  expect(told, [
                    'review pr-rocket-sled-7 can\'t be read: '
                        '${PullOnGitHub.url} can\'t be fetched: git fetch: '
                        'fatal: no such path ${PullOnGitHub.fetch}',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given PR acme/rocket-sled#7, and git out of GitHub\'s reach, which it says in new words at each fetch,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;

          setUpAll(() async {
            git = await HeldGit.make();
            pull = await brakesPull(
              git,
              pullEvery: const Duration(milliseconds: 50),
              told: true,
            );
            await git.failToConnect(PullOnGitHub.fetch);
          });

          group(
            'when its agent runs `ruddr review open` with its URL, and six fetches of its code fail since,',
            () {
              late List<String> told;

              setUpAll(() async {
                await pull.world.reviews.openFor(
                  pull.first.token,
                  PullOnGitHub.url,
                );
                await pull.world.nextWatch(pull.first);
                await fetchedAgain(git, 6);
                told = toldUnread(pull);
              });

              test('then its agent is told once that git can\'t fetch it.', () {
                expect(
                  [for (final line in told) line.split(' after ').first],
                  [
                    'review pr-rocket-sled-7 can\'t be read: '
                        '${PullOnGitHub.url} can\'t be fetched: git fetch: '
                        'fatal: Failed to connect to github.com port 443',
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given PR acme/rocket-sled#7\'s review, opened by its agent as git could fetch none of its code,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;
          late AgentException shown;

          setUp(() async {
            git = await HeldGit.make();
            pull = await brakesPull(git);
            await git.fail(PullOnGitHub.fetch);
            await pull.open();
            shown = await refusalOf(
              pull.world.reviews.get(pull.pageId).first,
            );
          });

          test(
            'when the app opens it, '
            'then it says why, in git\'s words, as what another read may change.',
            () {
              expect(
                (shown.kind, shown.message),
                (
                  AgentErrorKind.unavailable,
                  '${PullOnGitHub.url} can\'t be fetched: git fetch: '
                      'fatal: no such path ${PullOnGitHub.fetch}',
                ),
              );
            },
          );

          test(
            'when git can fetch it again, and the app opens it again, '
            'then it holds both commits and lib/sled.dart.',
            () async {
              await git.fail('');

              final view = (await pull.world.reviewViewing(
                pull.pageId,
              )).first.view!;

              expect(codeOf(view), [
                ['feat: Tune the brakes', 'fix: Bleed the brakes'],
                ['lib/sled.dart'],
              ]);
            },
          );

          test(
            'when git can fetch it again, and the app opens it again, nobody having given its repository\'s password since, '
            'then git asks for it once more, and it holds both commits (S895).',
            () async {
              await git.fail('');
              final host = UnansweredRemotes.hostOf(pull.bare);
              UnansweredRemotes.here.add(host);
              addTearDown(UnansweredRemotes.here.askAgain);

              final view = (await pull.world.reviewViewing(
                pull.pageId,
              )).first.view!;

              expect(codeOf(view).first, [
                'feat: Tune the brakes',
                'fix: Bleed the brakes',
              ]);
            },
          );

          test(
            'when git can fetch it again, and the server starts again, '
            'then the server reads it, its row in Work counting its file.',
            () async {
              await git.fail('');
              await pull.world.restart();
              final work = await followingWork(
                pull.world.reviews.work(pull.world.projectOf(pull.first)),
              );
              await until(
                () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
                what: 'the review\'s row in Work',
              );

              expect(rowsHeld(work)['pr:${pull.pageId}']!.files, 1);
            },
          );

          test(
            'when the PR merges on GitHub, and the server starts again, '
            'then the review closes with its PR, merged.',
            () async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              await pull.world.restart();
              List<Object?> closes() => [
                for (final entry in pull.world.pageThreadOf(
                  pull.first,
                  PullOnGitHub.topic,
                ))
                  if (entry['kind'] == 'close') entry['text'],
              ];
              await until(
                () => closes().isNotEmpty,
                what: 'the review to close with its PR',
              );

              expect(closes(), ['merged']);
            },
          );
        },
      );

      group(
        'Given the project whose repository is GitHub\'s acme/rocket-sled, its PR #7 with no review, and git\'s fetch of its code held,',
        () {
          late PullOnGitHub pull;
          late HeldGit git;
          late int projectId;

          setUpAll(() async {
            git = await HeldGit.make();
            pull = await brakesPull(git);
            await gitIn(pull.checkout, [
              'remote',
              'add',
              'origin',
              'https://github.com/${PullOnGitHub.repository}.git',
            ]);
            projectId = pull.world.projectOf(
              await pull.world.coordinatorInRepository(pull.checkout),
            );
            await git.holdLast(PullOnGitHub.fetch);
          });

          group('when you click #7\'s row,', () {
            late Page page;
            late ReviewView view;

            setUpAll(() async {
              page = await pull.world.reviews
                  .openPull(projectId, PullOnGitHub.number)
                  .timeout(answersWithin);
              await fetchHeld(git);
              await git.release();
              view = (await pull.world.reviewViewing(page.id!)).first.view!;
            });

            test(
              'then its review opens, held by no chat, while git\'s fetch still waits.',
              () {
                expect(
                  (page.topic, page.title, page.chatId),
                  ('pr-rocket-sled-7', 'Tune the sled\'s brakes', 0),
                );
              },
            );

            test(
              'then the review, read once git answers, holds both commits and lib/sled.dart.',
              () {
                expect(codeOf(view), [
                  ['feat: Tune the brakes', 'fix: Bleed the brakes'],
                  ['lib/sled.dart'],
                ]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
