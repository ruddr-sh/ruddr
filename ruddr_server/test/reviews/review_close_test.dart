import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';
import '../support/sessions.dart';

/// A review closes (S291; review.md, A PR's review closes with its PR): a
/// PR's once gh's read finds the PR merged or closed, a branch's with
/// `ruddr review close`, a local one's (S283) too. Its line comes into its
/// chat, and its head is followed no more; with your notes on it, Work's
/// row of it stands under Reviewed, marked with its close, else its page
/// is dropped and its row leaves Work. Never while your notes on it wait
/// for its agent's answer; opening it again brings it back.
void main() {
  withServerpod('A review closes', (sessionBuilder, endpoints) {
    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, with no note of yours, and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUp(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          work = await _followingWork(pull.world, pull.first);
          await until(
            () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row of Work',
          );
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late ChatPage chat;
            late Page page;
            late Map<String, WorkRow> rows;

            setUp(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              await _closed(pull.world, pull.first, PullOnGitHub.topic);
              await until(
                () => !rowsHeld(work).containsKey('pr:${pull.pageId}'),
                what: 'its row to leave Work',
              );
              rows = rowsHeld(work);
              chat = await pull.world.streams.page(pull.first.chatId);
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test(
              'then the chat holds its close\'s line, merged, with the PR\'s URL.',
              () {
                expect(_closesIn(chat), [('merged', PullOnGitHub.url)]);
              },
            );

            test('then its row leaves Work.', () {
              expect(rows.keys, isNot(contains('pr:${pull.pageId}')));
            });

            test('then its page is dropped from its chat.', () {
              expect(page.droppedAt, isNotNull);
            });
          },
        );

        test(
          'when the PR closes unmerged on GitHub at 10:00 on 2026-12-01, and gh reads it, '
          'then the chat holds its close\'s line, closed, with the PR\'s URL.',
          () async {
            pull.closeOnGitHub(
              at: DateTime.utc(2026, 12, 1, 10),
              merged: false,
            );
            await _closed(pull.world, pull.first, PullOnGitHub.topic);
            final chat = await pull.world.streams.page(pull.first.chatId);

            expect(_closesIn(chat), [('closed', PullOnGitHub.url)]);
          },
        );

        test(
          'when its agent runs `ruddr review close pr-rocket-sled-7`, '
          'then the call is refused, as a PR\'s review closes with its PR, and its thread holds no close.',
          () async {
            String? refused;
            try {
              await pull.world.reviews.closeFor(
                pull.first.token,
                PullOnGitHub.topic,
              );
            } on AgentException catch (error) {
              refused = error.message;
            }
            final thread = pull.world.pageThreadOf(
              pull.first,
              PullOnGitHub.topic,
            );

            expect(
              [
                refused,
                [
                  for (final entry in thread)
                    if (entry['kind'] == 'close') entry,
                ],
              ],
              [
                'pr-rocket-sled-7 is a PR\'s review: it closes with its PR, '
                    'once the PR merges or closes',
                <Map<String, Object?>>[],
              ],
            );
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, dropped by its agent with `ruddr page drop` while the PR was open, '
      'and the PR merged on GitHub at 10:00 on 2026-12-01 since, '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await pull.world.pages.drop(
            pull.first.token,
            topic: PullOnGitHub.topic,
          );
          pull.closeOnGitHub(at: DateTime.utc(2026, 12, 1, 10), merged: true);
          work = await _followingWork(pull.world, pull.first);
        });

        group(
          'when its agent opens it again with `ruddr review open` and its URL, and gh reads the merged PR twice since,',
          () {
            late String line;
            late WorkRow row;

            setUpAll(() async {
              line = await pull.world.reviews.openFor(
                pull.first.token,
                PullOnGitHub.url,
              );
              await _readAgain(pull, 2);
              row = await _openRowIn(work, 'pr:${pull.pageId}');
            });

            test('then the call prints it back.', () {
              expect(line, '${PullOnGitHub.topic} · review · back');
            });

            test('then its row stands in Work, with no close.', () {
              expect((row.pageId, row.closed), (pull.pageId, null));
            });
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, its GitHub parts read by the app following it, '
      'and your note n1 on lib/sled.dart\'s line 2 at its head, "Why softer?", sent and answered by its agent, "For the hill.", '
      'and the PR merged on GitHub at 10:00 on 2026-12-01, its review closed as gh read it,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await pull.readByDevice();
          await _noted(
            pull.world,
            pull.pageId,
            path: 'lib/sled.dart:2',
            at: pull.head,
            text: 'Why softer?',
          );
          await pull.world.pages.reply(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'For the hill.',
          );
          pull.closeOnGitHub(at: DateTime.utc(2026, 12, 1, 10), merged: true);
          await _closed(pull.world, pull.first, PullOnGitHub.topic);
        });

        test(
          'when the app opens its page, '
          'then it holds no commits, no files and no GitHub parts: its PR\'s are a click away on GitHub.',
          () async {
            final snapshot = await pull.world.reviews.get(pull.pageId).first;

            expect(
              [snapshot.view!.commits, snapshot.view!.files, snapshot.github],
              [isEmpty, isEmpty, isNull],
            );
          },
        );

        test(
          'when GitHub can\'t be reached, the server starts again, and the app opens its page, '
          'then it holds n1 outdated, and no files.',
          () async {
            await pull.github.close();
            await pull.world.restart();
            final snapshot = await pull.world.reviews.get(pull.pageId).first;

            expect(
              [
                snapshot.view!.files,
                for (final lines in snapshot.state!.lines!)
                  (lines.note, lines.path),
              ],
              [isEmpty, ('n1', null)],
            );
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and your note n1 on lib/sled.dart\'s line 2 at its head, "Why softer?", sent and answered by its agent, "For the hill.", '
      'and your draft for GitHub in its thread, "Softer for the hill.",',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await _noted(
            pull.world,
            pull.pageId,
            path: 'lib/sled.dart:2',
            at: pull.head,
            text: 'Why softer?',
          );
          await pull.world.pages.reply(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'For the hill.',
          );
          await pull.world.reviews.editDraft(
            pull.pageId,
            'n1',
            'Softer for the hill.',
          );
        });

        group(
          'and the PR merged on GitHub at 10:00 on 2026-12-01, its review closed as gh read it,',
          () {
            setUp(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              await _closed(pull.world, pull.first, PullOnGitHub.topic);
            });

            test(
              'when the app reads Post\'s sheet, '
              'then it\'s refused, as the PR merged, and GitHub is asked nothing of your review.',
              () async {
                final failure = await failureOf(
                  () => pull.world.reviews.postSheet(pull.pageId),
                );

                expect(
                  [failure, _reviewRequestsOf(pull)],
                  [_closedPost('merged'), isEmpty],
                );
              },
            );

            test(
              'when the app opens its page, '
              'then n1\'s thread still holds your draft, "Softer for the hill.".',
              () async {
                final page = await pull.world.pages.get(pull.pageId).first;

                expect(
                  [
                    for (final entry in page.thread!)
                      if (entry.kind == PageEntryKind.draft)
                        (entry.note, entry.text),
                  ],
                  [('n1', 'Softer for the hill.')],
                );
              },
            );
          },
        );

        group('and Post\'s sheet read by the app,', () {
          late ReviewPostSheet sheet;

          setUp(() async {
            sheet = await pull.world.reviews.postSheet(pull.pageId);
          });

          test(
            'when the PR merges on GitHub at 10:00 on 2026-12-01, its review closes as gh reads it, and you click Post review on that sheet, with Comment and "Thanks.", '
            'then it\'s refused, as the PR merged, and nothing is sent to GitHub.',
            () async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              await _closed(pull.world, pull.first, PullOnGitHub.topic);

              final failure = await failureOf(
                () => pull.world.reviews.post(
                  pull.pageId,
                  ReviewVerdict.comment,
                  'Thanks.',
                  sheet.stamp,
                ),
              );

              expect(
                [failure, pull.github.writes],
                [_closedPost('merged'), isEmpty],
              );
            },
          );
        });
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and your note n1 on lib/sled.dart\'s line 2 at its head, "Why softer?", sent and answered by its agent, "For the hill.", '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await _noted(
            pull.world,
            pull.pageId,
            path: 'lib/sled.dart:2',
            at: pull.head,
            text: 'Why softer?',
          );
          await pull.world.pages.reply(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'For the hill.',
          );
          work = await _followingWork(pull.world, pull.first);
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late WorkRow row;
            late Page page;

            setUpAll(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              await _closed(pull.world, pull.first, PullOnGitHub.topic);
              await until(
                () =>
                    rowsHeld(work)['pr:${pull.pageId}']?.closed ==
                    ReviewClose.merged,
                what: 'its row to be marked merged',
              );
              row = rowsHeld(work)['pr:${pull.pageId}']!;
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test(
              'then its row stays in Work, under Reviewed, marked merged, n1\'s answer unread waiting on you.',
              () {
                expect(
                  [row.group, row.closed, row.waits],
                  [ReviewGroup.reviewed, ReviewClose.merged, WorkWaits.answer],
                );
              },
            );

            test('then its page stays on its chat.', () {
              expect(
                (page.chatId, page.droppedAt),
                (pull.first.chatId, null),
              );
            });

            group(
              'and its agent opens it again with `ruddr review open` and its URL, and gh reads the merged PR twice since,',
              () {
                late String line;
                late WorkRow row;
                late List<Map<String, Object?>> thread;

                setUpAll(() async {
                  line = await pull.world.reviews.openFor(
                    pull.first.token,
                    PullOnGitHub.url,
                  );
                  await _readAgain(pull, 2);
                  row = await _openRowIn(work, 'pr:${pull.pageId}');
                  thread = pull.world.pageThreadOf(
                    pull.first,
                    PullOnGitHub.topic,
                  );
                });

                test('then the call prints it back.', () {
                  expect(line, '${PullOnGitHub.topic} · review · back');
                });

                test('then its row stands in Work, with no close.', () {
                  expect((row.pageId, row.closed), (pull.pageId, null));
                });

                test(
                  'then its thread holds its close, then its coming back, and no close after.',
                  () {
                    expect(
                      [
                        for (final entry in thread)
                          if (entry['kind'] == 'close' ||
                              entry['kind'] == 'back')
                            entry['kind'],
                      ],
                      ['close', 'back'],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and its agent\'s note n1 on lib/sled.dart\'s lines 2 to 3, "Does this need a change?", '
      'and your answer n2 in its thread, "Yes, please.", sent and answered by its agent, "Done.", '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await pull.world.pages.openNote(
            pull.first.token,
            PullOnGitHub.topic,
            on: 'lib/sled.dart:2-3',
            markdown: 'Does this need a change?',
          );
          await pull.world.pages.write(pull.pageId, 'n1', 'Yes, please.');
          await pull.world.pages.sendNotes(pull.pageId);
          await pull.world.pages.reply(
            pull.first.token,
            '${PullOnGitHub.topic}/n2',
            'Done.',
          );
          work = await _followingWork(pull.world, pull.first);
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late WorkRow? row;
            late Page page;

            setUpAll(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              row = await _rowAfterClose(
                pull.world,
                pull.first,
                PullOnGitHub.topic,
                work,
                'pr:${pull.pageId}',
              );
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test(
              'then its row stays in Work, under Reviewed, marked merged.',
              () {
                expect(
                  (row?.group, row?.closed),
                  (ReviewGroup.reviewed, ReviewClose.merged),
                );
              },
            );

            test('then its page stays on its chat.', () {
              expect(
                (page.chatId, page.droppedAt),
                (pull.first.chatId, null),
              );
            });
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and its agent\'s note n1 on lib/sled.dart\'s lines 2 to 3, "Does this need a change?", with no word of yours in its thread, '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await pull.world.pages.openNote(
            pull.first.token,
            PullOnGitHub.topic,
            on: 'lib/sled.dart:2-3',
            markdown: 'Does this need a change?',
          );
          work = await _followingWork(pull.world, pull.first);
          await until(
            () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row of Work',
          );
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late WorkRow? row;
            late Page page;

            setUpAll(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              row = await _rowAfterClose(
                pull.world,
                pull.first,
                PullOnGitHub.topic,
                work,
                'pr:${pull.pageId}',
              );
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test('then its row leaves Work.', () {
              expect(row, isNull);
            });

            test('then its page is dropped from its chat.', () {
              expect(page.droppedAt, isNotNull);
            });
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and its agent\'s note n1 on lib/sled.dart\'s lines 2 to 3, "Should we explain the brake change?", '
      'and its agent\'s draft for GitHub in its thread, "This makes the brakes softer.", '
      'and your edit of that draft, "Softer brakes improve control on the hill.", your only words in its thread, '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await pull.world.pages.openNote(
            pull.first.token,
            PullOnGitHub.topic,
            on: 'lib/sled.dart:2-3',
            markdown: 'Should we explain the brake change?',
          );
          await pull.world.pages.draft(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'This makes the brakes softer.',
          );
          await pull.world.reviews.editDraft(
            pull.pageId,
            'n1',
            'Softer brakes improve control on the hill.',
          );
          work = await _followingWork(pull.world, pull.first);
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late WorkRow? row;
            late Page page;

            setUpAll(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              row = await _rowAfterClose(
                pull.world,
                pull.first,
                PullOnGitHub.topic,
                work,
                'pr:${pull.pageId}',
              );
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test(
              'then its row stays in Work, under Reviewed, marked merged.',
              () {
                expect(
                  (row?.group, row?.closed),
                  (ReviewGroup.reviewed, ReviewClose.merged),
                );
              },
            );

            test('then its page stays on its chat.', () {
              expect(
                (page.chatId, page.droppedAt),
                (pull.first.chatId, null),
              );
            });
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and its agent\'s note n1 on lib/sled.dart\'s lines 2 to 3, "Should we explain the brake change?", '
      'and its agent\'s draft for GitHub in its thread, "This makes the brakes softer.", '
      'and your edit of that draft, "Softer brakes improve control on the hill.", your only words in its thread, '
      'and your discard of that draft, '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await pull.world.pages.openNote(
            pull.first.token,
            PullOnGitHub.topic,
            on: 'lib/sled.dart:2-3',
            markdown: 'Should we explain the brake change?',
          );
          await pull.world.pages.draft(
            pull.first.token,
            '${PullOnGitHub.topic}/n1',
            'This makes the brakes softer.',
          );
          await pull.world.reviews.editDraft(
            pull.pageId,
            'n1',
            'Softer brakes improve control on the hill.',
          );
          await pull.world.reviews.discardDraft(pull.pageId, 'n1');
          work = await _followingWork(pull.world, pull.first);
          await until(
            () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row of Work',
          );
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late WorkRow? row;
            late Page page;

            setUpAll(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              row = await _rowAfterClose(
                pull.world,
                pull.first,
                PullOnGitHub.topic,
                work,
                'pr:${pull.pageId}',
              );
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test('then its row leaves Work.', () {
              expect(row, isNull);
            });

            test('then its page is dropped from its chat.', () {
              expect(page.droppedAt, isNotNull);
            });
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and rider\'s thread on GitHub on lib/sled.dart\'s line 2, "Why 2?", '
      'and your Comment in it, "Thanks, fixed.", your only words in the review, '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(
            sessionBuilder,
            thread: (id: 101, who: 'rider', body: 'Why 2?', line: 2),
          );
          await pull.readByDevice();
          await pull.world.reviews.commentOnGitHub(
            pull.pageId,
            101,
            'Thanks, fixed.',
          );
          work = await _followingWork(pull.world, pull.first);
          await until(
            () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row of Work',
          );
        });

        test(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it, '
          'then its row stays in Work, under Reviewed, marked merged.',
          () async {
            pull.closeOnGitHub(at: DateTime.utc(2026, 12, 1, 10), merged: true);
            final row = await _rowAfterClose(
              pull.world,
              pull.first,
              PullOnGitHub.topic,
              work,
              'pr:${pull.pageId}',
            );

            expect(
              (row?.group, row?.closed),
              (
                ReviewGroup.reviewed,
                ReviewClose.merged,
              ),
            );
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and rider\'s thread on GitHub on lib/sled.dart\'s line 2, "Why 2?", '
      'and your Comment in it, "Thanks, fixed.", your only words in the review, '
      'and your discard of it, '
      'and the app following its project\'s work,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;

        setUpAll(() async {
          pull = await _pullOnGitHub(
            sessionBuilder,
            thread: (id: 101, who: 'rider', body: 'Why 2?', line: 2),
          );
          await pull.readByDevice();
          final reply = await pull.world.reviews.commentOnGitHub(
            pull.pageId,
            101,
            'Thanks, fixed.',
          );
          await pull.world.reviews.discardDraft(pull.pageId, reply.note!);
          work = await _followingWork(pull.world, pull.first);
          await until(
            () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row of Work',
          );
        });

        group(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it,',
          () {
            late WorkRow? row;
            late Page page;

            setUpAll(() async {
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 1, 10),
                merged: true,
              );
              row = await _rowAfterClose(
                pull.world,
                pull.first,
                PullOnGitHub.topic,
                work,
                'pr:${pull.pageId}',
              );
              page = (await pull.world.pageRowsOf(pull.first)).single;
            });

            test('then its row leaves Work.', () {
              expect(row, isNull);
            });

            test('then its page is dropped from its chat.', () {
              expect(page.droppedAt, isNotNull);
            });
          },
        );
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, the PR read again every 50 ms, '
      'and your note n1 on lib/sled.dart\'s line 2 at its head, "Why softer?", sent, waiting for its agent\'s answer,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          await _noted(
            pull.world,
            pull.pageId,
            path: 'lib/sled.dart:2',
            at: pull.head,
            text: 'Why softer?',
          );
        });

        test(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, and gh reads it twice since, '
          'then its thread holds no close, and its page stays on its chat.',
          () async {
            pull.closeOnGitHub(at: DateTime.utc(2026, 12, 1, 10), merged: true);
            await _readAgain(pull, 2);
            final thread = pull.world.pageThreadOf(
              pull.first,
              PullOnGitHub.topic,
            );
            final page = (await pull.world.pageRowsOf(pull.first)).single;

            expect(
              [
                [
                  for (final entry in thread)
                    if (entry['kind'] == 'close') entry,
                ],
                page.droppedAt,
              ],
              [<Map<String, Object?>>[], null],
            );
          },
        );

        test(
          'when a commit "feat: Add grip" on lib/sled.dart\'s line 4 is pushed to the PR as it merges on GitHub at 10:00 on 2026-12-01, the review takes it, and gh reads the PR twice more, '
          'then the chat holds that commit\'s line, and no close.',
          () async {
            final grip = await commitChanges(
              pull.checkout,
              'feat: Add grip',
              branch: 'brakes',
              at: '2026-12-01T09:59:00Z',
              files: {
                'lib/sled.dart': numberedLines(
                  5,
                  replaced: {2: 'brakes 2', 4: 'grip 4'},
                ),
              },
            );
            await pushTo(pull.checkout, pull.bare, grip, 'refs/pull/7/head');
            pull.closeOnGitHub(
              at: DateTime.utc(2026, 12, 1, 10),
              merged: true,
              head: grip,
            );
            await until(
              () => pull.world
                  .pageThreadOf(pull.first, PullOnGitHub.topic)
                  .any((entry) => entry['kind'] == 'commit'),
              what: 'the review to take "feat: Add grip"',
            );
            await _readAgain(pull, 2);
            final chat = await pull.world.streams.page(pull.first.chatId);

            expect(
              [
                [
                  for (final item in chat.items)
                    if (item.pageEntry case final entry?
                        when entry.kind == PageEntryKind.commit)
                      (entry.address, entry.text),
                ],
                _closesIn(chat),
              ],
              [
                [(grip, 'feat: Add grip')],
                <(String?, String?)>[],
              ],
            );
          },
        );

        test(
          'when the PR merges on GitHub at 10:00 on 2026-12-01, gh reads it twice since, and its agent answers the note after it, "For the hill.", '
          'then it closes, its close\'s line, merged, in the chat.',
          () async {
            pull.closeOnGitHub(at: DateTime.utc(2026, 12, 1, 10), merged: true);
            await _readAgain(pull, 2);
            await pull.world.pages.reply(
              pull.first.token,
              '${PullOnGitHub.topic}/n1',
              'For the hill.',
            );
            await _closed(pull.world, pull.first, PullOnGitHub.topic);
            final chat = await pull.world.streams.page(pull.first.chatId);

            expect(_closesIn(chat), [('merged', PullOnGitHub.url)]);
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened with `ruddr review open`, '
      'and your note n1 on its lines 2 to 3 at its head, "Why two lines?", sent and answered by its agent, "One each.", '
      'and the app following its project\'s work,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late List<WorkEvent> work;

        setUpAll(() async {
          // As the server wires them: Work reads the chats' rows.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          final draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          final pageId = (await world.pageRowsOf(first)).single.id!;
          await _noted(
            world,
            pageId,
            path: 'lib/picker.dart:2-3',
            at: draw,
            text: 'Why two lines?',
          );
          await world.pages.reply(first.token, 'review-picker/n1', 'One each.');
          work = await _followingWork(world, first);
        });

        group('when its agent runs `ruddr review close review-picker`,', () {
          late String line;
          late WorkRow row;
          late ChatPage chat;

          setUpAll(() async {
            line = await world.reviews.closeFor(first.token, 'review-picker');
            await until(
              () =>
                  rowsHeld(work)['chat:${first.chatId}']?.closed ==
                  ReviewClose.closed,
              what: 'its row to be marked closed',
            );
            row = rowsHeld(work)['chat:${first.chatId}']!;
            chat = await world.streams.page(first.chatId);
          });

          test('then the call prints it closed.', () {
            expect(line, 'review-picker · closed');
          });

          test(
            'then its row stays in Work, under Reviewed, marked closed.',
            () {
              expect(
                (row.group, row.closed),
                (ReviewGroup.reviewed, ReviewClose.closed),
              );
            },
          );

          test(
            'then the chat holds its close\'s line, closed, with no PR.',
            () {
              expect(_closesIn(chat), [('closed', null)]);
            },
          );

          group('and runs `ruddr review open` after it,', () {
            late String line;
            late WorkRow row;

            setUpAll(() async {
              line = await world.reviews.openFor(first.token, null);
              row = await _openRowIn(work, 'chat:${first.chatId}');
            });

            test('then the call prints it back, with how to close it.', () {
              expect(
                line,
                'review-picker · review · back · close it with ruddr review '
                'close review-picker once its work is done',
              );
            });

            test('then its row stands in Work, with no close.', () {
              expect((row.chatId, row.closed), (first.chatId, null));
            });
          });
        });
      },
    );

    group(
      'Given the review of a coordinator\'s branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened with `ruddr review open`, '
      'and its agent\'s note n1 on lib/picker.dart\'s lines 2 to 3, "Why two lines?", '
      'and your answer n2 in its thread, "One each?", sent and answered by its agent, "Yes.", '
      'and the app following its project\'s work,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late List<WorkEvent> work;

        setUpAll(() async {
          // As the server wires them: Work reads the chats' rows.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          final pageId = (await world.pageRowsOf(first)).single.id!;
          await world.pages.openNote(
            first.token,
            'review-picker',
            on: 'lib/picker.dart:2-3',
            markdown: 'Why two lines?',
          );
          await world.pages.write(pageId, 'n1', 'One each?');
          await world.pages.sendNotes(pageId);
          await world.pages.reply(first.token, 'review-picker/n2', 'Yes.');
          work = await _followingWork(world, first);
        });

        group('when its agent runs `ruddr review close review-picker`,', () {
          late WorkRow? row;
          late Page page;

          setUpAll(() async {
            await world.reviews.closeFor(first.token, 'review-picker');
            row = await _rowAfterClose(
              world,
              first,
              'review-picker',
              work,
              'chat:${first.chatId}',
            );
            page = (await world.pageRowsOf(first)).single;
          });

          test(
            'then its row stays in Work, under Reviewed, marked closed.',
            () {
              expect(
                (row?.group, row?.closed),
                (ReviewGroup.reviewed, ReviewClose.closed),
              );
            },
          );

          test('then its page stays on its chat.', () {
            expect((page.chatId, page.droppedAt), (first.chatId, null));
          });
        });
      },
    );

    group(
      'Given the review of a coordinator\'s branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened with `ruddr review open`, '
      'and your note n1 on its lines 2 to 3 at its head, "Why two lines?", sent, waiting for its agent\'s answer,',
      () {
        late DecisionWorld world;
        late Teammate first;

        setUp(() async {
          // As the server wires them: Work reads the chats' rows.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          final draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          final pageId = (await world.pageRowsOf(first)).single.id!;
          await _noted(
            world,
            pageId,
            path: 'lib/picker.dart:2-3',
            at: draw,
            text: 'Why two lines?',
          );
        });

        test(
          'when its agent runs `ruddr review close review-picker`, '
          'then the call is refused, naming the note, and its thread holds no close.',
          () async {
            String? refused;
            try {
              await world.reviews.closeFor(first.token, 'review-picker');
            } on AgentException catch (error) {
              refused = error.message;
            }
            final thread = world.pageThreadOf(first, 'review-picker');

            expect(
              [
                refused,
                [
                  for (final entry in thread)
                    if (entry['kind'] == 'close') entry,
                ],
              ],
              [
                'the owner\'s notes on review-picker wait for your answer: '
                    'review-picker/n1',
                <Map<String, Object?>>[],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s branch "picker", one commit beyond main, "feat: Draw the picker", opened with `ruddr review open`, with no note of yours, '
      'and the branch squash-merged into main since, "feat: Draw the picker (#3)", and checked out again, '
      'and the app following its project\'s work,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late List<WorkEvent> work;

        setUpAll(() async {
          // As the server wires them: Work reads the chats' rows.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          await gitIn(repository, ['switch', '-q', 'main']);
          await gitIn(repository, ['merge', '-q', '--squash', 'picker']);
          await gitIn(repository, [
            'commit',
            '-q',
            '-m',
            'feat: Draw the picker (#3)',
          ], at: '2026-11-15T10:00:00Z');
          await gitIn(repository, ['switch', '-q', 'picker']);
          work = await _followingWork(world, first);
          await until(
            () => rowsHeld(work).containsKey('chat:${first.chatId}'),
            what: 'its row of Work',
          );
        });

        group('when its agent runs `ruddr review close review-picker`,', () {
          late Map<String, WorkRow> rows;
          late Page page;

          setUpAll(() async {
            await world.reviews.closeFor(first.token, 'review-picker');
            await until(
              () => !rowsHeld(work).containsKey('chat:${first.chatId}'),
              what: 'its row to leave Work',
            );
            rows = rowsHeld(work);
            page = (await world.pageRowsOf(first)).single;
          });

          test('then its row leaves Work.', () {
            expect(rows.keys, isNot(contains('chat:${first.chatId}')));
          });

          test('then its page is dropped from its chat.', () {
            expect(page.droppedAt, isNotNull);
          });
        });
      },
    );

    group(
      'Given a coordinator in the repository "app" on main, and the review of the branch "sync" of its worktree app-sync, holding "feat: Sync the grip", opened with `ruddr review open --branch sync`, with no note of yours, '
      'and the app following its project\'s work,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late int pageId;
        late List<WorkEvent> work;

        setUpAll(() async {
          // As the server wires them: Work reads the chats' rows.
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          repository = await gitRepository(name: 'app');
          final worktree = '$repository-sync';
          await gitIn(repository, [
            'worktree',
            'add',
            '-q',
            '-b',
            'sync',
            worktree,
          ]);
          await commitChanges(
            worktree,
            'feat: Sync the grip',
            branch: 'sync',
            at: '2026-11-30T09:00:00Z',
            files: {'lib/sync.sled': 'fn sync() {\n  return 1\n}\n'},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(
            first.token,
            null,
            cwd: repository,
            branch: 'sync',
          );
          pageId = (await world.pageRowsOf(first)).single.id!;
          work = await _followingWork(world, first);
          await until(
            () => rowsHeld(work).containsKey('branch:$pageId'),
            what: 'its row of Work',
          );
        });

        group('when its agent runs `ruddr review close review-sync`,', () {
          late String line;
          late Map<String, WorkRow> rows;
          late Page page;

          setUpAll(() async {
            line = await world.reviews.closeFor(first.token, 'review-sync');
            await until(
              () => !rowsHeld(work).containsKey('branch:$pageId'),
              what: 'its row to leave Work',
            );
            rows = rowsHeld(work);
            page = (await world.pageRowsOf(first)).single;
          });

          test('then the call prints it closed.', () {
            expect(line, 'review-sync · closed');
          });

          test('then its row leaves Work.', () {
            expect(rows.keys, isNot(contains('branch:$pageId')));
          });

          test('then its page is dropped from its chat.', () {
            expect(page.droppedAt, isNotNull);
          });

          group('and runs `ruddr review open --branch sync` after it,', () {
            late String line;
            late WorkRow row;

            setUpAll(() async {
              line = await world.reviews.openFor(
                first.token,
                null,
                cwd: repository,
                branch: 'sync',
              );
              row = await _openRowIn(work, 'branch:$pageId');
            });

            test('then the call prints it back, with how to close it.', () {
              expect(
                line,
                'review-sync · review · back · close it with ruddr review '
                'close review-sync once its work is done',
              );
            });

            test('then its row stands in Work, with no close.', () {
              expect((row.chatId, row.closed), (first.chatId, null));
            });
          });
        });
      },
    );

    group(
      'Given PR acme/rocket-sled#7, one commit, "feat: Tune the brakes", on lib/sled.dart\'s line 2, its review on a coordinator\'s chat, the PR read again every 50 ms, with no note of yours, '
      'and the PR merged on GitHub at 10:00 on 2026-12-01, its review closed and its page dropped as gh read it, '
      'and the app following its project\'s work, and the review as you look at it closed,',
      () {
        late PullOnGitHub pull;
        late List<WorkEvent> work;
        late List<ReviewEvent> viewed;

        setUpAll(() async {
          pull = await pullOnGitHub(
            sessionBuilder,
            author: 'sled-maker',
            description: 'Softer brakes for the hill.',
            commits: [
              (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            ],
            pullEvery: const Duration(milliseconds: 50),
          );
          await pull.open();
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          work = await _followingWork(pull.world, pull.first);
          await until(
            () => rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row of Work',
          );
          pull.closeOnGitHub(at: DateTime.utc(2026, 12, 1, 10), merged: true);
          await _closed(pull.world, pull.first, PullOnGitHub.topic);
          await until(
            () => !rowsHeld(work).containsKey('pr:${pull.pageId}'),
            what: 'its row to leave Work',
          );
          viewed = await pull.world.reviewViewing(pull.pageId);
        });

        group(
          'when you reopen it from the app, and gh reads the merged PR twice since,',
          () {
            late Page reopened;
            late WorkRow row;
            late List<Map<String, Object?>> thread;
            late ReviewView view;

            setUpAll(() async {
              reopened = await endpoints.reviews.reopen(
                asOwner(sessionBuilder),
                pull.pageId,
              );
              await _readAgain(pull, 2);
              row = await _openRowIn(work, 'pr:${pull.pageId}');
              thread = pull.world.pageThreadOf(
                pull.first,
                PullOnGitHub.topic,
              );
              view = viewed.lastWhere((event) => event.view != null).view!;
            });

            test('then the call returns its page, back on its chat.', () {
              expect(
                (reopened.id, reopened.chatId, reopened.droppedAt),
                (pull.pageId, pull.first.chatId, null),
              );
            });

            test('then its row stands in Work, with no close.', () {
              expect((row.pageId, row.closed), (pull.pageId, null));
            });

            test(
              'then its thread holds its close, then its coming back, and no close after.',
              () {
                expect(
                  [
                    for (final entry in thread)
                      if (entry['kind'] == 'close' || entry['kind'] == 'back')
                        entry['kind'],
                  ],
                  ['close', 'back'],
                );
              },
            );

            test(
              'then the review you look at holds its commit, "feat: Tune the brakes", and lib/sled.dart again.',
              () {
                expect(
                  [
                    [for (final commit in view.commits) commit.subject],
                    [for (final file in view.files) file.path],
                  ],
                  [
                    ['feat: Tune the brakes'],
                    ['lib/sled.dart'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened with `ruddr review open`, '
      'and your note n1 on its lines 2 to 3 at its head, "Why two lines?", sent and answered by its agent, "One each.", '
      'and the review closed by its agent with `ruddr review close review-picker`, '
      'and the app following its project\'s work,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late int pageId;
        late List<WorkEvent> work;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          final draw = await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          pageId = (await world.pageRowsOf(first)).single.id!;
          await _noted(
            world,
            pageId,
            path: 'lib/picker.dart:2-3',
            at: draw,
            text: 'Why two lines?',
          );
          await world.pages.reply(first.token, 'review-picker/n1', 'One each.');
          work = await _followingWork(world, first);
          await world.reviews.closeFor(first.token, 'review-picker');
          await until(
            () =>
                rowsHeld(work)['chat:${first.chatId}']?.closed ==
                ReviewClose.closed,
            what: 'its row to be marked closed',
          );
        });

        group('when you reopen it from the app,', () {
          late WorkRow row;
          late List<Map<String, Object?>> thread;
          late ReviewEvent snapshot;

          setUpAll(() async {
            await endpoints.reviews.reopen(asOwner(sessionBuilder), pageId);
            row = await _openRowIn(work, 'chat:${first.chatId}');
            thread = world.pageThreadOf(first, 'review-picker');
            snapshot = await untilDone(
              world.reviews.get(pageId).first,
              'the read of the review',
            );
          });

          test('then its row stands in Work, with no close.', () {
            expect((row.chatId, row.closed), (first.chatId, null));
          });

          test(
            'then its thread holds n1, its answer, its close and its coming back, in that order.',
            () {
              expect(
                [
                  for (final entry in thread)
                    if (const {
                      'note',
                      'reply',
                      'close',
                      'back',
                    }.contains(entry['kind']))
                      (entry['kind'], entry['text']),
                ],
                [
                  ('note', 'Why two lines?'),
                  ('reply', 'One each.'),
                  ('close', 'closed'),
                  ('back', null),
                ],
              );
            },
          );

          test(
            'then the app\'s read of it holds n1 on lib/picker.dart\'s lines 2 to 3 again.',
            () {
              expect(
                [
                  for (final lines in snapshot.state!.lines!)
                    (lines.note, lines.path),
                ],
                [('n1', 'lib/picker.dart:2-3')],
              );
            },
          );
        });
      },
    );

    group(
      'Given PR acme/rocket-sled#7\'s review on a coordinator\'s chat, open, the PR read again every 50 ms, with no note of yours,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await _pullOnGitHub(sessionBuilder);
          RuddrServices.decisions = pull.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
        });

        test(
          'when you reopen it from the app, '
          'then the call returns its page as it was, and its thread is as it was.',
          () async {
            final thread = pull.world.pageThreadOf(
              pull.first,
              PullOnGitHub.topic,
            );
            final page = (await pull.world.pageRowsOf(pull.first)).single;

            final reopened = await endpoints.reviews.reopen(
              asOwner(sessionBuilder),
              pull.pageId,
            );

            expect(
              [
                (reopened.id, reopened.chatId, reopened.droppedAt),
                pull.world.pageThreadOf(pull.first, PullOnGitHub.topic),
              ],
              [(page.id, page.chatId, page.droppedAt), thread],
            );
          },
        );
      },
    );

    group(
      'Given the page "design", drawn in design/index.html, opened on a coordinator\'s chat, a page that\'s no review,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await world.pages.open(
            coordinator.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          'when you reopen it from the app, '
          'then it is refused as not found: no review has its id.',
          () async {
            final refusal = await failureOf(
              () => endpoints.reviews.reopen(asOwner(sessionBuilder), pageId),
            );

            expect(
              refusal,
              agentError(AgentErrorKind.notFound, 'no review $pageId'),
            );
          },
        );
      },
    );

    group(
      'Given the review of a coordinator\'s branch "picker", one commit beyond main, "feat: Draw the picker", opened with `ruddr review open`, with no note of yours, '
      'and closed by its agent with `ruddr review close review-picker`,',
      () {
        // The agent's calls, as the decisions' sessions tell them apart.
        final agentsCall = Object();
        late DecisionWorld world;
        late Teammate first;
        late int pageId;
        late Completer<void> held;
        late Completer<void> release;
        var holding = false;

        setUp(() async {
          held = Completer<void>();
          release = Completer<void>();
          holding = false;
          world = await DecisionWorld.start(
            sessionBuilder,
            // Once armed, the agent's write that brings the review back is
            // held at its next row, once its coming back is in its thread.
            decisionSessions: <T>(action) async {
              if (holding &&
                  Zone.current[agentsCall] == true &&
                  !held.isCompleted &&
                  world
                      .pageThreadOf(first, 'review-picker')
                      .any((entry) => entry['kind'] == 'back')) {
                held.complete();
                await release.future;
              }
              return action(sessionBuilder.build());
            },
          );
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(5)},
          );
          first = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(first.token, null);
          pageId = (await world.pageRowsOf(first)).single.id!;
          await world.reviews.closeFor(first.token, 'review-picker');
        });

        group(
          'when its agent runs `ruddr review open`, held in its write once its coming back is in its thread, '
          'and you reopen it from the app meanwhile, '
          'and the agent\'s open then goes on,',
          () {
            late List<Map<String, Object?>> thread;

            setUp(() async {
              holding = true;
              final agents = runZoned(
                () => endpoints.reviews.openFor(
                  asAgent(sessionBuilder),
                  first.token,
                  null,
                ),
                zoneValues: {agentsCall: true},
              );
              await untilDone(
                held.future,
                'the agent\'s open held in its write',
              );
              final yours = endpoints.reviews.reopen(
                asOwner(sessionBuilder),
                pageId,
              );
              // Yours as far as it goes while the agent's write is held.
              await pumpEventQueue();
              release.complete();
              await Future.wait([agents, yours]);
              thread = world.pageThreadOf(first, 'review-picker');
            });

            test('then its thread holds its close and one coming back.', () {
              expect(
                [
                  for (final entry in thread)
                    if (entry['kind'] == 'close' || entry['kind'] == 'back')
                      entry['kind'],
                ],
                ['close', 'back'],
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// PR acme/rocket-sled#7 ([pullOnGitHub]), one commit, "feat: Tune the
/// brakes", on lib/sled.dart's line 2, read again every 50 ms, its review
/// opened on its coordinator's chat.
Future<PullOnGitHub> _pullOnGitHub(
  TestSessionBuilder sessionBuilder, {
  ({int id, String who, String body, int line})? thread,
}) async {
  final pull = await pullOnGitHub(
    sessionBuilder,
    author: 'sled-maker',
    description: 'Softer brakes for the hill.',
    commits: [
      (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
    ],
    pullEvery: const Duration(milliseconds: 50),
  );
  if (thread case (:final id, :final who, :final body, :final line)) {
    pull.threadOn(id: id, who: who, body: body, line: line);
  }
  await pull.open();
  return pull;
}

/// Your note on review [pageId]'s lines [path] at commit [at], [text],
/// sent to its agent.
Future<void> _noted(
  DecisionWorld world,
  int pageId, {
  required String path,
  required String at,
  required String text,
}) async {
  await world.pages.note(
    pageId,
    version: 0,
    path: path,
    element: '',
    address: at,
    text: text,
  );
  await world.pages.sendNotes(pageId);
}

/// [caller]'s project's work as the app follows it, its reading done.
Future<List<WorkEvent>> _followingWork(
  DecisionWorld world,
  Teammate caller,
) => followingWork(world.reviews.work(world.projectOf(caller)));

/// Waits until [caller]'s review on [topic] closed: its close's line in
/// [caller]'s chat, as the app reads it, which the server holds once it
/// took the close. Its thread's file holds the close a moment before, as
/// the server writes it, when a read of the chat finds none yet (S562).
Future<void> _closed(
  DecisionWorld world,
  Teammate caller,
  String topic,
) async {
  final pageId = (await world.pageRowsOf(
    caller,
  )).singleWhere((row) => row.topic == topic).id;
  await until(
    () async => (await world.streams.page(caller.chatId)).items.any(
      (item) =>
          item.pageId == pageId && item.pageEntry?.kind == PageEntryKind.close,
    ),
    what: '$topic to close',
  );
}

/// The closes' lines [chat] holds, each how it closed and its PR's URL.
List<(String?, String?)> _closesIn(ChatPage chat) => [
  for (final item in chat.items)
    if (item.pageEntry case final entry? when entry.kind == PageEntryKind.close)
      (entry.text, entry.url),
];

/// Waits until [caller]'s review on [topic] closed, and [work] tells its
/// row [key] as that close left its page: none once it dropped it, else
/// closed, past a read of Work under way as it closed. Returns the row;
/// null for none.
Future<WorkRow?> _rowAfterClose(
  DecisionWorld world,
  Teammate caller,
  String topic,
  List<WorkEvent> work,
  String key,
) async {
  await _closed(world, caller, topic);
  final close = world
      .pageThreadOf(caller, topic)
      .lastWhere((entry) => entry['kind'] == 'close');
  // What the close wrote with its entry: whether it dropped its page.
  final dropped = close['dropped'] == true;
  await until(
    () => dropped
        ? !rowsHeld(work).containsKey(key)
        : rowsHeld(work)[key]?.closed != null,
    what: dropped ? 'row $key to leave Work' : 'row $key in Work closed',
  );
  return rowsHeld(work)[key];
}

/// Waits until [work] holds row [key] with no close, and returns it.
Future<WorkRow> _openRowIn(List<WorkEvent> work, String key) async {
  await until(
    () => switch (rowsHeld(work)[key]) {
      final row? => row.closed == null,
      null => false,
    },
    what: 'row $key in Work with no close',
  );
  return rowsHeld(work)[key]!;
}

/// Post's refusal on PR acme/rocket-sled#7's review once the PR went
/// [how], merged or closed, and its review closed with it.
Matcher _closedPost(String how) => agentError(
  AgentErrorKind.invalid,
  'the PR is $how, so its review closed and Post sends nothing: see it on '
  'GitHub at ${PullOnGitHub.url}',
);

/// The requests [pull]'s GitHub took of its PR's reviews, yours among
/// them, as Post's sheet reads them.
List<String> _reviewRequestsOf(PullOnGitHub pull) => [
  for (final request in pull.github.requests)
    if (request.path.startsWith(
      '${PullOnGitHub.api}/pulls/${PullOnGitHub.number}/reviews',
    ))
      request.path,
];

/// How many times gh read [pull]'s PR.
int _readsOf(PullOnGitHub pull) => pull.github.answered
    .where(
      (answer) =>
          answer.method == 'GET' &&
          answer.path == '${PullOnGitHub.api}/pulls/${PullOnGitHub.number}',
    )
    .length;

/// Waits until gh read [pull]'s PR [times] times since, past a read under
/// way, each taken by its review before the next starts.
Future<void> _readAgain(PullOnGitHub pull, int times) {
  final before = _readsOf(pull);
  return until(
    () => _readsOf(pull) > before + times + 1,
    what: 'gh to read the PR $times times',
  );
}
