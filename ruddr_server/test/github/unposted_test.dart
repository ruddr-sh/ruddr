import 'dart:convert';

import 'package:ruddr_client/waits_for_post.dart' show editsBeside;
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/held_sessions.dart';
import '../decisions/support/decision_world.dart' show pngImage;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/sessions.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// What you haven't posted on GitHub (S709; github.md, *What you haven't
/// posted*): one row for each PR and each issue that holds something of
/// yours, what moves it, and what takes it away, on every device. GitHub is
/// a stand-in signed in as sam, you, with made-up PRs and issues of
/// harbor-dev/harbor.
void main() {
  withServerpod('What you haven\'t posted', (sessionBuilder, endpoints) {
    const repository = HarborPulls.repository;
    const other = HarborPulls.other;
    final opened = DateTime.utc(2026, 12, 9, 12);
    final updated = DateTime.utc(2026, 12, 10, 12);
    final later = DateTime.utc(2026, 12, 11, 12);

    /// Harbor's PR #11 "Moor the ferry" by mira, holding [reviews] on GitHub.
    HarborPull ferry({List<Map<String, Object?>> reviews = const []}) =>
        HarborPull(
          11,
          title: 'Moor the ferry',
          author: 'mira',
          association: 'MEMBER',
          at: opened,
          reviews: reviews,
        );

    /// Harbor with PR #11 on GitHub, its review opened from its row, held by
    /// no chat, and read again every [pullEvery].
    Future<({HarborPulls harbor, Page review})> harborWithFerry({
      Duration pullEvery = const Duration(hours: 1),
    }) async {
      final harbor = await harborPulls(sessionBuilder, pullEvery: pullEvery);
      await harbor.put([ferry()], updated: updated);
      return (
        harbor: harbor,
        review: await harbor.world.reviews.openPull(harbor.projectId, 11),
      );
    }

    /// Your comment [words] on lib/dock.dart:1 of [review], drafted.
    Future<PageEntry> comments(
      HarborPulls harbor,
      Page review,
      String words,
    ) => harbor.world.reviews.commentOnLines(
      review.id!,
      'lib/dock.dart:1',
      harbor.heads[11],
      words,
    );

    /// Harbor's issue #5 "Dredge the channel", by mira, [state], last updated
    /// at [updated].
    Map<String, Object?> channel({
      String state = 'open',
      required DateTime updated,
    }) => issueShape(
      repository: repository,
      number: 5,
      title: 'Dredge the channel',
      author: 'mira',
      association: 'MEMBER',
      at: opened,
      updated: updated,
      body: 'Silt fills the north basin.',
      state: state,
    );

    /// GitHub gives [issue] by itself and among harbor's.
    void putChannel(HarborPulls harbor, Map<String, Object?> issue) => harbor
      ..putRepoIssue(issue)
      ..putIssue(issue, modified: DateTime.parse('${issue['updated_at']}'));

    /// Harbor with issue #5 on GitHub, open, and a device showing its
    /// glance; your notes typed into its agents with [typesNotes], and what the
    /// server keeps written through [sessions], when given.
    Future<({HarborPulls harbor, List<IssueGlance> glances})>
    harborWithChannel({bool typesNotes = false, HeldSessions? sessions}) async {
      final harbor = await harborPulls(
        sessionBuilder,
        typesNotes: typesNotes,
        decisionSessions: sessions?.call,
      );
      putChannel(harbor, channel(updated: updated));
      return (harbor: harbor, glances: await harbor.watchIssue(5));
    }

    /// Issue #5's glance in [harbor], [of] a repository when given, as a
    /// device that opens it, then leaves it, is told it.
    Future<IssueGlance> glanceOnce(HarborPulls harbor, {String? of}) =>
        untilDone(
          harbor.world.reviews.issue(harbor.projectId, 5, repository: of).first,
          '#5\'s glance',
        );

    /// Once [events] hold one row that [holds], it.
    Future<UnpostedRow> rowOnce(
      List<UnpostedEvent> events,
      bool Function(UnpostedRow row) holds, {
      required String what,
    }) async {
      await until(() => unpostedHeld(events).any(holds), what: what);
      return unpostedHeld(events).single;
    }

    /// Once [events] hold no row.
    Future<void> goneOnce(List<UnpostedEvent> events) =>
        until(() => unpostedHeld(events).isEmpty, what: 'the row to leave');

    test(
      'Given harbor\'s PR #11 "Moor the ferry" by mira, whose review holds your comment "Moor it at the pier", then your reply "Done." in tove\'s thread on GitHub, then your summary "Good to go.", '
      'when a device watches what you haven\'t posted, '
      'then #11 is its one row, with all three, the summary\'s words over it, written when it was.',
      () async {
        final (:harbor, :review) = await harborWithFerry();
        harbor.github.putList('${HarborPulls.api}/pulls/11/comments', [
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
        ], modified: later);
        final reviewing = await harbor.world.reviewViewing(review.id!);
        await until(
          () => reviewing.any(
            (event) => event.github?.threads.isNotEmpty ?? false,
          ),
          what: 'tove\'s thread read',
        );
        await comments(harbor, review, 'Moor it at the pier');
        await harbor.world.reviews.commentOnGitHub(review.id!, 901, 'Done.');
        final summary = await harbor.world.reviews.askSummary(review.id!, '');
        final last = await harbor.world.reviews.editDraft(
          review.id!,
          summary.id!,
          'Good to go.',
        );

        final row = unpostedHeld(await harbor.watchUnposted()).single;

        expect(row.toJson(), {
          ...UnpostedRow(
            key: row.key,
            kind: UnpostedKind.review,
            projectId: harbor.projectId,
            repository: repository,
            number: 11,
            title: 'Moor the ferry',
            author: 'mira',
            avatarUrl: row.avatarUrl,
            byYou: false,
            state: UnpostedState.open,
            posts: true,
            pageId: review.id,
            comments: 1,
            replies: 1,
            summary: true,
            begun: false,
            words: 'Good to go.',
            writtenAt: last.at,
            inBox: false,
            comment: false,
          ).toJson(),
        });
      },
    );

    group(
      'Given harbor\'s PR #11, its review open with nothing in it, and two devices watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late Page review;
        late List<List<UnpostedEvent>> devices;

        setUp(() async {
          (:harbor, :review) = await harborWithFerry();
          devices = [
            await harbor.watchUnposted(),
            await harbor.watchUnposted(),
          ];
        });

        test(
          'when you comment "Moor it at the pier" on it, '
          'then both hold #11, with one comment.',
          () async {
            await comments(harbor, review, 'Moor it at the pier');
            final rows = [
              for (final events in devices)
                await rowOnce(events, (_) => true, what: '#11\'s row'),
            ];

            expect(
              [for (final row in rows) (row.number, row.comments, row.words)],
              [
                (11, 1, 'Moor it at the pier'),
                (11, 1, 'Moor it at the pier'),
              ],
            );
          },
        );

        test(
          'when you comment on it and post the review, '
          'then #11 leaves both.',
          () async {
            await comments(harbor, review, 'Moor it at the pier');
            for (final events in devices) {
              await rowOnce(events, (_) => true, what: '#11\'s row');
            }
            final sheet = await harbor.world.reviews.postSheet(review.id!);
            await harbor.world.reviews.post(
              review.id!,
              ReviewVerdict.comment,
              '',
              sheet.stamp,
            );
            for (final events in devices) {
              await goneOnce(events);
            }

            expect(
              [for (final events in devices) events.last.kind],
              [UnpostedEventKind.removed, UnpostedEventKind.removed],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11, its review open with nothing in it, "Yes, both do." in the box at its Conversation\'s foot, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late Page review;
        late List<UnpostedEvent> events;

        setUp(() async {
          (:harbor, :review) = await harborWithFerry(
            pullEvery: const Duration(milliseconds: 50),
          );
          harbor.putIssue({
            ...issueShape(
              repository: repository,
              number: 11,
              title: 'Moor the ferry',
              author: 'mira',
              at: opened,
            ),
            'pull_request': {
              'html_url': 'https://github.com/$repository/pull/11',
            },
          }, modified: updated);
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            11,
            'Yes, both do.',
            note: false,
          );
          events = await harbor.watchUnposted();
        });

        test(
          'when the device reads it, '
          'then #11 is its one row, with your comment alone, still in its box (A784).',
          () {
            final row = unpostedHeld(events).single;

            expect(
              [
                row.kind,
                row.number,
                row.comment,
                row.inBox,
                row.comments,
                row.summary,
                row.words,
                row.byYou,
              ],
              [
                UnpostedKind.review,
                11,
                true,
                true,
                0,
                false,
                'Yes, both do.',
                false,
              ],
            );
          },
        );

        test(
          'when you also comment "Moor it at the pier" on its lines, delete the row, then undo, '
          'then all of it left at once, and all of it is back (A784).',
          () async {
            await comments(harbor, review, 'Moor it at the pier');
            final before = await rowOnce(
              events,
              (row) => row.comments == 1,
              what: 'both on #11\'s row',
            );
            final dropped = await harbor.world.reviews.dropUnposted(before.key);
            await goneOnce(events);
            final left = unpostedHeld(events);
            await harbor.world.reviews.restoreUnposted(dropped);
            final back = await rowOnce(
              events,
              (row) => row.comments == 1 && row.comment!,
              what: 'both back on #11\'s row',
            );

            expect([left, back.toJson()], [isEmpty, before.toJson()]);
          },
        );

        test(
          'when #11 merges on GitHub, and you post your comment from its row, '
          'then GitHub gets it, and the row leaves (A784).',
          () async {
            harbor.closeWhole(11, at: later, merged: true);
            final merged = await rowOnce(
              events,
              (row) => row.state == UnpostedState.merged,
              what: '#11 told merged',
            );
            final reviews = harbor.world.reviews;
            await reviews.replyToIssueFromBox(harbor.projectId, 11);
            await reviews.postIssueReply(
              harbor.projectId,
              11,
              words: 'Yes, both do.',
            );
            await goneOnce(events);

            expect(
              [
                merged.posts,
                for (final write in harbor.github.writes) write.body,
              ],
              [
                true,
                {'body': 'Yes, both do.'},
              ],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11, whose review holds your comment "Moor it at the pier", and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late Page review;
        late PageEntry comment;
        late List<UnpostedEvent> events;
        late UnpostedRow before;

        setUp(() async {
          (:harbor, :review) = await harborWithFerry(
            pullEvery: const Duration(milliseconds: 50),
          );
          comment = await comments(harbor, review, 'Moor it at the pier');
          events = await harbor.watchUnposted();
          before = unpostedHeld(events).single;
        });

        test(
          'when #11 merges on GitHub and gh reads it, '
          'then its row stays, merged, with your words, and no Post takes it.',
          () async {
            harbor.closeWhole(11, at: later, merged: true);
            final row = await rowOnce(
              events,
              (row) => row.state != UnpostedState.open,
              what: '#11 told merged',
            );

            expect(
              [row.key, row.state, row.posts, row.words, row.writtenAt],
              [
                before.key,
                UnpostedState.merged,
                false,
                'Moor it at the pier',
                comment.at,
              ],
            );
          },
        );

        test(
          'when #11 closes unmerged, and you open its review again from its row, '
          'then its row can be posted again.',
          () async {
            harbor.closeWhole(11, at: later, merged: false);
            final closed = await rowOnce(
              events,
              (row) => !row.posts,
              what: '#11 told closed',
            );
            await harbor.world.reviews.openPull(harbor.projectId, 11);
            final again = await rowOnce(
              events,
              (row) => row.posts,
              what: '#11 told open again',
            );

            expect(
              [closed.state, again.state, again.words],
              [
                UnpostedState.closed,
                UnpostedState.open,
                'Moor it at the pier',
              ],
            );
          },
        );

        test(
          'when you delete it, then undo, '
          'then the row left, and is back as it stood, its words, its time and its key.',
          () async {
            final dropped = await harbor.world.reviews.dropUnposted(before.key);
            await goneOnce(events);
            final left = unpostedHeld(events);
            await harbor.world.reviews.restoreUnposted(dropped);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );

            expect([left, back.toJson()], [isEmpty, before.toJson()]);
          },
        );

        test(
          'when you delete it, comment "By the crane" in its place, and undo, '
          'then the newer comment stays, alone.',
          () async {
            final dropped = await harbor.world.reviews.dropUnposted(before.key);
            await harbor.world.reviews.editDraft(
              review.id!,
              comment.note!,
              'By the crane',
            );
            await harbor.world.reviews.restoreUnposted(dropped);
            final row = await rowOnce(
              events,
              (row) => row.words == 'By the crane',
              what: 'your newer comment',
            );

            expect((row.comments, row.words), (1, 'By the crane'));
          },
        );

        test(
          'when you delete it, the server starts again, and you undo, '
          'then it is back as it stood (A670).',
          () async {
            final dropped = await harbor.world.reviews.dropUnposted(before.key);
            await harbor.restart();

            await harbor.world.reviews.restoreUnposted(dropped);
            final back = unpostedHeld(await harbor.watchUnposted()).single;

            expect(back.toJson(), before.toJson());
          },
        );

        test(
          'when you undo a Delete that a server from before this one took, '
          'then the undo is refused, as only that one knew what it took (A670).',
          () async {
            await expectLater(
              harbor.world.reviews.restoreUnposted('mj3k-1'),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              ),
            );
          },
        );

        test(
          'when you delete the comment in its review, the last it holds, then undo, '
          'then the row left, and is back as it stood (A670).',
          () async {
            final dropped = await harbor.world.reviews.dropDraft(
              review.id!,
              comment.note!,
            );
            await goneOnce(events);
            final left = unpostedHeld(events);
            await harbor.world.reviews.restoreUnposted(dropped);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );

            expect([left, back.toJson()], [isEmpty, before.toJson()]);
          },
        );

        test(
          'when you write a summary, "Good to go.", and delete the comment alone in its review, '
          'then the row holds the summary alone (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final summary = await reviews.askSummary(review.id!, '');
            await reviews.editDraft(review.id!, summary.id!, 'Good to go.');
            await rowOnce(
              events,
              (row) => row.summary,
              what: 'the summary',
            );

            await reviews.dropDraft(review.id!, comment.note!);
            final row = await rowOnce(
              events,
              (row) => row.comments == 0,
              what: 'the comment gone',
            );

            expect((row.summary, row.words), (true, 'Good to go.'));
          },
        );

        test(
          'when you delete the comment in its review, undo, delete it again, ask the first undo again, and the server starts again, '
          'then it stays deleted, as that undo brought back its one (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final first = await reviews.dropDraft(review.id!, comment.note!);
            await reviews.restoreUnposted(first);
            await reviews.dropDraft(review.id!, comment.note!);
            await reviews.restoreUnposted(first);
            // A watch holds the rows as they were last read, a change's read after
            // it: a new start's first watch reads them as they're kept.
            await harbor.restart();
            final rows = unpostedHeld(await harbor.watchUnposted());

            expect(rows, isEmpty);
          },
        );

        test(
          'when you delete the comment in its review twice, '
          'then the second is refused, as nothing waits there (A670).',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.dropDraft(review.id!, comment.note!);

            await expectLater(
              reviews.dropDraft(review.id!, comment.note!),
              throwsA(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              ),
            );
          },
        );

        test(
          'when the server starts again with GitHub out of reach, and a device watches, '
          'then the row is as it was.',
          () async {
            harbor.github.remaining = 0;
            await harbor.restart();
            final again = unpostedHeld(await harbor.watchUnposted()).single;

            expect(again.toJson(), before.toJson());
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11, whose review harbor\'s coordinator opened, its agent\'s own note and its draft "Moor it at the pier" there, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late int pageId;
        late List<UnpostedEvent> events;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(milliseconds: 50),
          );
          await harbor.put([ferry()], updated: updated);
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.reviews.openFor(
            coordinator.token,
            'https://github.com/$repository/pull/11',
          );
          pageId = (await harbor.world.pageRowsOf(coordinator)).single.id!;
          final note = await harbor.world.pages.openNote(
            coordinator.token,
            'pr-harbor-11',
            on: 'lib/dock.dart:1',
            markdown: 'It drifts here.',
          );
          await harbor.world.pages.draft(
            coordinator.token,
            note,
            'Moor it at the pier',
          );
          events = await harbor.watchUnposted();
        });

        /// Its agent drafts [words] as your comment in #11's Conversation, from
        /// a note of its own on the review (mechanics only).
        Future<void> draftsComment(String words) async {
          final note = await harbor.world.pages.openNote(
            coordinator.token,
            'pr-harbor-11',
            on: 'review',
            markdown: 'mira asks which piers.',
          );
          await harbor.world.pages.draft(coordinator.token, note, words);
        }

        test(
          'when a second device watches, '
          'then its row is drafted by the coordinator, by its name.',
          () async {
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              (row.words, row.byChatId, row.by),
              (
                'Moor it at the pier',
                coordinator.chatId,
                harbor.world.chats.list.rowOf(coordinator.chatId)!.name,
              ),
            );
          },
        );

        test(
          'when you change its draft to "Moor it by the crane", '
          'then its row is drafted by no chat, as it\'s yours.',
          () async {
            await harbor.world.reviews.editDraft(
              pageId,
              'n1',
              'Moor it by the crane',
            );
            final row = await rowOnce(
              events,
              (row) => row.words == 'Moor it by the crane',
              what: 'your change',
            );

            expect((row.byChatId, row.by), (null, null));
          },
        );

        test(
          'when you take the review back from the coordinator and write a summary, "Good to go.", then discard it, '
          'then its row is drafted by the coordinator still.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.takeBack(pageId);
            final summary = await reviews.askSummary(pageId, '');
            await reviews.editDraft(pageId, summary.id!, 'Good to go.');
            await rowOnce(events, (row) => row.summary, what: 'the summary');
            await reviews.discardDraft(pageId, summary.id!);
            final row = await rowOnce(
              events,
              (row) => !row.summary,
              what: 'the summary gone',
            );

            expect(row.byChatId, coordinator.chatId);
          },
        );

        test(
          'when #11 merges on GitHub and gh reads it, '
          'then its row leaves, as an agent\'s drafts alone go with their PR.',
          () async {
            harbor.closeWhole(11, at: later, merged: true);
            await goneOnce(events);

            expect(events.last.kind, UnpostedEventKind.removed);
          },
        );

        test(
          'when it drafts "Both do." for #11\'s Conversation too, and #11 merges on GitHub, '
          'then its row leaves with that (github.md, *What you haven\'t posted*).',
          () async {
            await draftsComment('Both do.');
            await rowOnce(events, (row) => row.comment!, what: 'its comment');
            harbor.closeWhole(11, at: later, merged: true);
            await goneOnce(events);

            expect(events.last.kind, UnpostedEventKind.removed);
          },
        );

        test(
          'when it drafts "Both do." for #11\'s Conversation too, you change that to "Both do, by May.", and #11 merges on GitHub, '
          'then its row stays with your comment alone, and Post takes it (github.md, *What you haven\'t posted*).',
          () async {
            await draftsComment('Both do.');
            await harbor.world.reviews.replyToIssue(
              harbor.projectId,
              11,
              'Both do, by May.',
            );
            harbor.closeWhole(11, at: later, merged: true);
            final row = await rowOnce(
              events,
              (row) => row.state == UnpostedState.merged,
              what: '#11 told merged',
            );

            expect(
              (row.words, row.comment, row.comments, row.posts),
              ('Both do, by May.', true, 0, true),
            );
          },
        );

        test(
          'when you delete it, then undo, '
          'then its row is the coordinator\'s again.',
          () async {
            final reviews = harbor.world.reviews;
            final before = unpostedHeld(events).single;
            final dropped = await reviews.dropUnposted(before.key);
            await goneOnce(events);
            await reviews.restoreUnposted(dropped);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );

            expect(back.toJson(), before.toJson());
          },
        );

        test(
          'when you change its draft, the coordinator\'s chat is deleted, and the server starts again, '
          'then its row stays, with your words.',
          () async {
            await harbor.world.reviews.editDraft(
              pageId,
              'n1',
              'Moor it by the crane',
            );
            await harbor.world.decisions.deleteChat!(coordinator.chatId);
            await harbor.restart();
            final again = await harbor.watchUnposted();

            expect(
              [for (final row in unpostedHeld(again)) row.words],
              ['Moor it by the crane'],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 with your review begun on GitHub, its PRs read once, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late List<UnpostedEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([
            ferry(
              reviews: [
                reviewShape(id: 110, who: 'sam', state: 'PENDING', commit: 'c'),
              ],
            ),
          ], updated: updated);
          await harbor.readOnce();
          events = await harbor.watchUnposted();
        });

        test(
          'when a second device watches, '
          'then #11 is its one row, begun on GitHub, with no words, no time and no page.',
          () async {
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              [
                (row.number, row.title, row.begun, row.posts),
                (row.comments, row.replies, row.summary),
                (row.words, row.writtenAt, row.pageId, row.begunComments),
              ],
              [
                (11, 'Moor the ferry', true, true),
                (0, 0, false),
                ('', null, null, null),
              ],
            );
          },
        );

        test(
          'when you comment on it here, '
          'then #11 is one row, begun on GitHub, with your comment.',
          () async {
            final review = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );
            await comments(harbor, review, 'Moor it at the pier');
            final row = await rowOnce(
              events,
              (row) => row.comments == 1,
              what: 'your comment',
            );

            expect(
              (row.begun, row.words, row.pageId),
              (true, 'Moor it at the pier', review.id),
            );
          },
        );

        test(
          'when you delete it, '
          'then it\'s refused, and its row stays.',
          () async {
            final key = unpostedHeld(events).single.key;
            AgentException? refusal;
            try {
              await harbor.world.reviews.dropUnposted(key);
            } on AgentException catch (error) {
              refusal = error;
            }

            expect(
              [refusal?.kind, unpostedHeld(events).length],
              [AgentErrorKind.invalid, 1],
            );
          },
        );

        test(
          'when you pick your fork sam/harbor, whose PRs the project reads from then on, '
          'then its row leaves.',
          () async {
            await harbor.addFork(other, remote: 'fork', updated: updated);
            await harbor.world.projects.pickGitHub(harbor.projectId, other);
            await harbor.readOnce();
            await goneOnce(events);

            expect(events.last.kind, UnpostedEventKind.removed);
          },
        );

        test(
          'when #11 closes on GitHub and harbor\'s PRs are read again, '
          'then its row leaves.',
          () async {
            harbor.close(11, updated: later);
            await harbor.readOnce();
            await goneOnce(events);

            expect(events.last.kind, UnpostedEventKind.removed);
          },
        );
      },
    );

    group(
      'Given harbor\'s PR #11 with your review begun on GitHub, two comments in it, its PRs read once, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late List<UnpostedEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.put([ferry()], updated: updated);
          harbor.github
            ..putList('${HarborPulls.api}/pulls/11/reviews', [
              reviewShape(
                id: 110,
                who: 'sam',
                state: 'PENDING',
                commit: harbor.heads[11]!,
              ),
            ], modified: updated)
            ..putList('${HarborPulls.api}/pulls/11/reviews/110/comments', [
              for (final (id, words) in [
                (111, 'Moor it at the pier'),
                (112, 'Mind the tide'),
              ])
                reviewCommentShape(
                  id: id,
                  review: 110,
                  who: 'sam',
                  at: updated,
                  body: words,
                  path: 'lib/dock.dart',
                  line: 1,
                  commit: harbor.heads[11]!,
                  repository: repository,
                  number: 11,
                ),
            ], modified: updated);
          await harbor.readOnce();
          events = await harbor.watchUnposted();
        });

        test(
          'when a device opens its review, '
          'then its row says two comments wait on GitHub, and none here.',
          () async {
            await harbor.lookAt(11);
            final row = await rowOnce(
              events,
              (row) => row.begunComments != null,
              what: 'the comments begun',
            );

            expect(
              (row.begun, row.begunComments, row.comments),
              (true, 2, 0),
            );
          },
        );

        test(
          'when Post\'s sheet opens on its review, and harbor\'s PRs are read again, #11 titled "Moor the ferry by noon" since, '
          'then its row says two comments wait on GitHub still.',
          () async {
            final review = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );
            await harbor.world.reviews.postSheet(review.id!);
            await rowOnce(
              events,
              (row) => row.begunComments != null,
              what: 'the comments begun',
            );
            await harbor.put([
              HarborPull(
                11,
                title: 'Moor the ferry by noon',
                author: 'mira',
                association: 'MEMBER',
                at: opened,
                reviews: [
                  reviewShape(
                    id: 110,
                    who: 'sam',
                    state: 'PENDING',
                    commit: harbor.heads[11]!,
                  ),
                ],
              ),
            ], updated: later);
            await harbor.readOnce();
            final row = await rowOnce(
              events,
              (row) => row.title == 'Moor the ferry by noon',
              what: '#11\'s new title',
            );

            expect((row.begun, row.begunComments), (true, 2));
          },
        );

        test(
          'when a device opens its review, the server starts again with GitHub out of reach, and harbor\'s PRs are opened, '
          'then its row says two comments wait on GitHub still.',
          () async {
            await harbor.lookAt(11);
            await rowOnce(
              events,
              (row) => row.begunComments != null,
              what: 'the comments begun',
            );
            harbor.github.remaining = 0;
            await harbor.restart();
            final again = await harbor.watchUnposted();
            await harbor.watchShown();
            final row = await rowOnce(
              again,
              (row) => row.begun,
              what: 'your review begun',
            );

            expect((row.number, row.begunComments), (11, 2));
          },
        );
      },
    );

    test(
      'Given harbor\'s PR #11 with your review begun on GitHub and your comment "Moor it at the pier" here, merged since, and a device watching what you haven\'t posted, '
      'when you delete its row, '
      'then the row leaves, as nothing of it can be posted any more.',
      () async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 50),
        );
        await harbor.put([
          ferry(
            reviews: [
              reviewShape(id: 110, who: 'sam', state: 'PENDING', commit: 'c'),
            ],
          ),
        ], updated: updated);
        await harbor.readOnce();
        final review = await harbor.world.reviews.openPull(
          harbor.projectId,
          11,
        );
        await comments(harbor, review, 'Moor it at the pier');
        final events = await harbor.watchUnposted();
        harbor.closeWhole(11, at: later, merged: true);
        final merged = await rowOnce(
          events,
          (row) => row.state == UnpostedState.merged,
          what: '#11 told merged',
        );

        await harbor.world.reviews.dropUnposted(merged.key);
        await goneOnce(events);

        expect(
          [merged.begun, merged.comments, events.last.kind],
          [true, 1, UnpostedEventKind.removed],
        );
      },
    );

    group(
      'Given harbor\'s issue #5 "Dredge the channel" by mira, your reply "On it." waiting on it, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late List<IssueGlance> glances;
        late List<UnpostedEvent> events;
        late UnpostedRow before;

        setUp(() async {
          (:harbor, :glances) = await harborWithChannel();
          await harbor.world.reviews.replyToIssue(
            harbor.projectId,
            5,
            'On it.',
          );
          events = await harbor.watchUnposted();
          before = unpostedHeld(events).single;
        });

        test(
          'when a second device watches, '
          'then #5 is its one row, with its title, its author and your reply, which Post takes.',
          () async {
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              [
                (row.kind, row.number, row.title, row.author),
                (row.state, row.posts, row.words, row.inBox),
                row.writtenAt,
              ],
              [
                (UnpostedKind.reply, 5, 'Dredge the channel', 'mira'),
                (UnpostedState.open, true, 'On it.', false),
                glances.last.reply!.at,
              ],
            );
          },
        );

        test(
          'when mira closes #5 before harbor\'s issues are first read here, and a device opens them, '
          'then its row stays, closed, with its title, and Post still takes it.',
          () async {
            putChannel(harbor, channel(state: 'closed', updated: later));
            await harbor.watchIssues();
            final row = await rowOnce(
              events,
              (row) => row.state == UnpostedState.closed,
              what: '#5 told closed',
            );

            expect(
              (row.title, row.posts, row.words),
              ('Dredge the channel', true, 'On it.'),
            );
          },
        );

        test(
          'when a device reads harbor\'s issues, and mira closes #5, then opens it again, '
          'then its row is told closed, then open.',
          () async {
            final issues = await harbor.watchIssues();
            putChannel(harbor, channel(state: 'closed', updated: later));
            await harbor.readIssuesAgain(issues);
            final closed = await rowOnce(
              events,
              (row) => row.state != UnpostedState.open,
              what: '#5 told closed',
            );
            putChannel(
              harbor,
              channel(updated: later.add(const Duration(hours: 1))),
            );
            await harbor.readIssuesAgain(issues);
            final open = await rowOnce(
              events,
              (row) => row.state == UnpostedState.open,
              what: '#5 told open again',
            );

            expect(
              [closed.state, open.state],
              [UnpostedState.closed, UnpostedState.open],
            );
          },
        );

        test(
          'when the server starts again with GitHub out of reach, and a device watches, '
          'then the row is as it was, its title with it.',
          () async {
            harbor.github.remaining = 0;
            await harbor.restart();
            final again = unpostedHeld(await harbor.watchUnposted()).single;

            expect(again.toJson(), before.toJson());
          },
        );

        test(
          'when you post it, '
          'then its row leaves.',
          () async {
            await harbor.world.reviews.postIssueReply(
              harbor.projectId,
              5,
              words: 'On it.',
            );
            await goneOnce(events);

            expect(events.last.kind, UnpostedEventKind.removed);
          },
        );

        test(
          'when you type "Soon." in its box, delete the row, then undo, '
          'then the reply and the box are both empty, then both back.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Soon.',
              note: false,
            );
            final typed = await rowOnce(
              events,
              (row) => row.words == 'Soon.',
              what: 'the box\'s words',
            );
            final dropped = await reviews.dropUnposted(typed.key);
            await goneOnce(events);
            final left = (glances.last.reply?.words, glances.last.draft?.text);
            await reviews.restoreUnposted(dropped);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );

            expect(
              [
                left,
                (glances.last.reply?.words, glances.last.draft?.text),
                back.toJson(),
              ],
              [
                (null, ''),
                ('On it.', 'Soon.'),
                typed.toJson(),
              ],
            );
          },
        );

        test(
          'when you type "Soon." in its box, delete the reply alone on its card, the server starts again, and you undo twice, '
          'then the reply alone went, and is back once (A670).',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Soon.',
              note: false,
            );
            final dropped = await reviews.dropIssueReply(harbor.projectId, 5);
            await until(
              () => glances.last.reply == null,
              what: 'the reply told gone',
            );
            final left = (glances.last.reply?.words, glances.last.draft?.text);
            await harbor.restart();

            await harbor.world.reviews.restoreUnposted(dropped);
            await harbor.world.reviews.restoreUnposted(dropped);

            final back = (await harbor.watchIssue(5)).last;
            expect(
              [left, (back.reply?.words, back.draft?.text)],
              [(null, 'Soon.'), ('On it.', 'Soon.')],
            );
          },
        );

        test(
          'when you delete the reply on its card, undo, delete it again, the server starts again, and that first Undo is asked again, '
          'then the reply stays deleted (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final first = await reviews.dropIssueReply(harbor.projectId, 5);
            await goneOnce(events);
            await reviews.restoreUnposted(first);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );
            await reviews.dropIssueReply(harbor.projectId, 5);
            await harbor.restart();

            await harbor.world.reviews.restoreUnposted(first);

            final last = (await harbor.watchIssue(5)).last;
            expect((back.words, last.reply?.words), ('On it.', null));
          },
        );

        test(
          'when its box holds "Look at " and gauge.png after it, you delete the row, the server starts again, and you undo, '
          'then the words and the picture are back in their places (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final id = harbor.world.images.putUp(pngImage('gauge.png'));
            await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Look at ',
              note: false,
              images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
            );
            final typed = await rowOnce(
              events,
              (row) => row.inBox,
              what: 'the box\'s words',
            );
            final dropped = await reviews.dropUnposted(typed.key);
            await harbor.restart();

            await harbor.world.reviews.restoreUnposted(dropped);

            final box = (await harbor.watchIssue(5)).last.draft!;
            final picture = box.images!.single;
            expect(
              (box.text, picture.id, picture.name, picture.at),
              ('Look at ', id, 'gauge.png', 8),
            );
          },
        );

        test(
          'when its box holds your edit of it, "On it, soon.", you delete the row, undo that, and the edit becomes your reply, for Post, '
          'then it stands in place of "On it." (A620).',
          () async {
            final reviews = harbor.world.reviews;
            final waiting = glances.last.reply!;
            await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'On it, soon.',
              note: false,
              extra: jsonEncode({editsBeside: waiting.at.toIso8601String()}),
            );
            final typed = await rowOnce(
              events,
              (row) => row.words == 'On it, soon.',
              what: 'the box\'s words',
            );
            final dropped = await reviews.dropUnposted(typed.key);
            await goneOnce(events);
            await reviews.restoreUnposted(dropped);

            await reviews.replyToIssueFromBox(harbor.projectId, 5);

            final last = (await harbor.watchIssue(5)).last;
            expect(last.reply?.words, 'On it, soon.');
          },
        );
      },
    );

    group(
      'Given harbor\'s issue #5, "Soon." typed on its box\'s Reply side, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late List<IssueGlance> glances;
        late List<UnpostedEvent> events;
        late UnpostedRow before;
        late HeldSessions sessions;

        setUp(() async {
          sessions = HeldSessions(sessionBuilder);
          addTearDown(sessions.release);
          (:harbor, :glances) = await harborWithChannel(sessions: sessions);
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            5,
            'Soon.',
            note: false,
          );
          events = await harbor.watchUnposted();
          before = unpostedHeld(events).single;
        });

        test(
          'when a second device watches, '
          'then #5 is its one row, its words still in the box, written as they were typed.',
          () async {
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              [row.words, row.inBox, row.title, row.writtenAt],
              ['Soon.', true, 'Dredge the channel', glances.last.draft!.at],
            );
          },
        );

        test(
          'when you turn its words to the Note side, '
          'then its row leaves, as they\'re for your agent.',
          () async {
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Soon.',
              note: true,
            );
            await goneOnce(events);

            expect(events.last.kind, UnpostedEventKind.removed);
          },
        );

        test(
          'when your reply "On it." waits, its box holds your edit of it, "On it, soon.", and that becomes your reply, for Post, '
          'then the edit stands in its place (A620).',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
            final waiting = (await harbor.watchIssue(5)).last.reply!;
            await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'On it, soon.',
              note: false,
              extra: jsonEncode({editsBeside: waiting.at.toIso8601String()}),
            );

            await reviews.replyToIssueFromBox(harbor.projectId, 5);

            final last = (await harbor.watchIssue(5)).last;
            expect(last.reply?.words, 'On it, soon.');
          },
        );

        test(
          'when you delete the row, undo, delete it again, the server starts again, and that first Undo is asked again, '
          'then the box stays empty (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final first = await reviews.dropUnposted(before.key);
            await goneOnce(events);
            await reviews.restoreUnposted(first);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );
            await reviews.dropUnposted(back.key);
            await harbor.restart();

            await harbor.world.reviews.restoreUnposted(first);

            final last = (await harbor.watchIssue(5)).last;
            expect((back.words, last.draft?.text), ('Soon.', ''));
          },
        );

        /// Holds the box's next write that leaves [words] in it, once the
        /// database has them and before the server goes on.
        void holdOnceBoxKeeps(String words) =>
            sessions.holdOnceWritten((session) async {
              final row = await IssueYours.db.findFirstRow(
                session,
                where: (t) =>
                    t.projectId.equals(harbor.projectId) & t.number.equals(5),
              );
              return row?.draft == words;
            });

        test(
          'when you delete the row, and undo as your note "Ask her first." from another device is being kept in the box, '
          'then the Undo waits for it, and the note stays there, on its Note side (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final dropped = await reviews.dropUnposted(before.key);
            holdOnceBoxKeeps('Ask her first.');
            final noted = reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Ask her first.',
              note: true,
              repository: repository,
            );
            await untilDone(sessions.held, 'the note in the database');

            var ended = false;
            final undone = reviews
                .restoreUnposted(dropped)
                .whenComplete(() => ended = true);
            // All the Undo does before the box's turn is in memory.
            await pumpEventQueue();
            final waited = !ended;
            sessions.release();
            await untilDone((noted, undone).wait, 'the note and the Undo');

            final last = (await harbor.watchIssue(5)).last;
            expect(
              (waited, last.draft?.text, last.draftNote),
              (true, 'Ask her first.', true),
            );
          },
        );

        test(
          'when you delete the row, and your note "Ask her first." comes from another device as the Undo is being kept, '
          'then the note waits for it, and stands in the box, on its Note side (A670).',
          () async {
            final reviews = harbor.world.reviews;
            final dropped = await reviews.dropUnposted(before.key);
            holdOnceBoxKeeps('Soon.');
            final undone = reviews.restoreUnposted(dropped);
            await untilDone(sessions.held, 'the Undo in the database');

            var ended = false;
            final noted = reviews
                .setIssueDraft(
                  harbor.projectId,
                  5,
                  'Ask her first.',
                  note: true,
                  repository: repository,
                )
                .whenComplete(() => ended = true);
            // With its repository named, all the note does before the box's
            // turn is in memory.
            await pumpEventQueue();
            final waited = !ended;
            sessions.release();
            await untilDone((undone, noted).wait, 'the Undo and the note');

            final last = (await harbor.watchIssue(5)).last;
            expect(
              (waited, last.draft?.text, last.draftNote),
              (true, 'Ask her first.', true),
            );
          },
        );

        test(
          'when its box\'s words become your reply, for Post, '
          'then its row is that reply in its place, and the box is empty.',
          () async {
            await harbor.world.reviews.replyToIssueFromBox(harbor.projectId, 5);
            final row = await rowOnce(
              events,
              (row) => !row.inBox,
              what: 'the reply kept',
            );
            await until(
              () => glances.last.draft?.text == '',
              what: 'the box empty',
            );

            expect(
              [
                (row.key, row.words, row.writtenAt),
                (glances.last.reply?.words, glances.last.draft?.text),
              ],
              [
                (before.key, 'Soon.', before.writtenAt),
                ('Soon.', ''),
              ],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s issue #5, "Soon." typed on its box\'s Reply side, its glance left, #5 closed by mira and harbor\'s issues read since, and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late List<UnpostedEvent> events;
        late UnpostedRow before;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          putChannel(harbor, channel(updated: updated));
          final issues = await harbor.watchIssues();
          await glanceOnce(harbor);
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            5,
            'Soon.',
            note: false,
          );
          events = await harbor.watchUnposted();
          putChannel(harbor, channel(state: 'closed', updated: later));
          await harbor.readIssuesAgain(issues);
          before = await rowOnce(
            events,
            (row) => row.state == UnpostedState.closed,
            what: '#5 told closed',
          );
        });

        test(
          'when you delete its row, then undo, '
          'then it\'s back as it was, #5 closed.',
          () async {
            final reviews = harbor.world.reviews;
            final dropped = await reviews.dropUnposted(before.key);
            await goneOnce(events);
            await reviews.restoreUnposted(dropped);
            final back = await rowOnce(
              events,
              (_) => true,
              what: 'the row back',
            );

            expect(back.toJson(), before.toJson());
          },
        );

        test(
          'when its box\'s words become your reply, for Post, '
          'then its row is that reply, #5 closed still.',
          () async {
            await harbor.world.reviews.replyToIssueFromBox(harbor.projectId, 5);
            final row = await rowOnce(
              events,
              (row) => !row.inBox,
              what: 'the reply kept',
            );

            expect(
              (row.words, row.state, row.title),
              ('Soon.', UnpostedState.closed, 'Dredge the channel'),
            );
          },
        );
      },
    );

    test(
      'Given harbor\'s issue #5 "Dredge the channel", its glance opened and left with nothing of yours in it, and #5 closed by mira and harbor\'s issues read since, '
      'when you reply "On it." to it, '
      'then its row says #5 is closed, by its title.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        putChannel(harbor, channel(updated: updated));
        final issues = await harbor.watchIssues();
        await glanceOnce(harbor);
        putChannel(harbor, channel(state: 'closed', updated: later));
        await harbor.readIssuesAgain(issues);

        await harbor.world.reviews.replyToIssue(harbor.projectId, 5, 'On it.');
        final row = unpostedHeld(await harbor.watchUnposted()).single;

        expect(
          (row.title, row.author, row.state),
          ('Dredge the channel', 'mira', UnpostedState.closed),
        );
      },
    );

    test(
      'Given harbor\'s issues, #4 "Paint the buoy" alone, read before mira opened #5 "Dredge the channel", and #5\'s glance opened and left since, '
      'when you reply "On it." to it, '
      'then its row says #5 is open, by its title.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        harbor.putRepoIssue(
          issueShape(
            repository: repository,
            number: 4,
            title: 'Paint the buoy',
            at: opened,
          ),
        );
        await harbor.watchIssues();
        putChannel(harbor, channel(updated: updated));
        await glanceOnce(harbor);

        await harbor.world.reviews.replyToIssue(harbor.projectId, 5, 'On it.');
        final row = unpostedHeld(await harbor.watchUnposted()).single;

        expect(
          (row.title, row.author, row.state),
          ('Dredge the channel', 'mira', UnpostedState.open),
        );
      },
    );

    group(
      'Given your fork sam/harbor among harbor\'s remotes, your comment on harbor-dev/harbor\'s PR #11 and your reply "On it." to its issue #5, #5\'s glance opened by its repository, and your pick of sam/harbor since,',
      () {
        late HarborPulls harbor;
        late List<UnpostedEvent> events;
        late List<IssueGlance> glances;
        late bool ended;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await harbor.addFork(other, remote: 'fork', updated: updated);
          await harbor.put([ferry()], updated: updated);
          putChannel(harbor, channel(updated: updated));
          final review = await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          );
          await comments(harbor, review, 'Moor it at the pier');
          glances = [];
          ended = false;
          final watching = harbor.world.reviews
              .issue(harbor.projectId, 5, repository: repository)
              .listen(glances.add, onDone: () => ended = true);
          addTearDown(watching.cancel);
          await until(() => glances.isNotEmpty, what: '#5\'s glance');
          await harbor.world.reviews.replyToIssue(
            harbor.projectId,
            5,
            'On it.',
          );
          await harbor.world.projects.pickGitHub(harbor.projectId, other);
          events = await harbor.watchUnposted();
        });

        test(
          'when a device watches what you haven\'t posted, '
          'then both are its rows still, each of harbor-dev/harbor.',
          () {
            expect(
              {
                for (final row in unpostedHeld(events))
                  row.number: row.repository,
              },
              {11: repository, 5: repository},
            );
          },
        );

        test(
          'when you change the reply and post it, by its repository, '
          'then GitHub gets it on harbor-dev/harbor\'s #5, its glance open all along, and its row leaves.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(
              harbor.projectId,
              5,
              'On it, in May.',
              repository: repository,
            );
            final sheet = await reviews.issuePostSheet(
              harbor.projectId,
              5,
              repository: repository,
            );
            await reviews.postIssueReply(
              harbor.projectId,
              5,
              words: sheet.words,
              repository: repository,
            );
            await until(
              () => unpostedHeld(events).length == 1,
              what: '#5\'s row to leave',
            );

            expect(
              [
                for (final write in harbor.github.writes)
                  (write.path, '${write.body}'),
                (ended, glances.last.reply?.words),
                unpostedHeld(events).single.number,
              ],
              [
                (
                  '/repos/$repository/issues/5/comments',
                  '{body: On it, in May.}',
                ),
                (false, null),
                11,
              ],
            );
          },
        );
      },
    );

    group(
      'Given your reply "On it." to harbor-dev/harbor\'s issue #5, your pick of your fork sam/harbor since, and your reply "Sanding." to its own #5 "Sand the deck",',
      () {
        late HarborPulls harbor;

        /// What's yours in each #5, harbor-dev/harbor's first, as its glance
        /// tells it.
        Future<List<Object?>> yoursInEach(
          Object? Function(IssueGlance glance) read,
        ) async => [
          read(await glanceOnce(harbor, of: repository)),
          read(await glanceOnce(harbor, of: other)),
        ];

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          RuddrServices.decisions = harbor.world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          await harbor.addFork(other, remote: 'fork', updated: updated);
          putChannel(harbor, channel(updated: updated));
          harbor.putIssue(
            issueShape(
              repository: other,
              number: 5,
              title: 'Sand the deck',
              author: 'mira',
              association: 'MEMBER',
              at: opened,
              updated: updated,
              body: 'Splinters by the hatch.',
            ),
            modified: updated,
            repository: other,
          );
          final reviews = harbor.world.reviews;
          await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
          await harbor.world.projects.pickGitHub(harbor.projectId, other);
          await reviews.replyToIssue(harbor.projectId, 5, 'Sanding.');
        });

        test(
          'when you type "Soon." in harbor-dev/harbor\'s #5\'s box, by its repository, '
          'then its box alone holds it.',
          () async {
            await endpoints.issues.setDraft(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              'Soon.',
              repository: repository,
            );

            expect(await yoursInEach((glance) => glance.draft?.text), [
              'Soon.',
              '',
            ]);
          },
        );

        test(
          'when you clear "Soon." from harbor-dev/harbor\'s #5\'s box on your phone, and the desktop writes "Soon, in May." typed there a minute before with no connection, '
          'then its box stays empty.',
          () async {
            Future<ChatDraft> write(
              String words, {
              Duration? typedAgo,
              int? typedOver,
            }) => endpoints.issues.setDraft(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              words,
              repository: repository,
              typedAgo: typedAgo,
              typedOver: typedOver,
            );
            final soon = await write('Soon.');
            await write('');

            final answer = await write(
              'Soon, in May.',
              typedAgo: const Duration(minutes: 1),
              typedOver: soon.version,
            );

            expect(answer.text, '');
          },
        );

        test(
          'when you type "Soon." in harbor-dev/harbor\'s #5\'s box and it becomes your reply, by its repository, '
          'then your reply to that one alone has "Soon." under "On it." (A620).',
          () async {
            await endpoints.issues.setDraft(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              'Soon.',
              repository: repository,
            );
            await endpoints.issues.replyFromBox(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              repository: repository,
            );

            expect(await yoursInEach((glance) => glance.reply?.words), [
              'On it.\n\nSoon.',
              'Sanding.',
            ]);
          },
        );

        test(
          'when you discard your reply to harbor-dev/harbor\'s #5, by its repository, '
          'then it goes, and the one to sam/harbor\'s stays.',
          () async {
            await endpoints.issues.discardReply(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              repository: repository,
            );

            expect(await yoursInEach((glance) => glance.reply?.words), [
              null,
              'Sanding.',
            ]);
          },
        );

        test(
          'when you read harbor-dev/harbor\'s #5 up to its post, 7000005, by its repository, '
          'then you\'ve seen that one alone.',
          () async {
            await endpoints.issues.seen(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              7000005,
              repository: repository,
            );

            expect(await yoursInEach((glance) => glance.seenUpTo), [
              7000005,
              null,
            ]);
          },
        );

        test(
          'when you open harbor-dev/harbor\'s #5, by its repository, '
          'then its page is that one\'s.',
          () async {
            final page = await endpoints.issues.open(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              repository: repository,
            );

            expect(
              (page.repository, page.issue, page.topic),
              (repository, 5, 'issue-harbor-5'),
            );
          },
        );

        test(
          'when you ask for a draft on harbor-dev/harbor\'s #5, "Say which month.", by its repository, '
          'then its page alone holds the ask.',
          () async {
            await endpoints.issues.askDraft(
              asOwner(sessionBuilder),
              harbor.projectId,
              5,
              null,
              'Say which month.',
              repository: repository,
            );
            final reviews = harbor.world.reviews;
            final asked = await reviews.openIssue(
              harbor.projectId,
              5,
              repository: repository,
            );
            final forks = await reviews.openIssue(harbor.projectId, 5);

            expect(
              [
                for (final page in [asked, forks])
                  [
                    for (final entry in harbor.world.threadAt(page.folder))
                      entry['text'],
                  ],
              ],
              [
                ['Say which month.'],
                <String>[],
              ],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s issue #5, on which harbor\'s coordinator, asked by your note "When?", drafted "We dredge in May.", and a device watching what you haven\'t posted,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late List<UnpostedEvent> events;

        setUp(() async {
          (:harbor, glances: _) = await harborWithChannel(typesNotes: true);
          await harbor.watchIssues();
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.reviews.noteIssueTo(
            harbor.projectId,
            5,
            coordinator.chatId,
            const FirstNote(element: 'issue', text: 'When?'),
          );
          await harbor.world.pages.draft(
            coordinator.token,
            'issue-harbor-5/n1',
            'We dredge in May.',
          );
          events = await harbor.watchUnposted();
        });

        test(
          'when a second device watches, '
          'then #5\'s row is drafted by the coordinator, by its name.',
          () async {
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              (row.words, row.byChatId, row.by),
              (
                'We dredge in May.',
                coordinator.chatId,
                harbor.world.chats.list.rowOf(coordinator.chatId)!.name,
              ),
            );
          },
        );

        test(
          'when you change it to "We dredge on May 4.", '
          'then its row is drafted by no chat, as it\'s yours.',
          () async {
            await harbor.world.reviews.replyToIssue(
              harbor.projectId,
              5,
              'We dredge on May 4.',
            );
            final row = await rowOnce(
              events,
              (row) => row.words == 'We dredge on May 4.',
              what: 'your change',
            );

            expect((row.byChatId, row.by), (null, null));
          },
        );
      },
    );

    group(
      'Given your reply "On it." to harbor\'s issue #5, kept with no repository and no title, as one from before its repository was kept,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          await IssueReplyDraft.db.insertRow(
            sessionBuilder.build(),
            IssueReplyDraft(
              projectId: harbor.projectId,
              number: 5,
              words: 'On it.',
              writtenAt: opened,
            ),
          );
        });

        test(
          'when a device watches what you haven\'t posted before harbor\'s issues are ever read, '
          'then #5 is a row of harbor-dev/harbor, with your words, no title and its state unknown.',
          () async {
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              [
                (row.repository, row.number, row.words, row.writtenAt),
                (row.title, row.author, row.state, row.posts),
              ],
              [
                (repository, 5, 'On it.', opened),
                ('', '', UnpostedState.unknown, true),
              ],
            );
          },
        );

        test(
          'when harbor\'s issues are read, #5 "Dredge the channel" open among them, and a device watches what you haven\'t posted, '
          'then #5\'s row has its title and its author, open.',
          () async {
            putChannel(harbor, channel(updated: updated));
            await harbor.watchIssues();
            final row = unpostedHeld(await harbor.watchUnposted()).single;

            expect(
              (row.title, row.author, row.state),
              ('Dredge the channel', 'mira', UnpostedState.open),
            );
          },
        );
      },
    );

    test(
      'Given harbor, a project, '
      'when a device watches what you haven\'t posted in a project that isn\'t there, '
      'then the watch ends refused, as there\'s none.',
      () async {
        final harbor = await harborPulls(sessionBuilder);

        await untilDone(
          expectLater(
            harbor.world.reviews.unposted(harbor.projectId + 1000),
            emitsInOrder([
              emitsError(
                isA<AgentException>().having(
                  (error) => error.kind,
                  'kind',
                  AgentErrorKind.notFound,
                ),
              ),
              emitsDone,
            ]),
          ),
          'the watch of a project that isn\'t there to end',
        );
      },
    );

    test(
      'Given harbor and quay, two projects on harbor-dev/harbor, each with your reply to its issue #5, '
      'when one device watches every project and another harbor, '
      'then the first holds a row for each, and the second harbor\'s alone.',
      () async {
        final (:harbor, glances: _) = await harborWithChannel();
        final quay = await harbor.projectOnRepository('quay');
        final reviews = harbor.world.reviews;
        await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
        await reviews.replyToIssue(quay, 5, 'On it too.');

        final every = unpostedHeld(await harbor.watchUnposted(every: true));
        final harbors = unpostedHeld(await harbor.watchUnposted());

        expect(
          [
            {
              for (final row in every)
                if ({harbor.projectId, quay}.contains(row.projectId))
                  row.projectId: row.words,
            },
            [for (final row in harbors) row.projectId],
          ],
          [
            {harbor.projectId: 'On it.', quay: 'On it too.'},
            [harbor.projectId],
          ],
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
