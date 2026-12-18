import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart' show agentError, failureOf;
import '../github/support/pull_shapes.dart' show reviewCommentShape;
import 'support/pull_on_github.dart';

/// A comment on a PR's lines posts as GitHub does (S516; review.md, A
/// note's card: "A comment posts as GitHub does: Add single comment now,
/// or Start a review, which Post review sends. Once a review waits, Add
/// review comment"): Start a review, or Add review comment, drafts it into
/// your review, on its file, its lines and their side, which Post review
/// sends; Add single comment posts it now, alone, as its own Post, and the
/// review's next read brings its thread; Draft comment asks the agent for
/// it. Each takes the app's id for it once. Blank words, and a review of
/// no PR, are refused. To a fake GitHub alone.
void main() {
  withServerpod('A comment on a PR\'s lines', (sessionBuilder, endpoints) {
    const api = PullOnGitHub.api;
    const topic = PullOnGitHub.topic;

    /// PR acme/rocket-sled#7, one commit changing lib/sled.dart's line 2,
    /// its decisions typing your notes into its agent with [typesNotes].
    Future<PullOnGitHub> brakesPull({bool typesNotes = false}) => pullOnGitHub(
      sessionBuilder,
      author: 'sled-maker',
      description: 'Softer brakes for the hill.',
      commits: [
        (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
      ],
      typesNotes: typesNotes,
    );

    /// [pull]'s review's thread, as the page keeps it.
    List<Map<String, Object?>> threadOf(PullOnGitHub pull) =>
        pull.world.pageThreadOf(pull.first, topic);

    /// Each entry of [pull]'s review's thread, as its kind, its id, the
    /// note it's in, its file and lines, its words, whether it's yours,
    /// and what GitHub made of a posted one.
    List<(Object?, Object?, Object?, Object?, Object?, Object?, Object?)>
    entriesOf(PullOnGitHub pull) => [
      for (final entry in threadOf(pull))
        (
          entry['kind'],
          entry['id'],
          entry['note'],
          entry['path'],
          entry['text'],
          entry['yours'],
          entry['github'],
        ),
    ];

    /// Each comment of [sheet]'s review: its note, its file, its lines and
    /// their side, and its words.
    List<(String?, String, int?, int?, ReviewSide, String)> commentsOf(
      ReviewPostSheet sheet,
    ) => [
      for (final comment in sheet.review.comments)
        (
          comment.note,
          comment.path,
          comment.startLine,
          comment.line,
          comment.side,
          comment.body,
        ),
    ];

    /// The GitHub parts [events] last told.
    ReviewGitHub lastToldIn(List<ReviewEvent> events) => events
        .lastWhere((event) => event.kind == ReviewEventKind.github)
        .github!;

    group('Given the PR\'s review read by a device, with no review waiting,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await brakesPull();
        RuddrServices.decisions = pull.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        await pull.open();
        await pull.readByDevice();
      });

      group(
        'when you Start a review with "Name this constant." on lib/sled.dart:2 at its head, '
        'and Post\'s sheet opens,',
        () {
          late PageEntry started;
          late ReviewPostSheet sheet;
          late List<
            (Object?, Object?, Object?, Object?, Object?, Object?, Object?)
          >
          entries;
          late List<Object?> writes;

          setUpAll(() async {
            started = await endpoints.reviews.commentOnLines(
              asOwner(sessionBuilder),
              pull.pageId,
              'lib/sled.dart:2',
              pull.head,
              'Name this constant.',
            );
            sheet = await pull.world.reviews.postSheet(pull.pageId);
            entries = entriesOf(pull);
            writes = [...pull.github.writes];
          });

          test(
            'then the sheet\'s review, none begun on GitHub, holds your comment on lib/sled.dart\'s line 2, on the head\'s side, on the head.',
            () {
              expect(
                [
                  sheet.review.pendingId,
                  sheet.review.commit,
                  commentsOf(sheet),
                ],
                [
                  null,
                  pull.head,
                  [
                    (
                      'n1',
                      'lib/sled.dart',
                      null,
                      2,
                      ReviewSide.head,
                      'Name this constant.',
                    ),
                  ],
                ],
              );
            },
          );

          test(
            'then the review\'s thread holds a note on lib/sled.dart:2 with no words of yours, then your draft in it, marked yours.',
            () {
              expect(entries, [
                ('note', 'n1', null, 'lib/sled.dart:2', '', null, null),
                (
                  'draft',
                  'n2',
                  'n1',
                  null,
                  'Name this constant.',
                  true,
                  null,
                ),
              ]);
            },
          );

          test('then the call answers with your draft\'s entry.', () {
            expect(
              (started.kind, started.id, started.note, started.text),
              (PageEntryKind.draft, 'n2', 'n1', 'Name this constant.'),
            );
          });

          test('then GitHub got no write.', () {
            expect(writes, isEmpty);
          });

          group(
            'and you Add review comment "Why 4?" on lib/sled.dart:4 at its head, '
            'and Post\'s sheet opens again,',
            () {
              late ReviewPostSheet again;

              setUpAll(() async {
                await pull.world.reviews.commentOnLines(
                  pull.pageId,
                  'lib/sled.dart:4',
                  pull.head,
                  'Why 4?',
                );
                again = await pull.world.reviews.postSheet(pull.pageId);
              });

              test(
                'then the sheet\'s one review holds both comments, by their lines.',
                () {
                  expect(commentsOf(again), [
                    (
                      'n1',
                      'lib/sled.dart',
                      null,
                      2,
                      ReviewSide.head,
                      'Name this constant.',
                    ),
                    (
                      'n3',
                      'lib/sled.dart',
                      null,
                      4,
                      ReviewSide.head,
                      'Why 4?',
                    ),
                  ]);
                },
              );
            },
          );
        },
      );
    });

    group('Given the PR\'s review read by a device, with no review waiting,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await brakesPull();
        await pull.open();
        await pull.readByDevice();
      });

      group(
        'when you Start a review with "These two." on lib/sled.dart:2-3 at its head, '
        'and Post it with Comment,',
        () {
          setUpAll(() async {
            await pull.world.reviews.commentOnLines(
              pull.pageId,
              'lib/sled.dart:2-3',
              pull.head,
              'These two.',
            );
            final sheet = await pull.world.reviews.postSheet(pull.pageId);
            await pull.world.reviews.post(
              pull.pageId,
              ReviewVerdict.comment,
              '',
              sheet.stamp,
            );
          });

          test(
            'then GitHub got one review on the head, its comment on lib/sled.dart\'s lines 2 to 3, each on the right side.',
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
                      'event': 'COMMENT',
                      'comments': [
                        {
                          'path': 'lib/sled.dart',
                          'line': 3,
                          'side': 'RIGHT',
                          'start_line': 2,
                          'start_side': 'RIGHT',
                          'body': 'These two.',
                        },
                      ],
                    },
                  ],
                ],
              );
            },
          );
        },
      );
    });

    group('Given the PR\'s review read by a device, with no review waiting,', () {
      late PullOnGitHub pull;
      late List<ReviewEvent> events;

      setUpAll(() async {
        pull = await brakesPull();
        RuddrServices.decisions = pull.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        await pull.open();
        events = await pull.readByDevice();
      });

      group(
        'when you Add single comment "Name this constant." on lib/sled.dart:2 at its head, with the app\'s id s1, '
        'and the review\'s GitHub parts are read again,',
        () {
          late PageEntry added;
          late ReviewGitHub told;
          late List<({String path, Map<String, Object?> body})> writes;
          late List<
            (Object?, Object?, Object?, Object?, Object?, Object?, Object?)
          >
          entries;

          setUpAll(() async {
            added = await endpoints.reviews.commentOnLinesNow(
              asOwner(sessionBuilder),
              pull.pageId,
              'lib/sled.dart:2',
              pull.head,
              'Name this constant.',
              sendId: 's1',
            );
            await until(
              () => lastToldIn(events).threads.isNotEmpty,
              what: 'the comment\'s thread read from GitHub',
            );
            told = lastToldIn(events);
            writes = [...pull.github.writes];
            entries = entriesOf(pull);
          });

          test(
            'then GitHub got your comment alone, no review, on lib/sled.dart\'s line 2 of the head, on the head\'s side.',
            () {
              expect(
                [
                  for (final write in writes) [write.path, write.body],
                ],
                [
                  [
                    '$api/pulls/7/comments',
                    {
                      'commit_id': pull.head,
                      'path': 'lib/sled.dart',
                      'line': 2,
                      'side': 'RIGHT',
                      'body': 'Name this constant.',
                    },
                  ],
                ],
              );
            },
          );

          test(
            'then the device is told its thread on GitHub, on lib/sled.dart:2, your comment in it.',
            () {
              expect(
                [
                  for (final thread in told.threads)
                    [
                      thread.id,
                      thread.path,
                      thread.line,
                      [
                        for (final comment in thread.comments)
                          (comment.who, comment.body),
                      ],
                    ],
                ],
                [
                  [
                    9001,
                    'lib/sled.dart',
                    2,
                    [('you', 'Name this constant.')],
                  ],
                ],
              );
            },
          );

          test(
            'then the review\'s thread holds your note on its lines, your draft, and its posting as GitHub\'s comment 9001.',
            () {
              expect(entries, [
                ('note', 'n1', null, 'lib/sled.dart:2', '', null, null),
                (
                  'draft',
                  'n2',
                  'n1',
                  null,
                  'Name this constant.',
                  true,
                  null,
                ),
                ('posted', null, 'n1', null, null, null, 9001),
              ]);
            },
          );

          test('then the call answers with your draft\'s entry.', () {
            expect(
              (added.kind, added.id, added.note, added.sendId),
              (PageEntryKind.draft, 'n2', 'n1', 's1'),
            );
          });

          group('and you send it again with s1, its answer lost,', () {
            late PageEntry again;

            setUpAll(() async {
              again = await endpoints.reviews.commentOnLinesNow(
                asOwner(sessionBuilder),
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Name this constant.',
                sendId: 's1',
              );
            });

            test('then GitHub got the one comment still.', () {
              expect(
                [for (final write in pull.github.writes) write.path],
                ['$api/pulls/7/comments'],
              );
            });

            test('then it answers with the first send\'s draft.', () {
              expect((again.id, again.note), ('n2', 'n1'));
            });
          });
        },
      );
    });

    group(
      'Given the PR\'s review read by a device, and your Start a review "Name this constant." on lib/sled.dart:2 at its head, sent with the app\'s id s1,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.commentOnLines(
            pull.pageId,
            'lib/sled.dart:2',
            pull.head,
            'Name this constant.',
            sendId: 's1',
          );
        });

        group(
          'when you send it again with s1, its answer lost, as "Other words.",',
          () {
            late PageEntry again;

            setUpAll(() async {
              again = await pull.world.reviews.commentOnLines(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Other words.',
                sendId: 's1',
              );
            });

            test('then it answers with the first send\'s draft.', () {
              expect(
                (again.id, again.note, again.text),
                ('n2', 'n1', 'Name this constant.'),
              );
            });

            test(
              'then the review\'s thread holds the one note and its draft.',
              () {
                expect(entriesOf(pull), [
                  ('note', 'n1', null, 'lib/sled.dart:2', '', null, null),
                  (
                    'draft',
                    'n2',
                    'n1',
                    null,
                    'Name this constant.',
                    true,
                    null,
                  ),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, GitHub refusing the next single comment with 422 "Validation Failed",',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          await pull.open();
          await pull.readByDevice();
          pull.github.answerNext(
            422,
            path: '$api/pulls/7/comments',
            body: {'message': 'Validation Failed'},
          );
        });

        group(
          'when you Add single comment "Name this constant." on lib/sled.dart:2 at its head, '
          'and Post\'s sheet opens,',
          () {
            late Object? failure;
            late ReviewPostSheet sheet;

            setUpAll(() async {
              failure = await failureOf(
                () => pull.world.reviews.commentOnLinesNow(
                  pull.pageId,
                  'lib/sled.dart:2',
                  pull.head,
                  'Name this constant.',
                ),
              );
              sheet = await pull.world.reviews.postSheet(pull.pageId);
            });

            test(
              'then the call fails in GitHub\'s words, saying the comment stays a draft in your review.',
              () {
                expect(
                  failure,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.failed,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        allOf(
                          startsWith(
                            'GitHub didn\'t take your comment on '
                            'lib/sled.dart:2: ',
                          ),
                          contains('Validation Failed'),
                          endsWith('. It stays a draft in your review'),
                        ),
                      ),
                );
              },
            );

            test('then Post\'s sheet holds it, for your review.', () {
              expect(commentsOf(sheet), [
                (
                  'n1',
                  'lib/sled.dart',
                  null,
                  2,
                  ReviewSide.head,
                  'Name this constant.',
                ),
              ]);
            });
          },
        );
      },
    );

    group('Given the PR\'s review read by a device,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await brakesPull();
        await pull.open();
        await pull.readByDevice();
      });

      group(
        'when you Add single comment "Name this constant." on lib/sled.dart:2 at its head, GitHub taking it and losing its answer on its way back, '
        'and Post\'s sheet opens,',
        () {
          late Object? failure;
          late ReviewPostSheet sheet;

          setUpAll(() async {
            pull.github.loseNextAnswer('$api/pulls/7/comments', taken: true);
            failure = await failureOf(
              () => pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Name this constant.',
              ),
            );
            sheet = await pull.world.reviews.postSheet(pull.pageId);
          });

          test(
            'then the call says GitHub may have taken it, and that your next Post review looks for it first.',
            () {
              expect(
                failure,
                agentError(
                  AgentErrorKind.failed,
                  'GitHub didn\'t answer, so it may have taken your comment '
                  'on lib/sled.dart:2. Your next Post review looks for it '
                  'first',
                ),
              );
            },
          );

          test(
            'then the sheet, having found it on GitHub, offers no comment.',
            () {
              expect(commentsOf(sheet), isEmpty);
            },
          );

          test(
            'then the review\'s thread marks it posted, as GitHub\'s comment 9001.',
            () {
              expect(
                [
                  for (final entry in threadOf(pull))
                    if (entry['kind'] == 'posted')
                      (entry['note'], entry['sent'], entry['github']),
                ],
                [('n1', 'n2', 9001)],
              );
            },
          );
        },
      );
    });

    group(
      'Given the PR\'s review read by a device, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull(typesNotes: true);
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          await pull.open();
          await pull.readByDevice();
        });

        group(
          'when you ask Draft comment "Say why 2." on lib/sled.dart:2 at its head, and send the notes, '
          'and its agent drafts "Two grips the hill." with `ruddr note draft`, and Post\'s sheet opens,',
          () {
            late String given;
            late ReviewPostSheet sheet;

            setUpAll(() async {
              await endpoints.reviews.draftOnLines(
                asOwner(sessionBuilder),
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Say why 2.',
              );
              await pull.world.pages.sendNotes(pull.pageId);
              given = await pull.world.nextWatch(pull.first);
              await endpoints.pages.draft(
                asAgent(sessionBuilder),
                pull.first.token,
                '$topic/n1',
                'Two grips the hill.',
              );
              sheet = await pull.world.reviews.postSheet(pull.pageId);
            });

            test(
              'then its agent is given your note on those lines, with the call that drafts your comment.',
              () {
                expect(
                  given,
                  startsWith(
                    '$topic page note n1 on lib/sled.dart:2 at '
                    '${pull.head.substring(0, 7)} · “Say why 2.”',
                  ),
                );
                expect(
                  given,
                  endsWith(
                    '  Draft comment: draft it for GitHub with `ruddr note '
                    'draft $topic/n1`; it waits for the owner\'s Post review.',
                  ),
                );
              },
            );

            test(
              'then Post\'s sheet holds its agent\'s draft as your comment on lib/sled.dart:2.',
              () {
                expect(commentsOf(sheet), [
                  (
                    'n1',
                    'lib/sled.dart',
                    null,
                    2,
                    ReviewSide.head,
                    'Two grips the hill.',
                  ),
                ]);
              },
            );

            test('then GitHub got no write.', () {
              expect(pull.github.writes, isEmpty);
            });
          },
        );
      },
    );

    group('Given the PR\'s review read by a device,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await brakesPull();
        await pull.open();
        await pull.readByDevice();
      });

      group(
        'when you Add single comment "Name this constant." on lib/sled.dart:2 at its head, its send lost before GitHub took it, '
        'and you write the same words on its line 4 on GitHub meanwhile, and Post\'s sheet opens,',
        () {
          late ReviewPostSheet sheet;
          late List<(Object?, Object?, Object?)> posted;

          setUpAll(() async {
            pull.github.loseNextAnswer(
              '$api/pulls/7/comments',
              taken: false,
              then: () => pull.github.putList('$api/pulls/7/comments', [
                reviewCommentShape(
                  id: 501,
                  review: 51,
                  who: 'you',
                  at: DateTime.utc(2026, 11, 29, 12),
                  body: 'Name this constant.',
                  path: 'lib/sled.dart',
                  line: 4,
                  commit: pull.head,
                  repository: PullOnGitHub.repository,
                  number: 7,
                ),
              ], modified: DateTime.utc(2026, 11, 29, 12)),
            );
            await failureOf(
              () => pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Name this constant.',
              ),
            );
            sheet = await pull.world.reviews.postSheet(pull.pageId);
            posted = [
              for (final entry in threadOf(pull))
                if (entry['kind'] == 'posted')
                  (entry['note'], entry['sent'], entry['github']),
            ];
          });

          test(
            'then the sheet still offers your comment on line 2, for your review.',
            () {
              expect(commentsOf(sheet), [
                (
                  'n1',
                  'lib/sled.dart',
                  null,
                  2,
                  ReviewSide.head,
                  'Name this constant.',
                ),
              ]);
            },
          );

          test('then nothing is marked posted.', () {
            expect(posted, isEmpty);
          });
        },
      );
    });

    group(
      'Given the PR\'s review read by a device, its PR merged on GitHub since that read,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull();
          await pull.open();
          await pull.readByDevice();
          pull.closeOnGitHub(at: DateTime.utc(2026, 11, 29, 13), merged: true);
        });

        test(
          'when you Add single comment "Name this constant." on lib/sled.dart:2 at its head, '
          'then it\'s refused, as the PR merged, and GitHub gets no write.',
          () async {
            final failure = await failureOf(
              () => pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Name this constant.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'the PR is merged, so its review closes and Add single '
                'comment sent nothing: see it on GitHub at ${PullOnGitHub.url}',
              ),
            );
            expect(pull.github.writes, isEmpty);
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, its decisions typing your notes into its agent,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesPull(typesNotes: true);
          await pull.open();
          await pull.readByDevice();
        });

        group(
          'when you ask Draft comment "Say why 2." on lib/sled.dart:2 at its head with the app\'s id s1, '
          'and send it again with s1, its answer lost, and send the notes,',
          () {
            late PageEntry first;
            late PageEntry again;
            late List<(Object?, Object?, Object?)> entries;
            late String given;

            setUpAll(() async {
              Future<PageEntry> ask() => pull.world.reviews.draftOnLines(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                'Say why 2.',
                sendId: 's1',
              );
              first = await ask();
              again = await ask();
              await pull.world.pages.sendNotes(pull.pageId);
              given = await pull.world.nextWatch(pull.first);
              entries = [
                for (final entry in threadOf(pull))
                  (entry['kind'], entry['id'], entry['draft']),
              ];
            });

            test('then the second send answers with the first\'s note.', () {
              expect((again.id, again.sendId), (first.id, 's1'));
            });

            test(
              'then the review\'s thread holds the one note, then its send.',
              () {
                expect(entries, [
                  ('note', 'n1', true),
                  ('send', null, null),
                ]);
              },
            );

            test('then its agent is given the note once.', () {
              expect(
                RegExp('page note n[0-9]+').allMatches(given).length,
                1,
              );
            });
          },
        );
      },
    );

    group(
      'Given the PR\'s review read by a device, and a review of its branch brakes, of no PR,',
      () {
        late PullOnGitHub pull;
        late int branchReview;

        setUpAll(() async {
          pull = await brakesPull();
          await pull.open();
          await pull.readByDevice();
          await pull.world.reviews.openFor(
            pull.first.token,
            null,
            repo: pull.checkout,
            branch: 'brakes',
          );
          branchReview = (await pull.world.pageRowsOf(
            pull.first,
          )).singleWhere((page) => page.id != pull.pageId).id!;
        });

        test(
          'when you Start a review with blank words on the PR\'s lib/sled.dart:2, '
          'then it\'s refused, and nothing is written.',
          () async {
            final failure = await failureOf(
              () => pull.world.reviews.commentOnLines(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                '  ',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'a draft needs its words: discard it instead',
              ),
            );
            expect(threadOf(pull), isEmpty);
          },
        );

        test(
          'when you Add single comment with blank words on the PR\'s lib/sled.dart:2, '
          'then it\'s refused, and GitHub gets no write.',
          () async {
            final failure = await failureOf(
              () => pull.world.reviews.commentOnLinesNow(
                pull.pageId,
                'lib/sled.dart:2',
                pull.head,
                '  ',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'a draft needs its words: discard it instead',
              ),
            );
            expect(pull.github.writes, isEmpty);
          },
        );

        test(
          'when you Start a review on the branch\'s lib/sled.dart:2, '
          'then it\'s refused, as its review reads no PR.',
          () async {
            final failure = await failureOf(
              () => pull.world.reviews.commentOnLines(
                branchReview,
                'lib/sled.dart:2',
                null,
                'Name this constant.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'review $branchReview reads no PR: only a PR\'s review goes '
                'to GitHub',
              ),
            );
          },
        );

        test(
          'when you Add single comment on the branch\'s lib/sled.dart:2, '
          'then it\'s refused, as its review reads no PR.',
          () async {
            final failure = await failureOf(
              () => pull.world.reviews.commentOnLinesNow(
                branchReview,
                'lib/sled.dart:2',
                null,
                'Name this constant.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'review $branchReview reads no PR: only a PR\'s review goes '
                'to GitHub',
              ),
            );
          },
        );

        test(
          'when you ask Draft comment on the branch\'s lib/sled.dart:2, '
          'then it\'s refused, as its review reads no PR.',
          () async {
            final failure = await failureOf(
              () => pull.world.reviews.draftOnLines(
                branchReview,
                'lib/sled.dart:2',
                null,
                'Say why 2.',
              ),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                'review $branchReview reads no PR: only a PR\'s review goes '
                'to GitHub',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
