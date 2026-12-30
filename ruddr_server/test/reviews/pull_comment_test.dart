import 'dart:async';

import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/harbor_pulls.dart' show unpostedHeld;
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_on_github.dart';

/// Your comment in a pull request's Conversation (A784; github.md): kept, by
/// its number, as an issue's reply is, posted as GitHub's comment and never a
/// review, in the Conversation from then on; and its agent's draft of it. To a
/// fake GitHub alone, signed in as you.
void main() {
  withServerpod('Your comment on a pull request', (sessionBuilder, _) {
    const repository = PullOnGitHub.repository;
    const number = PullOnGitHub.number;
    const comments = '${PullOnGitHub.api}/issues/7/comments';
    const timeline = '${PullOnGitHub.api}/issues/7/timeline';
    final opened = DateTime.utc(2026, 11, 29, 8, 30);

    /// PR acme/rocket-sled#7 by sled-maker, its review open on its
    /// coordinator's chat, GitHub giving #7 among the repository's issues too,
    /// as it numbers the two together (mechanics only).
    Future<PullOnGitHub> sledReview({
      bool typesNotes = false,
      DateTime Function()? now,
    }) async {
      final pull = await pullOnGitHub(
        sessionBuilder,
        author: 'sled-maker',
        description: 'Softer brakes for the hill.',
        commits: [
          (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
        ],
        typesNotes: typesNotes,
        now: now,
      );
      pull.github
        ..put(
          '${PullOnGitHub.api}/issues/$number',
          {
            ...issueShape(
              repository: repository,
              number: number,
              title: 'Tune the sled\'s brakes',
              author: 'sled-maker',
              at: opened,
            ),
            'pull_request': {'html_url': PullOnGitHub.url},
          },
          modified: opened,
        )
        ..putList(comments, [], modified: opened);
      await pull.open();
      return pull;
    }

    /// The project its review is in (mechanics only).
    Future<int> projectOf(PullOnGitHub pull) async =>
        (await pull.world.pageRowsOf(pull.first)).single.projectId;

    /// What a device showing its Conversation is told of what you wrote for it,
    /// followed until the test ends, once its first came (mechanics only).
    Future<List<IssueGlance>> followsBox(PullOnGitHub pull) async {
      final glances = <IssueGlance>[];
      final watching = pull.world.reviews
          .issue(await projectOf(pull), number, repository: repository)
          .listen(glances.add);
      addTearDown(watching.cancel);
      await until(() => glances.isNotEmpty, what: '#7\'s box read');
      return glances;
    }

    /// The last Conversation [events] told, each item's author and words
    /// (mechanics only).
    List<(String?, String?)> saidIn(List<ReviewEvent> events) => [
      for (final item
          in events.lastWhere((event) => event.github != null).github!.talk)
        (item.who, item.body),
    ];

    group(
      'Given PR acme/rocket-sled#7 by sled-maker, its review followed by a device, and nothing of yours on it,',
      () {
        late PullOnGitHub pull;
        late int project;
        late List<ReviewEvent> events;
        late List<IssueGlance> glances;

        setUp(() async {
          pull = await sledReview();
          project = await projectOf(pull);
          events = await pull.readByDevice();
          glances = await followsBox(pull);
        });

        group('when you keep "Yes, both do." for it and post it,', () {
          setUp(() async {
            await pull.world.reviews.replyToIssue(
              project,
              number,
              'Yes, both do.',
              repository: repository,
            );
            await pull.world.reviews.postIssueReply(
              project,
              number,
              words: 'Yes, both do.',
              repository: repository,
            );
            await until(
              () => saidIn(events).length > 1 && glances.last.reply == null,
              what: 'your comment in the Conversation, and none waiting',
            );
          });

          test('then GitHub gets one comment, and no review.', () {
            expect(
              [
                for (final write in pull.github.writes)
                  [write.path, write.body],
              ],
              [
                [
                  comments,
                  {'body': 'Yes, both do.'},
                ],
              ],
            );
          });

          test('then its Conversation ends in it, as yours.', () {
            expect(saidIn(events), [
              ('sled-maker', 'Softer brakes for the hill.'),
              ('you', 'Yes, both do.'),
            ]);
          });
        });

        test(
          'when GitHub takes your comment "Yes, both do." but loses its answer, and you post again, '
          'then GitHub got it once, and the Conversation ends in it.',
          () async {
            final reviews = pull.world.reviews;
            Future<void> posts() => reviews.postIssueReply(
              project,
              number,
              words: 'Yes, both do.',
              repository: repository,
            );
            await reviews.replyToIssue(
              project,
              number,
              'Yes, both do.',
              repository: repository,
            );
            pull.github.loseNextAnswer(comments, taken: true);
            await expectLater(posts(), throwsA(isA<AgentException>()));
            await posts();
            await until(
              () => saidIn(events).length > 1,
              what: 'your comment in the Conversation',
            );

            expect(
              [
                for (final write in pull.github.writes) write.body['body'],
                ...saidIn(events),
              ],
              [
                'Yes, both do.',
                ('sled-maker', 'Softer brakes for the hill.'),
                ('you', 'Yes, both do.'),
              ],
            );
          },
        );
      },
    );

    test(
      'Given #7\'s review read once, and rider\'s "Thanks." on GitHub since, '
      'when a device opens it, and you post "Yes, both do." before GitHub answers what #7 holds, '
      'then its Conversation has both once that read ends, yours last.',
      () async {
        final pull = await sledReview();
        final project = await projectOf(pull);
        pull.github.putList(timeline, [
          {
            'event': 'commented',
            ...issueCommentShape(
              repository: repository,
              number: number,
              id: 501,
              author: 'rider',
              at: DateTime.utc(2026, 11, 29, 10),
              body: 'Thanks.',
            ),
          },
        ], modified: DateTime.utc(2026, 11, 29, 10));
        final answers = Completer<void>();
        addTearDown(() {
          if (!answers.isCompleted) answers.complete();
        });
        pull.github
          ..holdsAnswers = answers.future
          ..holdsOnly = (path) => path == timeline;
        final before = pull.github.requests.length;
        final events = await pull.world.reviewViewing(pull.pageId);
        await until(
          () => pull.github.requests
              .skip(before)
              .any((request) => request.path.startsWith(timeline)),
          what: 'its Conversation asked of GitHub',
        );
        await pull.world.reviews.replyToIssue(
          project,
          number,
          'Yes, both do.',
          repository: repository,
        );
        await pull.world.reviews.postIssueReply(
          project,
          number,
          words: 'Yes, both do.',
          repository: repository,
        );
        answers.complete();
        await until(
          () => events.any(
            (event) =>
                event.github?.talk.any((item) => item.who == 'rider') ?? false,
          ),
          what: 'rider\'s comment read',
        );

        expect(saidIn(events), [
          ('sled-maker', 'Softer brakes for the hill.'),
          ('rider', 'Thanks.'),
          ('you', 'Yes, both do.'),
        ]);
      },
    );

    group(
      'Given "Yes, both do." in the box at the foot of #7\'s Conversation, on two devices,',
      () {
        late PullOnGitHub pull;
        late int project;
        late List<List<IssueGlance>> devices;
        late ChatDraft draft;

        setUp(() async {
          pull = await sledReview();
          project = await projectOf(pull);
          devices = [await followsBox(pull), await followsBox(pull)];
          draft = await pull.world.reviews.setIssueDraft(
            project,
            number,
            'Yes, both do.',
            note: false,
            repository: repository,
          );
        });

        /// Keeps the words of [draft] as your comment, naming it, and nothing
        /// more, as a device whose connection goes right after does.
        Future<void> keepsIt() => pull.world.reviews.replyToIssue(
          project,
          number,
          'Yes, both do.',
          repository: repository,
          joins: true,
          takes: draft.version,
        );

        test(
          'when you keep them as your comment, and nothing more comes from your device, '
          'then both hold it waiting for Post, their box empty.',
          () async {
            await keepsIt();
            for (final glances in devices) {
              await until(
                () =>
                    glances.last.reply != null &&
                    glances.last.draft!.text == '',
                what: 'the comment told, and its box',
              );
            }

            expect(
              [
                for (final glances in devices)
                  (glances.last.reply!.words, glances.last.draft!.text),
              ],
              [('Yes, both do.', ''), ('Yes, both do.', '')],
            );
          },
        );

        test(
          'when your phone writes "And 2.2?" there, and your PC keeps the words it had, '
          'then the phone\'s stay in the box.',
          () async {
            await pull.world.reviews.setIssueDraft(
              project,
              number,
              'And 2.2?',
              note: false,
              repository: repository,
            );
            await keepsIt();
            await until(
              () => devices.first.last.reply != null,
              what: 'the comment told',
            );

            expect(devices.first.last.draft!.text, 'And 2.2?');
          },
        );

        test(
          'when the server starts again, '
          'then its box holds them still.',
          () async {
            await pull.world.restart();
            final glances = await followsBox(pull);

            expect(glances.last.draft!.text, 'Yes, both do.');
          },
        );

        test(
          'when they go as a note to its agent, '
          'then the box is empty, and the note is on the review itself.',
          () async {
            final note = await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: reviewItselfPath,
              element: '',
              text: 'Yes, both do.',
              takes: draft.version,
            );
            await until(
              () => devices.first.last.draft!.text == '',
              what: 'its box told empty',
            );

            expect(
              (note.path, devices.first.last.reply),
              (reviewItselfPath, null),
            );
          },
        );
      },
    );

    group(
      'Given #7\'s review held by the chat that opened it, and your Draft reply, "Say which releases.", from the box at its Conversation\'s foot,',
      () {
        late PullOnGitHub pull;
        late int project;
        late List<IssueGlance> glances;

        setUp(() async {
          pull = await sledReview(typesNotes: true);
          project = await projectOf(pull);
          await pull.readByDevice();
          glances = await followsBox(pull);
          await pull.world.reviews.draftOnLines(
            pull.pageId,
            reviewItselfPath,
            null,
            'Say which releases.',
          );
        });

        /// Its agent's draft [words], and what it's refused with, if it is
        /// (mechanics only).
        Future<AgentException?> drafts(String words) async {
          try {
            await pull.world.pages.draft(
              pull.first.token,
              '${PullOnGitHub.topic}/n1',
              words,
            );
            return null;
          } on AgentException catch (refused) {
            return refused;
          }
        }

        group('when its agent drafts "Both do.",', () {
          setUp(() async {
            await drafts('Both do.');
            await until(
              () => glances.last.reply != null,
              what: 'its draft waiting',
            );
          });

          test('then it waits for your Post as its chat\'s words.', () {
            expect(
              (glances.last.reply!.words, glances.last.reply!.byChatId),
              ('Both do.', pull.first.chatId),
            );
          });

          test('then nothing reaches GitHub.', () {
            expect(pull.github.writes, isEmpty);
          });

          test('then your review holds nothing of it.', () async {
            final row = unpostedHeld([
              await pull.world.reviews
                  .unposted(project)
                  .first
                  .timeout(const Duration(seconds: 10)),
            ]).single;

            expect(
              (row.comment, row.comments, row.replies, row.summary),
              (true, 0, 0, false),
            );
          });
        });

        test(
          'when "Yes, both do." of yours waits there, and its agent drafts "Both do.", '
          'then the draft is refused, and yours stays.',
          () async {
            await pull.world.reviews.replyToIssue(
              project,
              number,
              'Yes, both do.',
              repository: repository,
            );
            await until(
              () => glances.last.reply != null,
              what: 'your comment waiting',
            );
            final refused = await drafts('Both do.');

            expect(
              (refused?.kind, glances.last.reply?.words),
              (AgentErrorKind.invalid, 'Yes, both do.'),
            );
          },
        );
      },
    );

    group(
      'Given #7\'s review held by the chat that opened it, its notes sent at once, and your Draft reply of 16:00, "Say which releases.", n1, from the box at its Conversation\'s foot,',
      () {
        const topic = PullOnGitHub.topic;
        late DateTime now;
        late PullOnGitHub pull;
        late int project;
        late String asked;

        /// Its agent drafts [words] in [note]'s thread, at 16:03.
        Future<void> drafts(String words, {String note = 'n1'}) async {
          now = DateTime(2026, 12, 29, 16, 3);
          await pull.world.pages.draft(
            pull.first.token,
            '$topic/$note',
            words,
          );
        }

        /// Your comment is [words] from 16:07 on.
        Future<void> changes(String words) async {
          now = DateTime(2026, 12, 29, 16, 7);
          await pull.world.reviews.replyToIssue(
            project,
            number,
            words,
            repository: repository,
          );
        }

        setUp(() async {
          now = DateTime(2026, 12, 29, 16);
          pull = await sledReview(typesNotes: true, now: () => now);
          project = await projectOf(pull);
          await pull.readByDevice();
          await pull.world.pages.setNotes(pull.pageId, PageNotes.atOnce);
          await pull.world.reviews.draftOnLines(
            pull.pageId,
            reviewItselfPath,
            null,
            'Say which releases.',
          );
          asked = await pull.world.nextWatch(pull.first);
        });

        test(
          'when it goes in, '
          'then it says how its agent drafts it, for your Post reply.',
          () {
            expect(
              asked,
              '$topic page note n1 on the review · “Say which releases.”\n'
              '  Draft reply: draft it for GitHub with `ruddr note draft '
              '$topic/n1`; it waits for the owner\'s Post reply.',
            );
          },
        );

        test(
          'when its agent drafts "Both do." at 16:03, and lists the review\'s threads, '
          'then your note is resolved, and the comment is that agent\'s.',
          () async {
            await drafts('Both do.');

            expect(
              await pull.world.pages.listNotes(pull.first.token, topic),
              '$topic/n1 · on the review · resolved\n'
              'the comment on the pull request · written by you at 16:03',
            );
          },
        );

        test(
          'when its agent opens a note of its own on the review, drafts "Both do." there at 16:03, and lists the review\'s threads, '
          'then its note stays open, for you to answer.',
          () async {
            final note = await pull.world.pages.openNote(
              pull.first.token,
              topic,
              on: 'review',
              markdown: 'It reads both.',
            );
            await drafts('Both do.', note: note.split('/').last);

            expect(
              (await pull.world.pages.listNotes(
                pull.first.token,
                topic,
              )).split('\n')[1],
              '$note · on the review · on the owner',
            );
          },
        );

        test(
          'when its agent drafts "Both do." at 16:03, you change it to "Both do, this week." at 16:07, and its agent shows n1, '
          'then it reads the comment as you left it, with its own from before.',
          () async {
            await drafts('Both do.');
            await changes('Both do, this week.');

            expect(
              await pull.world.pages.showNote(pull.first.token, '$topic/n1'),
              '$topic/n1 · resolved · on the review\n'
              '\n'
              '[n1 · the owner, asking for a draft · 16:00]\n'
              'Say which releases.\n'
              '\n'
              '[the comment on the pull request, not posted · edited by the owner at 16:07]\n'
              'Both do, this week.\n'
              '\n'
              '[your draft before that · 16:03]\n'
              'Both do.',
            );
          },
        );

        test(
          'when its agent drafts "Both do.", you change it to "Both do, this week." at 16:07, and write "Is that so?" in n1, '
          'then your words go in with the comment as you left it.',
          () async {
            await drafts('Both do.');
            await changes('Both do, this week.');
            await pull.world.pages.write(pull.pageId, 'n1', 'Is that so?');

            expect(
              await pull.world.nextWatch(pull.first),
              '$topic page note n2 in n1 · “Is that so?”\n'
              '  The comment on the pull request that waits, as the owner edited it at 16:07:\n'
              '  > Both do, this week.',
            );
          },
        );

        test(
          'when its agent drafts "Both do.", you change it at 16:07, and note "Why 2?" on lib/sled.dart\'s line 2, '
          'then that goes in with none of the comment.',
          () async {
            await drafts('Both do.');
            await changes('Both do, this week.');
            await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: 'lib/sled.dart:2',
              element: '',
              address: pull.head,
              text: 'Why 2?',
            );

            expect(
              await pull.world.nextWatch(pull.first),
              '$topic page note n2 on lib/sled.dart:2 at '
              '${pull.head.substring(0, 7)} · “Why 2?”\n'
              '  2 | brakes 2',
            );
          },
        );

        test(
          'when its agent drafts "Both do.", you change it at 16:07, note "Why 2?" on lib/sled.dart\'s line 2, and its agent shows that, '
          'then it reads none of the comment.',
          () async {
            await drafts('Both do.');
            await changes('Both do, this week.');
            await pull.world.pages.note(
              pull.pageId,
              version: 0,
              path: 'lib/sled.dart:2',
              element: '',
              address: pull.head,
              text: 'Why 2?',
            );
            await pull.world.nextWatch(pull.first);

            expect(
              await pull.world.pages.showNote(pull.first.token, '$topic/n2'),
              '$topic/n2 · on you · on lib/sled.dart:2 at '
              '${pull.head.substring(0, 7)}\n'
              '  2 | brakes 2\n'
              '\n'
              '[n2 · the owner · 16:07]\n'
              'Why 2?',
            );
          },
        );

        test(
          'when your "Both do, this week." of 16:07 waits, and you ask for it again from the box, "Shorter.", '
          'then the ask quotes yours, as the comment it takes the place of.',
          () async {
            await changes('Both do, this week.');
            await pull.world.reviews.draftOnLines(
              pull.pageId,
              reviewItselfPath,
              null,
              'Shorter.',
            );

            expect(
              await pull.world.nextWatch(pull.first),
              '$topic page note n2 on the review · “Shorter.”\n'
              '  Draft reply: draft it for GitHub with `ruddr note draft '
              '$topic/n2`; it waits for the owner\'s Post reply.\n'
              '  It takes the place of the one that waits, as the owner wrote it at 16:07:\n'
              '  > Both do, this week.',
            );
          },
        );

        test(
          'when your "Both do, this week." waits, you ask for it again from the box, and its agent drafts "Both." there, '
          'then that takes the place of yours.',
          () async {
            await changes('Both do, this week.');
            await pull.world.reviews.draftOnLines(
              pull.pageId,
              reviewItselfPath,
              null,
              'Shorter.',
            );
            await drafts('Both.', note: 'n2');

            expect((await followsBox(pull)).last.reply!.words, 'Both.');
          },
        );
      },
    );

    test(
      'Given "Say why 2." drafted on #7\'s line 2 and "Yes, both do." waiting for its Conversation, deleted together, '
      'when its agent drops the review, and you undo, '
      'then your comment is back, though the review\'s drafts are not.',
      () async {
        final pull = await sledReview();
        final project = await projectOf(pull);
        final reviews = pull.world.reviews;
        await pull.readByDevice();
        final glances = await followsBox(pull);
        await reviews.commentOnLines(
          pull.pageId,
          'lib/sled.dart:2',
          pull.head,
          'Say why 2.',
        );
        await reviews.replyToIssue(
          project,
          number,
          'Yes, both do.',
          repository: repository,
        );
        final row = unpostedHeld([
          await reviews
              .unposted(project)
              .first
              .timeout(const Duration(seconds: 10)),
        ]).single;
        final dropped = await reviews.dropUnposted(row.key);
        await until(
          () => glances.last.reply == null,
          what: 'your comment deleted',
        );
        await pull.world.pages.drop(
          pull.first.token,
          topic: PullOnGitHub.topic,
        );

        await expectLater(
          reviews.restoreUnposted(dropped),
          throwsA(isA<AgentException>()),
        );
        await until(
          () => glances.last.reply != null,
          what: 'your comment back',
        );

        expect(glances.last.reply!.words, 'Yes, both do.');
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
