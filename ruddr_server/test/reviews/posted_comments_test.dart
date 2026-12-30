import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';

/// The comments Post review sent, each named as the one it is on GitHub, so
/// that it stays in the thread you wrote it in (A724; review.md, *What Post
/// review sends*): as GitHub takes them, as a later read of the PR finds
/// them, and once they're deleted there.
void main() {
  withServerpod('The comments Post review sent', (sessionBuilder, endpoints) {
    const api = PullOnGitHub.api;
    const comments = '$api/pulls/7/comments';

    /// PR acme/rocket-sled#7, whose one commit changes lib/sled.dart's five
    /// lines, its review read by a device, and read again every [pullEvery]
    /// when given.
    Future<PullOnGitHub> brakesRead({Duration? pullEvery}) async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: [
          (
            message: 'feat: Tune the brakes',
            lines: {
              for (var line = 1; line <= 5; line++) line: 'brakes $line',
            },
          ),
        ],
        pullEvery: pullEvery,
      );
      await pull.open();
      await pull.readByDevice();
      return pull;
    }

    /// Your note "This?" on lib/sled.dart's [line] at [pull]'s head, with your
    /// comment for GitHub, [text], drafted in it: its id.
    Future<String> draftOn(PullOnGitHub pull, int line, String text) async {
      final note = await pull.world.pages.note(
        pull.pageId,
        version: 0,
        path: 'lib/sled.dart:$line',
        element: '',
        address: pull.head,
        text: 'This?',
      );
      await pull.world.reviews.editDraft(pull.pageId, note.id!, text);
      return note.id!;
    }

    /// Posts [pull]'s review with Comment and [summary].
    Future<void> post(PullOnGitHub pull, {String summary = ''}) async {
      final reviews = pull.world.reviews;
      final sheet = await reviews.postSheet(pull.pageId);
      await reviews.post(
        pull.pageId,
        ReviewVerdict.comment,
        summary,
        sheet.stamp,
      );
    }

    /// The thread of [pull]'s review as a device reads it.
    Future<List<PageEntry>> readThread(PullOnGitHub pull) async =>
        (await pull.world.pageViewing(pull.pageId)).first.thread!;

    /// What each comment posted from [thread] is: its lines, its words as they
    /// were drafted, its id on GitHub and its page there.
    List<String> postedIn(List<PageEntry> thread) {
      final entries = {for (final entry in thread) ?entry.id: entry};
      return [
        for (final entry in thread)
          if (entry.kind == PageEntryKind.posted)
            '${entries[entry.note]!.path} "${entries[entry.sent]!.text}" '
                '${entry.github} ${entry.url?.split('#').last}',
      ];
    }

    /// Waits until each comment posted from [pull]'s review is named.
    Future<void> allNamed(PullOnGitHub pull) => until(() async {
      final posted = [
        for (final entry in await readThread(pull))
          if (entry.kind == PageEntryKind.posted) entry,
      ];
      return posted.isNotEmpty && posted.every((entry) => entry.github != null);
    }, what: 'each comment posted named');

    /// Waits until [pull]'s review holds GitHub's thread [id], as a device
    /// reads it: in its snapshot, where the read that a Post begins came first,
    /// else as it's told since.
    Future<void> readBack(PullOnGitHub pull, int id) async {
      final events = await pull.world.reviewViewing(pull.pageId);
      await until(
        () => events.any(
          (event) =>
              event.github?.threads.any((thread) => thread.id == id) ?? false,
        ),
        what: 'GitHub\'s thread $id read back',
      );
    }

    group(
      'Given the PR\'s review with five comments drafted on lib/sled.dart, "Name this constant." on its lines 2 and 4 and others on 1, 3 and 5,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesRead();
          await draftOn(pull, 1, 'Say what it holds.');
          await draftOn(pull, 2, 'Name this constant.');
          await draftOn(pull, 3, 'Is this one used?');
          await draftOn(pull, 4, 'Name this constant.');
          await draftOn(pull, 5, 'Round it up.');
        });

        group('when you Post them in one review,', () {
          late List<PageEntry> thread;

          setUpAll(() async {
            await post(pull);
            await allNamed(pull);
            thread = await readThread(pull);
          });

          test(
            'then each thread\'s comment is its own on GitHub, on its lines, though two say the same (A724).',
            () {
              expect(postedIn(thread), [
                'lib/sled.dart:1 "Say what it holds." 90011 discussion_r90011',
                'lib/sled.dart:2 "Name this constant." 90012 discussion_r90012',
                'lib/sled.dart:3 "Is this one used?" 90013 discussion_r90013',
                'lib/sled.dart:4 "Name this constant." 90014 discussion_r90014',
                'lib/sled.dart:5 "Round it up." 90015 discussion_r90015',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the PR\'s review with your comment "Name this constant." drafted on lib/sled.dart:2, GitHub refusing to list a review\'s comments,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesRead();
          await draftOn(pull, 2, 'Name this constant.');
          pull.github.answerNext(
            502,
            path: '$api/pulls/7/reviews/9001/comments?per_page=100',
          );
        });

        group('when you Post it,', () {
          late List<PageEntry> thread;

          setUpAll(() async {
            await post(pull);
            await allNamed(pull);
            thread = await readThread(pull);
          });

          test(
            'then its thread\'s comment is its own on GitHub, as the PR\'s comments name it (A724).',
            () {
              expect(postedIn(thread), [
                'lib/sled.dart:2 "Name this constant." 90011 discussion_r90011',
              ]);
            },
          );
        });
      },
    );

    group(
      'Given the PR\'s review whose thread keeps two comments posted before, on lib/sled.dart:2 and 4, each by the review they went in, 9001,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesRead();
          final second = await draftOn(pull, 2, 'Name this constant.');
          final fourth = await draftOn(pull, 4, 'Round it up.');
          final file = File(
            '${pull.world.pageFolderOf(pull.first, PullOnGitHub.topic)}/thread.jsonl',
          );
          await file.writeAsString(
            [
              for (final (note, sent) in [(second, 'n2'), (fourth, 'n4')])
                '${jsonEncode({'kind': 'posted', 'at': '2026-11-29T12:00:00.000Z', 'note': note, 'sent': sent, 'github': 9001, 'url': '${PullOnGitHub.url}#pullrequestreview-9001'})}\n',
            ].join(),
            mode: FileMode.append,
          );
          pull.github.putList(comments, [
            for (final (id, line, body) in [
              (311, 2, 'Name this constant.'),
              (312, 4, 'Round it up.'),
            ])
              reviewCommentShape(
                id: id,
                review: 9001,
                who: 'you',
                at: DateTime.utc(2026, 11, 29, 12),
                body: body,
                path: 'lib/sled.dart',
                line: line,
                commit: pull.head,
                repository: PullOnGitHub.repository,
                number: PullOnGitHub.number,
              ),
          ], modified: DateTime.utc(2026, 11, 29, 13));
        });

        group(
          'when the server starts on this version and a device reads the review,',
          () {
            late List<PageEntry> thread;

            setUpAll(() async {
              await pull.world.restart();
              await pull.readByDevice();
              await allNamed(pull);
              thread = await readThread(pull);
            });

            test(
              'then each thread\'s comment is its own on GitHub, posted when it was (A724).',
              () {
                expect(postedIn(thread), [
                  'lib/sled.dart:2 "Name this constant." 311 discussion_r311',
                  'lib/sled.dart:4 "Round it up." 312 discussion_r312',
                ]);
                expect(
                  {
                    for (final entry in thread)
                      if (entry.kind == PageEntryKind.posted) entry.at,
                  },
                  {DateTime.utc(2026, 11, 29, 12)},
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review whose thread keeps two comments posted before, "Name this constant." on lib/sled.dart:2 and "Round it up." on 4, each by the review they went in, 9001, their words exchanged on GitHub since,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesRead();
          final second = await draftOn(pull, 2, 'Name this constant.');
          final fourth = await draftOn(pull, 4, 'Round it up.');
          final file = File(
            '${pull.world.pageFolderOf(pull.first, PullOnGitHub.topic)}/thread.jsonl',
          );
          await file.writeAsString(
            [
              for (final (note, sent) in [(second, 'n2'), (fourth, 'n4')])
                '${jsonEncode({'kind': 'posted', 'at': '2026-11-29T12:00:00.000Z', 'note': note, 'sent': sent, 'github': 9001, 'url': '${PullOnGitHub.url}#pullrequestreview-9001'})}\n',
            ].join(),
            mode: FileMode.append,
          );
          pull.github.putList(comments, [
            for (final (id, line, body) in [
              (311, 2, 'Round it up.'),
              (312, 4, 'Name this constant.'),
            ])
              reviewCommentShape(
                id: id,
                review: 9001,
                who: 'you',
                at: DateTime.utc(2026, 11, 29, 12),
                body: body,
                path: 'lib/sled.dart',
                line: line,
                commit: pull.head,
                repository: PullOnGitHub.repository,
                number: PullOnGitHub.number,
              ),
          ], modified: DateTime.utc(2026, 11, 29, 13));
        });

        group(
          'when the server starts on this version and a device reads the review,',
          () {
            late List<PageEntry> thread;

            setUpAll(() async {
              await pull.world.restart();
              await pull.readByDevice();
              await allNamed(pull);
              thread = await readThread(pull);
            });

            test(
              'then each thread\'s comment is the one on its own lines (A724).',
              () {
                expect(postedIn(thread), [
                  'lib/sled.dart:2 "Name this constant." 311 discussion_r311',
                  'lib/sled.dart:4 "Round it up." 312 discussion_r312',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given the PR\'s review whose comment "Name this constant." you posted on lib/sled.dart:2, which made GitHub\'s thread 90011,',
      () {
        late PullOnGitHub pull;
        late String note;

        setUp(() async {
          pull = await brakesRead();
          note = await draftOn(pull, 2, 'Name this constant.');
          await post(pull);
          await readBack(pull, 90011);
        });

        test(
          'when you draft another comment in its note\'s thread and open Post\'s sheet, '
          'then the sheet has it as a reply to 90011, and no comment on lines (A724).',
          () async {
            await pull.world.reviews.editDraft(
              pull.pageId,
              note,
              'As gripRatio, say.',
            );

            final sheet = await pull.world.reviews.postSheet(pull.pageId);

            expect(
              [
                sheet.review.comments.length,
                for (final reply in sheet.replies)
                  (reply.note, reply.to, reply.body),
              ],
              [0, (note, 90011, 'As gripRatio, say.')],
            );
          },
        );

        test(
          'when you write to your agent in GitHub\'s thread 90011, '
          'then your words are in the note the comment was drafted in (A724).',
          () async {
            final written = await pull.world.reviews.noteOnGitHub(
              pull.pageId,
              90011,
              'Would you name it?',
              draft: false,
            );

            expect((written.kind, written.note), (PageEntryKind.write, note));
          },
        );
      },
    );

    group(
      'Given the PR\'s review, its PR read again every 50 ms, whose comment "Name this constant." you posted on lib/sled.dart:2,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesRead(
            pullEvery: const Duration(milliseconds: 50),
          );
          await draftOn(pull, 2, 'Name this constant.');
          await post(pull);
          await allNamed(pull);
          await readBack(pull, 90011);
        });

        group('when you delete it on GitHub, and the PR is read again,', () {
          late List<PageEntry> thread;

          setUpAll(() async {
            pull.github.putList(
              comments,
              [],
              modified: DateTime.utc(2026, 11, 29, 13),
            );
            await until(
              () async => (await readThread(
                pull,
              )).any((entry) => entry.goneAt != null),
              what: 'the comment found gone',
            );
            thread = await readThread(pull);
          });

          test(
            'then its thread keeps your words, their comment marked gone from GitHub (A724).',
            () {
              expect(
                [
                  for (final entry in thread)
                    if (entry.kind == PageEntryKind.draft ||
                        entry.kind == PageEntryKind.posted)
                      (entry.kind, entry.text, entry.goneAt != null),
                ],
                [
                  (PageEntryKind.draft, 'Name this constant.', false),
                  (PageEntryKind.posted, null, true),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the PR\'s review with your summary drafted as "Good to go once named.",',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await brakesRead();
          final summary = await pull.world.reviews.askSummary(pull.pageId, '');
          await pull.world.reviews.editDraft(
            pull.pageId,
            summary.id!,
            'Good to go once named.',
          );
        });

        group('when you Post it as "Good to go.",', () {
          late List<PageEntry> thread;

          setUpAll(() async {
            await post(pull, summary: 'Good to go.');
            thread = await readThread(pull);
          });

          test(
            'then its thread holds the words that went, by no comment on GitHub (A724).',
            () {
              expect(
                [
                  for (final entry in thread)
                    if (entry.kind == PageEntryKind.posted)
                      (entry.text, entry.github),
                ],
                [('Good to go.', null)],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
