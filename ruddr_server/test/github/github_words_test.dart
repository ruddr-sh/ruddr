import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show takeAway;
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// The files you pick with `#` in words for GitHub (L645): by their paths in
/// their projects, whichever way the words go, and never by where they are
/// on this computer; and the chats you mention there, by their names alone. GitHub is a stand-in signed in as sam, you, with
/// made-up PRs and issues of harbor-dev/harbor.
void main() {
  withServerpod('Words for GitHub', (sessionBuilder, _) {
    const repository = HarborPulls.repository;
    const pull = '${HarborPulls.api}/pulls/11';
    const replies = '${HarborPulls.api}/issues/5/comments';
    final opened = DateTime.utc(2026, 12, 9, 12);
    final updated = DateTime.utc(2026, 12, 10, 12);

    /// Harbor with PR #11 by mira, which writes lib/dock.dart, tove's comment
    /// 901 on its first line, and issue #5 by mira; and its review, read by a
    /// device, with the folder its server keeps it in.
    Future<({HarborPulls harbor, int review, String folder})>
    harborOnGitHub() async {
      final harbor = await harborPulls(sessionBuilder);
      await harbor.put([
        HarborPull(
          11,
          title: 'Moor the ferry',
          author: 'mira',
          association: 'MEMBER',
          at: opened,
        ),
      ], updated: updated);
      harbor
        ..github.putList('$pull/comments', [
          reviewCommentShape(
            id: 901,
            review: 90,
            who: 'tove',
            at: opened,
            body: 'Which pier?',
            path: 'lib/dock.dart',
            line: 1,
            commit: harbor.heads[11]!,
            repository: repository,
            number: 11,
          ),
        ], modified: updated)
        ..putIssue(
          issueShape(
            repository: repository,
            number: 5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: opened,
            updated: updated,
            body: 'Silt fills the north basin.',
          ),
          modified: updated,
        );
      final page = await harbor.world.reviews.openPull(harbor.projectId, 11);
      final review = page.id!;
      final reviewing = await harbor.world.reviewViewing(review);
      await until(
        () => reviewing.any(
          (event) => event.github?.threads.isNotEmpty ?? false,
        ),
        what: 'tove\'s thread read',
      );
      return (
        harbor: harbor,
        review: review,
        folder: '${harbor.world.directory}/${page.folder}',
      );
    }

    /// The whole path of [name], a file at the top of project tide, made
    /// beside harbor in [harbor]'s server.
    Future<String> fileOfTide(HarborPulls harbor, String name) async {
      final tide = await gitRepository(name: 'tide');
      await harbor.world.projects.make(tide, name: 'tide');
      return (await File('$tide/$name').create()).path;
    }

    /// The whole path of [name], a file in a folder no project holds.
    Future<String> fileOfNoProject(String name) async {
      final folder = await Directory('/dev/shm').createTemp('loose.');
      addTearDown(() => takeAway(folder));
      return (await File('${folder.path}/$name').create()).path;
    }

    /// Writes [to] in place of [from] in the thread of the review kept in
    /// [folder], as its server keeps it on the disk.
    Future<void> rewriteThread(
      String folder, {
      required String from,
      required String to,
    }) async {
      final thread = File('$folder/thread.jsonl');
      await thread.writeAsString(
        (await thread.readAsString()).replaceFirst(from, to),
      );
    }

    /// The bodies of the writes GitHub took of [harbor]'s.
    List<Object?> bodiesOf(HarborPulls harbor) => [
      for (final write in harbor.github.writes) write.body['body'],
    ];

    group(
      'Given harbor\'s PR #11 and its issue #5, and your words "See" with three files picked in them, harbor\'s lib/dock.dart, project tide\'s tide.dart and plan.md of no project, and the chat Night watch mentioned,',
      () {
        late HarborPulls harbor;
        late int review;
        late String folder;
        late String picked;
        const said =
            'See `lib/dock.dart`, `tide/tide.dart` and `plan.md`, by Night watch.';

        setUp(() async {
          (:harbor, :review, :folder) = await harborOnGitHub();
          picked =
              'See #${harbor.checkout}/lib/dock.dart, '
              '#${await fileOfTide(harbor, 'tide.dart')} and '
              '#${await fileOfNoProject('plan.md')}, by @Night watch (chat 12).';
        });

        test(
          'when you add them as a single comment on lib/dock.dart:1, '
          'then GitHub and the comment\'s thread get each file by its path in its project, and the last by its name.',
          () async {
            final entry = await harbor.world.reviews.commentOnLinesNow(
              review,
              'lib/dock.dart:1',
              harbor.heads[11],
              picked,
            );

            expect(
              [entry.text, ...bodiesOf(harbor)],
              [said, said],
            );
          },
        );

        test(
          'when you start a review with them on lib/dock.dart:1, write them as its summary and request changes, '
          'then the comment and the summary say what Post\'s sheet showed, each file by its path in its project.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.commentOnLines(
              review,
              'lib/dock.dart:1',
              harbor.heads[11],
              picked,
            );
            final sheet = await reviews.postSheet(review);
            await reviews.post(
              review,
              ReviewVerdict.requestChanges,
              picked,
              sheet.stamp,
            );

            final sent = harbor.github.writes.single.body;
            expect(
              [
                sheet.review.comments.single.body,
                sent['event'],
                sent['body'],
                for (final comment in sent['comments']! as List)
                  (comment as Map)['body'],
              ],
              [said, 'REQUEST_CHANGES', said, said],
            );
          },
        );

        test(
          'when you reply with them in tove\'s thread on GitHub and post the review, '
          'then the reply says what Post\'s sheet showed, each file by its path in its project.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.commentOnGitHub(review, 901, picked);
            final sheet = await reviews.postSheet(review);
            await reviews.post(
              review,
              ReviewVerdict.comment,
              '',
              sheet.stamp,
            );

            expect(
              [sheet.replies.single.body, ...bodiesOf(harbor)],
              [said, said],
            );
          },
        );

        test(
          'when a summary drafted from them, kept with their whole paths as before L645, is posted after a restart, '
          'then GitHub gets what Post\'s sheet showed, each file by its path in its project.',
          () async {
            final asked = await harbor.world.reviews.askSummary(review, '');
            await harbor.world.reviews.editDraft(review, asked.id!, 'Old.');
            await rewriteThread(folder, from: 'Old.', to: picked);
            await harbor.restart();
            final reviews = harbor.world.reviews;
            final sheet = await reviews.postSheet(review);
            await reviews.post(
              review,
              ReviewVerdict.comment,
              sheet.review.summary!,
              sheet.stamp,
            );

            expect(
              [sheet.review.summary, ...bodiesOf(harbor)],
              [said, said],
            );
          },
        );

        test(
          'when you write them on the Reply side of #5\'s box, '
          'then what you haven\'t posted lists them, each file by its path in its project.',
          () async {
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              picked,
              note: false,
            );
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(row.words, said);
          },
        );

        test(
          'when you reply to #5 with them, and GitHub refuses the first Post and takes the second, '
          'then both sent what Post\'s sheet showed, each file by its path in its project.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, picked);
            final sheet = await reviews.issuePostSheet(harbor.projectId, 5);
            harbor.github.answerNext(502, path: replies);
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 5, words: sheet.words),
              throwsA(isA<AgentException>()),
            );
            await reviews.postIssueReply(
              harbor.projectId,
              5,
              words: sheet.words,
            );

            expect([sheet.words, ...bodiesOf(harbor)], [said, said, said]);
          },
        );

        test(
          'when you reply to #5 with them, and Post it by what the server kept it as, with no sheet opened, '
          'then GitHub gets that, each file by its path in its project (A804).',
          () async {
            final reviews = harbor.world.reviews;
            final kept = await reviews.replyToIssue(
              harbor.projectId,
              5,
              picked,
            );
            await reviews.postIssueReply(harbor.projectId, 5, words: kept);

            expect([kept, ...bodiesOf(harbor)], [said, said]);
          },
        );

        test(
          'when you reply to #5 with them, GitHub takes the Post but its answer is lost, and you Post again, '
          'then GitHub got your reply once.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, picked);
            final sheet = await reviews.issuePostSheet(harbor.projectId, 5);
            harbor.github.loseNextAnswer(replies, taken: true);
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 5, words: sheet.words),
              throwsA(isA<AgentException>()),
            );
            await reviews.postIssueReply(
              harbor.projectId,
              5,
              words: sheet.words,
            );

            expect(bodiesOf(harbor), [said]);
          },
        );

        test(
          'when your reply to #5, kept with their whole paths as before L645, is posted, '
          'then GitHub gets what #5\'s glance showed, each file by its path in its project.',
          () async {
            await IssueReplyDraft.db.insertRow(
              sessionBuilder.build(),
              IssueReplyDraft(
                projectId: harbor.projectId,
                repository: repository,
                number: 5,
                words: picked,
                writtenAt: updated,
              ),
            );
            final glances = await harbor.watchIssue(5);
            await harbor.world.reviews.postIssueReply(
              harbor.projectId,
              5,
              words: glances.last.reply!.words,
            );

            expect(bodiesOf(harbor), [said]);
          },
        );

        test(
          'when a note of harbor\'s is posted as an issue titled and written with them, '
          'then the issue\'s title and its text name each file by its path in its project.',
          () async {
            const note = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a71';
            final projects = harbor.world.projects;
            await projects.save(
              NoteView(
                id: note,
                projectId: harbor.projectId,
                title: picked,
                text: picked,
              ),
            );
            await projects.postIssue(note, picked, picked);

            final issue = harbor.github.issues.single;
            expect((issue.title, issue.body), (said, said));
          },
        );

        test(
          'when a note of harbor\'s is posted as an issue with them, GitHub takes it but its answer is lost, and you Post again, '
          'then GitHub has the issue once.',
          () async {
            const note = '0b7f6a1e-2c3d-4e5f-8a9b-0c1d2e3f4a72';
            final projects = harbor.world.projects;
            await projects.save(
              NoteView(
                id: note,
                projectId: harbor.projectId,
                title: 'Moorings',
                text: picked,
              ),
            );
            harbor.github.loseNextAnswer(
              '${HarborPulls.api}/issues',
              taken: true,
            );
            await expectLater(
              projects.postIssue(note, 'Moorings', picked),
              throwsA(isA<AgentException>()),
            );
            await projects.postIssue(note, 'Moorings', picked);

            expect(
              [for (final issue in harbor.github.issues) issue.body],
              [said],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
