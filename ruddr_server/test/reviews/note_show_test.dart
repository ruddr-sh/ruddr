import 'package:ruddr_client/review_notes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pull_on_github.dart';

/// A review's threads as its agent reads them back (S979): `ruddr note show`
/// prints one, GitHub's comments, yours and its own under whose each is and
/// when, and its draft for GitHub as it stands with the agent's own from before
/// your edit; `ruddr note ls` a line for each. To a fake GitHub alone.
void main() {
  withServerpod('A review\'s threads, read back', (sessionBuilder, _) {
    const topic = PullOnGitHub.topic;

    /// What time it is where the reviews are kept.
    var now = DateTime(2026, 12, 29, 16);

    void nowIs(int hour, int minute) =>
        now = DateTime(2026, 12, 29, hour, minute);

    /// The review of PR acme/rocket-sled#7 on its coordinator's chat, read by a
    /// device, with rider's comment "Why 2?" of 15:40 on lib/sled.dart's line 2.
    Future<PullOnGitHub> withRider() async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: [
          (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
        ],
        now: () => now,
      );
      pull.github.putList('${PullOnGitHub.api}/pulls/7/comments', [
        reviewCommentShape(
          id: 101,
          review: 41,
          who: 'rider',
          at: DateTime(2026, 12, 29, 15, 40).toUtc(),
          body: 'Why 2?',
          path: 'lib/sled.dart',
          line: 2,
          commit: pull.head,
          repository: PullOnGitHub.repository,
          number: PullOnGitHub.number,
        ),
      ], modified: DateTime.utc(2026, 11, 29, 12));
      await pull.open();
      await pull.readByDevice();
      await pull.world.pages.setNotes(pull.pageId, PageNotes.atOnce);
      return pull;
    }

    /// [withRider]'s review, with your note "What do we say?" of 16:00 in
    /// rider's thread, n1, its agent's answer "The hill is steep." of 16:01 and
    /// draft "For the hill." of 16:03, and your edit of that, "For the steep
    /// hill.", of 16:07.
    Future<PullOnGitHub> edited() async {
      final pull = await withRider();
      final pages = pull.world.pages;
      nowIs(16, 0);
      await pull.world.reviews.noteOnGitHub(
        pull.pageId,
        101,
        'What do we say?',
        draft: false,
      );
      nowIs(16, 1);
      await pages.reply(pull.first.token, '$topic/n1', 'The hill is steep.');
      nowIs(16, 3);
      await pages.draft(pull.first.token, '$topic/n1', 'For the hill.');
      nowIs(16, 7);
      await pull.world.reviews.editDraft(
        pull.pageId,
        'n1',
        'For the steep hill.',
      );
      return pull;
    }

    /// What `ruddr note show` prints its agent of n1's thread in [pull]'s review.
    Future<String> shown(PullOnGitHub pull) =>
        pull.world.pages.showNote(pull.first.token, '$topic/n1');

    group(
      'Given rider\'s comment "Why 2?" on GitHub, your note under it here, its agent\'s answer and draft "For the hill.", and your edit of that at 16:07, "For the steep hill.",',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await edited();
        });

        test(
          'when its agent shows the note\'s thread, '
          'then it reads each message with whose it is and when, rider\'s among them, and the draft as you left it, with its own from before.',
          () async {
            expect(
              await shown(pull),
              '$topic/n1 · on the owner · in GitHub\'s thread on lib/sled.dart:2\n'
              '\n'
              '[rider on GitHub · 15:40]\n'
              'Why 2?\n'
              '\n'
              '[n1 · the owner · 16:00]\n'
              'What do we say?\n'
              '\n'
              '[n2 · you · 16:01]\n'
              'The hill is steep.\n'
              '\n'
              '[the draft for GitHub, not posted · edited by the owner at 16:07]\n'
              'For the steep hill.\n'
              '\n'
              '[your draft before that · 16:03]\n'
              'For the hill.',
            );
          },
        );

        test(
          'when its agent shows n9, which the review doesn\'t have, '
          'then it\'s refused as not found.',
          () async {
            await expectLater(
              pull.world.pages.showNote(pull.first.token, '$topic/n9'),
              throwsA(
                agentError(AgentErrorKind.notFound, 'no note $topic/n9'),
              ),
            );
          },
        );

        test(
          'when another chat\'s agent shows the note\'s thread, '
          'then it\'s refused, saying whose the review is.',
          () async {
            final other = await pull.world.coordinatorBeside(pull.first);

            await expectLater(
              pull.world.pages.showNote(other.token, '$topic/n1'),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  '$topic is chat:${pull.first.chatId}\'s: only its own agent '
                  'reads its threads',
                ),
              ),
            );
          },
        );

        test(
          'when another chat\'s agent lists the review\'s threads, '
          'then it\'s refused, saying whose the review is.',
          () async {
            final other = await pull.world.coordinatorBeside(pull.first);

            await expectLater(
              pull.world.pages.listNotes(other.token, topic),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  '$topic is chat:${pull.first.chatId}\'s: only its own agent '
                  'reads its threads',
                ),
              ),
            );
          },
        );
      },
    );

    group(
      'Given a draft of its agent\'s in rider\'s thread on GitHub, edited by you at 16:07,',
      () {
        late PullOnGitHub pull;

        setUp(() async {
          pull = await edited();
        });

        test(
          'when the server restarts, no device on the review, and its agent shows the thread, '
          'then rider\'s comment is there, as GitHub has it.',
          () async {
            await pull.world.restart();

            expect(
              await shown(pull),
              contains('\n\n[rider on GitHub · 15:40]\nWhy 2?\n\n'),
            );
          },
        );

        test(
          'when you post it at 16:20, and its agent shows the thread once the review has read your reply on GitHub, '
          'then it says it was posted, and where, and holds your words once.',
          () async {
            final events = await pull.readByDevice();
            nowIs(16, 20);
            final sheet = await pull.world.reviews.postSheet(pull.pageId);
            await pull.world.reviews.post(
              pull.pageId,
              ReviewVerdict.comment,
              '',
              sheet.stamp,
            );
            await until(
              () => events.any(
                (event) =>
                    event.github?.threads.any(
                      (thread) => thread.comments.length == 2,
                    ) ??
                    false,
              ),
              what: 'your reply read on GitHub',
            );
            final posted = pull.world
                .pageThreadOf(pull.first, topic)
                .lastWhere((entry) => entry['kind'] == 'posted');
            final parts = (await shown(pull)).split('\n\n');

            expect(
              [
                for (final part in parts)
                  if (part.endsWith('\nFor the steep hill.')) part,
              ],
              [
                '[posted on GitHub by the owner · 16:20 · ${posted['url']}]\n'
                    'For the steep hill.',
              ],
            );
          },
        );

        test(
          'when you delete it at 16:20, and its agent shows the thread, '
          'then it ends saying so, with no draft.',
          () async {
            nowIs(16, 20);
            await pull.world.reviews.discardDraft(pull.pageId, 'n1');

            expect(
              (await shown(pull)).split('\n\n').skip(4),
              ['[the owner discarded the draft · 16:20]'],
            );
          },
        );

        test(
          'when you delete it and undo that, and its agent shows the thread, '
          'then the draft stands as you edited it at 16:07, with its own from before.',
          () async {
            final dropped = await pull.world.reviews.dropDraft(
              pull.pageId,
              'n1',
            );
            await pull.world.reviews.restoreUnposted(dropped);

            expect((await shown(pull)).split('\n\n').skip(4), [
              '[the draft for GitHub, not posted · edited by the owner at 16:07]\n'
                  'For the steep hill.',
              '[your draft before that · 16:03]\nFor the hill.',
            ]);
          },
        );

        test(
          'when you write "Not yet sent" under it, its notes sent together, and its agent shows the thread, '
          'then it ends with the draft and its own from before, without those words.',
          () async {
            await pull.world.pages.setNotes(pull.pageId, PageNotes.together);
            await pull.world.pages.write(pull.pageId, 'n1', 'Not yet sent');

            expect(await shown(pull), isNot(contains('Not yet sent')));
          },
        );
      },
    );

    group(
      'Given rider\'s thread holding your edited draft, your ask for its review\'s summary, your note "Nice." on the review, resolved, and two that wait to be sent, "One more." under it and "Later." on line 2,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await edited();
          final pages = pull.world.pages;
          Future<PageEntry> note(String path, String text) => pages.note(
            pull.pageId,
            version: 0,
            path: path,
            element: '',
            address: path == reviewItselfPath ? null : pull.head,
            text: text,
          );
          await pull.world.reviews.askSummary(pull.pageId, '');
          final nice = await note(reviewItselfPath, 'Nice.');
          await pages.resolveYours(pull.pageId, nice.id!);
          await pages.setNotes(pull.pageId, PageNotes.together);
          await pages.write(pull.pageId, nice.id!, 'One more.');
          await note('lib/sled.dart:2', 'Later.');
        });

        test(
          'when its agent lists the review\'s threads, '
          'then each it was sent has a line: what it\'s on, whose turn it is, and the draft, edited by you at 16:07.',
          () async {
            expect(
              (await pull.world.pages.listNotes(pull.first.token, topic)).split(
                '\n',
              ),
              [
                '$topic/n1 · in GitHub\'s thread on lib/sled.dart:2 · on the owner · '
                    'draft edited by the owner at 16:07',
                '$topic/n5 · on your review\'s summary · on you',
                '$topic/n6 · on the review · resolved',
              ],
            );
          },
        );

        test(
          'when its agent shows the note that waits to be sent, '
          'then it\'s refused as not found.',
          () async {
            await expectLater(
              pull.world.pages.showNote(pull.first.token, '$topic/n8'),
              throwsA(
                agentError(AgentErrorKind.notFound, 'no note $topic/n8'),
              ),
            );
          },
        );
      },
    );

    group('Given a review with a note of yours, "Why 2?", on line 2,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await withRider();
        nowIs(16, 0);
        await pull.world.pages.note(
          pull.pageId,
          version: 0,
          path: 'lib/sled.dart:2',
          element: '',
          address: pull.head,
          text: 'Why 2?',
        );
      });

      test(
        'when its agent shows the thread, '
        'then it reads the line as the note shows it, your words, and that it\'s its turn.',
        () async {
          expect(
            await shown(pull),
            '$topic/n1 · on you · on lib/sled.dart:2 at '
            '${pull.head.substring(0, 7)}\n'
            '  2 | brakes 2\n'
            '\n'
            '[n1 · the owner · 16:00]\n'
            'Why 2?',
          );
        },
      );
    });

    group(
      'Given your comment "Two grips it." on lib/sled.dart\'s line 2, posted at 16:20, and its thread read on GitHub,',
      () {
        late PullOnGitHub pull;

        setUpAll(() async {
          pull = await withRider();
          final events = await pull.readByDevice();
          nowIs(16, 20);
          await pull.world.reviews.commentOnLines(
            pull.pageId,
            'lib/sled.dart:2',
            pull.head,
            'Two grips it.',
          );
          final sheet = await pull.world.reviews.postSheet(pull.pageId);
          await pull.world.reviews.post(
            pull.pageId,
            ReviewVerdict.comment,
            '',
            sheet.stamp,
          );
          await until(
            () => events.any(
              (event) =>
                  event.github?.threads.any(
                    (thread) => thread.comments.any(
                      (comment) => comment.body == 'Two grips it.',
                    ),
                  ) ??
                  false,
            ),
            what: 'your comment read on GitHub',
          );
        });

        test(
          'when its agent shows the comment\'s thread, '
          'then it reads the line it\'s on, and that you posted it.',
          () async {
            expect(
              await shown(pull),
              startsWith(
                '$topic/n1 · on the owner · on lib/sled.dart:2 at '
                '${pull.head.substring(0, 7)}\n'
                '  2 | brakes 2\n'
                '\n'
                '[posted on GitHub by the owner · 16:20 · ',
              ),
            );
          },
        );
      },
    );

    group('Given a review with no note of yours,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await withRider();
      });

      test(
        'when its agent lists the review\'s threads, '
        'then it reads that there are none.',
        () async {
          expect(
            await pull.world.pages.listNotes(pull.first.token, topic),
            'no notes on $topic',
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
