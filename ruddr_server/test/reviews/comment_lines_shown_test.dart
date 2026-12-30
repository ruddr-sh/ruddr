import 'package:ruddr_client/github_lines.dart'
    show itsLinesChanged, suggestionCut;
import 'package:ruddr_server/src/decisions/decision_service.dart'
    show ReviewService;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';

/// A comment for GitHub goes on lines GitHub takes (A723; review.md, *What
/// Post review sends*): of those it was drafted on, the ones the PR's diff
/// shows in one hunk, where the review lands. One it shows none of stays a
/// draft, named on Post's sheet, and the rest goes.
void main() {
  withServerpod(
    'A comment for GitHub on the lines its diff shows',
    (sessionBuilder, endpoints) {
      const api = PullOnGitHub.api;

      /// PR acme/rocket-sled#7 on lib/sled.dart, 40 lines long, changed by
      /// [commits], its review read by a device.
      Future<PullOnGitHub> sledRead(
        List<({String message, Map<int, String> lines})> commits,
      ) async {
        final pull = await pullOnGitHub(
          sessionBuilder,
          author: 'sled-maker',
          description: 'Softer brakes for the hill.',
          commits: commits,
          long: 40,
        );
        await pull.open();
        await pull.readByDevice();
        return pull;
      }

      /// Your comment [text] drafted for GitHub on lib/sled.dart's [lines] at
      /// [address].
      Future<void> commentOn(
        PullOnGitHub pull,
        String lines,
        String text, {
        required String address,
      }) => pull.world.reviews.commentOnLines(
        pull.pageId,
        'lib/sled.dart:$lines',
        address,
        text,
      );

      /// Posts [pull]'s review with Comment, as [sheet] shows it.
      Future<void> post(PullOnGitHub pull, ReviewPostSheet sheet) => pull
          .world
          .reviews
          .post(pull.pageId, ReviewVerdict.comment, '', sheet.stamp);

      /// The comments [pull]'s Post sent in its review: their lines, side and
      /// words.
      List<String> sentIn(PullOnGitHub pull) => [
        for (final write in pull.github.writes)
          if (write.path == '$api/pulls/7/reviews')
            for (final comment in write.body['comments']! as List<Object?>)
              if (comment case {
                'line': final int line,
                'side': final String side,
                'body': final String body,
              })
                '${(comment as Map)['start_line'] ?? line}–$line $side "$body"',
      ];

      /// The words of each draft that still waits in [pull]'s review.
      Future<List<String>> draftsIn(PullOnGitHub pull) async => [
        for (final comment in (await pull.world.reviews.postSheet(
          pull.pageId,
        )).review.comments)
          comment.body,
      ];

      group(
        'Given a PR that changes lib/sled.dart\'s lines 10 and 30, so that GitHub shows its lines 7 to 13 and 27 to 33, with your comments "Inside." drafted on lines 8 to 11, "Half out." on 4 to 8, "Across." on 12 to 31 and "All out." on 20,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (
                message: 'feat: Tune the brakes',
                lines: {10: 'brakes 10', 30: 'brakes 30'},
              ),
            ]);
            await commentOn(pull, '8-11', 'Inside.', address: pull.head);
            await commentOn(pull, '4-8', 'Half out.', address: pull.head);
            await commentOn(pull, '12-31', 'Across.', address: pull.head);
            await commentOn(pull, '20', 'All out.', address: pull.head);
          });

          group('when Post\'s sheet opens and you Post it with Comment,', () {
            late ReviewPostSheet sheet;
            late List<String> left;

            setUpAll(() async {
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              await post(pull, sheet);
              left = await draftsIn(pull);
            });

            test(
              'then the sheet names "All out." alone as one GitHub shows no line of (A723).',
              () {
                expect(
                  [
                    for (final comment in sheet.review.comments)
                      if (comment.outside ?? false)
                        '${comment.line} ${comment.body}',
                  ],
                  ['20 All out.'],
                );
              },
            );

            test(
              'then GitHub gets the other three, each on the lines it shows of its own, in the change that shows most of them (A723).',
              () {
                expect(
                  sentIn(pull),
                  unorderedEquals([
                    '7–8 RIGHT "Half out."',
                    '8–11 RIGHT "Inside."',
                    '27–31 RIGHT "Across."',
                  ]),
                );
              },
            );

            test('then "All out." waits still, a draft (A723).', () {
              expect(left, ['All out.']);
            });
          });
        },
      );

      group(
        'Given a PR that puts three lines in place of lib/sled.dart\'s line 10 and changes line 30, so that GitHub shows lines 27 to 33 of the base as 29 to 35 of the head, with "Why drop it?" drafted on the base\'s lines 26 to 28,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (
                message: 'feat: Tune the brakes',
                lines: {
                  10: 'brakes 10\nbrakes 10b\nbrakes 10c',
                  30: 'brakes 30',
                },
              ),
            ]);
            await commentOn(pull, '26-28', 'Why drop it?', address: pull.main);
          });

          test(
            'when Post\'s sheet opens and you Post it with Comment, '
            'then GitHub gets it on the base\'s lines 27 to 28 (A723).',
            () async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);
              await post(pull, sheet);

              expect(sentIn(pull), ['27–28 LEFT "Why drop it?"']);
            },
          );
        },
      );

      group(
        'Given a PR whose first commit changes lib/sled.dart\'s line 10, "Near ten." drafted on line 8 at it, and whose second puts line 10 back and changes line 30, "Near thirty." drafted on line 30 at that,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
              (
                message: 'feat: Tune the grip instead',
                lines: {10: 'line 10', 30: 'grip 30'},
              ),
            ]);
            final [brakes, grip] = pull.commits;
            await commentOn(pull, '8', 'Near ten.', address: brakes);
            await commentOn(pull, '30', 'Near thirty.', address: grip);
          });

          group('when Post\'s sheet opens and you Post it with Comment,', () {
            late ReviewPostSheet sheet;

            setUpAll(() async {
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              await post(pull, sheet);
            });

            test(
              'then the sheet names "Near ten." as one GitHub shows no line of any more (A723).',
              () {
                expect(
                  [
                    for (final comment in sheet.review.comments)
                      '${comment.body} ${comment.outside}',
                  ],
                  ['Near ten. true', 'Near thirty. false'],
                );
              },
            );

            test('then GitHub gets "Near thirty." alone (A723).', () {
              expect(sentIn(pull), ['30–30 RIGHT "Near thirty."']);
            });
          });
        },
      );

      group(
        'Given a PR that changes lib/sled.dart\'s lines 10 and 30, "Near ten." and "Near thirty." drafted on the base\'s lines 10 and 30, and a commit pushed since that puts line 10 back, which GitHub has and the review has not read,',
        () {
          late PullOnGitHub pull;
          late String back;

          setUpAll(() async {
            pull = await sledRead([
              (
                message: 'feat: Tune the brakes',
                lines: {10: 'brakes 10', 30: 'brakes 30'},
              ),
            ]);
            await commentOn(pull, '10', 'Near ten.', address: pull.main);
            await commentOn(pull, '30', 'Near thirty.', address: pull.main);
            back = await commitChanges(
              pull.checkout,
              'fix: Leave line 10 as it was',
              branch: 'brakes',
              at: '2026-11-29T10:00:00Z',
              files: {
                'lib/sled.dart': numberedLines(40, replaced: {30: 'brakes 30'}),
              },
            );
            await pushTo(pull.checkout, pull.bare, back, 'refs/pull/7/head');
            pull.github
              ..put('$api/pulls/7', {
                ...pull.shape,
                'head': {
                  ...pull.shape['head']! as Map<String, Object?>,
                  'sha': back,
                },
                'commits': 2,
              }, modified: DateTime.utc(2026, 11, 29, 10))
              ..putList('$api/pulls/7/commits', [
                ...pull.commitShapes,
                pullCommitShape(
                  back,
                  parent: pull.head,
                  message: 'fix: Leave line 10 as it was',
                  author: 'sled-maker',
                  at: DateTime.utc(2026, 11, 29, 10),
                ),
              ], modified: DateTime.utc(2026, 11, 29, 10));
          });

          group('when Post\'s sheet opens and you Post it with Comment,', () {
            late ReviewPostSheet sheet;

            setUpAll(() async {
              sheet = await pull.world.reviews.postSheet(pull.pageId);
              await post(pull, sheet);
            });

            test(
              'then the sheet names "Near ten." as one GitHub shows no line of (A723).',
              () {
                expect(
                  [
                    for (final comment in sheet.review.comments)
                      '${comment.body} ${comment.outside}',
                  ],
                  ['Near ten. true', 'Near thirty. false'],
                );
              },
            );

            test(
              'then GitHub gets "Near thirty." alone, on the commit pushed (A723).',
              () {
                expect(
                  (
                    on: pull.github.writes.single.body['commit_id'],
                    sent: sentIn(pull).join(),
                  ),
                  (on: back, sent: '30–30 LEFT "Near thirty."'),
                );
              },
            );
          });
        },
      );

      group(
        'Given a PR over main whose first commit changes lib/sled.dart\'s line 30 and whose second line 10, "On the grip." drafted on line 30 and "On the brakes." on line 10, and Post\'s sheet read,',
        () {
          late PullOnGitHub pull;
          late ReviewPostSheet sheet;

          setUpAll(() async {
            pull = await sledRead([
              (message: 'feat: Tune the grip', lines: {30: 'grip 30'}),
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
            ]);
            await commentOn(pull, '30', 'On the grip.', address: pull.head);
            await commentOn(pull, '10', 'On the brakes.', address: pull.head);
            sheet = await pull.world.reviews.postSheet(pull.pageId);
          });

          group(
            'when main takes the first commit, and you Post what the sheet showed,',
            () {
              String? refused;
              late ReviewPostSheet again;

              setUpAll(() async {
                final grip = pull.commits.first;
                await pushTo(
                  pull.checkout,
                  pull.bare,
                  grip,
                  'refs/heads/main',
                );
                pull.github.put('$api/git/ref/heads/main', {
                  'ref': 'refs/heads/main',
                  'object': {'sha': grip, 'type': 'commit'},
                }, modified: DateTime.utc(2026, 11, 29, 12));
                try {
                  await post(pull, sheet);
                } on AgentException catch (error) {
                  refused = error.message;
                }
                again = await pull.world.reviews.postSheet(pull.pageId);
              });

              test(
                'then Post stops, as the lines your comments go on moved, and GitHub gets nothing (A723).',
                () {
                  expect(
                    (why: refused, got: pull.github.writes.length),
                    (
                      why:
                          'the lines your comments go on moved since you read '
                          'them: Post sent nothing',
                      got: 0,
                    ),
                  );
                },
              );

              test(
                'then the sheet read again names "On the grip." as one GitHub shows no line of (A723).',
                () {
                  expect(
                    [
                      for (final comment in again.review.comments)
                        '${comment.body} ${comment.outside}',
                    ],
                    ['On the brakes. false', 'On the grip. true'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a PR over main whose first commit adds a line at lib/sled.dart\'s top and whose second changes its line 10, no comment of yours on it,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (message: 'docs: Say what it is', lines: {1: 'a sled\nline 1'}),
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
            ]);
          });

          test(
            'when main takes the first commit, and you Add single comment "Why drop it?" on the removed line 10 as main had it, '
            'then GitHub gets it on line 11, where the base has that line now (A723).',
            () async {
              final top = pull.commits.first;
              await pushTo(pull.checkout, pull.bare, top, 'refs/heads/main');
              pull.github.put('$api/git/ref/heads/main', {
                'ref': 'refs/heads/main',
                'object': {'sha': top, 'type': 'commit'},
              }, modified: DateTime.utc(2026, 11, 29, 12));

              await pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:10',
                pull.main,
                'Why drop it?',
                sendId: 's1',
              );

              final sent = pull.github.writes.single.body;
              expect('${sent['line']} ${sent['side']}', '11 LEFT');
            },
          );
        },
      );

      group(
        'Given a PR that puts over 1 MB in lib/sled.dart\'s line 10, more than a review shows of a file, "Near it." drafted on line 8 and "Far from it." on line 20,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (
                message: 'feat: Hold the whole hill',
                lines: {10: 'x' * (ReviewService.foldPastBytes + 1)},
              ),
            ]);
            await commentOn(pull, '8', 'Near it.', address: pull.head);
            await commentOn(pull, '20', 'Far from it.', address: pull.head);
          });

          test(
            'when Post\'s sheet opens, '
            'then it names the one on line 20 alone as one GitHub shows no line of (A723).',
            () async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);

              expect(
                [
                  for (final comment in sheet.review.comments)
                    '${comment.body} ${comment.outside}',
                ],
                ['Near it. false', 'Far from it. true'],
              );
            },
          );
        },
      );

      group(
        'Given a PR that changes lib/sled.dart\'s line 10, your note on line 20, and the comment "Is it used?" its agent drafted in it,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
            ]);
            final note = await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: 'lib/sled.dart:20',
              element: '',
              address: pull.head,
              text: 'Still used?',
            );
            await pull.world.pages.draft(
              pull.first.token,
              '${PullOnGitHub.topic}/${note.id}',
              'Is it used?',
            );
          });

          test(
            'when Post\'s sheet opens, '
            'then it names the agent\'s draft as one GitHub shows no line of (A723).',
            () async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);

              expect(
                [
                  for (final comment in sheet.review.comments)
                    '${comment.body} ${comment.outside}',
                ],
                ['Is it used? true'],
              );
            },
          );
        },
      );

      group(
        'Given a PR that changes lib/sled.dart\'s line 10, so that GitHub shows its lines 7 to 13, and a suggestion of yours drafted on lines 4 to 8,',
        () {
          late PullOnGitHub pull;

          setUpAll(() async {
            pull = await sledRead([
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
            ]);
            await commentOn(
              pull,
              '4-8',
              '```suggestion\none line\n```',
              address: pull.head,
            );
          });

          test(
            'when Post\'s sheet opens, '
            'then it names the suggestion on its own lines, as one GitHub shows only lines 7 to 8 of (A723).',
            () async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);

              expect(
                [
                  for (final comment in sheet.review.comments)
                    (
                      on: '${comment.startLine}–${comment.line}',
                      outside: comment.outside,
                      shown: '${comment.shownFirst}–${comment.shownLast}',
                    ),
                ],
                [(on: '4–8', outside: true, shown: '7–8')],
              );
            },
          );
        },
      );

      group(
        'Given a PR that changes lib/sled.dart\'s line 10, so that GitHub shows its lines 7 to 13, no comment of yours on it,',
        () {
          late PullOnGitHub pull;

          setUp(() async {
            pull = await sledRead([
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
            ]);
          });

          test(
            'when you Add single comment, a suggestion on lines 4 to 8, '
            'then it is refused by the lines GitHub shows, and GitHub gets nothing (A723).',
            () async {
              String? refused;
              try {
                await pull.world.reviews.commentOnLinesNow(
                  pull.pageId,
                  'lib/sled.dart:4-8',
                  pull.head,
                  '```suggestion\none line\n```',
                  sendId: 's1',
                );
              } on AgentException catch (error) {
                refused = error.message;
              }

              expect(
                (
                  why: refused?.startsWith(suggestionCut(7, 8)),
                  got: pull.github.writes.length,
                ),
                (why: true, got: 0),
              );
            },
          );

          /// What GitHub got of your single comments, by their lines.
          List<String> singles() => [
            for (final write in pull.github.writes)
              if (write.path == '$api/pulls/7/comments')
                '${write.body['start_line']}–${write.body['line']}',
          ];

          test(
            'when you Add single comment "Half out." on lines 4 to 8, '
            'then GitHub gets it on lines 7 to 8 (A723).',
            () async {
              await pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:4-8',
                pull.head,
                'Half out.',
                sendId: 's1',
              );

              expect(singles(), ['7–8']);
            },
          );

          test(
            'when you Add single comment "All out." on line 20, '
            'then it is refused, GitHub gets nothing, and it stays a draft in your review (A723).',
            () async {
              Object? refused;
              try {
                await pull.world.reviews.commentOnLinesNow(
                  pull.pageId,
                  'lib/sled.dart:20',
                  pull.head,
                  'All out.',
                  sendId: 's1',
                );
              } on AgentException catch (error) {
                refused = error.kind;
              }

              expect(
                [refused, singles(), await draftsIn(pull)],
                [
                  AgentErrorKind.invalid,
                  isEmpty,
                  ['All out.'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a PR that changes lib/sled.dart\'s line 10 and then its line 11, its review read, no comment of yours on it,',
        () {
          late PullOnGitHub pull;

          setUp(() async {
            pull = await sledRead([
              (message: 'feat: Tune the brakes', lines: {10: 'brakes 10'}),
              (message: 'feat: Tune the grip', lines: {11: 'grip 11'}),
            ]);
            final [brakes, grip] = pull.commits;
            pull.github.putCompare('$api/compare/$brakes...$grip', {
              ...compareShape(
                base: brakes,
                head: grip,
                behind: 0,
                commits: [pull.commitShapes.last],
              ),
              'files': [
                {'filename': 'lib/sled.dart', 'status': 'modified'},
              ],
            }, modified: DateTime.utc(2026, 11, 29, 10));
          });

          test(
            'when you Add single comment, a suggestion on line 11 as you read it at the first commit, '
            'then it is refused as its lines changed, GitHub gets nothing, and it stays a draft in your review (A723).',
            () async {
              String? refused;
              try {
                await pull.world.reviews.commentOnLinesNow(
                  pull.pageId,
                  'lib/sled.dart:11',
                  pull.commits.first,
                  '```suggestion\none line\n```',
                  sendId: 's1',
                );
              } on AgentException catch (error) {
                refused = error.message;
              }

              expect(
                (
                  why: refused?.startsWith(itsLinesChanged),
                  got: pull.github.writes.length,
                  waits: (await draftsIn(pull)).join(),
                ),
                (why: true, got: 0, waits: '```suggestion\none line\n```'),
              );
            },
          );

          test(
            'when you Add single comment, a suggestion on line 10 as you read it at the first commit, '
            'then GitHub gets it on line 10 of that commit (A723).',
            () async {
              await pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:10',
                pull.commits.first,
                '```suggestion\none line\n```',
                sendId: 's1',
              );

              final sent = pull.github.writes.single.body;
              expect(
                (line: sent['line'], at: sent['commit_id']),
                (line: 10, at: pull.commits.first),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
