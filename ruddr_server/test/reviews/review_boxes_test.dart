import 'package:ruddr_server/src/chats/place_drafts.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/box_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import 'support/pull_on_github.dart';

/// Every call that takes the words of one of a review's boxes empties that
/// box (S748; chat.md, *Your draft follows you*), whichever of its buttons
/// sends them: a new note's on lines, a thread's of GitHub's, your draft's
/// edit, Post's summary, and Ask an agent's. To a fake GitHub alone.
void main() {
  withServerpod(
    'A review\'s box, by the call its words go in',
    (builder, endpoints) {
      /// Your drafts, and PR acme/rocket-sled#7's review read by a device,
      /// rider's thread 101, "Why 2?", on lib/sled.dart:2.
      Future<({PullOnGitHub pull, PlaceDrafts drafts})> reviewed() async {
        final pull = await pullOnGitHub(
          builder,
          author: 'sled-maker',
          description: 'Softer brakes for the hill.',
          commits: [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ],
        );
        RuddrServices.decisions = pull.world.decisions;
        addTearDown(() => RuddrServices.decisions = null);
        final drafts = await boxesOver(pull.world.chats);
        pull.threadOn(id: 101, who: 'rider', body: 'Why 2?', line: 2);
        await pull.open();
        await pull.readByDevice();
        return (pull: pull, drafts: drafts);
      }

      group(
        'Given a PR\'s review with rider\'s thread "Why 2?" of GitHub\'s on lib/sled.dart:2, and "Name this constant." in the box you write in,',
        () {
          late PullOnGitHub pull;
          late PlaceDrafts drafts;
          late DraftPlace box;

          setUp(() async {
            (:pull, :drafts) = await reviewed();
            box = pageBox(pull.pageId, reply: 'the box');
            await drafts.set(box, 'Name this constant.');
          });

          test(
            'when you Start a review with it on lib/sled.dart:3, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.commentOnLines(
                asOwner(builder),
                pull.pageId,
                'lib/sled.dart:3',
                pull.head,
                'Name this constant.',
                box: box,
                sendId: 'starts-a-review',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you Add single comment with it on lib/sled.dart:3, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.commentOnLinesNow(
                asOwner(builder),
                pull.pageId,
                'lib/sled.dart:3',
                pull.head,
                'Name this constant.',
                box: box,
                sendId: 'adds-a-comment',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you ask for a Draft comment with it on lib/sled.dart:3, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.draftOnLines(
                asOwner(builder),
                pull.pageId,
                'lib/sled.dart:3',
                pull.head,
                'Name this constant.',
                box: box,
                sendId: 'drafts-on-lines',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you note it in rider\'s thread, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.noteOnGitHub(
                asOwner(builder),
                pull.pageId,
                101,
                'Name this constant.',
                false,
                box: box,
                sendId: 'notes-in-a-thread',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you Comment it in rider\'s thread, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.commentOnGitHub(
                asOwner(builder),
                pull.pageId,
                101,
                'Name this constant.',
                box: box,
                sendId: 'comments-in-a-thread',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you ask for your review\'s summary with it, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.askSummary(
                asOwner(builder),
                pull.pageId,
                'Name this constant.',
                box: box,
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );
        },
      );

      group(
        'Given a PR\'s review with your comment "Name this." drafted on lib/sled.dart:3, and "Name this constant." in the box you write in,',
        () {
          late PullOnGitHub pull;
          late PlaceDrafts drafts;
          late DraftPlace box;

          setUp(() async {
            (:pull, :drafts) = await reviewed();
            await pull.world.reviews.commentOnLines(
              pull.pageId,
              'lib/sled.dart:3',
              pull.head,
              'Name this.',
            );
            box = pageBox(pull.pageId, reply: 'the box');
            await drafts.set(box, 'Name this constant.');
          });

          test(
            'when you edit your draft to it, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.editDraft(
                asOwner(builder),
                pull.pageId,
                'n1',
                'Name this constant.',
                box: box,
                sendId: 'edits-a-draft',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you ask for a Draft comment with it in your comment\'s thread, '
            'then the box is empty.',
            () async {
              await endpoints.reviews.askDraft(
                asOwner(builder),
                pull.pageId,
                'n1',
                'Name this constant.',
                box: box,
                sendId: 'asks-for-a-draft',
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you Save it as your comment that waits in the PR\'s Conversation (A784), '
            'then the box is empty.',
            () async {
              final page = (await pull.world.pageRowsOf(pull.first)).single;

              await endpoints.issues.reply(
                asOwner(builder),
                page.projectId,
                PullOnGitHub.number,
                'Name this constant.',
                repository: PullOnGitHub.repository,
                box: box,
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );

          test(
            'when you Post your review with it as its summary, '
            'then the box is empty.',
            () async {
              final sheet = await pull.world.reviews.postSheet(pull.pageId);

              await endpoints.reviews.post(
                asOwner(builder),
                pull.pageId,
                ReviewVerdict.comment,
                'Name this constant.',
                sheet.stamp,
                box: box,
              );
              final held = await wordsIn(drafts, box);

              expect(held, isNull);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
