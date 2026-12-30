import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/landed_units.dart';
import 'support/pull_on_github.dart';
import '../support/sessions.dart';

/// A PR's own parts of its review (S258; review.md, Round 4: "A PR only
/// adds its own parts: Conversation, GitHub's threads and Post review"):
/// its Conversation and GitHub's threads read through gh's conditional
/// reads, your drafts for GitHub kept in its page's thread until Post
/// review, and Post review, which reads its sheet again and sends it in
/// order, as github.md's What Post sends says, to a fake GitHub alone.
void main() {
  withServerpod('A PR\'s own parts of its review', (sessionBuilder, endpoints) {
    const api = PullOnGitHub.api;
    const repository = PullOnGitHub.repository;
    final at = DateTime.utc(2026, 11, 29, 12);

    /// The kinds of [talk] and who said each, in order.
    List<(ReviewTalkKind, String?)> spokenIn(List<ReviewTalk> talk) => [
      for (final item in talk) (item.kind, item.who),
    ];

    /// The `posted` entries of [pull]'s review's thread, as a device reads
    /// them: each one's note, the draft that went, and the comment GitHub
    /// made of it, by its id.
    Future<List<(String?, String?, int?)>> postedIn(PullOnGitHub pull) async =>
        [
          for (final entry in (await pull.world.pageViewing(
            pull.pageId,
          )).first.thread!)
            if (entry.kind == PageEntryKind.posted)
              (entry.note, entry.sent, entry.github),
        ];

    /// Your note on [lines] of [pull]'s review at its head, its draft for
    /// GitHub [text]: its id.
    Future<String> draftOnLines(
      PullOnGitHub pull,
      String lines,
      String text,
    ) async {
      final note = await pull.world.pages.note(
        pull.pageId,
        version: 0,
        path: lines,
        element: '',
        address: pull.head,
        text: 'This?',
      );
      await pull.world.reviews.editDraft(pull.pageId, note.id!, text);
      return note.id!;
    }

    /// Your note in GitHub's [thread] of [pull]'s review, its draft for
    /// GitHub [text].
    Future<void> draftInThread(
      PullOnGitHub pull,
      int thread,
      String text,
    ) async {
      final note = await pull.world.reviews.noteOnGitHub(
        pull.pageId,
        thread,
        'What do we say?',
        draft: false,
      );
      await pull.world.reviews.editDraft(pull.pageId, note.id!, text);
    }

    /// The GitHub parts [events] last told.
    ReviewGitHub lastToldIn(List<ReviewEvent> events) => events
        .lastWhere((event) => event.kind == ReviewEventKind.github)
        .github!;

    group(
      'Given PR acme/rocket-sled#7 by sled-maker, "Softer brakes for the hill.", whose commits "feat: Tune the brakes" and "feat: Add grip" were pushed, then octo commented "Looks solid.", rider asked for changes with "Why 2?" on lib/sled.dart:2, which sled-maker answered "For the hill.", sled-maker force pushed, and rider\'s thread on lib/sled.dart:4 went outdated, the first thread resolved on GitHub,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
              (message: 'feat: Add grip', lines: {4: 'grip 4'}),
            ],
          );
          final [tune, grip] = pull.commits;
          pull.github
            ..putList('$api/issues/7/timeline', [
              committedEvent(
                tune,
                author: 'Sled Maker',
                at: DateTime.utc(2026, 11, 29, 9),
                message: 'feat: Tune the brakes',
              ),
              committedEvent(
                grip,
                author: 'Sled Maker',
                at: DateTime.utc(2026, 11, 29, 10),
                message: 'feat: Add grip',
              ),
              commentedEvent(
                id: 31,
                who: 'octo',
                at: DateTime.utc(2026, 11, 29, 10, 30),
                body: 'Looks solid.',
                repository: repository,
                number: 7,
              ),
              reviewedEvent(
                id: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                state: 'changes_requested',
                body: 'A question first.',
                commit: grip,
                repository: repository,
                number: 7,
              ),
              forcePushedEvent(
                sha: grip,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11, 30),
              ),
            ], modified: at)
            ..putList('$api/pulls/7/comments', [
              reviewCommentShape(
                id: 101,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 2?',
                path: 'lib/sled.dart',
                line: 2,
                commit: grip,
                repository: repository,
                number: 7,
              ),
              reviewCommentShape(
                id: 102,
                review: 42,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11, 15),
                body: 'For the hill.',
                path: 'lib/sled.dart',
                line: 2,
                commit: grip,
                inReplyTo: 101,
                repository: repository,
                number: 7,
              ),
              reviewCommentShape(
                id: 103,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'And 4?',
                path: 'lib/sled.dart',
                line: 4,
                commit: tune,
                outdated: true,
                repository: repository,
                number: 7,
              ),
            ], modified: at)
            ..resolvedThreads['$repository#7'] = {101: true, 103: false};
          await pull.open();
        });

        group('when the app reads its review,', () {
          late ReviewGitHub told;

          setUpAll(() async {
            told = lastToldIn(await pull.readByDevice());
          });

          test(
            'then it\'s told its Conversation in GitHub\'s order: the description, the push of both commits, the comment, the review naming its thread, then the force push.',
            () {
              expect(spokenIn(told.talk), [
                (ReviewTalkKind.description, 'sled-maker'),
                (ReviewTalkKind.push, 'Sled Maker'),
                (ReviewTalkKind.comment, 'octo'),
                (ReviewTalkKind.review, 'rider'),
                (ReviewTalkKind.forcePush, 'sled-maker'),
              ]);
              expect(
                [
                  for (final item in told.talk)
                    [item.body, item.state, item.commits, item.threads],
                ],
                [
                  ['Softer brakes for the hill.', null, null, null],
                  [null, null, pull.commits, null],
                  ['Looks solid.', null, null, null],
                  [
                    'A question first.',
                    ReviewTalkState.changesRequested,
                    null,
                    [101, 103],
                  ],
                  [
                    null,
                    null,
                    [pull.head],
                    null,
                  ],
                ],
              );
            },
          );

          test(
            'then it\'s told GitHub\'s thread on lib/sled.dart:2, with its reply, resolved on GitHub.',
            () {
              final thread = told.threads.singleWhere((each) => each.id == 101);
              expect(
                [
                  thread.path,
                  thread.line,
                  thread.outdated,
                  thread.resolved,
                  [
                    for (final comment in thread.comments)
                      (comment.who, comment.body),
                  ],
                ],
                [
                  'lib/sled.dart',
                  2,
                  false,
                  true,
                  [('rider', 'Why 2?'), ('sled-maker', 'For the hill.')],
                ],
              );
            },
          );

          test(
            'then it\'s told rider\'s thread of lib/sled.dart:4 outdated, on line 4 where it was written, and open on GitHub.',
            () {
              final thread = told.threads.singleWhere((each) => each.id == 103);
              expect(
                (
                  thread.line,
                  thread.originalLine,
                  thread.commit,
                  thread.outdated,
                  thread.resolved,
                ),
                (null, 4, pull.commits.first, true, false),
              );
            },
          );
        });
      },
    );

    group(
      'Given PR acme/rocket-sled#7 by sled-maker, where rider reviewed at 11:00 with "Why 2?" on lib/sled.dart:2 and "And 4?" on lib/sled.dart:4, since outdated, '
      'and sled-maker answered "For the hill." at 11:15 and "Gone now." at 11:16, each by itself, '
      'and rider approved at 11:30 with "Good to go.", answering "Fine then." on lib/sled.dart:2,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (
                message: 'feat: Tune the brakes',
                lines: {2: 'brakes 2', 4: 'grip 4'},
              ),
            ],
          );
          Map<String, Object?> review(
            int id, {
            required String who,
            required DateTime at,
            required String state,
            required String body,
          }) => reviewedEvent(
            id: id,
            who: who,
            at: at,
            state: state,
            body: body,
            commit: pull.head,
            repository: repository,
            number: 7,
          );
          Map<String, Object?> comment(
            int id, {
            required int review,
            required String who,
            required DateTime at,
            required String body,
            required int line,
            bool outdated = false,
            int? answers,
          }) => reviewCommentShape(
            id: id,
            review: review,
            who: who,
            at: at,
            body: body,
            path: 'lib/sled.dart',
            line: line,
            commit: pull.head,
            outdated: outdated,
            inReplyTo: answers,
            repository: repository,
            number: 7,
          );
          pull.github
            ..putList('$api/issues/7/timeline', [
              review(
                41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                state: 'commented',
                body: '',
              ),
              review(
                42,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11, 15),
                state: 'commented',
                body: '',
              ),
              review(
                43,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11, 16),
                state: 'commented',
                body: '',
              ),
              review(
                44,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11, 30),
                state: 'approved',
                body: 'Good to go.',
              ),
            ], modified: at)
            ..putList('$api/pulls/7/comments', [
              comment(
                101,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 2?',
                line: 2,
              ),
              comment(
                102,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'And 4?',
                line: 4,
                outdated: true,
              ),
              comment(
                103,
                review: 42,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11, 15),
                body: 'For the hill.',
                line: 2,
                answers: 101,
              ),
              comment(
                104,
                review: 43,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11, 16),
                body: 'Gone now.',
                line: 4,
                outdated: true,
                answers: 102,
              ),
              comment(
                105,
                review: 44,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11, 30),
                body: 'Fine then.',
                line: 2,
                answers: 101,
              ),
            ], modified: at)
            ..resolvedThreads['$repository#7'] = {101: false, 102: false};
          await pull.open();
        });

        group('when the app reads its review,', () {
          late List<ReviewTalk> reviews;
          late List<ReviewGitHubThread> threads;

          setUpAll(() async {
            final told = lastToldIn(await pull.readByDevice());
            reviews = [
              for (final item in told.talk)
                if (item.kind == ReviewTalkKind.review) item,
            ];
            threads = told.threads;
          });

          test(
            'then rider\'s first review holds both its comments, each the first of its thread (A749).',
            () {
              expect(
                [reviews.first.threads, reviews.first.comments],
                [
                  [101, 102],
                  [101, 102],
                ],
              );
            },
          );

          test(
            'then each of sled-maker\'s answers is a review of its own, with no words, holding that answer in rider\'s thread (A749).',
            () {
              expect(
                [
                  for (final review in reviews)
                    if (review.who == 'sled-maker')
                      [
                        review.body,
                        review.state,
                        review.threads,
                        review.comments,
                      ],
                ],
                [
                  [
                    null,
                    ReviewTalkState.commented,
                    [101],
                    [103],
                  ],
                  [
                    null,
                    ReviewTalkState.commented,
                    [102],
                    [104],
                  ],
                ],
              );
            },
          );

          test(
            'then rider\'s approval holds its words and its answer in the thread it began (A749).',
            () {
              final approval = reviews.last;
              expect(
                [
                  approval.body,
                  approval.state,
                  approval.threads,
                  approval.comments,
                ],
                [
                  'Good to go.',
                  ReviewTalkState.approved,
                  [101],
                  [105],
                ],
              );
            },
          );

          test(
            'then rider\'s thread on lib/sled.dart:2 has the three comments those reviews hold, oldest first (A749).',
            () {
              final thread = threads.singleWhere((each) => each.id == 101);
              expect(
                [
                  for (final comment in thread.comments)
                    (comment.id, comment.who, comment.body),
                ],
                [
                  (101, 'rider', 'Why 2?'),
                  (103, 'sled-maker', 'For the hill.'),
                  (105, 'rider', 'Fine then.'),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given PR acme/rocket-sled#7 by sled-maker, whose commit "feat: Tune the brakes" was pushed, '
      'and sled-maker force pushed at 10:00 over "feat: Tune the brakes too hard", by Sled Maker at 09:10, and "fix: Ease off the brakes", by You at 09:20, which S80, "Ease off the brakes", built by server-implementer in the team of the coordinator in chat 12, landed in round 2, '
      'and sled-maker force pushed again at 11:00 over a head GitHub no longer holds, '
      'and your git email is you@example.com, the one "fix: Ease off the brakes" names,',
      () {
        const tooHard = '1111111111111111111111111111111111111111';
        const easeOff = '2222222222222222222222222222222222222222';
        const between = '3333333333333333333333333333333333333333';
        const gone = '4444444444444444444444444444444444444444';
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
            email: 'you@example.com',
            teamUnits: LandedUnits({
              easeOff: [
                landedUnit(
                  'S80',
                  title: 'Ease off the brakes',
                  member: 'server-implementer',
                  round: 2,
                  coordinatorChatId: 12,
                ),
              ],
            }),
          );
          pull.github
            ..putList('$api/issues/7/timeline', [
              committedEvent(
                pull.head,
                author: 'Sled Maker',
                at: DateTime.utc(2026, 11, 29, 9),
                message: 'feat: Tune the brakes',
              ),
              forcePushedEvent(
                sha: between,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 10),
                nodeId: 'HRFPE_first',
              ),
              forcePushedEvent(
                sha: pull.head,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11),
                nodeId: 'HRFPE_second',
              ),
            ], modified: at)
            ..putCompare(
              '$api/compare/$between...$easeOff',
              compareShape(
                base: between,
                head: easeOff,
                behind: 1,
                commits: [
                  pullCommitShape(
                    tooHard,
                    parent: pull.main,
                    message: 'feat: Tune the brakes too hard\n\nAll the way.',
                    author: 'Sled Maker',
                    at: DateTime.utc(2026, 11, 29, 9, 10),
                  ),
                  pullCommitShape(
                    easeOff,
                    parent: tooHard,
                    message: 'fix: Ease off the brakes',
                    author: 'You',
                    email: 'you@example.com',
                    at: DateTime.utc(2026, 11, 29, 9, 20),
                  ),
                ],
              ),
              modified: at,
            )
            ..forcePushes['HRFPE_first'] = (before: easeOff, after: between)
            ..forcePushes['HRFPE_second'] = (before: gone, after: pull.head);
          await pull.open();
        });

        group('when the app reads its review,', () {
          late List<ReviewTalk> forcePushes;

          setUpAll(() async {
            forcePushes = [
              for (final item in lastToldIn(await pull.readByDevice()).talk)
                if (item.kind == ReviewTalkKind.forcePush) item,
            ];
          });

          test(
            'then its first force push names the two commits it replaced, oldest first, each with its subject, its author and when they wrote it (S374).',
            () {
              expect(
                [
                  for (final commit in forcePushes.first.replaced!)
                    [commit.sha, commit.subject, commit.author, commit.at],
                ],
                [
                  [
                    tooHard,
                    'feat: Tune the brakes too hard',
                    'Sled Maker',
                    DateTime.utc(2026, 11, 29, 9, 10),
                  ],
                  [
                    easeOff,
                    'fix: Ease off the brakes',
                    'You',
                    DateTime.utc(2026, 11, 29, 9, 20),
                  ],
                ],
              );
            },
          );

          test(
            'then its second replaced commit names S80, "Ease off the brakes", server-implementer\'s, in round 2, landed by you, and its first none.',
            () {
              expect(
                [
                  for (final commit in forcePushes.first.replaced!)
                    [
                      for (final unit
                          in commit.landed ?? const <ReviewLanded>[])
                        [
                          unit.unit,
                          unit.title,
                          unit.member,
                          unit.round,
                          unit.byYou,
                        ],
                    ],
                ],
                [
                  <Object?>[],
                  [
                    [
                      'S80',
                      'Ease off the brakes',
                      'server-implementer',
                      2,
                      true,
                    ],
                  ],
                ],
              );
            },
          );

          test(
            'then its second replaced commit\'s S80 names its team by the coordinator\'s chat, 12 (L364).',
            () {
              expect(
                [
                  for (final unit
                      in forcePushes.first.replaced![1].landed ??
                          const <ReviewLanded>[])
                    unit.coordinatorChatId,
                ],
                [12],
              );
            },
          );

          test(
            'then its second force push names none it replaced, its old head gone from GitHub.',
            () {
              expect(
                [
                  for (final item in forcePushes)
                    [item.at, item.replaced == null],
                ],
                [
                  [DateTime.utc(2026, 11, 29, 10), false],
                  [DateTime.utc(2026, 11, 29, 11), true],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given PR acme/rocket-sled#7 by sled-maker, whose commit "feat: Tune the brakes" was pushed, '
      'and sled-maker force pushed at 10:00 by an event GitHub\'s GraphQL can\'t resolve, '
      'and again at 11:00 over 101 commits, "Brake 1" to "Brake 101", by Sled Maker, more than a page of GitHub\'s compare holds,',
      () {
        final brakes = [for (var n = 1; n <= 101; n++) '$n'.padLeft(40, 'c')];
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github
            ..putList('$api/issues/7/timeline', [
              forcePushedEvent(
                sha: '5555555555555555555555555555555555555555',
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 10),
                nodeId: 'HRFPE_unresolved',
              ),
              forcePushedEvent(
                sha: pull.head,
                who: 'sled-maker',
                at: DateTime.utc(2026, 11, 29, 11),
                nodeId: 'HRFPE_resolved',
              ),
            ], modified: at)
            ..putCompare(
              '$api/compare/${pull.head}...${brakes.last}',
              compareShape(
                base: pull.head,
                head: brakes.last,
                behind: 1,
                commits: [
                  for (final (place, sha) in brakes.indexed)
                    pullCommitShape(
                      sha,
                      parent: place == 0 ? pull.main : brakes[place - 1],
                      message: 'Brake ${place + 1}',
                      author: 'Sled Maker',
                      at: DateTime.utc(2026, 11, 29, 9),
                    ),
                ],
              ),
              modified: at,
            )
            ..forcePushes['HRFPE_resolved'] = (
              before: brakes.last,
              after: pull.head,
            );
          await pull.open();
        });

        group('when the app reads its review,', () {
          late List<ReviewTalk> forcePushes;

          setUpAll(() async {
            forcePushes = [
              for (final item in lastToldIn(await pull.readByDevice()).talk)
                if (item.kind == ReviewTalkKind.forcePush) item,
            ];
          });

          test(
            'then its 11:00 force push names the 101 commits it replaced, "Brake 1" first and "Brake 101" last.',
            () {
              expect(
                [
                  forcePushes.last.at,
                  [
                    for (final commit
                        in forcePushes.last.replaced ??
                            const <ReviewBlameCommit>[])
                      commit.sha,
                  ],
                ],
                [DateTime.utc(2026, 11, 29, 11), brakes],
              );
            },
          );

          test('then its 10:00 force push names none it replaced.', () {
            expect(
              [forcePushes.first.at, forcePushes.first.replaced],
              [DateTime.utc(2026, 11, 29, 10), null],
            );
          });
        });
      },
    );

    group(
      'Given the PR\'s review read by a device, octo\'s comment "Looks solid." on its Conversation and rider\'s thread "Why 2?" on lib/sled.dart:2 told,',
      () {
        late PullOnGitHub pull;
        late List<ReviewEvent> events;
        late int answeredBefore;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github
            ..putList('$api/issues/7/timeline', [
              commentedEvent(
                id: 31,
                who: 'octo',
                at: DateTime.utc(2026, 11, 29, 10, 30),
                body: 'Looks solid.',
                repository: repository,
                number: 7,
              ),
            ], modified: at)
            ..putList('$api/pulls/7/comments', [
              reviewCommentShape(
                id: 101,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 2?',
                path: 'lib/sled.dart',
                line: 2,
                commit: pull.head,
                repository: repository,
                number: 7,
              ),
            ], modified: at);
          await pull.open();
          events = await pull.readByDevice();
          answeredBefore = pull.github.answered.length;
        });

        group(
          'when a second device opens it with nothing changed on GitHub, then octo comments "Ship it." and a third device opens it,',
          () {
            setUpAll(() async {
              await pull.world.reviewViewing(pull.pageId);
              // Its read ends with the reviews' list, read before octo's
              // comment comes.
              await until(
                () =>
                    pull.github.answered
                        .where(
                          (answer) =>
                              answer.path ==
                              '$api/pulls/7/reviews?per_page=100',
                        )
                        .length ==
                    2,
                what: 'the second device\'s read of GitHub\'s parts',
              );
              pull.github.putList('$api/issues/7/timeline', [
                commentedEvent(
                  id: 31,
                  who: 'octo',
                  at: DateTime.utc(2026, 11, 29, 10, 30),
                  body: 'Looks solid.',
                  repository: repository,
                  number: 7,
                ),
                commentedEvent(
                  id: 32,
                  who: 'octo',
                  at: DateTime.utc(2026, 11, 29, 12),
                  body: 'Ship it.',
                  repository: repository,
                  number: 7,
                ),
              ], modified: at);
              await pull.world.reviewViewing(pull.pageId);
              await until(
                () =>
                    events
                        .where(
                          (event) => event.kind == ReviewEventKind.github,
                        )
                        .length >
                    1,
                what: 'GitHub\'s parts told again',
              );
            });

            test(
              'then the second device\'s reads of the timeline, the comments and the reviews are each answered 304, costing none of the rate limit.',
              () {
                const parts = [
                  '$api/issues/7/timeline?per_page=100',
                  '$api/pulls/7/comments?per_page=100',
                  '$api/pulls/7/reviews?per_page=100',
                ];
                expect(
                  [
                    // Its PR's checks are read beside them (S698).
                    for (final answer in pull.github.answered.skip(
                      answeredBefore,
                    ))
                      if (parts.contains(answer.path))
                        (answer.path, answer.status),
                  ].take(3).toList(),
                  [for (final part in parts) (part, 304)],
                );
              },
            );

            test(
              'then GitHub\'s GraphQL was read once, at the first read, as the comments never changed after it.',
              () {
                expect(pull.github.requestsOf('/graphql'), hasLength(1));
              },
            );

            test(
              'then the first device is told GitHub\'s parts once more, for "Ship it." alone.',
              () {
                final told = [
                  for (final event in events)
                    if (event.kind == ReviewEventKind.github)
                      [
                        for (final item in event.github!.talk)
                          if (item.kind == ReviewTalkKind.comment) item.body,
                      ],
                ];
                expect(told, [
                  ['Looks solid.'],
                  ['Looks solid.', 'Ship it.'],
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, with rider\'s thread "Why 2?" on lib/sled.dart:2, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
            typesNotes: true,
          );
          pull.github.putList('$api/pulls/7/comments', [
            reviewCommentShape(
              id: 101,
              review: 41,
              who: 'rider',
              at: DateTime.utc(2026, 11, 29, 11),
              body: 'Why 2?',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              repository: repository,
              number: 7,
            ),
          ], modified: at);
          await pull.open();
          await pull.readByDevice();
        });

        group(
          'when you ask Draft comment in that thread, "Say it\'s for the hill.", send the notes, its agent drafts "It\'s for the hill: softer pads grip better." with `ruddr note draft`, and Post\'s sheet opens,',
          () {
            late String given;
            late String printed;
            late List<Map<String, Object?>> thread;
            late ReviewPostSheet sheet;

            setUpAll(() async {
              RuddrServices.decisions = pull.world.decisions;
              addTearDown(() => RuddrServices.decisions = null);
              await pull.world.reviews.noteOnGitHub(
                pull.pageId,
                101,
                'Say it\'s for the hill.',
                draft: true,
              );
              await pull.world.pages.sendNotes(pull.pageId);
              given = await pull.world.nextWatch(pull.first);
              printed = await endpoints.pages.draft(
                asAgent(sessionBuilder),
                pull.first.token,
                '${PullOnGitHub.topic}/n1',
                'It\'s for the hill: softer pads grip better.',
              );
              thread = pull.world.pageThreadOf(pull.first, PullOnGitHub.topic);
              sheet = await pull.world.reviews.postSheet(pull.pageId);
            });

            test(
              'then its agent is given your ask in GitHub\'s thread, quoting its comment, with the call that drafts your reply.',
              () {
                expect(
                  given,
                  'pr-rocket-sled-7 page note n1 in GitHub\'s thread on '
                  'lib/sled.dart:2 · “Say it\'s for the hill.”\n'
                  '  @rider: Why 2?\n'
                  '  Draft comment: draft it for GitHub with `ruddr note draft '
                  'pr-rocket-sled-7/n1`; it waits for the owner\'s Post review.',
                );
              },
            );

            test('then `ruddr note draft` prints the draft\'s id.', () {
              expect(printed, 'pr-rocket-sled-7/n2');
            });

            test(
              'then the thread holds the draft after your ask, waiting for Post review.',
              () {
                expect(
                  [
                    for (final entry in thread)
                      (
                        entry['kind'],
                        entry['id'],
                        entry['github'],
                        entry['draft'],
                        entry['text'],
                      ),
                  ],
                  [
                    ('note', 'n1', 101, true, 'Say it\'s for the hill.'),
                    ('send', null, null, null, null),
                    (
                      'draft',
                      'n2',
                      null,
                      null,
                      'It\'s for the hill: softer pads grip better.',
                    ),
                  ],
                );
              },
            );

            test(
              'then Post\'s sheet holds the draft as your reply in rider\'s thread on lib/sled.dart:2.',
              () {
                expect(
                  [
                    for (final reply in sheet.replies)
                      (
                        reply.note,
                        reply.to,
                        reply.path,
                        reply.line,
                        reply.body,
                      ),
                  ],
                  [
                    (
                      'n1',
                      101,
                      'lib/sled.dart',
                      2,
                      'It\'s for the hill: softer pads grip better.',
                    ),
                  ],
                );
              },
            );

            test('then GitHub got no write.', () {
              expect(pull.github.writes, isEmpty);
            });
          },
        );
      },
    );

    test(
      'Given the PR\'s review read by a device as none of GraphQL\'s hour was left on GitHub, so which of its threads are resolved waits for the next, '
      'and your draft "Name this constant." on lib/sled.dart:2, '
      'when Post\'s sheet opens and you Post it with Comment, '
      'then GitHub gets your review with the draft\'s words.',
      () async {
        final pull = await pullOnGitHub(
          sessionBuilder,
          author: 'sled-maker',
          description: 'Softer brakes for the hill.',
          commits: [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ],
        );
        pull.github
          ..points = 0
          ..pointsReset = DateTime.now().add(const Duration(hours: 1));
        await pull.open();
        await pull.readByDevice();
        await draftOnLines(pull, 'lib/sled.dart:2', 'Name this constant.');

        final sheet = await pull.world.reviews.postSheet(pull.pageId);
        await pull.world.reviews.post(
          pull.pageId,
          ReviewVerdict.comment,
          '',
          sheet.stamp,
        );

        expect(
          [
            for (final write in pull.github.writes)
              if (write.body['comments'] case final List<Object?> comments)
                for (final comment in comments) (comment! as Map)['body'],
          ],
          ['Name this constant.'],
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, with three drafts: "Thanks, fixed." in rider\'s thread on lib/sled.dart:2, "Name this constant." on your note on lib/sled.dart:2 at its head, and your review\'s summary, "Good to go once named.",',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github.putList('$api/pulls/7/comments', [
            reviewCommentShape(
              id: 101,
              review: 41,
              who: 'rider',
              at: DateTime.utc(2026, 11, 29, 11),
              body: 'Why 2?',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              repository: repository,
              number: 7,
            ),
          ], modified: at);
          await pull.open();
          await pull.readByDevice();
          final reviews = pull.world.reviews;
          final pageId = pull.pageId;
          final reply = await reviews.noteOnGitHub(
            pageId,
            101,
            'What do we say?',
            draft: false,
          );
          await reviews.editDraft(pageId, reply.id!, 'Thanks, fixed.');
          final note = await pull.world.pages.note(
            pageId,
            version: 0,
            path: 'lib/sled.dart:2',
            element: '',
            address: pull.head,
            text: 'This name?',
          );
          await reviews.editDraft(pageId, note.id!, 'Name this constant.');
          final summary = await reviews.askSummary(pageId, '');
          await reviews.editDraft(
            pageId,
            summary.id!,
            'Good to go once named.',
          );
        });

        group(
          'when Post\'s sheet opens and you Post it with Approve and its summary,',
          () {
            late ReviewPostSheet sheet;
            late ReviewPosted posted;
            late List<(String?, String?, int?)> made;

            setUpAll(() async {
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              posted = await pull.world.reviews.post(
                pull.pageId,
                ReviewVerdict.approve,
                'Good to go once named.',
                sheet.stamp,
              );
              made = await postedIn(pull);
            });

            test(
              'then the sheet lists, as you and to sled-maker, your review on the head with its summary and its comment on lib/sled.dart:2, then the reply to rider\'s thread.',
              () {
                expect(
                  [
                    sheet.login,
                    sheet.notifies,
                    sheet.review.pendingId,
                    sheet.review.commit,
                    sheet.review.summary,
                    [
                      for (final comment in sheet.review.comments)
                        (comment.path, comment.line, comment.body),
                    ],
                    [
                      for (final reply in sheet.replies)
                        (reply.to, reply.path, reply.line, reply.body),
                    ],
                  ],
                  [
                    'you',
                    ['sled-maker', 'rider'],
                    null,
                    pull.head,
                    'Good to go once named.',
                    [('lib/sled.dart', 2, 'Name this constant.')],
                    [(101, 'lib/sled.dart', 2, 'Thanks, fixed.')],
                  ],
                );
              },
            );

            test(
              'then GitHub got, in the sheet\'s order, one review with the summary, Approve and the comment on the head, then the reply.',
              () {
                expect(
                  [
                    for (final write in pull.github.writes)
                      [write.path, write.body],
                  ],
                  [
                    [
                      '$api/pulls/7/reviews',
                      {
                        'commit_id': pull.head,
                        'event': 'APPROVE',
                        'body': 'Good to go once named.',
                        'comments': [
                          {
                            'path': 'lib/sled.dart',
                            'line': 2,
                            'side': 'RIGHT',
                            'body': 'Name this constant.',
                          },
                        ],
                      },
                    ],
                    [
                      '$api/pulls/7/comments/101/replies',
                      {'body': 'Thanks, fixed.'},
                    ],
                  ],
                );
              },
            );

            test(
              'then Post says it sent a review with one comment, and one reply.',
              () {
                expect(
                  (posted.url, posted.comments, posted.replies),
                  (
                    'https://github.com/acme/rocket-sled/pull/7#pullrequestreview-9001',
                    1,
                    1,
                  ),
                );
              },
            );

            test(
              'then each draft is posted in its thread, the comment on its lines and the reply each by its own comment on GitHub, and the summary by none (A724).',
              () {
                expect(
                  [for (final (note, _, github) in made) (note, github)],
                  [('n3', 90011), ('n5', null), ('n1', 9002)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review, your review begun on GitHub with its comment "Typo here." on lib/sled.dart:2, Post\'s sheet read,',
      () {
        late PullOnGitHub pull;
        late ReviewPostSheet sheet;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github
            ..putList('$api/pulls/7/reviews', [
              reviewShape(
                id: 500,
                who: 'you',
                state: 'PENDING',
                commit: pull.head,
              ),
            ], modified: at)
            ..putList('$api/pulls/7/reviews/500/comments', [
              reviewCommentShape(
                id: 501,
                review: 500,
                who: 'you',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Typo here.',
                path: 'lib/sled.dart',
                line: 2,
                commit: pull.head,
                repository: repository,
                number: 7,
              ),
            ], modified: at);
          await pull.open();
          sheet = await pull.world.reviews.postSheet(pull.pageId);
        });

        group(
          'when its comments move on GitHub, "And here." added on lib/sled.dart:4, and you Post it with Comment,',
          () {
            late Object failure;

            setUpAll(() async {
              pull.github.putList('$api/pulls/7/reviews/500/comments', [
                reviewCommentShape(
                  id: 501,
                  review: 500,
                  who: 'you',
                  at: DateTime.utc(2026, 11, 29, 11),
                  body: 'Typo here.',
                  path: 'lib/sled.dart',
                  line: 2,
                  commit: pull.head,
                  repository: repository,
                  number: 7,
                ),
                reviewCommentShape(
                  id: 502,
                  review: 500,
                  who: 'you',
                  at: DateTime.utc(2026, 11, 29, 12),
                  body: 'And here.',
                  path: 'lib/sled.dart',
                  line: 4,
                  commit: pull.head,
                  repository: repository,
                  number: 7,
                ),
              ], modified: at);
              failure = await pull.world.reviews
                  .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
                  .then<Object>((posted) => posted, onError: (Object e) => e);
            });

            test(
              'then Post stops, saying your pending comments on GitHub moved since you read them.',
              () {
                expect(
                  failure,
                  isA<AgentException>()
                      .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                      .having(
                        (e) => e.message,
                        'message',
                        'your pending comments on GitHub moved since you read '
                            'them: Post sent nothing',
                      ),
                );
              },
            );

            test('then GitHub got no write.', () {
              expect(pull.github.writes, isEmpty);
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s commits "feat: Tune the brakes" and "feat: Add grip", your review begun on GitHub on the first with its comment "Typo here." on lib/sled.dart:2, and here two drafts, "Thanks, fixed." in rider\'s thread and "Name this constant." on your note on lib/sled.dart:4 at the head, read by a device,',
      () {
        late PullOnGitHub pull;
        late String lineNote;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
              (message: 'feat: Add grip', lines: {4: 'grip 4'}),
            ],
          );
          final [tune, grip] = pull.commits;
          pull.github
            ..putList('$api/pulls/7/comments', [
              reviewCommentShape(
                id: 101,
                review: 41,
                who: 'rider',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Why 2?',
                path: 'lib/sled.dart',
                line: 2,
                commit: grip,
                repository: repository,
                number: 7,
              ),
            ], modified: at)
            ..putList('$api/pulls/7/reviews', [
              reviewShape(id: 500, who: 'you', state: 'PENDING', commit: tune),
            ], modified: at)
            ..putList('$api/pulls/7/reviews/500/comments', [
              reviewCommentShape(
                id: 501,
                review: 500,
                who: 'you',
                at: DateTime.utc(2026, 11, 29, 11),
                body: 'Typo here.',
                path: 'lib/sled.dart',
                line: 2,
                commit: tune,
                repository: repository,
                number: 7,
              ),
            ], modified: at)
            ..put('$api/compare/$tune...$grip', {
              'ahead_by': 1,
              'commits': [
                {'sha': grip},
              ],
              'files': [
                {'filename': 'lib/sled.dart', 'status': 'modified'},
              ],
            }, modified: at);
          await pull.open();
          await pull.readByDevice();
          final reviews = pull.world.reviews;
          final reply = await reviews.noteOnGitHub(
            pull.pageId,
            101,
            'What do we say?',
            draft: false,
          );
          await reviews.editDraft(pull.pageId, reply.id!, 'Thanks, fixed.');
          lineNote = (await pull.world.pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:4',
            element: '',
            address: grip,
            text: 'This name?',
          )).id!;
          await reviews.editDraft(pull.pageId, lineNote, 'Name this constant.');
        });

        group(
          'when Post\'s sheet opens and you Post it with Request changes, "Fix the typo.",',
          () {
            late ReviewPostSheet sheet;

            setUpAll(() async {
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              await pull.world.reviews.post(
                pull.pageId,
                ReviewVerdict.requestChanges,
                'Fix the typo.',
                sheet.stamp,
              );
            });

            test(
              'then the sheet lands your review where you began it, one commit past it changing its comment\'s file, and says your one draft on lines waits for your next Post review.',
              () {
                expect(
                  [
                    sheet.review.pendingId,
                    sheet.review.commit,
                    sheet.review.past,
                    [
                      for (final comment in sheet.review.comments)
                        (comment.id, comment.body, comment.touched),
                    ],
                    sheet.waiting,
                  ],
                  [
                    500,
                    pull.commits.first,
                    1,
                    [(501, 'Typo here.', true)],
                    1,
                  ],
                );
              },
            );

            test(
              'then GitHub got your review begun there submitted with your verdict and words, then the reply, and nothing else.',
              () {
                expect(
                  [
                    for (final write in pull.github.writes)
                      [write.path, write.body],
                  ],
                  [
                    [
                      '$api/pulls/7/reviews/500/events',
                      {'event': 'REQUEST_CHANGES', 'body': 'Fix the typo.'},
                    ],
                    [
                      '$api/pulls/7/comments/101/replies',
                      {'body': 'Thanks, fixed.'},
                    ],
                  ],
                );
              },
            );

            test('then your draft on lines still waits as a draft.', () {
              final thread = pull.world.pageThreadOf(
                pull.first,
                PullOnGitHub.topic,
              );
              expect(
                [
                  for (final entry in thread)
                    if (entry['note'] == lineNote) entry['kind'],
                ],
                ['draft'],
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s commits "feat: Tune the brakes", changing lib/sled.dart\'s line 2, and "feat: Add grip", changing it again and line 4, your note on line 2 at the first drafted "Name this.", and your note on line 4 at the second drafted "Why grip?", read by a device,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
              (
                message: 'feat: Add grip',
                lines: {2: 'grip brakes 2', 4: 'grip 4'},
              ),
            ],
          );
          final [tune, grip] = pull.commits;
          await pull.open();
          await pull.readByDevice();
          final pages = pull.world.pages;
          final reviews = pull.world.reviews;
          final older = await pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:2',
            element: '',
            address: tune,
            text: 'This name?',
          );
          await reviews.editDraft(pull.pageId, older.id!, 'Name this.');
          final newer = await pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:4',
            element: '',
            address: grip,
            text: 'Grip?',
          );
          await reviews.editDraft(pull.pageId, newer.id!, 'Why grip?');
        });

        group('when Post\'s sheet opens,', () {
          late ReviewPostSheet sheet;

          setUpAll(() async {
            sheet = await pull.world.reviews.postSheet(pull.pageId);
          });

          test(
            'then it lands your review on "feat: Add grip", the newest commit a draft was written on.',
            () {
              expect(sheet.review.commit, pull.commits.last);
            },
          );

          test(
            'then it marks the draft on line 2 moved, as "feat: Add grip" changed its line, and the one on line 4 not.',
            () {
              expect(
                [
                  for (final comment in sheet.review.comments)
                    (comment.line, comment.moved),
                ],
                [(2, true), (4, false)],
              );
            },
          );
        });

        group('when Post\'s sheet opens and you Post it with Comment,', () {
          late Object failure;

          setUpAll(() async {
            final sheet = await pull.world.reviews.postSheet(pull.pageId);
            failure = await pull.world.reviews
                .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
                .then<Object>((posted) => posted, onError: (Object e) => e);
          });

          test(
            'then Post stops, naming the draft on lib/sled.dart:2 and the commit where the review lands.',
            () {
              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.message,
                  'message',
                  'your draft on lib/sled.dart:2 was written on an older '
                      'commit, and its lines changed by '
                      '${pull.commits.last.substring(0, 7)}, where your review '
                      'lands: write it again or discard it. Post sent nothing',
                ),
              );
            },
          );

          test(
            'then you read that the lines under a comment have changed, and that nothing was posted.',
            () {
              expect(
                (failure as AgentException).says,
                'The lines under a comment have changed. Write it again or '
                'discard it. Nothing was posted.',
              );
            },
          );

          test('then GitHub got no write.', () {
            expect(pull.github.writes, isEmpty);
          });
        });
      },
    );

    group(
      'Given the PR\'s review, rider\'s thread "Why 2?" on lib/sled.dart:2 resolved on GitHub, and GitHub refusing the first read of its reviews once,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github.resolvedThreads['acme/rocket-sled#7'] = {101: true};
          pull.github.putList('$api/pulls/7/comments', [
            reviewCommentShape(
              id: 101,
              review: 41,
              who: 'rider',
              at: DateTime.utc(2026, 11, 29, 11),
              body: 'Why 2?',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              repository: repository,
              number: 7,
            ),
          ], modified: at);
          pull.github.answerNext(
            503,
            path: '$api/pulls/7/reviews?per_page=100',
            body: {'message': 'Unavailable'},
          );
        });

        group(
          'when a device opens it, its first read refused, and a second device opens it,',
          () {
            late List<ReviewEvent> second;

            setUpAll(() async {
              await pull.open();
              await pull.world.reviewViewing(pull.pageId);
              await until(
                () => pull.github.answered.any(
                  (answer) =>
                      answer.path == '$api/pulls/7/reviews?per_page=100' &&
                      answer.status == 503,
                ),
                what: 'the first read of the reviews refused',
              );
              second = await pull.readByDevice();
            });

            test(
              'then the second device is told rider\'s thread is resolved, as the read the refusal stopped still owed GraphQL\'s.',
              () {
                expect(
                  [
                    for (final thread in lastToldIn(second).threads)
                      (thread.id, thread.resolved),
                  ],
                  [(101, true)],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s commits "feat: Tune the brakes", changing lib/sled.dart\'s line 2, and "feat: Add a header and grip", adding a line above it and changing line 4, your note on line 2 at the first drafted "Name these brakes.", and your note on line 5 at the second drafted "Name this grip.", read by a device,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
              (
                message: 'feat: Add a header and grip',
                lines: {1: 'new header\nline 1', 4: 'grip 4'},
              ),
            ],
          );
          final [tune, grip] = pull.commits;
          await pull.open();
          await pull.readByDevice();
          final pages = pull.world.pages;
          final reviews = pull.world.reviews;
          final older = await pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:2',
            element: '',
            address: tune,
            text: 'These brakes?',
          );
          await reviews.editDraft(
            pull.pageId,
            older.id!,
            'Name these brakes.',
          );
          final newer = await pages.note(
            pull.pageId,
            version: 0,
            path: 'lib/sled.dart:5',
            element: '',
            address: grip,
            text: 'This grip?',
          );
          await reviews.editDraft(pull.pageId, newer.id!, 'Name this grip.');
        });

        group('when Post\'s sheet opens and you Post it with Comment,', () {
          late ReviewPostSheet sheet;

          setUpAll(() async {
            sheet = await pull.world.reviews.postSheet(pull.pageId);
            await pull.world.reviews.post(
              pull.pageId,
              ReviewVerdict.comment,
              '',
              sheet.stamp,
            );
          });

          test(
            'then the sheet carries the draft on line 2 at line 3, where its lines are on "feat: Add a header and grip", not moved, before the one on line 5.',
            () {
              expect(
                [
                  for (final comment in sheet.review.comments)
                    (comment.line, comment.moved, comment.body),
                ],
                [
                  (3, false, 'Name these brakes.'),
                  (5, false, 'Name this grip.'),
                ],
              );
            },
          );

          test(
            'then GitHub got your review on "feat: Add a header and grip", with the draft on line 2 on its line 3.',
            () {
              expect(
                [
                  for (final write in pull.github.writes)
                    [write.path, write.body],
                ],
                [
                  [
                    '$api/pulls/7/reviews',
                    {
                      'commit_id': pull.commits.last,
                      'event': 'COMMENT',
                      'comments': [
                        {
                          'path': 'lib/sled.dart',
                          'line': 3,
                          'side': 'RIGHT',
                          'body': 'Name these brakes.',
                        },
                        {
                          'path': 'lib/sled.dart',
                          'line': 5,
                          'side': 'RIGHT',
                          'body': 'Name this grip.',
                        },
                      ],
                    },
                  ],
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the PR\'s review read by a device, with your draft "Name this constant." on your note on lib/sled.dart:2 at its head,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          await pull.open();
          await pull.readByDevice();
          await draftOnLines(pull, 'lib/sled.dart:2', 'Name this constant.');
        });

        group(
          'when Post\'s sheet opens and you Post it with Comment, GitHub taking your review and losing its answer on its way back,',
          () {
            late Object failure;
            late List<(String?, String?, int?)> made;

            setUpAll(() async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);
              pull.github.loseNextAnswer('$api/pulls/7/reviews', taken: true);
              failure = await pull.world.reviews
                  .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
                  .then<Object>((posted) => posted, onError: (Object e) => e);
              made = await postedIn(pull);
            });

            test(
              'then Post says GitHub may have taken your review, and that your next Post review looks for it first.',
              () {
                expect(
                  failure,
                  isA<AgentException>().having(
                    (e) => e.message,
                    'message',
                    'GitHub didn\'t answer, so it may have taken your review. '
                        'Your next Post review looks for it first',
                  ),
                );
              },
            );

            test('then the draft stays a draft, nothing marked posted.', () {
              expect(made, isEmpty);
            });

            test('then GitHub got one review.', () {
              expect(
                [for (final write in pull.github.writes) write.path],
                ['$api/pulls/7/reviews'],
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, your draft "Name this constant." on your note on lib/sled.dart:2 at its head, and your Post of it with Comment, which GitHub took, its answer lost,',
      () {
        late PullOnGitHub pull;
        late Object first;
        late List<(String?, String?, int?)> postedAfterFirst;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          await pull.open();
          await pull.readByDevice();
          await draftOnLines(pull, 'lib/sled.dart:2', 'Name this constant.');
          final sheet = await pull.world.reviews.postSheet(pull.pageId);
          pull.github.loseNextAnswer('$api/pulls/7/reviews', taken: true);
          first = await pull.world.reviews
              .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
              .then<Object>((posted) => posted, onError: (Object e) => e);
          postedAfterFirst = await postedIn(pull);
        });

        group(
          'when you write the draft again, "Name this constant, please.", Post\'s sheet opens, and a device reads the page\'s thread,',
          () {
            late ReviewPostSheet sheet;
            late List<PageEntry> read;
            late List<(String?, String?, int?)> postedNow;

            setUpAll(() async {
              await pull.world.reviews.editDraft(
                pull.pageId,
                'n1',
                'Name this constant, please.',
              );
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              read = (await pull.world.pageViewing(pull.pageId)).first.thread!;
              postedNow = await postedIn(pull);
            });

            test(
              'then it holds your draft written since alone, as a reply to the comment that went (A724).',
              () {
                expect(
                  [
                    sheet.review.comments.length,
                    for (final reply in sheet.replies) (reply.to, reply.body),
                  ],
                  [0, (90011, 'Name this constant, please.')],
                );
              },
            );

            test(
              'then the draft that went, which your first Post left unconfirmed, is marked posted once the sheet finds it on GitHub.',
              () {
                expect(
                  [first is ReviewPosted, postedAfterFirst, postedNow],
                  [
                    false,
                    isEmpty,
                    [('n1', 'n2', 90011)],
                  ],
                );
              },
            );

            test(
              'then the device reads which draft went, so it knows the one written since still waits.',
              () {
                expect(
                  [
                    for (final entry in read)
                      if (entry.kind == PageEntryKind.posted)
                        (entry.note, entry.sent, entry.github),
                  ],
                  [('n1', 'n2', 90011)],
                );
              },
            );

            test('then GitHub got one review.', () {
              expect(
                [for (final write in pull.github.writes) write.path],
                ['$api/pulls/7/reviews'],
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, your draft "Name this constant." on your note on lib/sled.dart:2 at its head, and your Post of it with Comment, which GitHub took, its answer lost, '
      'and Post\'s sheet opened again on your reviews as GitHub held them before it (S569),',
      () {
        late PullOnGitHub pull;
        late ReviewPostSheet stale;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          await pull.open();
          await pull.readByDevice();
          await draftOnLines(pull, 'lib/sled.dart:2', 'Name this constant.');
          final sheet = await pull.world.reviews.postSheet(pull.pageId);
          pull.github.loseNextAnswer(
            '$api/pulls/7/reviews',
            taken: true,
            then: () => pull.github.answerNext(
              304,
              path: '$api/pulls/7/reviews?per_page=100',
            ),
          );
          await pull.world.reviews
              .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
              .then<void>((_) {}, onError: (Object _) {});
          stale = await pull.world.reviews.postSheet(pull.pageId);
        });

        group('when you Post it with Comment again,', () {
          late List<(String?, String?, int?)> made;

          setUpAll(() async {
            await pull.world.reviews
                .post(pull.pageId, ReviewVerdict.comment, '', stale.stamp)
                .then<void>((_) {}, onError: (Object _) {});
            made = await postedIn(pull);
          });

          test('then GitHub got one review.', () {
            expect(
              [for (final write in pull.github.writes) write.path],
              ['$api/pulls/7/reviews'],
            );
          });

          test(
            'then the draft that went is marked posted, as Post\'s read finds it on GitHub.',
            () {
              expect(made, [('n1', 'n2', 90011)]);
            },
          );
        });
      },
    );

    group(
      'Given the PR\'s review read by a device, your draft "Name this constant." on your note on lib/sled.dart:2 at its head, and your Post of it with Comment, whose connection GitHub lost before it took your review,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          await pull.open();
          await pull.readByDevice();
          await draftOnLines(pull, 'lib/sled.dart:2', 'Name this constant.');
          final sheet = await pull.world.reviews.postSheet(pull.pageId);
          pull.github.loseNextAnswer('$api/pulls/7/reviews', taken: false);
          await pull.world.reviews
              .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
              .then<void>((_) {}, onError: (Object _) {});
        });

        group('when Post\'s sheet opens again,', () {
          late ReviewPostSheet sheet;
          late List<(String?, String?, int?)> made;

          setUpAll(() async {
            sheet = await pull.world.reviews.postSheet(pull.pageId);
            made = await postedIn(pull);
          });

          test('then it offers your draft again.', () {
            expect(
              [for (final comment in sheet.review.comments) comment.body],
              ['Name this constant.'],
            );
          });

          test('then nothing is marked posted.', () {
            expect(made, isEmpty);
          });
        });
      },
    );

    group(
      'Given the PR\'s review read by a device, your draft "First." on your note on lib/sled.dart:2 at its head, your Post of it with Comment, whose connection GitHub lost before it took your review, '
      'and that draft since edited to "Second." and posted with Comment, which GitHub took as its review (S569),',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          await pull.open();
          await pull.readByDevice();
          final note = await draftOnLines(pull, 'lib/sled.dart:2', 'First.');
          final reviews = pull.world.reviews;
          final sheet = await reviews.postSheet(pull.pageId);
          pull.github.loseNextAnswer('$api/pulls/7/reviews', taken: false);
          await reviews
              .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp)
              .then<void>((_) {}, onError: (Object _) {});
          await reviews.editDraft(pull.pageId, note, 'Second.');
          final again = await reviews.postSheet(pull.pageId);
          await reviews.post(
            pull.pageId,
            ReviewVerdict.comment,
            '',
            again.stamp,
          );
        });

        group('when Post\'s sheet opens again,', () {
          late List<(String?, String?, int?)> made;

          setUpAll(() async {
            await pull.world.reviews.postSheet(pull.pageId);
            made = await postedIn(pull);
          });

          test(
            'then only the draft that went, "Second.", is marked posted, as its comment on GitHub.',
            () {
              expect(made, [('n1', 'n3', 90011)]);
            },
          );
        });
      },
    );

    group(
      'Given the PR\'s review read by a device, with your draft "Thanks, fixed." in rider\'s thread on lib/sled.dart:2,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github.putList('$api/pulls/7/comments', [
            reviewCommentShape(
              id: 101,
              review: 41,
              who: 'rider',
              at: DateTime.utc(2026, 11, 29, 11),
              body: 'Why 2?',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              repository: repository,
              number: 7,
            ),
          ], modified: at);
          await pull.open();
          await pull.readByDevice();
          await draftInThread(pull, 101, 'Thanks, fixed.');
        });

        group(
          'when you Post it with Comment, GitHub taking your reply and losing its answer on its way back, and Post\'s sheet opens again,',
          () {
            late Object first;
            late List<(String?, String?, int?)> postedAfterFirst;
            late ReviewPostSheet sheet;
            late List<(String?, String?, int?)> postedNow;

            setUpAll(() async {
              final shown = await pull.world.reviews.postSheet(pull.pageId);
              pull.github.loseNextAnswer(
                '$api/pulls/7/comments/101/replies',
                taken: true,
              );
              first = await pull.world.reviews
                  .post(pull.pageId, ReviewVerdict.comment, '', shown.stamp)
                  .then<Object>((posted) => posted, onError: (Object e) => e);
              postedAfterFirst = await postedIn(pull);
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              postedNow = await postedIn(pull);
            });

            test('then the sheet offers no reply.', () {
              expect(sheet.replies, isEmpty);
            });

            test(
              'then the draft, which your first Post left unconfirmed, is marked posted once the sheet finds it on GitHub.',
              () {
                expect(
                  [first is ReviewPosted, postedAfterFirst, postedNow],
                  [
                    false,
                    isEmpty,
                    [('n1', 'n2', 9001)],
                  ],
                );
              },
            );

            test('then GitHub got one reply.', () {
              expect(
                [for (final write in pull.github.writes) write.path],
                ['$api/pulls/7/comments/101/replies'],
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, your draft "Thanks!" in rider\'s thread on lib/sled.dart:2, and your own "Thanks!" posted there on GitHub since the review last read it,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
          );
          pull.github.putList('$api/pulls/7/comments', [
            reviewCommentShape(
              id: 101,
              review: 41,
              who: 'rider',
              at: DateTime.utc(2026, 11, 29, 11),
              body: 'Why 2?',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              repository: repository,
              number: 7,
            ),
          ], modified: at);
          await pull.open();
          await pull.readByDevice();
          await draftInThread(pull, 101, 'Thanks!');
          pull.github.putList('$api/pulls/7/comments', [
            reviewCommentShape(
              id: 101,
              review: 41,
              who: 'rider',
              at: DateTime.utc(2026, 11, 29, 11),
              body: 'Why 2?',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              repository: repository,
              number: 7,
            ),
            reviewCommentShape(
              id: 102,
              review: 42,
              who: 'you',
              at: DateTime.utc(2026, 11, 29, 11, 1),
              body: 'Thanks!',
              path: 'lib/sled.dart',
              line: 2,
              commit: pull.head,
              inReplyTo: 101,
              repository: repository,
              number: 7,
            ),
          ], modified: at);
        });

        group(
          'when you Post it with Comment, GitHub losing the connection before it takes your reply, and Post\'s sheet opens again,',
          () {
            late ReviewPostSheet sheet;
            late List<(String?, String?, int?)> made;

            setUpAll(() async {
              final first = await pull.world.reviews.postSheet(pull.pageId);
              pull.github.loseNextAnswer(
                '$api/pulls/7/comments/101/replies',
                taken: false,
              );
              await pull.world.reviews
                  .post(pull.pageId, ReviewVerdict.comment, '', first.stamp)
                  .then<void>((_) {}, onError: (Object _) {});
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              made = await postedIn(pull);
            });

            test('then the sheet offers your reply again.', () {
              expect(
                [for (final reply in sheet.replies) (reply.to, reply.body)],
                [(101, 'Thanks!')],
              );
            });

            test('then nothing is marked posted.', () {
              expect(made, isEmpty);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
