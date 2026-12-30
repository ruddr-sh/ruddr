import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_github.dart' show gitHubTime;
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// An issue you open shows what others wrote since (S986; github.md, *Reads and
/// refresh*): it opens at once as the server holds it, and GitHub is read behind
/// it: those who ask at once share one read, and one that came back is enough for
/// a minute. What's older never takes the place of what's newer, by GitHub's own
/// `updated_at`, the issue's words by the issue's and each comment by its own.
/// With GitHub out of reach it stands, and says since when. Each of
/// the app's doors opens it by this one watch. GitHub is a stand-in
/// signed in as sam, you, with made-up issues of harbor-dev/harbor, and the
/// server's clock is each scenario's.
void main() {
  withServerpod('An issue you open', (sessionBuilder, _) {
    /// [hour]:[minute] on December 9, 2026.
    DateTime at(int hour, [int minute = 0]) =>
        DateTime.utc(2026, 12, 9, hour, minute);

    late HarborPulls harbor;

    /// What time it is on the server.
    late DateTime now;

    /// Comment [id] of issue [number], [body] by [author] at [when], last changed
    /// at [changed], else then (mechanics only).
    Map<String, Object?> comment(
      int number,
      int id, {
      required String author,
      required DateTime when,
      DateTime? changed,
      required String body,
    }) => issueCommentShape(
      repository: HarborPulls.repository,
      number: number,
      id: id,
      author: author,
      at: when,
      updated: changed,
      body: body,
    );

    /// Tove's comment on #5, as the Givens have it.
    final toveOnFive = comment(
      5,
      501,
      author: 'tove',
      when: at(11),
      body: 'The dredger is booked.',
    );

    /// That comment, which tove changed to [body] on GitHub at [when].
    Map<String, Object?> toveChanged(String body, DateTime when) => comment(
      5,
      501,
      author: 'tove',
      when: at(11),
      changed: when,
      body: body,
    );

    /// Tove's comment on #4, as the Givens have it.
    final toveOnFour = comment(
      4,
      401,
      author: 'tove',
      when: at(11),
      body: 'Sanded.',
    );

    /// #5 on GitHub, [title] by mira, with [comments], last updated at [updated],
    /// open unless [state] says else (mechanics only).
    void putsFive(
      List<Map<String, Object?>> comments, {
      required DateTime updated,
      String state = 'open',
      String title = 'Dredge the channel',
    }) => harbor.putIssueWhole(
      issueShape(
        repository: HarborPulls.repository,
        number: 5,
        title: title,
        author: 'mira',
        association: 'MEMBER',
        state: state,
        at: at(9),
        updated: updated,
        comments: comments.length,
      ),
      comments: comments,
    );

    /// #4 on GitHub, "Sand the deck" by mira, closed, with [comments], last
    /// updated at [updated] (mechanics only).
    void putsFour(
      List<Map<String, Object?>> comments, {
      required DateTime updated,
    }) => harbor.putIssueWhole(
      issueShape(
        repository: HarborPulls.repository,
        number: 4,
        title: 'Sand the deck',
        author: 'mira',
        association: 'MEMBER',
        state: 'closed',
        at: at(9),
        updated: updated,
        comments: comments.length,
      ),
      comments: comments,
    );

    /// Mira's comment [body] on #5, of [when].
    Map<String, Object?> miraOnFive(String body, DateTime when) =>
        comment(5, 502, author: 'mira', when: when, body: body);

    /// Mira comments [body] on #5 on GitHub at [when].
    void miraWritesOnFive(String body, DateTime when) =>
        putsFive([toveOnFive, miraOnFive(body, when)], updated: when);

    /// Mira comments [body] on #4 on GitHub at [when].
    void miraWritesOnFour(String body, DateTime when) => putsFour([
      toveOnFour,
      comment(4, 402, author: 'mira', when: when, body: body),
    ], updated: when);

    /// Opens the list of harbor's issues, and closes it once GitHub was read for
    /// it (mechanics only).
    Future<void> opensAndClosesList() async {
      final events = <IssuesEvent>[];
      final watching = harbor.world.reviews
          .openIssues(harbor.projectId)
          .listen(events.add);
      try {
        await until(
          () => events.any((event) => event.kind == IssuesEventKind.reach),
          what: 'harbor\'s issues read',
        );
      } finally {
        await watching.cancel();
      }
    }

    /// How many times GitHub was asked what changed in the comments of harbor's
    /// issues, as each read of them all asks once.
    int readsOfChanges() => harbor.github.requests
        .where(
          (request) =>
              request.path.startsWith('${HarborPulls.api}/issues/comments?'),
        )
        .length;

    /// How many times GitHub was asked for #4 by itself.
    int readsOfFour() => harbor.github.callsTo('${HarborPulls.api}/issues/4');

    /// Who wrote each comment of [glance], and its words, in its order
    /// (mechanics only).
    List<(String, String)> saidIn(IssueGlance glance) => [
      for (final comment in glance.comments) (comment.login, comment.body),
    ];

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", where tove commented "The dredger is booked." at 11:00, which you\'ve read, '
      'and #4 "Sand the deck", closed, where tove commented "Sanded.", '
      'and the list of harbor\'s issues opened at 12:00 and closed since,',
      () {
        setUp(() async {
          now = at(12);
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(minutes: 1),
            now: () => now,
          );
          putsFive([toveOnFive], updated: at(11));
          putsFour([toveOnFour], updated: at(11));
          await opensAndClosesList();
          await harbor.world.reviews.seenIssue(harbor.projectId, 5, 501);
        });

        group(
          'when mira comments "Is it deep enough?" on #5 at 12:30, and you open it at 13:00,',
          () {
            late List<IssueGlance> glances;

            setUp(() async {
              miraWritesOnFive('Is it deep enough?', at(12, 30));
              now = at(13);
              glances = await harbor.watchIssue(5);
              await until(
                () => glances.last.comments.length > 1,
                what: 'mira\'s comment on #5',
              );
            });

            test('then it opens as the list last read it.', () {
              expect(saidIn(glances.first), [
                ('tove', 'The dredger is booked.'),
              ]);
            });

            test('then mira\'s comment comes under tove\'s.', () {
              expect(saidIn(glances.last), [
                ('tove', 'The dredger is booked.'),
                ('mira', 'Is it deep enough?'),
              ]);
            });

            test(
              'then tove\'s is still the last you\'ve seen, so mira\'s is new.',
              () {
                expect(glances.last.seenUpTo, 501);
              },
            );

            test('then it says that GitHub was read at 13:00.', () {
              expect(
                (glances.last.reached, glances.last.readAt),
                (true, at(13)),
              );
            });
          },
        );

        test(
          'and a device showing harbor\'s PRs, #76 among them, which closes #5, '
          'when mira comments "Is it deep enough?" on #5 at 12:30, and you open it at 13:00, '
          'then mira\'s comment comes under tove\'s.',
          () async {
            await harbor.put([
              HarborPull(
                76,
                title: 'Book the dredger',
                author: 'tove',
                association: 'CONTRIBUTOR',
                body: 'Closes #5.',
                at: at(10),
              ),
            ], updated: at(10));
            await harbor.watch();
            miraWritesOnFive('Is it deep enough?', at(12, 30));
            now = at(13);
            final glances = await harbor.watchIssue(5);
            await until(
              () => glances.last.comments.length > 1,
              what: 'mira\'s comment on #5',
            );

            expect(saidIn(glances.last), [
              ('tove', 'The dredger is booked.'),
              ('mira', 'Is it deep enough?'),
            ]);
          },
        );

        test(
          'and harbor\'s open PR #76, which closes #5, '
          'when a device has #5 open, the PRs are read with GitHub slow to end that read, mira renames #5 "Dredge the north channel" meanwhile, Post\'s sheet reads it, and the PRs\' read ends, '
          'then #5 keeps its new name.',
          () async {
            await harbor.put([
              HarborPull(
                76,
                title: 'Book the dredger',
                author: 'tove',
                association: 'CONTRIBUTOR',
                body: 'Closes #5.',
                at: at(10),
              ),
            ], updated: at(10));
            await harbor.readOnce();
            final reviews = harbor.world.reviews;
            await harbor.watchIssue(5);
            await reviews.replyToIssue(harbor.projectId, 5, 'Twelve feet.');
            final asked = harbor.github.questions('PullParts').length;
            // Both moved: the PRs' read takes #5 as it was named, then asks for
            // #76's parts.
            miraWritesOnFive('Is it deep enough?', at(12, 10));
            harbor.rename(76, 'Book two dredgers', updated: at(12, 10));
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) => asked == '/graphql#PullParts';
            final read = harbor.readOnce();
            await until(
              () => harbor.github.questions('PullParts').length > asked,
              what: '#76\'s parts asked for',
            );
            putsFive(
              [toveOnFive, miraOnFive('Is it deep enough?', at(12, 10))],
              updated: at(12, 20),
              title: 'Dredge the north channel',
            );
            await reviews.issuePostSheet(harbor.projectId, 5);
            held.complete();
            await read;

            expect(
              (await harbor.watchIssue(5)).first.title,
              'Dredge the north channel',
            );
          },
        );

        test(
          'and your fork sam/harbor of it, with no open issue, '
          'when a device opens harbor-dev\'s #5 at 13:00, GitHub slow to answer, another opens the list, you pick sam/harbor, and GitHub answers for harbor-dev at 13:30, '
          'then the list says that sam/harbor\'s issues were read at 13:00.',
          () async {
            await harbor.addFork(
              HarborPulls.other,
              remote: 'fork',
              updated: at(9),
            );
            miraWritesOnFive('Is it deep enough?', at(12, 30));
            now = at(13);
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) =>
                asked.startsWith('${HarborPulls.api}/issues/comments?');
            final before = readsOfChanges();
            final glances = await harbor.watchIssue(
              5,
              repository: HarborPulls.repository,
            );
            await until(
              () => readsOfChanges() > before,
              what: 'harbor-dev\'s changes asked for',
            );
            final events = await harbor.watchIssuesShown();
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              HarborPulls.other,
            );
            bool isReach(IssuesEvent event) =>
                event.kind == IssuesEventKind.reach;
            await until(
              () => events.any(isReach),
              what: 'sam/harbor\'s issues read',
            );
            now = at(13, 30);
            held.complete();
            await until(
              () => glances.last.comments.length > 1,
              what: 'mira\'s comment on harbor-dev\'s #5',
            );
            // GitHub answers this after harbor-dev's read ended.
            await harbor.watchIssue(4, repository: HarborPulls.repository);

            expect(
              {for (final event in events.where(isReach)) event.readAt},
              {at(13)},
            );
          },
        );

        test(
          'when mira comments on #5 at 12:30, and two devices open it at once at 13:00, '
          'then GitHub is asked once for what changed.',
          () async {
            final before = readsOfChanges();
            miraWritesOnFive('Is it deep enough?', at(12, 30));
            now = at(13);
            final held = harbor.holdGitHub();
            final devices = [
              await harbor.watchIssue(5),
              await harbor.watchIssue(5),
            ];
            held.complete();
            await until(
              () => devices.every((told) => told.last.comments.length > 1),
              what: 'mira\'s comment on both devices',
            );
            // GitHub answered it after anything asked behind #5.
            await harbor.watchIssue(4);

            expect(readsOfChanges() - before, 1);
          },
        );

        group(
          'when mira comments "Is it deep enough?" on #5 at 12:30, a device opens it at 13:00, and another opens the list in that minute,',
          () {
            late int reads;
            late Map<int, IssueRow> rows;

            setUp(() async {
              final before = readsOfChanges();
              miraWritesOnFive('Is it deep enough?', at(12, 30));
              now = at(13);
              final glances = await harbor.watchIssue(5);
              await until(
                () => glances.last.comments.length > 1,
                what: 'mira\'s comment on #5',
              );
              rows = issueRowsHeld(await harbor.watchIssues());
              reads = readsOfChanges() - before;
            });

            test('then GitHub is asked once for what changed.', () {
              expect(reads, 1);
            });

            test('then #5\'s row says that mira spoke last.', () {
              expect(rows[5]!.lastWord?.login, 'mira');
            });
          },
        );

        test(
          'when a device opens #4, closes it, and opens it again in the same minute, '
          'then GitHub is asked for it once.',
          () async {
            final first = <IssueGlance>[];
            final watching = harbor.world.reviews
                .issue(harbor.projectId, 4)
                .listen(first.add);
            addTearDown(watching.cancel);
            await until(() => first.isNotEmpty, what: 'harbor\'s #4 read');
            await watching.cancel();
            await harbor.watchIssue(4);
            // GitHub answered it after anything asked behind #4.
            await opensAndClosesList();

            expect(readsOfFour(), 1);
          },
        );

        test(
          'when mira closes #5 on GitHub at 12:30, and you open it at 13:00, '
          'then it opens as the list last read it, open, and then says it\'s closed.',
          () async {
            putsFive([toveOnFive], updated: at(12, 30), state: 'closed');
            now = at(13);
            final glances = await harbor.watchIssue(5);
            await until(() => !glances.last.open, what: '#5 closed');

            expect((glances.first.open, glances.last.open), (true, false));
          },
        );

        test(
          'when a device opens #4 at 12:00, mira comments "It peels." on it at 12:30, and another device opens it at 13:00, '
          'then both read mira\'s comment.',
          () async {
            final first = await harbor.watchIssue(4);
            miraWritesOnFour('It peels.', at(12, 30));
            now = at(13);
            final second = await harbor.watchIssue(4);
            await until(
              () => [first, second].every((on) => on.last.comments.length > 1),
              what: 'mira\'s comment on both devices',
            );

            expect(
              [saidIn(first.last), saidIn(second.last)],
              [
                [('tove', 'Sanded.'), ('mira', 'It peels.')],
                [('tove', 'Sanded.'), ('mira', 'It peels.')],
              ],
            );
          },
        );

        group(
          'and sam/harbor, which harbor doesn\'t read, with its own open issue #5, '
          'when a device opens that one at 12:00, mira comments "Which deck?" on it at 12:30, and another opens it at 13:00,',
          () {
            late List<IssueGlance> glances;

            /// Sam/harbor's #5 on GitHub, with [comments], last updated at
            /// [updated] (mechanics only).
            void putsOther(
              List<Map<String, Object?>> comments, {
              required DateTime updated,
            }) => harbor.putIssueWhole(
              issueShape(
                repository: HarborPulls.other,
                number: 5,
                title: 'Paint the deck',
                author: 'mira',
                at: at(9),
                updated: updated,
                comments: comments.length,
              ),
              comments: comments,
              repository: HarborPulls.other,
            );

            setUp(() async {
              putsOther(const [], updated: at(9));
              await harbor.watchIssue(5, repository: HarborPulls.other);
              putsOther([
                comment(
                  5,
                  901,
                  author: 'mira',
                  when: at(12, 30),
                  body: 'Which deck?',
                ),
              ], updated: at(12, 30));
              now = at(13);
              glances = await harbor.watchIssue(
                5,
                repository: HarborPulls.other,
              );
              await until(
                () => glances.last.comments.isNotEmpty,
                what: 'mira\'s comment on sam/harbor\'s #5',
              );
            });

            test('then it reads mira\'s comment.', () {
              expect(saidIn(glances.last), [('mira', 'Which deck?')]);
            });

            test('then GitHub is asked for no other issue of sam/harbor.', () {
              const issues = '/repos/${HarborPulls.other}/issues';

              expect(
                {
                  for (final request in harbor.github.requests)
                    if (request.path.startsWith(issues))
                      request.path.split('?').first,
                },
                {'$issues/5', '$issues/5/comments'},
              );
            });
          },
        );

        test(
          'when GitHub goes out of reach, and you open #5 at 13:00, '
          'then it stands as the list last read it, and says that was at 12:00.',
          () async {
            harbor.github.remaining = 0;
            now = at(13);
            final glances = await harbor.watchIssue(5);
            await until(
              () => glances.last.reached == false,
              what: 'GitHub out of reach on #5',
            );

            expect(
              [saidIn(glances.last), glances.last.readAt],
              [
                [('tove', 'The dredger is booked.')],
                at(12),
              ],
            );
          },
        );

        test(
          'when a device opened #4 at 12:00 and closed it, GitHub goes out of reach, Post\'s sheet on your reply there is refused, and a device opens #4 again in that minute, '
          'then it says that GitHub is out of reach, #4 last read at 12:00.',
          () async {
            final first = <IssueGlance>[];
            final watching = harbor.world.reviews
                .issue(harbor.projectId, 4)
                .listen(first.add);
            addTearDown(watching.cancel);
            await until(() => first.isNotEmpty, what: 'harbor\'s #4 read');
            await watching.cancel();
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 4, 'Twice.');
            harbor.github.remaining = 0;
            now = now.add(const Duration(seconds: 20));
            await expectLater(
              reviews.issuePostSheet(harbor.projectId, 4),
              throwsA(isA<AgentException>()),
            );
            final again = (await harbor.watchIssue(4)).first;

            expect((again.reached, again.readAt), (false, at(12)));
          },
        );

        test(
          'when a device opens #4 at 12:00, GitHub goes out of reach, and another device opens it at 13:00, '
          'then the first says that it was last read at 12:00.',
          () async {
            final first = await harbor.watchIssue(4);
            harbor.github.remaining = 0;
            now = at(13);
            await harbor.watchIssue(4);
            await until(
              () => first.last.reached == false,
              what: 'GitHub out of reach on #4',
            );

            expect(first.last.readAt, at(12));
          },
        );

        test(
          'when GitHub goes out of reach, a device opens #5 at 13:00, and another opens it 20 seconds later with GitHub back, '
          'then the first says that GitHub was read then, as a read that failed is none.',
          () async {
            harbor.github.remaining = 0;
            now = at(13);
            final first = await harbor.watchIssue(5);
            await until(
              () => first.last.reached == false,
              what: 'GitHub out of reach on #5',
            );
            harbor.github.remaining = 5000;
            now = at(13).add(const Duration(seconds: 20));
            await harbor.watchIssue(5);
            await until(
              () => first.last.reached ?? false,
              what: 'GitHub back on #5',
            );

            expect(
              first.last.readAt,
              at(13).add(const Duration(seconds: 20)),
            );
          },
        );

        test(
          'when the server restarts with GitHub out of reach, and you open #5, '
          'then it opens as the list last read it, as sam.',
          () async {
            harbor.github.remaining = 0;
            await harbor.restart();
            final glance = (await harbor.watchIssue(5)).first;

            expect(
              [glance.login, saidIn(glance)],
              [
                'sam',
                [('tove', 'The dredger is booked.')],
              ],
            );
          },
        );

        test(
          'when mira comments "Is it deep enough?" on #5 at 12:00, you post "Twelve feet." there in that minute, close it and open it again, '
          'then it opens with mira\'s comment over your reply.',
          () async {
            miraWritesOnFive('Is it deep enough?', at(12));
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, 'Twelve feet.');
            await reviews.postIssueReply(
              harbor.projectId,
              5,
              words: 'Twelve feet.',
            );

            expect(saidIn((await harbor.watchIssue(5)).first), [
              ('tove', 'The dredger is booked.'),
              ('mira', 'Is it deep enough?'),
              ('sam', 'Twelve feet.'),
            ]);
          },
        );

        test(
          'when a device opens #4 in quay, another project on harbor-dev/harbor, with GitHub slow to answer, you post "Twice." on it in harbor meanwhile, and that answer lacks your reply, though it has "It peels.", which mira commented a minute after it, '
          'then quay\'s #4 reads both.',
          () async {
            const four = '${HarborPulls.api}/issues/4';
            final reviews = harbor.world.reviews;
            final quay = await harbor.projectOnRepository('quay');
            final before = readsOfFour();
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) => asked == four;
            final glances = <IssueGlance>[];
            final watching = reviews.issue(quay, 4).listen(glances.add);
            addTearDown(watching.cancel);
            await until(
              () => readsOfFour() > before,
              what: 'quay\'s #4 asked for',
            );
            // That one alone waits.
            harbor.github.holdsOnly = (_) => false;
            await reviews.replyToIssue(harbor.projectId, 4, 'Twice.');
            await reviews.postIssueReply(harbor.projectId, 4, words: 'Twice.');
            final reply = (await harbor.watchIssue(4)).last.comments.last;
            miraWritesOnFour(
              'It peels.',
              reply.at.add(const Duration(minutes: 1)),
            );
            held.complete();
            await until(() => glances.isNotEmpty, what: 'quay\'s #4 read');

            expect(saidIn(glances.last), [
              ('tove', 'Sanded.'),
              ('sam', 'Twice.'),
              ('mira', 'It peels.'),
            ]);
          },
        );

        test(
          'when tove changes their comment on GitHub to "The dredger is late.", which moves nothing else of #5, Post\'s sheet opens on your reply there, and you open #5 again in the same minute, '
          'then it opens with tove\'s comment as they changed it.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, 'Twelve feet.');
            putsFive([
              toveChanged('The dredger is late.', at(12)),
            ], updated: at(11));
            await reviews.issuePostSheet(harbor.projectId, 5);

            expect(saidIn((await harbor.watchIssue(5)).first), [
              ('tove', 'The dredger is late.'),
            ]);
          },
        );

        group(
          'when a device has #5 open, the list opens at 13:00 with GitHub slow to end that read, tove changes their comment to "The dredger is late." meanwhile, Post\'s sheet reads it, and the list\'s read ends at 13:05,',
          () {
            late IssueGlance glance;

            setUp(() async {
              const nine = '${HarborPulls.api}/issues/9/comments?per_page=100';
              final mira = miraOnFive('Is it deep enough?', at(12, 30));
              final reviews = harbor.world.reviews;
              await harbor.watchIssue(5);
              await reviews.replyToIssue(harbor.projectId, 5, 'Twelve feet.');
              putsFive([toveOnFive, mira], updated: at(12, 30));
              // New to the list, #9 is read after #5's changes.
              harbor.putIssueWhole(
                issueShape(
                  repository: HarborPulls.repository,
                  number: 9,
                  title: 'Mend the winch',
                  author: 'mira',
                  at: at(12, 40),
                ),
              );
              now = at(13);
              final held = harbor.holdGitHub();
              harbor.github.holdsOnly = (asked) => asked == nine;
              final list = harbor.watchIssues();
              await until(
                () => harbor.github.requestsOf(nine).isNotEmpty,
                what: '#9\'s comments asked for',
              );
              putsFive([
                toveChanged('The dredger is late.', at(13)),
                mira,
              ], updated: at(12, 30));
              await reviews.issuePostSheet(harbor.projectId, 5);
              now = at(13, 5);
              held.complete();
              await list;
              glance = (await harbor.watchIssue(5)).first;
            });

            test('then #5 keeps tove\'s comment as they changed it.', () {
              expect(saidIn(glance), [
                ('tove', 'The dredger is late.'),
                ('mira', 'Is it deep enough?'),
              ]);
            });
          },
        );

        test(
          'when a device has #5 open, the list opens at 13:00 with GitHub slow to answer, Post\'s sheet reads #5 meanwhile, and mira comments "Is it deep enough?" before GitHub answers the list, '
          'then #5 reads mira\'s comment.',
          () async {
            // What changed since #5's last update, as the list held it.
            final changes =
                '${HarborPulls.api}/issues?state=all&sort=updated&direction=asc'
                '&since=${Uri.encodeQueryComponent(gitHubTime(at(11)))}'
                '&per_page=100';
            final reviews = harbor.world.reviews;
            final glances = await harbor.watchIssue(5);
            await reviews.replyToIssue(harbor.projectId, 5, 'Twelve feet.');
            now = at(13);
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) => asked == changes;
            final list = harbor.watchIssues();
            await until(
              () => harbor.github.requestsOf(changes).isNotEmpty,
              what: 'the list asked for',
            );
            await reviews.issuePostSheet(harbor.projectId, 5);
            miraWritesOnFive('Is it deep enough?', at(13));
            held.complete();
            await list;
            await until(
              () => glances.last.comments.length > 1,
              what: 'mira\'s comment on #5',
            );

            expect(saidIn(glances.last), [
              ('tove', 'The dredger is booked.'),
              ('mira', 'Is it deep enough?'),
            ]);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", where tove commented "The dredger is booked.", '
      'and #4 "Sand the deck", closed, where tove commented "Sanded.", '
      'and a device that opened both at 12:00 and left them open, the list of harbor\'s issues closed,',
      () {
        late List<IssueGlance> five;
        late List<IssueGlance> four;

        setUp(() async {
          now = at(12);
          harbor = await harborPulls(
            sessionBuilder,
            // How often a read may be due, by the server's clock above.
            pullEvery: const Duration(milliseconds: 200),
            now: () => now,
          );
          putsFive([toveOnFive], updated: at(11));
          putsFour([toveOnFour], updated: at(11));
          await opensAndClosesList();
          five = await harbor.watchIssue(5);
          four = await harbor.watchIssue(4);
        });

        test(
          'when mira comments "Is it deep enough?" on #5 at 12:30, and it\'s 13:00, nobody pressing anything, '
          'then the device reads it.',
          () async {
            miraWritesOnFive('Is it deep enough?', at(12, 30));
            now = at(13);
            await until(
              () => five.last.comments.length > 1,
              what: 'mira\'s comment on #5',
            );

            expect(saidIn(five.last), [
              ('tove', 'The dredger is booked.'),
              ('mira', 'Is it deep enough?'),
            ]);
          },
        );

        test(
          'when mira comments "It peels." on #4 at 12:30, and it\'s 13:00, nobody pressing anything, '
          'then the device reads it.',
          () async {
            miraWritesOnFour('It peels.', at(12, 30));
            now = at(13);
            await until(
              () => four.last.comments.length > 1,
              what: 'mira\'s comment on #4',
            );

            expect(saidIn(four.last), [
              ('tove', 'Sanded.'),
              ('mira', 'It peels.'),
            ]);
          },
        );

        test(
          'when mira comments "It peels." on #4 at 12:30, it\'s 13:00, and GitHub first answers for #4 with something that is no issue, '
          'then the device reads mira\'s comment by the read after it.',
          () async {
            miraWritesOnFour('It peels.', at(12, 30));
            harbor.github.answerNext(
              200,
              path: '${HarborPulls.api}/issues/4',
              body: const <Object?>[],
            );
            now = at(13);
            await until(
              () => four.last.comments.length > 1,
              what: 'mira\'s comment on #4',
            );

            expect(saidIn(four.last), [
              ('tove', 'Sanded.'),
              ('mira', 'It peels.'),
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
