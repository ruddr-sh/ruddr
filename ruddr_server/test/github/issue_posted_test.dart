import 'dart:async';

import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/said_time.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// What you posted on an issue from Ruddr stays in it from the moment GitHub
/// took it, whichever copy it's read from (S985; github.md, *Reads and
/// refresh*): in the issue opened again, its row, Find, another project's glance
/// and what an agent reads, once, before GitHub is read again and after, and as
/// you changed or deleted it there since. GitHub is a stand-in signed in as sam,
/// you, with made-up issues of harbor-dev/harbor.
void main() {
  withServerpod('What you posted on an issue', (sessionBuilder, _) {
    const repository = HarborPulls.repository;
    const comments = '${HarborPulls.api}/issues/5/comments';

    /// Noon of [day], December 2026.
    DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

    late HarborPulls harbor;

    /// What time it is where the decisions are kept.
    late DateTime now;

    /// Comment [id] of harbor's issue [number] by [author] (mechanics only).
    Map<String, Object?> comment(
      int number,
      int id, {
      required String author,
      required DateTime at,
      DateTime? updated,
      required String body,
    }) => issueCommentShape(
      repository: repository,
      number: number,
      id: id,
      author: author,
      at: at,
      updated: updated,
      body: body,
    );

    /// Tove's comment on #5, as the Givens have it.
    final toveOnFive = comment(
      5,
      501,
      author: 'tove',
      at: december(2),
      body: 'The dredger is booked.',
    );

    /// Puts harbor's open issue [number] on GitHub, [title] by [author], a
    /// MEMBER, opened at [at], with [comments], last updated at [updated], for
    /// its lists and for its glance (mechanics only).
    void puts(
      int number, {
      required String title,
      required String author,
      required DateTime at,
      required DateTime updated,
      List<Map<String, Object?>> comments = const [],
      String state = 'open',
    }) {
      final issue = issueShape(
        repository: repository,
        number: number,
        title: title,
        author: author,
        association: 'MEMBER',
        state: state,
        at: at,
        updated: updated,
        comments: comments.length,
      );
      harbor
        ..putRepoIssue(issue, comments: comments)
        ..putIssue(issue, comments: comments, modified: updated);
    }

    /// Puts #5 as the Givens have it, with [comments], last updated at
    /// [updated], open unless [state] says else (mechanics only).
    void putsFive(
      List<Map<String, Object?>> comments, {
      required DateTime updated,
      String state = 'open',
    }) => puts(
      5,
      title: 'Dredge the channel',
      author: 'mira',
      at: december(1),
      updated: updated,
      comments: comments,
      state: state,
    );

    /// Puts #6 as the first Given has it, with [comments], last updated at
    /// [updated] (mechanics only).
    void putsSix(
      List<Map<String, Object?>> comments, {
      required DateTime updated,
    }) => puts(
      6,
      title: 'Paint the hull',
      author: 'tove',
      at: december(3),
      updated: updated,
      comments: comments,
    );

    /// Posts [words] on #5 from its glance, then closes that, and returns the
    /// comment it became (mechanics only).
    Future<IssueComment> posts(String words) async {
      final reviews = harbor.world.reviews;
      final glances = <IssueGlance>[];
      final watching = reviews.issue(harbor.projectId, 5).listen(glances.add);
      addTearDown(watching.cancel);
      await until(() => glances.isNotEmpty, what: 'harbor\'s #5 read');
      await reviews.replyToIssue(harbor.projectId, 5, words);
      await reviews.postIssueReply(harbor.projectId, 5, words: words);
      IssueComment? posted() => glances.last.comments
          .where((comment) => comment.body == words)
          .firstOrNull;
      await until(
        () => posted() != null,
        what: 'your reply among #5\'s comments',
      );
      await watching.cancel();
      return posted()!;
    }

    /// Who wrote each comment of [glance], and its words, in its order
    /// (mechanics only).
    List<(String, String)> saidIn(IssueGlance glance) => [
      for (final comment in glance.comments) (comment.login, comment.body),
    ];

    /// What #5 says as it's opened, the first a device is told (mechanics only).
    Future<List<(String, String)>> fiveOpened() async =>
        saidIn((await harbor.watchIssue(5)).first);

    /// What a device showing #5 in project [projectId] is told, followed until
    /// the test ends (mechanics only).
    List<IssueGlance> fiveIn(int projectId) {
      final glances = <IssueGlance>[];
      final watching = harbor.world.reviews
          .issue(projectId, 5)
          .listen(glances.add);
      addTearDown(watching.cancel);
      return glances;
    }

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", opened by mira on December 1, where tove commented "The dredger is booked." on December 2, '
      'and #6 "Paint the hull", opened by tove on December 3, with no comment, '
      'and a device showing their list,',
      () {
        late List<IssuesEvent> events;

        setUp(() async {
          now = december(9).toLocal();
          harbor = await harborPulls(
            sessionBuilder,
            typesNotes: true,
            now: () => now,
          );
          putsFive([toveOnFive], updated: december(2));
          putsSix(const [], updated: december(3));
          events = await harbor.watchIssues();
        });

        group('when you post "On it." on #5, close it and open it again,', () {
          late IssueComment posted;
          late List<(String, String)> opened;

          setUp(() async {
            posted = await posts('On it.');
            opened = await fiveOpened();
          });

          test('then it reads tove\'s comment, then your reply, once.', () {
            expect(opened, [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it.'),
            ]);
          });

          test('then #5\'s row says you spoke last, as GitHub took it.', () {
            final last = issueRowsHeld(events)[5]!.lastWord!;

            expect(
              (last.login, last.byYou, last.at),
              ('sam', true, posted.at),
            );
          });

          test('then #5 keeps its place in the list, under #6.', () {
            final rows = issueRowsHeld(events);

            expect(rows[5]!.at.isBefore(rows[6]!.at), isTrue);
          });
        });

        test(
          'when you post "On it." on #5, and GitHub is read again, '
          'then #5 reads your reply once.',
          () async {
            await posts('On it.');
            await harbor.readIssuesAgain(events);

            expect(await fiveOpened(), [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it.'),
            ]);
          },
        );

        test(
          'when mira comments "Is it dry?" on #6 on December 8, you post "On it." on #5, and GitHub is read again, '
          'then #6\'s row says that mira spoke last.',
          () async {
            putsSix([
              comment(
                6,
                601,
                author: 'mira',
                at: december(8),
                body: 'Is it dry?',
              ),
            ], updated: december(8));
            await posts('On it.');
            await harbor.readIssuesAgain(events);

            expect(issueRowsHeld(events)[6]!.lastWord?.login, 'mira');
          },
        );

        test(
          'when you post "On it." on #5, change it on GitHub to "On it, in May.", and GitHub is read again, '
          'then #5 reads your reply once, as you changed it.',
          () async {
            final posted = await posts('On it.');
            final changed = posted.at.add(const Duration(minutes: 1));
            putsFive([
              toveOnFive,
              comment(
                5,
                posted.id,
                author: 'sam',
                at: posted.at,
                updated: changed,
                body: 'On it, in May.',
              ),
            ], updated: changed);
            await harbor.readIssuesAgain(events);

            expect(await fiveOpened(), [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it, in May.'),
            ]);
          },
        );

        group(
          'when you post "On it." on #5, delete it on GitHub, and GitHub is read again,',
          () {
            late List<(String, String)> opened;

            setUp(() async {
              final posted = await posts('On it.');
              putsFive([
                toveOnFive,
              ], updated: posted.at.add(const Duration(minutes: 1)));
              await harbor.readIssuesAgain(events);
              opened = await fiveOpened();
            });

            test('then #5 reads tove\'s comment alone.', () {
              expect(opened, [('tove', 'The dredger is booked.')]);
            });

            test('then #5\'s row says that tove spoke last.', () {
              expect(issueRowsHeld(events)[5]!.lastWord?.login, 'tove');
            });
          },
        );

        group(
          'when you post "On it." on #5, and GitHub refuses it with 422 "Validation Failed",',
          () {
            late List<(String, String)> opened;

            setUp(() async {
              final reviews = harbor.world.reviews;
              await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
              harbor.github.answerNext(
                422,
                path: comments,
                body: {'message': 'Validation Failed', 'status': '422'},
              );
              await expectLater(
                reviews.postIssueReply(harbor.projectId, 5, words: 'On it.'),
                throwsA(isA<AgentException>()),
              );
              opened = await fiveOpened();
            });

            test('then #5 reads tove\'s comment alone.', () {
              expect(opened, [('tove', 'The dredger is booked.')]);
            });

            test('then #5\'s row says that tove spoke last.', () {
              expect(issueRowsHeld(events)[5]!.lastWord?.login, 'tove');
            });
          },
        );

        test(
          'when you post "On it." on #5, GitHub takes it but loses its answer, you Post again, and open #5, '
          'then it reads your reply once.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
            harbor.github.loseNextAnswer(comments, taken: true);
            await expectLater(
              reviews.postIssueReply(harbor.projectId, 5, words: 'On it.'),
              throwsA(isA<AgentException>()),
            );
            await reviews.postIssueReply(harbor.projectId, 5, words: 'On it.');

            expect(await fiveOpened(), [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it.'),
            ]);
          },
        );

        test(
          'when tove deletes their comment on #5 and mira opens #9, GitHub is read again, slow to answer for #9, and you post "On it." on #5 meanwhile, '
          'then #5 still reads your reply once that read ended.',
          () async {
            const nine = '${HarborPulls.api}/issues/9/comments?per_page=100';
            putsFive(const [], updated: december(7));
            puts(
              9,
              title: 'Mend the winch',
              author: 'mira',
              at: december(8),
              updated: december(8),
            );
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) => asked == nine;
            final read = harbor.readIssuesAgain(events);
            await until(
              () => harbor.github.requestsOf(nine).isNotEmpty,
              what: '#9\'s comments asked for',
            );
            await posts('On it.');
            held.complete();
            await read;

            expect(await fiveOpened(), [('sam', 'On it.')]);
          },
        );

        test(
          'when a device opens #5 in quay, another project on harbor-dev/harbor, and you post "On it." on it in harbor, '
          'then quay\'s #5 reads your reply too.',
          () async {
            final glances = fiveIn(await harbor.projectOnRepository('quay'));
            await until(() => glances.isNotEmpty, what: 'quay\'s #5 read');
            await posts('On it.');
            await until(
              () => glances.last.comments.length > 1,
              what: 'your reply on quay\'s #5',
            );

            expect(saidIn(glances.last), [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it.'),
            ]);
          },
        );

        test(
          'when you post "On it." on #5, the server restarts, and a device opens the list, '
          'then its first rows say that you spoke last in #5.',
          () async {
            await posts('On it.');
            await harbor.restart();
            final after = await harbor.watchIssuesShown();

            expect(
              issueRowsHeld([after.first])[5]!.lastWord?.login,
              'sam',
            );
          },
        );

        test(
          'when you post "On it." on #5, the server restarts, you post "In May." there before any device opens the list, and find "in may" in Collaborators, '
          'then it answers #5, in your second reply.',
          () async {
            await posts('On it.');
            await harbor.restart();
            final second = await posts('In May.');

            final found = await harbor.world.reviews.findIssues(
              harbor.projectId,
              IssueTab.collaborators,
              'in may',
            );

            expect(
              [for (final each in found) (each.number, each.comment)],
              [(5, second.id)],
            );
          },
        );

        group('and harbor\'s coordinator,', () {
          late Teammate coordinator;

          setUp(() async {
            coordinator = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
          });

          /// Notes [text] to the coordinator on [posted], your reply on #5, a
          /// minute after that, and waits until its agent has it (mechanics
          /// only).
          Future<void> notes(String text, IssueComment posted) async {
            now = posted.at.toLocal().add(const Duration(minutes: 1));
            await harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              FirstNote(element: 'comment-${posted.id}', text: text),
            );
            await harbor.world.nextWatch(coordinator);
          }

          /// What `ruddr note show` prints the coordinator of its first note on
          /// #5 (mechanics only).
          Future<String> shown() => harbor.world.pages.showNote(
            coordinator.token,
            'issue-harbor-5/n1',
          );

          test(
            'when you post "On it." on #5, open it again, note "Since when?" on your reply to the coordinator, and its agent shows the note, '
            'then it reads your reply once, then your note.',
            () async {
              final posted = await posts('On it.');
              await harbor.watchIssue(5);
              await notes('Since when?', posted);

              expect(
                await shown(),
                'issue-harbor-5/n1 · on you · on sam\'s comment\n'
                '\n'
                '[posted on GitHub by the owner · ${timeNamed(posted.at, now)} · '
                'https://github.com/harbor-dev/harbor/issues/5#issuecomment-${posted.id}]\n'
                'On it.\n'
                '\n'
                '[n1 · the owner · ${timeNamed(now, now)}]\n'
                'Since when?',
              );
            },
          );

          test(
            'when you post "On it." on #5, note "Since when?" on it to the coordinator, change it on GitHub to "On it, in May.", GitHub is read again, and its agent shows the note, '
            'then it reads your reply once, as you changed it.',
            () async {
              final posted = await posts('On it.');
              await notes('Since when?', posted);
              final changed = posted.at.add(const Duration(minutes: 1));
              putsFive([
                toveOnFive,
                comment(
                  5,
                  posted.id,
                  author: 'sam',
                  at: posted.at,
                  updated: changed,
                  body: 'On it, in May.',
                ),
              ], updated: changed);
              await harbor.readIssuesAgain(events);

              expect(
                await shown(),
                'issue-harbor-5/n1 · on you · on sam\'s comment\n'
                '\n'
                '[posted on GitHub by the owner · ${timeNamed(posted.at, now)} · '
                'https://github.com/harbor-dev/harbor/issues/5#issuecomment-${posted.id}]\n'
                'On it, in May.\n'
                '\n'
                '[n1 · the owner · ${timeNamed(now, now)}]\n'
                'Since when?',
              );
            },
          );

          test(
            'when you post "On it." on #5, note "Since when?" on it to the coordinator, delete it on GitHub, GitHub is read again, and its agent shows the note, '
            'then it reads that your reply was deleted there since.',
            () async {
              final posted = await posts('On it.');
              await notes('Since when?', posted);
              putsFive([
                toveOnFive,
              ], updated: posted.at.add(const Duration(minutes: 1)));
              await harbor.readIssuesAgain(events);

              expect(
                await shown(),
                'issue-harbor-5/n1 · on you · on sam\'s comment\n'
                '\n'
                '[posted on GitHub by the owner · ${timeNamed(posted.at, now)} · '
                'https://github.com/harbor-dev/harbor/issues/5#issuecomment-${posted.id} · '
                'deleted there since]\n'
                'On it.\n'
                '\n'
                '[n1 · the owner · ${timeNamed(now, now)}]\n'
                'Since when?',
              );
            },
          );

          test(
            'when you post "On it." on #5, note "Since when?" on it to the coordinator, delete it and close #5 on GitHub, GitHub is read again, and its agent shows the note, '
            'then it reads that your reply was deleted there since.',
            () async {
              final posted = await posts('On it.');
              await notes('Since when?', posted);
              putsFive(
                [toveOnFive],
                updated: posted.at.add(const Duration(minutes: 1)),
                state: 'closed',
              );
              await harbor.readIssuesAgain(events);

              expect(
                await shown(),
                contains(
                  'issues/5#issuecomment-${posted.id} · deleted there since]\n'
                  'On it.\n',
                ),
              );
            },
          );
        });
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", where tove commented "The dredger is booked." on December 2, '
      'and quay, another project on harbor-dev/harbor, neither\'s list ever opened,',
      () {
        late int quay;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          putsFive([toveOnFive], updated: december(2));
          quay = await harbor.projectOnRepository('quay');
        });

        test(
          'when a device opens #5 in quay, GitHub slow to give its comments as they stand, and you post "On it." on it in harbor meanwhile, '
          'then quay\'s #5 opens with your reply.',
          () async {
            const listed = '$comments?per_page=100';
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) => asked == listed;
            final glances = fiveIn(quay);
            await until(
              () => harbor.github.requestsOf(listed).isNotEmpty,
              what: '#5\'s comments asked for quay',
            );
            harbor.github.holdsOnly = (_) => false;
            await posts('On it.');
            harbor.github.answerNext(200, path: listed, body: [toveOnFive]);
            held.complete();
            await until(() => glances.isNotEmpty, what: 'quay\'s #5 read');

            expect(saidIn(glances.first), [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it.'),
            ]);
          },
        );

        test(
          'when a device shows #5 in quay, you post "On it." on it in harbor on December 8, GitHub slow to say that it took it, and "In May." in quay meanwhile, '
          'then quay\'s #5 reads "On it." before "In May.".',
          () async {
            final reviews = harbor.world.reviews;
            final glances = fiveIn(quay);
            await until(() => glances.isNotEmpty, what: 'quay\'s #5 read');
            await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
            await reviews.replyToIssue(quay, 5, 'In May.');
            final held = harbor.holdGitHub();
            harbor.github.holdsOnly = (asked) => asked == comments;
            final first = reviews.postIssueReply(
              harbor.projectId,
              5,
              words: 'On it.',
            );
            await until(
              () => harbor.github.requestsOf(comments).isNotEmpty,
              what: 'your reply in harbor sent',
            );
            harbor.github.holdsOnly = (_) => false;
            await reviews.postIssueReply(quay, 5, words: 'In May.');
            harbor.github.answerNext(
              201,
              path: comments,
              body: comment(
                5,
                502,
                author: 'sam',
                at: december(8),
                body: 'On it.',
              ),
            );
            held.complete();
            await first;
            await until(
              () => glances.last.comments.length > 2,
              what: 'both replies on quay\'s #5',
            );

            expect(saidIn(glances.last), [
              ('tove', 'The dredger is booked.'),
              ('sam', 'On it.'),
              ('sam', 'In May.'),
            ]);
          },
        );
      },
    );

    test(
      'Given harbor\'s open issue #5 "Dredge the channel", where tove commented "The dredger is booked.", and #6 "Paint the hull", with 101 comments, their list never opened, '
      'when a device opens it, GitHub slow to answer for #6\'s, and you post "On it." on #5 meanwhile, '
      'then the list\'s first rows say that you spoke last in #5.',
      () async {
        const six = '${HarborPulls.api}/issues/6/comments?per_page=100';
        harbor = await harborPulls(sessionBuilder);
        putsFive([toveOnFive], updated: december(2));
        putsSix([
          for (var each = 1; each <= 101; each++)
            comment(
              6,
              6000 + each,
              author: 'tove',
              at: december(3),
              body: 'Coat $each is on.',
            ),
        ], updated: december(3));
        final held = harbor.holdGitHub();
        harbor.github.holdsOnly = (asked) => asked == six;
        final opening = harbor.watchIssues();
        await until(
          () => harbor.github.requestsOf(six).isNotEmpty,
          what: '#6\'s comments asked for',
        );
        await posts('On it.');
        held.complete();
        final events = await opening;

        expect(issueRowsHeld([events.first])[5]!.lastWord?.login, 'sam');
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
