import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// An issue a PR closes, read from GitHub for its badge's card and for its
/// glance, and your reply to it, kept on the server until Post sends it
/// (S569; github-prs/p2 B and p4 A; github.md, *Pull requests,
/// Collaborators*, *What Post sends* and *Reads and refresh*). GitHub is a
/// stand-in signed in as sam, with made-up issues of harbor-dev/harbor.
void main() {
  withServerpod('An issue a PR closes', (sessionBuilder, _) {
    final opened = DateTime.utc(2026, 12, 9, 9);
    final updated = DateTime.utc(2026, 12, 10, 8);
    const repository = HarborPulls.repository;
    const comments = '${HarborPulls.api}/issues/7/comments';

    /// Harbor's open PR #76 by tove, its description [body].
    HarborPull pierPull(String body) => HarborPull(
      76,
      title: 'Build the pier',
      author: 'tove',
      association: 'CONTRIBUTOR',
      body: body,
      at: opened,
    );

    group(
      'Given harbor\'s open PR #76 by tove, closing #7 and #8, '
      'and #7 "Provide moorings" open, opened by mira, a member, with the label dock, and commented on by tove and by you, '
      'and #8 "Light the pier" closed, opened by tove, with no comment,',
      () {
        late HarborPulls harbor;

        setUpAll(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor
            ..putIssue(
              issueShape(
                repository: repository,
                number: 7,
                title: 'Provide moorings',
                comments: 2,
                labels: ['dock'],
                at: opened,
                author: 'mira',
                association: 'MEMBER',
                body: 'Boats need somewhere to tie up.',
              ),
              comments: [
                issueCommentShape(
                  repository: repository,
                  number: 7,
                  id: 701,
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  at: opened.add(const Duration(hours: 1)),
                  body: 'I can take this with the pier.',
                ),
                issueCommentShape(
                  repository: repository,
                  number: 7,
                  id: 702,
                  author: 'sam',
                  association: 'OWNER',
                  at: opened.add(const Duration(hours: 2)),
                  body: 'Please do.',
                ),
              ],
              modified: opened,
            )
            ..putIssue(
              issueShape(
                repository: repository,
                number: 8,
                title: 'Light the pier',
                state: 'closed',
                at: opened,
                author: 'tove',
                association: 'CONTRIBUTOR',
                body: 'Lamps along the pier.',
              ),
              modified: opened,
            );
          await harbor.put([
            pierPull('Closes #7. Closes #8.'),
          ], updated: updated);
        });

        group('when the view watches harbor\'s PRs,', () {
          late Map<int, PullRequestRow> rows;

          setUpAll(() async {
            rows = rowsHeld(await harbor.watch());
          });

          test(
            'then #76\'s cards read #7 open with 2 comments and the label dock, and #8 closed with none, each with its title and its age (github-prs/p2 B).',
            () {
              expect(
                [
                  for (final card in rows[76]!.closes)
                    [
                      card.number,
                      card.title,
                      card.open,
                      card.comments,
                      card.labels,
                      card.openedAt,
                    ],
                ],
                [
                  [
                    7,
                    'Provide moorings',
                    true,
                    2,
                    ['dock'],
                    opened,
                  ],
                  [8, 'Light the pier', false, 0, <String>[], opened],
                ],
              );
            },
          );
        });

        group('when the view opens #7\'s glance and #8\'s,', () {
          late IssueGlance seven;
          late IssueGlance eight;

          setUpAll(() async {
            seven = (await harbor.watchIssue(7)).last;
            eight = (await harbor.watchIssue(8)).last;
          });

          test(
            'then #7\'s glance reads its head: its title, open, the label dock and its address on GitHub, and no reply (github-prs/p4 A).',
            () {
              expect(
                [
                  seven.number,
                  seven.title,
                  seven.open,
                  seven.labels,
                  seven.url,
                  seven.reply,
                ],
                [
                  7,
                  'Provide moorings',
                  true,
                  ['dock'],
                  'https://github.com/$repository/issues/7',
                  null,
                ],
              );
            },
          );

          test(
            'then #7\'s glance reads mira\'s post, then tove\'s comment and yours, oldest first, each with its login, face, standing, time and words.',
            () {
              expect(
                [
                  for (final message in [seven.post, ...seven.comments])
                    [
                      message.login,
                      message.avatarUrl,
                      message.association,
                      message.at,
                      message.body,
                    ],
                ],
                [
                  [
                    'mira',
                    'https://avatars.example/mira',
                    'MEMBER',
                    opened,
                    'Boats need somewhere to tie up.',
                  ],
                  [
                    'tove',
                    'https://avatars.example/tove',
                    'CONTRIBUTOR',
                    opened.add(const Duration(hours: 1)),
                    'I can take this with the pier.',
                  ],
                  [
                    'sam',
                    'https://avatars.example/sam',
                    'OWNER',
                    opened.add(const Duration(hours: 2)),
                    'Please do.',
                  ],
                ],
              );
            },
          );

          test('then #7\'s glance reads your login, sam.', () {
            expect(seven.login, 'sam');
          });

          test(
            'then #8\'s glance reads it closed, tove\'s post alone, with no comment.',
            () {
              expect(
                [eight.open, eight.post.login, eight.post.body, eight.comments],
                [false, 'tove', 'Lamps along the pier.', <IssueComment>[]],
              );
            },
          );
        });
      },
    );

    test(
      'Given harbor\'s open PR #76 by tove, closing #7 "Provide moorings", opened by mira with no comment, and #7\'s glance open, '
      'when tove comments on #7 on GitHub and the view reads harbor\'s PRs again, '
      'then #7\'s glance reads tove\'s comment, with no call for #7 by itself, as the lanes read what moved (github.md, Reads and refresh).',
      () async {
        const issue = '${HarborPulls.api}/issues/7';
        final harbor = await harborPulls(sessionBuilder);
        harbor.putIssue(
          issueShape(
            repository: repository,
            number: 7,
            title: 'Provide moorings',
            at: opened,
            author: 'mira',
            body: 'Boats need somewhere to tie up.',
          ),
          modified: opened,
        );
        await harbor.put([pierPull('Closes #7.')], updated: updated);
        await harbor.readOnce();
        final glances = await harbor.watchIssue(7);
        final commented = updated.add(const Duration(hours: 1));
        harbor.putIssue(
          issueShape(
            repository: repository,
            number: 7,
            title: 'Provide moorings',
            comments: 1,
            at: opened,
            author: 'mira',
            body: 'Boats need somewhere to tie up.',
          ),
          comments: [
            issueCommentShape(
              repository: repository,
              number: 7,
              id: 701,
              author: 'tove',
              at: commented,
              body: 'I can take this with the pier.',
            ),
          ],
          modified: commented,
        );
        final asked = harbor.github.requestsOf(issue).length;

        await harbor.readOnce();
        await until(
          () => glances.last.comments.isNotEmpty,
          what: '#7\'s glance read again',
        );

        expect(
          [
            [for (final comment in glances.last.comments) comment.body],
            harbor.github.requestsOf(issue).length - asked,
          ],
          [
            ['I can take this with the pier.'],
            0,
          ],
        );
      },
    );

    test(
      'Given harbor\'s issue #7 "Provide moorings", opened by mira and commented on by tove, and its glance opened and closed, '
      'when the view opens it again, unchanged on GitHub, '
      'then it reads tove\'s comment as kept, GitHub asked for #7\'s comments once (github.md, Reads and refresh).',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        harbor.putIssue(
          issueShape(
            repository: repository,
            number: 7,
            title: 'Provide moorings',
            comments: 1,
            at: opened,
            author: 'mira',
            body: 'Boats need somewhere to tie up.',
          ),
          comments: [
            issueCommentShape(
              repository: repository,
              number: 7,
              id: 701,
              author: 'tove',
              at: opened,
              body: 'I can take this with the pier.',
            ),
          ],
          modified: opened,
        );
        final first = StreamIterator(
          harbor.world.reviews.issue(harbor.projectId, 7),
        );
        await untilDone(first.moveNext(), '#7\'s first glance');
        await first.cancel();

        final again = await untilDone(
          harbor.world.reviews.issue(harbor.projectId, 7).first,
          '#7\'s glance again',
        );

        expect(
          [
            [for (final comment in again.comments) comment.body],
            harbor.github
                .requestsOf('$comments?per_page=100')
                .where((request) => request.method == 'GET')
                .length,
          ],
          [
            ['I can take this with the pier.'],
            1,
          ],
        );
      },
    );

    test(
      'Given harbor\'s issue #7 "Provide moorings", which GitHub answers 404 "Not Found", '
      'when the view opens its glance, '
      'then its watch is refused in GitHub\'s words, as one GitHub can\'t read now.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        harbor.putIssue(
          issueShape(
            repository: repository,
            number: 7,
            title: 'Provide moorings',
            at: opened,
            author: 'mira',
          ),
          modified: opened,
        );
        harbor.github.answerNext(
          404,
          path: '${HarborPulls.api}/issues/7',
          body: {'message': 'Not Found'},
        );

        final refusal = await untilDone(
          harbor.world.reviews
              .issue(harbor.projectId, 7)
              .first
              .then<Object?>((_) => null, onError: (Object error) => error),
          '#7\'s glance refused',
        );

        expect(
          [(refusal as AgentException?)?.kind, refusal?.message],
          [AgentErrorKind.failed, startsWith('GitHub can\'t read #7 now: ')],
        );
      },
    );

    group(
      'Given harbor\'s open PR #76 by tove, closing #7, opened by mira and commented on by tove, by you and by mira again, '
      'and your reply to it "  On it: the pier first.  " kept in its glance,',
      () {
        late HarborPulls harbor;

        setUpAll(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor.putIssue(
            issueShape(
              repository: repository,
              number: 7,
              title: 'Provide moorings',
              comments: 3,
              at: opened,
              author: 'mira',
              association: 'MEMBER',
              body: 'Boats need somewhere to tie up.',
            ),
            comments: [
              issueCommentShape(
                repository: repository,
                number: 7,
                id: 701,
                author: 'tove',
                at: opened.add(const Duration(hours: 1)),
                body: 'I can take this with the pier.',
              ),
              issueCommentShape(
                repository: repository,
                number: 7,
                id: 702,
                author: 'sam',
                at: opened.add(const Duration(hours: 2)),
                body: 'Please do.',
              ),
              issueCommentShape(
                repository: repository,
                number: 7,
                id: 703,
                author: 'mira',
                at: opened.add(const Duration(hours: 3)),
                body: 'Thanks, both.',
              ),
            ],
            modified: opened,
          );
          await harbor.put([pierPull('Closes #7')], updated: updated);
          await harbor.watchIssue(7);
          await harbor.world.reviews.replyToIssue(
            harbor.projectId,
            7,
            '  On it: the pier first.  ',
          );
        });

        group(
          'when the server restarts, the view opens #7\'s glance again, Post\'s sheet opens, and you Post your reply twice,',
          () {
            late IssueGlance afterRestart;
            late List<({String path, Map<String, Object?> body})> before;
            late IssuePostSheet sheet;
            late Object? again;
            late List<IssueGlance> glances;

            setUpAll(() async {
              await harbor.world.restart();
              glances = await harbor.watchIssue(7);
              afterRestart = glances.last;
              before = harbor.github.writes;
              sheet = await harbor.world.reviews.issuePostSheet(
                harbor.projectId,
                7,
              );
              await harbor.world.reviews.postIssueReply(
                harbor.projectId,
                7,
                words: sheet.words,
              );
              await until(
                () => glances.last.reply == null,
                what: 'your reply posted on #7\'s glance',
              );
              try {
                await harbor.world.reviews.postIssueReply(
                  harbor.projectId,
                  7,
                  words: sheet.words,
                );
                again = null;
              } on AgentException catch (refusal) {
                again = refusal;
              }
            });

            test(
              'then the glance read your reply after the restart, its words trimmed.',
              () {
                expect(afterRestart.reply?.words, 'On it: the pier first.');
              },
            );

            test('then nothing had reached GitHub before Post.', () {
              expect(before, isEmpty);
            });

            test(
              'then Post\'s sheet read it as sam, to harbor-dev/harbor, GitHub notifying mira and tove, each once, with its words.',
              () {
                expect(
                  [sheet.login, sheet.repository, sheet.notifies, sheet.words],
                  [
                    'sam',
                    repository,
                    ['mira', 'tove'],
                    'On it: the pier first.',
                  ],
                );
              },
            );

            test(
              'then GitHub got it once, as your comment on #7, its words the sheet\'s.',
              () {
                expect(
                  [
                    for (final write in harbor.github.writes)
                      [write.path, write.body],
                  ],
                  [
                    [
                      comments,
                      {'body': 'On it: the pier first.'},
                    ],
                  ],
                );
              },
            );

            test(
              'then the glance reads it among #7\'s comments, yours, after mira\'s, and no reply waits.',
              () {
                expect(
                  [
                    for (final comment in glances.last.comments)
                      (comment.login, comment.body),
                    glances.last.reply,
                  ],
                  [
                    ('tove', 'I can take this with the pier.'),
                    ('sam', 'Please do.'),
                    ('mira', 'Thanks, both.'),
                    ('sam', 'On it: the pier first.'),
                    null,
                  ],
                );
              },
            );

            test(
              'then the second Post is refused, as no reply waits for Post.',
              () {
                expect(
                  again,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.invalid,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'no reply waits for Post',
                      ),
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open PR #76 by tove, closing #7, opened by mira, and the view showing #7\'s glance,',
      () {
        late HarborPulls harbor;
        late List<IssueGlance> glances;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor.putIssue(
            issueShape(
              repository: repository,
              number: 7,
              title: 'Provide moorings',
              at: opened,
              author: 'mira',
              body: 'Boats need somewhere to tie up.',
            ),
            modified: opened,
          );
          await harbor.put([pierPull('Closes #7')], updated: updated);
          glances = await harbor.watchIssue(7);
        });

        test(
          'when you write a reply, write it again and open Post\'s sheet, '
          'then the glance reads your last reply, and GitHub got no write.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'First thought.');
            await reviews.replyToIssue(harbor.projectId, 7, 'Last thought.');
            await reviews.issuePostSheet(harbor.projectId, 7);
            await until(
              () => glances.last.reply?.words == 'Last thought.',
              what: 'your last reply on #7\'s glance',
            );

            expect(
              [glances.last.reply?.words, harbor.github.writes],
              ['Last thought.', isEmpty],
            );
          },
        );

        group(
          'when you write a reply, "First thought.", a comment after it, "Last thought.", and the comment comes again, its answer lost,',
          () {
            late IssueGlance last;
            late List<String> kept;

            setUp(() async {
              final reviews = harbor.world.reviews;
              kept = [
                await reviews.replyToIssue(
                  harbor.projectId,
                  7,
                  'First thought.',
                ),
                for (var sent = 0; sent < 2; sent++)
                  await reviews.replyToIssue(
                    harbor.projectId,
                    7,
                    'Last thought.',
                    joins: true,
                  ),
              ];
              last = (await harbor.watchIssue(7)).last;
            });

            test(
              'then each is answered with what it was kept as, without what it joined (A804).',
              () {
                expect(kept, [
                  'First thought.',
                  'Last thought.',
                  'Last thought.',
                ]);
              },
            );

            test(
              'then one reply waits, the comment once under the first, a blank line between (A620).',
              () {
                expect(last.reply?.words, 'First thought.\n\nLast thought.');
              },
            );

            test('then GitHub got no write.', () {
              expect(harbor.github.writes, isEmpty);
            });
          },
        );

        test(
          'when you write a reply, discard it and open Post\'s sheet, '
          'then the glance reads no reply, the sheet is refused as none waits, and GitHub got no write.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'First thought.');
            await until(
              () => glances.last.reply?.words == 'First thought.',
              what: 'your reply on #7\'s glance',
            );
            await reviews.discardIssueReply(harbor.projectId, 7);
            await until(
              () => glances.last.reply == null,
              what: 'no reply on #7\'s glance',
            );
            final refusal = await reviews
                .issuePostSheet(harbor.projectId, 7)
                .then<Object?>((_) => null, onError: (Object error) => error);

            expect(
              [
                glances.last.reply,
                (refusal as AgentException?)?.message,
                harbor.github.writes,
              ],
              [null, 'no reply waits for Post', isEmpty],
            );
          },
        );

        test(
          'when you write a blank reply, '
          'then it\'s refused, and no reply waits.',
          () async {
            final refused = harbor.world.reviews.replyToIssue(
              harbor.projectId,
              7,
              '  \n ',
            );

            await expectLater(
              refused,
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'a reply needs its words',
                ),
              ),
            );
            expect(glances.last.reply, isNull);
          },
        );

        test(
          'when you write a reply, its sheet reads it, you change it, and Post sends the sheet\'s words, '
          'then Post is refused, as the reply changed, and nothing reaches GitHub.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'First thought.');
            final sheet = await reviews.issuePostSheet(harbor.projectId, 7);
            await reviews.replyToIssue(harbor.projectId, 7, 'Second thought.');

            await expectLater(
              reviews.postIssueReply(harbor.projectId, 7, words: sheet.words),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.message,
                  'message',
                  'Your reply changed since you read it, so nothing was posted. '
                      'Read it again, then post it.',
                ),
              ),
            );
            expect(harbor.github.writes, isEmpty);
          },
        );

        test(
          'when you write a reply, and GitHub refuses its Post with 422 "Validation Failed", '
          'then Post is refused in GitHub\'s words, and your reply stays your draft.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            harbor.github.answerNext(
              422,
              path: comments,
              body: {'message': 'Validation Failed', 'status': '422'},
            );
            Object? refusal;
            try {
              await reviews.postIssueReply(
                harbor.projectId,
                7,
                words: 'On it.',
              );
            } on AgentException catch (error) {
              refusal = error;
            }

            expect(
              [
                (refusal as AgentException?)?.kind,
                refusal?.message,
                glances.last.reply?.words,
              ],
              [
                AgentErrorKind.failed,
                contains('GitHub didn\'t take your reply'),
                'On it.',
              ],
            );
          },
        );

        test(
          'when you write a reply, GitHub takes its Post but loses its answer, and you Post again, '
          'then GitHub got your reply once, and no reply waits.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            harbor.github.loseNextAnswer(comments, taken: true);
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 7, words: 'On it.'),
              throwsA(isA<AgentException>()),
            );
            await reviews.postIssueReply(harbor.projectId, 7, words: 'On it.');
            await until(
              () => glances.last.reply == null,
              what: 'your reply gone from #7\'s glance',
            );

            expect(
              [
                for (final write in harbor.github.writes)
                  [write.path, write.body],
              ],
              [
                [
                  comments,
                  {'body': 'On it.'},
                ],
              ],
            );
          },
        );

        test(
          'when you write a reply, GitHub takes its Post but loses its answer, you keep the same words again, as Edit then Post reply unchanged does, and open Post\'s sheet, '
          'then the sheet is refused, as no reply waits, and GitHub got your reply once.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            harbor.github.loseNextAnswer(comments, taken: true);
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 7, words: 'On it.'),
              throwsA(isA<AgentException>()),
            );
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            String? refused;
            try {
              await reviews.issuePostSheet(harbor.projectId, 7);
            } on AgentException catch (error) {
              refused = error.message;
            }

            expect(
              [
                refused,
                for (final write in harbor.github.writes) write.body,
              ],
              [
                'no reply waits for Post',
                {'body': 'On it.'},
              ],
            );
          },
        );

        test(
          'when you write a reply, GitHub takes its Post but loses its answer, and you write new words before Post\'s sheet opens again, '
          'then the sheet offers your new words, and GitHub got the first once.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            harbor.github.loseNextAnswer(comments, taken: true);
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 7, words: 'On it.'),
              throwsA(isA<AgentException>()),
            );
            await reviews.replyToIssue(harbor.projectId, 7, 'Done: see #76.');
            final sheet = await reviews.issuePostSheet(harbor.projectId, 7);

            expect(
              [
                sheet.words,
                for (final write in harbor.github.writes) write.body,
              ],
              [
                'Done: see #76.',
                {'body': 'On it.'},
              ],
            );
          },
        );

        test(
          'when you write a reply, GitHub takes its Post but loses its answer, Post\'s sheet reads #7\'s comments as GitHub held them before it, and you Post again, '
          'then GitHub got your reply once, and no reply waits.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            harbor.github.loseNextAnswer(
              comments,
              taken: true,
              then: () =>
                  harbor.github.answerNext(304, path: '$comments?per_page=100'),
            );
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 7, words: 'On it.'),
              throwsA(isA<AgentException>()),
            );
            await reviews.issuePostSheet(harbor.projectId, 7);
            await reviews.postIssueReply(harbor.projectId, 7, words: 'On it.');
            await until(
              () => glances.last.reply == null,
              what: 'your reply gone from #7\'s glance',
            );

            expect(
              [for (final write in harbor.github.writes) write.body],
              [
                {'body': 'On it.'},
              ],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s issue #7 "Provide moorings", '
      'and your fork sam/harbor of it, its folder\'s remote fork, with its own #7 "Paint the fork\'s shed",',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.addFork('sam/harbor', remote: 'fork', updated: updated);
          harbor
            ..putIssue(
              issueShape(
                repository: repository,
                number: 7,
                title: 'Provide moorings',
                at: opened,
                author: 'mira',
              ),
              modified: opened,
            )
            ..putIssue(
              issueShape(
                repository: 'sam/harbor',
                number: 7,
                title: 'Paint the fork\'s shed',
                at: opened,
                author: 'sam',
              ),
              modified: opened,
              repository: 'sam/harbor',
            );
        });

        test(
          'when you reply to harbor\'s #7, pick sam/harbor, and open its #7\'s glance and Post\'s sheet there, '
          'then the glance reads no reply, and the sheet is refused, as none waits.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            final glance = (await harbor.watchIssue(7)).last;
            String? refused;
            try {
              await reviews.issuePostSheet(harbor.projectId, 7);
            } on AgentException catch (error) {
              refused = error.message;
            }

            expect(
              (glance.title, glance.reply?.words, refused),
              ('Paint the fork\'s shed', null, 'no reply waits for Post'),
            );
          },
        );

        test(
          'when you reply to harbor\'s #7, then to sam/harbor\'s once you picked it, and pick harbor-dev/harbor again, '
          'then each #7\'s glance reads its own reply.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 7, 'On it.');
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            await reviews.replyToIssue(harbor.projectId, 7, 'Blue, please.');
            final fork = (await harbor.watchIssue(7)).last;
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              repository,
            );
            final source = (await harbor.watchIssue(7)).last;

            expect(
              [
                for (final glance in [fork, source])
                  (glance.title, glance.reply?.words),
              ],
              [
                ('Paint the fork\'s shed', 'Blue, please.'),
                ('Provide moorings', 'On it.'),
              ],
            );
          },
        );

        test(
          'when a device shows harbor\'s #7 at a glance, and you pick sam/harbor, '
          'then its watch ends, for the app to open it again on sam/harbor\'s.',
          () async {
            final told = <IssueGlance>[];
            final ended = Completer<void>();
            final watching = harbor.world.reviews
                .issue(harbor.projectId, 7)
                .listen(told.add, onDone: ended.complete);
            addTearDown(watching.cancel);
            await until(() => told.isNotEmpty, what: 'harbor\'s #7 read');
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            await until(() => ended.isCompleted, what: 'the watch\'s end');

            expect(
              [for (final glance in told) glance.title],
              ['Provide moorings'],
            );
          },
        );

        test(
          'when a server from before replies named their repository kept yours to harbor\'s #7, and you pick sam/harbor, then harbor-dev/harbor again, '
          'then harbor\'s #7 alone reads it.',
          () async {
            await IssueReplyDraft.db.insertRow(
              sessionBuilder.build(),
              IssueReplyDraft(
                projectId: harbor.projectId,
                number: 7,
                words: 'On it.',
                writtenAt: opened,
              ),
            );
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              'sam/harbor',
            );
            final fork = (await harbor.watchIssue(7)).last;
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              repository,
            );
            final source = (await harbor.watchIssue(7)).last;

            expect(
              (fork.reply?.words, source.reply?.words),
              (null, 'On it.'),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
