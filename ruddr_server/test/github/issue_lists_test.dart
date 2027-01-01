import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/asks.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// A project's open issues, as its Issues view lists them (S579; github.md,
/// *Issues*, *The list*, *Reads and refresh*; design page 106, The list):
/// read from GitHub into the server's copy, then only what changed, who
/// spoke last, what's new to you since you last looked at a tab, Find over
/// the copy, and the chat each was started in. GitHub is a stand-in signed
/// in as sam, you, with made-up issues of harbor-dev/harbor.
void main() {
  withServerpod('A project\'s open issues', (sessionBuilder, _) {
    const repository = HarborPulls.repository;

    /// Noon of [day], December 2026.
    DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

    /// The numbers of [rows], the latest first, as the list orders them.
    List<int> latestFirst(Map<int, IssueRow> rows) => [
      for (final row in [...rows.values]..sort((a, b) => b.at.compareTo(a.at)))
        row.number,
    ];

    /// The numbers of [rows] that [tab] shows under New since you last
    /// looked, by its look in [looks]: what somebody else wrote after it.
    List<int> newIn(Map<int, IssueRow> rows, IssueLooks looks, IssueTab tab) {
      final look = switch (tab) {
        IssueTab.yours => looks.yours,
        IssueTab.collaborators => looks.collaborators,
        _ => looks.community,
      };
      return [
        for (final row in rows.values)
          if ((switch (tab) {
                IssueTab.yours => row.yours,
                IssueTab.collaborators => row.group == IssueGroup.collaborators,
                _ => row.group == IssueGroup.community,
              }) &&
              row.othersAt != null &&
              (look == null || row.othersAt!.isAfter(look)))
            row.number,
      ]..sort();
    }

    /// Issue [number] of harbor, open, as GitHub gives one (mechanics only).
    Map<String, Object?> issue(
      int number, {
      required String title,
      required String author,
      required String association,
      required DateTime at,
      DateTime? updated,
      int comments = 0,
      List<String> labels = const [],
      List<String> assignees = const [],
      String body = '',
      String state = 'open',
    }) => issueShape(
      repository: repository,
      number: number,
      title: title,
      author: author,
      association: association,
      at: at,
      updated: updated,
      comments: comments,
      labels: labels,
      assignees: assignees,
      body: body,
      state: state,
    );

    /// Comment [id] of harbor's issue [number] (mechanics only).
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

    /// How many times [harbor]'s GitHub was asked for its open issues
    /// whole, by GraphQL.
    int wholeReads(HarborPulls harbor) => [
      for (final request in harbor.github.requests)
        if (request.body.contains('issues(states: OPEN')) request,
    ].length;

    group(
      'Given harbor\'s open issue #5 "Dredge the channel" on GitHub, opened by mira, a MEMBER, on December 1, its post "Silt fills the north basin.", where tove commented "The dredger is booked." on December 2, '
      'and #6 "Paint the hull", opened by tove, a CONTRIBUTOR, on December 3, labelled drydock, its post "Red below the waterline.", with no comment, '
      'and #7 "Fix the crane", opened by you, its OWNER, on December 4, where mira commented "The cable frays." on December 5, '
      'and #8 "Chart the reef", opened by tove on December 6 and assigned to you,',
      () {
        late HarborPulls harbor;

        /// Puts #5 as the Given has it, its comments [comments] and its
        /// last update at [updated] (mechanics only).
        void putFive({
          required List<Map<String, Object?>> comments,
          required DateTime updated,
        }) => harbor.putRepoIssue(
          issue(
            5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
            updated: updated,
            comments: comments.length,
            body: 'Silt fills the north basin.',
          ),
          comments: comments,
        );

        final toveOnFive = comment(
          5,
          501,
          author: 'tove',
          at: december(2),
          body: 'The dredger is booked.',
        );

        /// Puts #6 as the Given has it, with [comments], [state] and its
        /// last update at [updated] (mechanics only).
        void putSix({
          List<Map<String, Object?>> comments = const [],
          String state = 'open',
          required DateTime updated,
        }) => harbor.putRepoIssue(
          issue(
            6,
            title: 'Paint the hull',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: december(3),
            updated: updated,
            comments: comments.length,
            labels: ['drydock'],
            body: 'Red below the waterline.',
            state: state,
          ),
          comments: comments,
        );

        /// Puts #7 as the Given has it, labelled [labels], last updated at
        /// [updated] (mechanics only).
        void putSeven({
          List<String> labels = const [],
          required DateTime updated,
        }) => harbor.putRepoIssue(
          issue(
            7,
            title: 'Fix the crane',
            author: 'sam',
            association: 'OWNER',
            at: december(4),
            updated: updated,
            comments: 1,
            labels: labels,
          ),
          comments: [
            comment(
              7,
              701,
              author: 'mira',
              at: december(5),
              body: 'The cable frays.',
            ),
          ],
        );

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          putFive(comments: [toveOnFive], updated: december(2));
          putSix(updated: december(3));
          putSeven(updated: december(5));
          harbor.putRepoIssue(
            issue(
              8,
              title: 'Chart the reef',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: december(6),
              assignees: ['sam'],
            ),
          );
        });

        group('when a device first watches them,', () {
          late List<IssuesEvent> events;
          late Map<int, IssueRow> rows;

          setUp(() async {
            events = await harbor.watchIssues();
            rows = issueRowsHeld(events);
          });

          test(
            'then each row reads its title, its group, whether it\'s yours, who spoke last, and when it last moved.',
            () {
              expect(
                [
                  for (final number in [5, 6, 7, 8])
                    (
                      number,
                      rows[number]!.title,
                      rows[number]!.group,
                      rows[number]!.yours,
                      rows[number]!.lastWord?.login,
                      rows[number]!.at,
                    ),
                ],
                [
                  (
                    5,
                    'Dredge the channel',
                    IssueGroup.collaborators,
                    false,
                    'tove',
                    december(2),
                  ),
                  (
                    6,
                    'Paint the hull',
                    IssueGroup.community,
                    false,
                    null,
                    december(3),
                  ),
                  (
                    7,
                    'Fix the crane',
                    IssueGroup.collaborators,
                    true,
                    'mira',
                    december(5),
                  ),
                  (
                    8,
                    'Chart the reef',
                    IssueGroup.community,
                    true,
                    null,
                    december(6),
                  ),
                ],
              );
            },
          );

          test('then the list is the latest first: #8, #7, #6, #5.', () {
            expect(latestFirst(rows), [8, 7, 6, 5]);
          });

          test(
            'then no tab has anything new: a first look marks all seen.',
            () {
              final looks = looksHeld(events);

              expect(
                [
                  newIn(rows, looks, IssueTab.yours),
                  newIn(rows, looks, IssueTab.collaborators),
                  newIn(rows, looks, IssueTab.community),
                ],
                [<int>[], <int>[], <int>[]],
              );
            },
          );

          test('then its reach says GitHub was reached.', () {
            expect(reachHeld(events).reached, isTrue);
          });
        });

        group(
          'when tove comments on #5 on December 20, '
          'and you comment on #6 on December 21, '
          'and someone labels #7 crane on December 22, '
          'and GitHub is read again,',
          () {
            late List<IssuesEvent> events;
            late Map<int, IssueRow> rows;

            setUp(() async {
              events = await harbor.watchIssues();
              putFive(
                comments: [
                  toveOnFive,
                  comment(
                    5,
                    502,
                    author: 'tove',
                    at: december(20),
                    body: 'Booked for Monday.',
                  ),
                ],
                updated: december(20),
              );
              putSix(
                comments: [
                  comment(
                    6,
                    601,
                    author: 'sam',
                    at: december(21),
                    body: 'Two coats.',
                  ),
                ],
                updated: december(21),
              );
              putSeven(labels: ['crane'], updated: december(22));
              await harbor.readIssuesAgain(events);
              rows = issueRowsHeld(events);
            });

            test(
              'then #5 tops the list, and #6 and #7 keep their places: #5, #8, #7, #6.',
              () {
                expect(latestFirst(rows), [5, 8, 7, 6]);
              },
            );

            test(
              'then #5 alone is new, in Collaborators, as its tab\'s look stays where it was.',
              () {
                final looks = looksHeld(events);

                expect(
                  [
                    newIn(rows, looks, IssueTab.yours),
                    newIn(rows, looks, IssueTab.collaborators),
                    newIn(rows, looks, IssueTab.community),
                  ],
                  [
                    <int>[],
                    [5],
                    <int>[],
                  ],
                );
              },
            );

            test('then #6\'s last word is yours, on December 21.', () {
              final word = rows[6]!.lastWord!;

              expect(
                (word.login, word.byYou, word.at),
                ('sam', true, december(21)),
              );
            });

            test('then #7 reads its label crane.', () {
              expect(rows[7]!.labels, ['crane']);
            });
          },
        );

        group(
          'when tove comments on #5 on December 20, '
          'and GitHub is read again, '
          'and you leave Collaborators on one device, shown up to her comment,',
          () {
            late List<IssuesEvent> other;
            late List<IssuesEvent> later;

            setUp(() async {
              final events = await harbor.watchIssues();
              other = await harbor.watchIssues();
              putFive(
                comments: [
                  toveOnFive,
                  comment(
                    5,
                    502,
                    author: 'tove',
                    at: december(20),
                    body: 'Booked for Monday.',
                  ),
                ],
                updated: december(20),
              );
              await harbor.readIssuesAgain(events);
              await harbor.world.reviews.lookedAtIssues(
                harbor.projectId,
                IssueTab.collaborators,
                december(20),
              );
              await until(
                () => other.any((e) => e.kind == IssuesEventKind.looked),
                what: 'the other device told the look',
              );
              later = await harbor.watchIssues();
            });

            test(
              'then another device watching is told the look, and #5 is no longer new there.',
              () {
                expect(
                  [
                    looksHeld(other).collaborators,
                    newIn(
                      issueRowsHeld(other),
                      looksHeld(other),
                      IssueTab.collaborators,
                    ),
                  ],
                  [december(20), <int>[]],
                );
              },
            );

            test(
              'then a device that opens the list after reads that look.',
              () {
                expect(looksHeld(later).collaborators, december(20));
              },
            );
          },
        );

        group(
          'when you leave Collaborators shown up to December 1, before its look,',
          () {
            late List<IssuesEvent> later;

            setUp(() async {
              await harbor.watchIssues();
              await harbor.world.reviews.lookedAtIssues(
                harbor.projectId,
                IssueTab.collaborators,
                december(1),
              );
              later = await harbor.watchIssues();
            });

            test('then its look stays on December 6, never moving back.', () {
              expect(looksHeld(later).collaborators, december(6));
            });
          },
        );

        group(
          'when #6 is closed on GitHub on December 20, and GitHub is read again,',
          () {
            late List<IssuesEvent> events;

            setUp(() async {
              events = await harbor.watchIssues();
              putSix(state: 'closed', updated: december(20));
              await harbor.readIssuesAgain(events);
            });

            test('then #6 leaves the list.', () {
              expect(issueRowsHeld(events).keys.toList()..sort(), [5, 7, 8]);
            });
          },
        );

        group(
          'when #6 is closed on December 20 and GitHub read, '
          'and it is reopened on December 21 with mira\'s comment "Blue, rather.", '
          'and GitHub is read again,',
          () {
            late List<IssuesEvent> events;

            setUp(() async {
              events = await harbor.watchIssues();
              putSix(state: 'closed', updated: december(20));
              await harbor.readIssuesAgain(events);
              putSix(
                comments: [
                  comment(
                    6,
                    602,
                    author: 'mira',
                    at: december(21),
                    body: 'Blue, rather.',
                  ),
                ],
                updated: december(21),
              );
              await harbor.readIssuesAgain(events);
            });

            test('then #6 is back, its last word mira\'s on December 21.', () {
              final word = issueRowsHeld(events)[6]!.lastWord!;

              expect((word.login, word.at), ('mira', december(21)));
            });

            test('then its comments were read whole, once.', () {
              expect(
                harbor.github.callsTo('${HarborPulls.api}/issues/6/comments'),
                1,
              );
            });
          },
        );

        group(
          'when tove comments on #5 on December 20, '
          'and #9 "Light the buoy" opens by tove on December 20 with mira\'s comment, '
          'and GitHub is read again,',
          () {
            late List<IssuesEvent> events;

            setUp(() async {
              events = await harbor.watchIssues();
              putFive(
                comments: [
                  toveOnFive,
                  comment(
                    5,
                    502,
                    author: 'tove',
                    at: december(20),
                    body: 'Booked for Monday.',
                  ),
                ],
                updated: december(20),
              );
              harbor.putRepoIssue(
                issue(
                  9,
                  title: 'Light the buoy',
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  at: december(20),
                  comments: 1,
                ),
                comments: [
                  comment(
                    9,
                    901,
                    author: 'mira',
                    at: december(20),
                    body: 'Solar, please.',
                  ),
                ],
              );
              await harbor.readIssuesAgain(events);
            });

            test(
              'then only #9\'s comments were read one by one, once: #5\'s came with the repository\'s new comments.',
              () {
                expect(
                  [
                    for (final number in [5, 6, 7, 8, 9])
                      harbor.github.callsTo(
                        '${HarborPulls.api}/issues/$number/comments',
                      ),
                  ],
                  [0, 0, 0, 0, 1],
                );
              },
            );

            test(
              'then #5\'s last word is tove\'s on December 20, and #9\'s mira\'s.',
              () {
                final rows = issueRowsHeld(events);

                expect(
                  [
                    (rows[5]!.lastWord!.login, rows[5]!.lastWord!.at),
                    (rows[9]!.lastWord!.login, rows[9]!.lastWord!.at),
                  ],
                  [('tove', december(20)), ('mira', december(20))],
                );
              },
            );
          },
        );

        group(
          'when the list was read, GitHub goes out of reach, and the server restarts, on a GitHub client that knows no login yet,',
          () {
            late List<IssuesEvent> before;
            late List<IssuesEvent> after;
            late List<IssueFound> found;
            late List<IssueFound> foundInYours;

            setUp(() async {
              before = await harbor.watchIssues();
              harbor.github
                ..remaining = 0
                ..points = 0;
              await harbor.restart();
              after = await harbor.watchIssues();
              found = await harbor.world.reviews.findIssues(
                harbor.projectId,
                IssueTab.collaborators,
                'dredger',
              );
              foundInYours = await harbor.world.reviews.findIssues(
                harbor.projectId,
                IssueTab.yours,
                'reef',
              );
            });

            test('then the list still holds #5, #6, #7 and #8.', () {
              expect(issueRowsHeld(after).keys.toList()..sort(), [5, 6, 7, 8]);
            });

            test(
              'then its reach says GitHub wasn\'t reached, and when the copy last matched it.',
              () {
                final reach = reachHeld(after);

                expect(
                  (reach.reached, reach.readAt),
                  (false, reachHeld(before).readAt),
                );
              },
            );

            test('then Find for "dredger" answers #5, in tove\'s comment.', () {
              expect(
                [
                  for (final each in found)
                    (each.number, each.where, each.comment),
                ],
                [(5, IssueFoundIn.comment, 501)],
              );
            });

            test(
              'then Yours holds #7, opened by you, and #8, assigned to you, as the copy keeps your login.',
              () {
                expect(
                  [
                    for (final row in issueRowsHeld(after).values)
                      if (row.yours) row.number,
                  ]..sort(),
                  [7, 8],
                );
              },
            );

            test('then Find in Yours for "reef" answers #8, in its title.', () {
              expect(
                [for (final each in foundInYours) (each.number, each.where)],
                [(8, IssueFoundIn.title)],
              );
            });
          },
        );

        group(
          'when a device watches them, GitHub goes out of reach and is read again, and a second device opens them,',
          () {
            late List<IssuesEvent> first;
            late IssuesEvent snapshot;

            setUp(() async {
              first = await harbor.watchIssues();
              harbor.github.remaining = 0;
              await harbor.readIssuesAgain(first);
              final second = await harbor.watchIssuesShown();
              snapshot = second.firstWhere(
                (event) => event.kind == IssuesEventKind.snapshot,
              );
            });

            test(
              'then the second\'s snapshot says GitHub is out of reach, and when the copy last matched it.',
              () {
                final read = first.firstWhere(
                  (event) => event.kind == IssuesEventKind.reach,
                );

                expect(
                  (snapshot.reached, snapshot.readAt),
                  (false, read.readAt!),
                );
              },
            );
          },
        );

        group(
          'when a device watches them, and a second opens them, GitHub holding its answers to the read that opening starts,',
          () {
            late List<IssuesEvent> third;
            late List<IssueFound> found;
            late bool readEnded;

            setUp(() async {
              await harbor.watchIssues();
              final held = Completer<void>();
              addTearDown(() {
                if (!held.isCompleted) held.complete();
              });
              harbor.github.holdsAnswers = held.future;
              final asked = harbor.github.requests.length;
              final second = await harbor.watchIssuesShown();
              await until(
                () => harbor.github.requests.length > asked,
                what: 'the read GitHub holds',
              );
              third = await harbor.watchIssuesShown();
              found = await harbor.world.reviews.findIssues(
                harbor.projectId,
                IssueTab.collaborators,
                'dredger',
              );
              readEnded = second.any(
                (event) => event.kind == IssuesEventKind.reach,
              );
            });

            test(
              'then a third device opening them is shown #5, #6, #7 and #8 from the copy, while that read waits.',
              () {
                expect(
                  [readEnded, issueRowsHeld(third).keys.toList()..sort()],
                  [
                    false,
                    [5, 6, 7, 8],
                  ],
                );
              },
            );

            test(
              'then Find for "dredger" answers #5 from the copy, while that read waits.',
              () {
                expect(
                  [
                    readEnded,
                    [for (final each in found) each.number],
                  ],
                  [
                    false,
                    [5],
                  ],
                );
              },
            );
          },
        );

        group(
          'when a device first watches them while GitHub is out of reach, and a device opens them once it\'s back,',
          () {
            late List<IssuesEvent> events;

            setUp(() async {
              harbor.github
                ..remaining = 0
                ..points = 0;
              events = await harbor.watchIssues();
              harbor.github
                ..remaining = 5000
                ..points = 5000;
              await harbor.readIssuesAgain(events);
            });

            test(
              'then the first device is told each tab\'s look, December 6, the latest somebody else wrote.',
              () {
                final looks = looksHeld(events);

                expect(
                  (looks.yours, looks.collaborators, looks.community),
                  (december(6), december(6), december(6)),
                );
              },
            );
          },
        );

        group(
          'when you start #5 on a new coordinator, asking "Work on #5.",',
          () {
            late List<IssuesEvent> events;
            late AgentView started;

            setUp(() async {
              events = await harbor.watchIssues();
              started = await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                5,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Work on #5.',
                ),
              );
              // Its first word, which the issue waits for (S899).
              await harbor.world.chats.report(started.id, 'idle');
              await until(
                () => harbor.world.typedInto(started.id).isNotEmpty,
                what: 'the issue typed into the new coordinator',
              );
            });

            test(
              'then a chat named "Dredge the channel" stands in harbor\'s folder.',
              () {
                final chat = harbor.world.chats.agents.chat(started.chatId)!;

                expect(
                  (chat.name, chat.cwd),
                  (
                    'Dredge the channel',
                    harbor.checkout,
                  ),
                );
              },
            );

            test(
              'then its agent\'s first message is the ask, #5 with its title and address, that its pull request closes it, and its post.',
              () {
                expect(
                  harbor.world.typedInto(started.id).first,
                  askTyped('Work on #5.', [
                    '#5 · Dredge the channel\n'
                        'https://github.com/$repository/issues/5\n'
                        'Its pull request says Closes #5.',
                    'Silt fills the north basin.',
                  ]),
                );
              },
            );

            test('then #5\'s row shows the new chat.', () {
              expect(issueRowsHeld(events)[5]!.chatId, started.chatId);
            });

            test('then the new chat\'s row names #5.', () {
              expect(
                harbor.world.chats.list.rowOf(started.chatId)!.issues,
                [5],
              );
            });
          },
        );

        group(
          'when #8 is titled "Chart the `reef` first" on GitHub, and you start it on a new coordinator,',
          () {
            late AgentView started;

            setUp(() async {
              harbor.putRepoIssue(
                issue(
                  8,
                  title: 'Chart the `reef` first',
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  at: december(6),
                  assignees: ['sam'],
                ),
              );
              await harbor.watchIssues();
              started = await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                8,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Work on #8.',
                ),
              );
            });

            test(
              'then its chat is named "Chart the reef first", without the backticks.',
              () {
                expect(
                  harbor.world.chats.agents.chat(started.chatId)!.name,
                  'Chart the reef first',
                );
              },
            );
          },
        );

        group(
          'when the list was read, tove edits her comment on #5 to "The dredger is late." on December 20, and GitHub is read again,',
          () {
            late List<IssueFound> late;
            late List<IssueFound> booked;

            setUp(() async {
              final events = await harbor.watchIssues();
              putFive(
                comments: [
                  comment(
                    5,
                    501,
                    author: 'tove',
                    at: december(2),
                    updated: december(20),
                    body: 'The dredger is late.',
                  ),
                ],
                updated: december(2),
              );
              await harbor.readIssuesAgain(events);
              late = await harbor.world.reviews.findIssues(
                harbor.projectId,
                IssueTab.collaborators,
                'late',
              );
              booked = await harbor.world.reviews.findIssues(
                harbor.projectId,
                IssueTab.collaborators,
                'booked',
              );
            });

            test('then Find for "late" answers #5, in tove\'s comment.', () {
              expect(
                [for (final each in late) (each.number, each.comment)],
                [(5, 501)],
              );
            });

            test('then Find for "booked" answers none.', () {
              expect(booked, isEmpty);
            });
          },
        );

        group(
          'when the list was read, tove\'s comment on #5 is deleted on GitHub on December 20, and GitHub is read again,',
          () {
            late List<IssueFound> found;

            setUp(() async {
              final events = await harbor.watchIssues();
              putFive(comments: [], updated: december(20));
              await harbor.readIssuesAgain(events);
              found = await harbor.world.reviews.findIssues(
                harbor.projectId,
                IssueTab.collaborators,
                'dredger',
              );
            });

            test('then Find for "dredger" answers none.', () {
              expect(found, isEmpty);
            });
          },
        );

        group(
          'and quay, a second project on harbor\'s repository, '
          'when a device watches harbor\'s issues, you leave its Collaborators tab shown up to December 10, and a device opens quay\'s,',
          () {
            late List<IssuesEvent> quay;

            setUp(() async {
              final quayId = await harbor.projectOnRepository('quay');
              await harbor.watchIssues();
              await harbor.world.reviews.lookedAtIssues(
                harbor.projectId,
                IssueTab.collaborators,
                december(10),
              );
              quay = await harbor.watchIssuesShown(project: quayId);
            });

            test('then quay\'s list holds #5, #6, #7 and #8.', () {
              expect(issueRowsHeld(quay).keys.toList()..sort(), [5, 6, 7, 8]);
            });

            test(
              'then quay\'s Collaborators look is December 10, as you left harbor\'s.',
              () {
                expect(looksHeld(quay).collaborators, december(10));
              },
            );

            test(
              'then GitHub was asked for the issues whole once, harbor\'s copy being quay\'s.',
              () {
                expect(wholeReads(harbor), 1);
              },
            );
          },
        );

        group(
          'when you start #5 on a new coordinator, give #6 to it too, undo #5, and then undo #8, which no chat has,',
          () {
            late List<IssuesEvent> events;
            late AgentView started;

            setUp(() async {
              events = await harbor.watchIssues();
              started = await harbor.world.reviews.startIssueCoordinator(
                harbor.projectId,
                5,
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '',
                  task: 'Work on #5.',
                ),
              );
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                started.chatId,
                'Work on #6.',
              );
              await harbor.world.reviews.takeIssueBack(harbor.projectId, 5);
              await harbor.world.reviews.takeIssueBack(harbor.projectId, 8);
              await until(
                () => issueRowsHeld(events)[6]!.chatId == null,
                what: '#6\'s row told with no chat',
              );
            });

            test('then its chat is deleted.', () async {
              final row = await Chat.db.findById(
                sessionBuilder.build(),
                started.chatId,
              );

              expect(row!.deletedAt, isNotNull);
            });

            test('then neither #5 nor #6 shows a chat.', () {
              final rows = issueRowsHeld(events);

              expect((rows[5]!.chatId, rows[6]!.chatId), (null, null));
            });
          },
        );

        group(
          'and harbor\'s coordinator, and a second chat in harbor, '
          'when you give #6 to the coordinator, then to the second chat,',
          () {
            late Teammate coordinator;
            AgentException? refusal;

            setUp(() async {
              refusal = null;
              coordinator = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              final second = await harbor.world.coordinatorBeside(coordinator);
              await harbor.watchIssues();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                coordinator.chatId,
                'Work on #6.',
              );
              try {
                await harbor.world.reviews.giveIssueTo(
                  harbor.projectId,
                  6,
                  second.chatId,
                  'Work on #6.',
                );
              } on AgentException catch (error) {
                refusal = error;
              }
            });

            test(
              'then the second is refused as invalid, saying the coordinator\'s chat has it.',
              () {
                expect(
                  (refusal?.kind, refusal?.message),
                  (
                    AgentErrorKind.invalid,
                    '#6 was started in chat ${coordinator.chatId}: Undo it '
                        'there first',
                  ),
                );
              },
            );
          },
        );

        group('when you start #5 on a new coordinator and undo it,', () {
          late List<IssuesEvent> events;
          late AgentView started;

          setUp(() async {
            events = await harbor.watchIssues();
            started = await harbor.world.reviews.startIssueCoordinator(
              harbor.projectId,
              5,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: '',
                task: 'Work on #5.',
              ),
            );
            final told = events.length;
            await harbor.world.reviews.takeIssueBack(harbor.projectId, 5);
            await until(
              () => events.skip(told).any((e) => e.row?.number == 5),
              what: '#5\'s row told again',
            );
          });

          test('then its chat is deleted.', () async {
            final row = await Chat.db.findById(
              sessionBuilder.build(),
              started.chatId,
            );

            expect(row!.deletedAt, isNotNull);
          });

          test('then #5\'s row shows no chat.', () {
            expect(issueRowsHeld(events)[5]!.chatId, isNull);
          });
        });

        group(
          'and harbor\'s coordinator, '
          'when you give #6 to it, asking "Work on #6.",',
          () {
            late List<IssuesEvent> events;
            late Teammate coordinator;

            setUp(() async {
              coordinator = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              events = await harbor.watchIssues();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                coordinator.chatId,
                'Work on #6.',
              );
              await until(
                () => harbor.world
                    .typedInto(coordinator.agent.id)
                    .any((text) => text.contains('/issues/6')),
                what: 'the issue typed into the coordinator',
              );
            });

            test(
              'then its agent gets one message: the ask, #6 with its title and address, that its pull request closes it, and its post.',
              () {
                expect(
                  [
                    for (final text in harbor.world.typedInto(
                      coordinator.agent.id,
                    ))
                      if (text.contains('/issues/6')) text,
                  ],
                  [
                    askTyped('Work on #6.', [
                      '#6 · Paint the hull\n'
                          'https://github.com/$repository/issues/6\n'
                          'Its pull request says Closes #6.',
                      'Red below the waterline.',
                    ]),
                  ],
                );
              },
            );

            test('then #6\'s row shows the coordinator.', () {
              expect(issueRowsHeld(events)[6]!.chatId, coordinator.chatId);
            });

            test('then the coordinator\'s row names #6.', () {
              expect(
                harbor.world.chats.list.rowOf(coordinator.chatId)!.issues,
                [6],
              );
            });
          },
        );

        group(
          'and harbor\'s coordinator, '
          'when you give #6 to it with the words the box came with,',
          () {
            const asItCame =
                'Work on #6: read it and its comments, then show me your plan '
                'before implementing.';
            late Teammate coordinator;

            setUp(() async {
              coordinator = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              await harbor.watchIssues();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                coordinator.chatId,
                asItCame,
              );
            });

            test(
              'then its agent gets one message, none of it yours: the ask, #6 with its title and address, that its pull request closes it, and its post (S900).',
              () async {
                expect(
                  await harbor.world.nextWatch(coordinator),
                  [
                    asItCame,
                    '#6 · Paint the hull\n'
                        'https://github.com/$repository/issues/6\n'
                        'Its pull request says Closes #6.',
                    'Red below the waterline.',
                  ].join(typedBlank),
                );
              },
            );

            test('then its chat\'s row says the issue.', () {
              expect(
                harbor.world.chats.list.rowOf(coordinator.chatId)!.line?.text,
                'Issue #6 · Paint the hull',
              );
            });
          },
        );

        group(
          'and harbor\'s coordinator, '
          'when an app from before A806 gives #6 to it with the words its box came with,',
          () {
            const asItCame =
                'Work on #6: read it and its comments, then show me your plan '
                'before you change anything.';
            late Teammate coordinator;

            setUp(() async {
              coordinator = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              await harbor.watchIssues();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                coordinator.chatId,
                asItCame,
              );
            });

            test(
              'then its agent gets one message, none of it yours: the ask, #6 with its title and address, that its pull request closes it, and its post (S900; A806).',
              () async {
                expect(
                  await harbor.world.nextWatch(coordinator),
                  [
                    asItCame,
                    '#6 · Paint the hull\n'
                        'https://github.com/$repository/issues/6\n'
                        'Its pull request says Closes #6.',
                    'Red below the waterline.',
                  ].join(typedBlank),
                );
              },
            );
          },
        );

        group(
          'and harbor\'s coordinator, '
          'when you give #6 to it and undo it,',
          () {
            late List<IssuesEvent> events;
            late Teammate coordinator;

            setUp(() async {
              coordinator = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              events = await harbor.watchIssues();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                coordinator.chatId,
                'Work on #6.',
              );
              final told = events.length;
              await harbor.world.reviews.takeIssueBack(harbor.projectId, 6);
              await until(
                () => events.skip(told).any((e) => e.row?.number == 6),
                what: '#6\'s row told again',
              );
            });

            test('then #6\'s row shows no chat.', () {
              expect(issueRowsHeld(events)[6]!.chatId, isNull);
            });

            test('then the coordinator stays, its row naming no issue.', () {
              final row = harbor.world.chats.list.rowOf(coordinator.chatId);

              expect(
                (
                  harbor.world.chats.agents.chat(coordinator.chatId)!.deletedAt,
                  row!.issues,
                ),
                (null, null),
              );
            });
          },
        );

        group(
          'and harbor\'s coordinator, '
          'when you give #6 to it and delete the coordinator,',
          () {
            late List<IssuesEvent> events;

            setUp(() async {
              final coordinator = await harbor.world.coordinatorInRepository(
                harbor.checkout,
              );
              events = await harbor.watchIssues();
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                6,
                coordinator.chatId,
                'Work on #6.',
              );
              final told = events.length;
              await harbor.world.decisions.deleteChat!(coordinator.chatId);
              await until(
                () => events.skip(told).any((e) => e.row?.number == 6),
                what: '#6\'s row told again',
              );
            });

            test('then #6\'s row shows no chat.', () {
              expect(issueRowsHeld(events)[6]!.chatId, isNull);
            });
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel" on GitHub, opened by mira, a MEMBER, its post "Silt fills the north basin.", where tove commented "The dredger is booked.", '
      'and #6 "Paint the hull", opened by tove, a CONTRIBUTOR, labelled drydock, '
      'and #8 "Chart the reef", opened by tove and assigned to you, '
      'and all three read into the copy,',
      () {
        late HarborPulls harbor;

        setUpAll(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor
            ..putRepoIssue(
              issue(
                5,
                title: 'Dredge the channel',
                author: 'mira',
                association: 'MEMBER',
                at: december(1),
                updated: december(2),
                comments: 1,
                body: 'Silt fills the north basin.',
              ),
              comments: [
                comment(
                  5,
                  501,
                  author: 'tove',
                  at: december(2),
                  body: 'The dredger is booked.',
                ),
              ],
            )
            ..putRepoIssue(
              issue(
                6,
                title: 'Paint the hull',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: december(3),
                labels: ['drydock'],
              ),
            )
            ..putRepoIssue(
              issue(
                8,
                title: 'Chart the reef',
                author: 'tove',
                association: 'CONTRIBUTOR',
                at: december(6),
                assignees: ['sam'],
              ),
            );
          await harbor.watchIssues();
        });

        /// Find's answer to [words] in [tab], each match as its number,
        /// where it matched and its comment (mechanics only).
        Future<List<(int, IssueFoundIn, int?)>> find(
          IssueTab tab,
          String words,
        ) async => [
          for (final each in await harbor.world.reviews.findIssues(
            harbor.projectId,
            tab,
            words,
          ))
            (each.number, each.where, each.comment),
        ];

        test(
          'when you find "#5" in Collaborators, then it answers #5, by its number.',
          () async {
            expect(await find(IssueTab.collaborators, '#5'), [
              (5, IssueFoundIn.number, null),
            ]);
          },
        );

        test(
          'when you find "channel" in Collaborators, then it answers #5, by its title.',
          () async {
            expect(await find(IssueTab.collaborators, 'channel'), [
              (5, IssueFoundIn.title, null),
            ]);
          },
        );

        test(
          'when you find "MIRA" in Collaborators, then it answers #5, by its author, whatever the case.',
          () async {
            expect(await find(IssueTab.collaborators, 'MIRA'), [
              (5, IssueFoundIn.author, null),
            ]);
          },
        );

        test(
          'when you find "drydock" in Community, then it answers #6, by its label.',
          () async {
            expect(await find(IssueTab.community, 'drydock'), [
              (6, IssueFoundIn.label, null),
            ]);
          },
        );

        test(
          'when you find "silt" in Collaborators, then it answers #5, by its post.',
          () async {
            expect(await find(IssueTab.collaborators, 'silt'), [
              (5, IssueFoundIn.post, null),
            ]);
          },
        );

        test(
          'when you find "dredger" in Collaborators, then it answers #5, in tove\'s comment.',
          () async {
            expect(await find(IssueTab.collaborators, 'dredger'), [
              (5, IssueFoundIn.comment, 501),
            ]);
          },
        );

        test(
          'when you find "drydock" in Collaborators, then it answers nothing, as #6 stands in Community.',
          () async {
            expect(await find(IssueTab.collaborators, 'drydock'), isEmpty);
          },
        );

        test(
          'when you find "tove" in Community, then it answers #8 and #6, the latest first.',
          () async {
            expect(await find(IssueTab.community, 'tove'), [
              (8, IssueFoundIn.author, null),
              (6, IssueFoundIn.author, null),
            ]);
          },
        );

        test(
          'when you find "reef" in Yours, then it answers #8, assigned to you.',
          () async {
            expect(await find(IssueTab.yours, 'reef'), [
              (8, IssueFoundIn.title, null),
            ]);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issues #5 "The CLI forgets `--berth` on restart" and #6 "Paint the hull", both by mira, a MEMBER, '
      'and both read into the copy,',
      () {
        late HarborPulls harbor;

        setUpAll(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor
            ..putRepoIssue(
              issue(
                5,
                title: 'The CLI forgets `--berth` on restart',
                author: 'mira',
                association: 'MEMBER',
                at: december(1),
              ),
            )
            ..putRepoIssue(
              issue(
                6,
                title: 'Paint the hull',
                author: 'mira',
                association: 'MEMBER',
                at: december(3),
              ),
            );
          await harbor.watchIssues();
        });

        /// Find's answer to [words] in Collaborators, each match as its
        /// number and where it matched (mechanics only).
        Future<List<(int, IssueFoundIn)>> find(String words) async => [
          for (final each in await harbor.world.reviews.findIssues(
            harbor.projectId,
            IssueTab.collaborators,
            words,
          ))
            (each.number, each.where),
        ];

        test(
          'when you find "forgets --berth on", words across its code, then it answers #5, by its title.',
          () async {
            expect(await find('forgets --berth on'), [(5, IssueFoundIn.title)]);
          },
        );

        test(
          'when you find "--ber", words inside its code, then it answers #5, by its title.',
          () async {
            expect(await find('--ber'), [(5, IssueFoundIn.title)]);
          },
        );

        test(
          'when you find "forgets `--berth", its backtick typed, then it answers #5, by its title.',
          () async {
            expect(await find('forgets `--berth'), [(5, IssueFoundIn.title)]);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel" by mira, a MEMBER, '
      'and its open PR #11 by tove whose description reads "Closes #5.",',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          final five = issue(
            5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
          );
          harbor
            ..putRepoIssue(five)
            ..putIssue(five, modified: december(1));
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              at: december(2),
            ),
          ], updated: december(2));
        });

        test(
          'when the view watches the PRs, and after them the issues, then #5\'s row names PR #11.',
          () async {
            await harbor.watch();
            final events = await harbor.watchIssues();

            expect(issueRowsHeld(events)[5]!.pulls, [11]);
          },
        );

        test(
          'when the view watches the issues, #5\'s row naming PR #11, and the PRs are read again with nothing moved, '
          'then no row is told again.',
          () async {
            final events = await harbor.watchIssues();
            await until(
              () => issueRowsHeld(events)[5]!.pulls.isNotEmpty,
              what: '#5\'s row naming its PR',
            );
            final told = events.length;
            await harbor.watch();

            expect(
              [
                for (final event in events.skip(told))
                  if (event.kind == IssuesEventKind.changed) event.row!.number,
              ],
              isEmpty,
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel" by mira, a MEMBER, and its open PR #9 by tove whose description reads "Closes #5.", '
      'and a device that watched harbor\'s issues until #5\'s row named PR #9, and left,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          final five = issue(
            5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
          );
          harbor
            ..putRepoIssue(five)
            ..putIssue(five, modified: december(1));
          await harbor.put([
            HarborPull(
              9,
              title: 'Survey it',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              at: december(1),
            ),
          ], updated: december(1));
          await harbor.issuesReadOnce(number: 5, pull: 9);
        });

        test(
          'when tove opens PR #11, "Closes #5.", on GitHub, and a device opens the issues again, '
          'then #5\'s row names PRs #9 and #11, with no view of the PRs opened.',
          () async {
            await harbor.put([
              HarborPull(
                11,
                title: 'Dredge it',
                author: 'tove',
                association: 'CONTRIBUTOR',
                body: 'Closes #5.',
                at: december(2),
              ),
            ], updated: december(2));
            final events = await harbor.watchIssues();
            await until(
              () => issueRowsHeld(events)[5]!.pulls.contains(11),
              what: '#5\'s row naming PR #11',
            );

            expect(issueRowsHeld(events)[5]!.pulls, unorderedEquals([9, 11]));
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 by mira, its open PRs #9, which closes #5, and #11, a device on its Issues view, and GitHub holding its answers on #11 while the PRs are first read,',
      () {
        late HarborPulls harbor;
        late List<IssuesEvent> first;
        late Completer<void> held;
        late List<PullRequestEvent> pulls;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          final five = issue(
            5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
          );
          harbor
            ..putRepoIssue(five)
            ..putIssue(five, modified: december(1));
          await harbor.put([
            HarborPull(
              9,
              title: 'Survey the channel',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              at: december(2),
            ),
            HarborPull(
              11,
              title: 'Paint the pier',
              author: 'tove',
              association: 'CONTRIBUTOR',
              at: december(2),
            ),
          ], updated: december(2));
          held = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          harbor.github
            ..holdsAnswers = held.future
            ..holdsOnly = (path) =>
                path.contains('/pulls/11/') || path.contains('/issues/11/');
          first = await harbor.watchIssues();
          pulls = [];
          final watching = harbor.world.reviews
              .pullRequests(harbor.projectId)
              .listen(pulls.add);
          addTearDown(watching.cancel);
        });

        group(
          'when a second device opens it once #9 was read, and GitHub then answers on #11,',
          () {
            late List<IssuesEvent> second;

            setUp(() async {
              await until(
                () => rowsHeld(pulls).containsKey(9),
                what: 'PR #9 read',
              );
              second = await harbor.watchIssuesShown();
              held.complete();
              await until(
                () => rowsHeld(pulls).containsKey(11),
                what: 'PR #11 read',
              );
              await until(
                () => issueRowsHeld(first)[5]!.pulls.isNotEmpty,
                what: 'the PR that closes #5 told to the first device',
              );
            });

            test('then #5 names #9 on both devices.', () {
              expect(
                [
                  issueRowsHeld(first)[5]!.pulls,
                  issueRowsHeld(second.take(1))[5]!.pulls,
                ],
                [
                  [9],
                  [9],
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given harbor with 101 open issues on GitHub, #1 to #101, by mira,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          for (var number = 1; number <= 101; number++) {
            harbor.putRepoIssue(
              issue(
                number,
                title: 'Buoy $number',
                author: 'mira',
                association: 'MEMBER',
                at: december(1).add(Duration(minutes: number)),
              ),
            );
          }
        });

        test(
          'when a device first watches them, then its list holds all 101, those of GraphQL\'s second page too.',
          () async {
            final events = await harbor.watchIssues();

            expect(issueRowsHeld(events).length, 101);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel" by mira, a MEMBER, with 101 comments by tove, the last "Comment 101.",',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder);
          harbor.putRepoIssue(
            issue(
              5,
              title: 'Dredge the channel',
              author: 'mira',
              association: 'MEMBER',
              at: december(1),
              comments: 101,
            ),
            comments: [
              for (var each = 1; each <= 101; each++)
                comment(
                  5,
                  5000 + each,
                  author: 'tove',
                  at: december(2).add(Duration(minutes: each)),
                  body: 'Comment $each.',
                ),
            ],
          );
        });

        test(
          'when a device first watches them, then Find for "comment 101" answers #5, in its 101st comment, past GraphQL\'s first 100.',
          () async {
            await harbor.watchIssues();
            final found = await harbor.world.reviews.findIssues(
              harbor.projectId,
              IssueTab.collaborators,
              'comment 101',
            );

            expect(
              [for (final each in found) (each.number, each.comment)],
              [(5, 5101)],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", given to its coordinator, an open issue #5 "Sand the deck" in another repository, sam/harbor, and a device that watches harbor\'s issues,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late List<IssuesEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          harbor
            ..putRepoIssue(
              issue(
                5,
                title: 'Dredge the channel',
                author: 'mira',
                association: 'MEMBER',
                at: december(1),
              ),
            )
            ..github.putRepoIssue(
              HarborPulls.other,
              issue(
                5,
                title: 'Sand the deck',
                author: 'mira',
                association: 'MEMBER',
                at: december(1),
              ),
            );
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          events = await harbor.watchIssues();
          await harbor.world.reviews.giveIssueTo(
            harbor.projectId,
            5,
            coordinator.chatId,
            'Work on #5.',
          );
        });

        group(
          'when harbor\'s folder names sam/harbor as its remote, and GitHub is read again,',
          () {
            setUp(() async {
              await harbor.remoteNames(HarborPulls.other);
              await harbor.readIssuesAgain(events);
              await until(
                () => issueRowsHeld(events)[5]?.title == 'Sand the deck',
                what: 'sam/harbor\'s #5 on the device',
              );
            });

            test(
              'then the device holds sam/harbor\'s #5 alone, "Sand the deck", in no chat.',
              () {
                expect(
                  [
                    for (final row in issueRowsHeld(events).values)
                      (row.number, row.title, row.chatId),
                  ],
                  [(5, 'Sand the deck', null)],
                );
              },
            );

            test('then the coordinator\'s row names no issue.', () {
              expect(
                harbor.world.chats.list.rowOf(coordinator.chatId)!.issues,
                isNull,
              );
            });
          },
        );

        group(
          'when harbor\'s folder names sam/harbor as its remote, you give its #5 to a second chat, and the folder names harbor-dev/harbor again,',
          () {
            late Teammate second;

            setUp(() async {
              second = await harbor.world.coordinatorBeside(coordinator);
              await harbor.remoteNames(HarborPulls.other);
              await harbor.readIssuesAgain(events);
              await until(
                () => issueRowsHeld(events)[5]?.title == 'Sand the deck',
                what: 'sam/harbor\'s #5 on the device',
              );
              await harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                5,
                second.chatId,
                'Work on #5.',
              );
              await harbor.remoteNames(repository);
              await harbor.readIssuesAgain(events);
              await until(
                () => issueRowsHeld(events)[5]?.title == 'Dredge the channel',
                what: 'harbor-dev/harbor\'s #5 on the device',
              );
            });

            test(
              'then the device holds harbor-dev/harbor\'s #5 again, "Dredge the channel", in the coordinator\'s chat.',
              () {
                expect(
                  [
                    for (final row in issueRowsHeld(events).values)
                      (row.number, row.title, row.chatId),
                  ],
                  [(5, 'Dredge the channel', coordinator.chatId)],
                );
              },
            );

            test(
              'then the coordinator\'s row names #5, and the second chat\'s none.',
              () {
                final list = harbor.world.chats.list;

                expect(
                  [
                    list.rowOf(coordinator.chatId)!.issues,
                    list.rowOf(second.chatId)!.issues,
                  ],
                  [
                    [5],
                    null,
                  ],
                );
              },
            );
          },
        );

        test(
          'when the server restarts, and no device opens its issues, then the coordinator\'s chat still has #5.',
          () async {
            await harbor.restart();
            List<int> issues() =>
                harbor.world.reviews.issuesOfChat(coordinator.chatId);
            await until(
              () => issues().isNotEmpty,
              what: 'the coordinator\'s issues',
            );

            expect(issues(), [5]);
          },
        );
      },
    );

    test(
      'Given harbor\'s open issue #5 "Dredge the channel", never read, and none of REST\'s hour left on GitHub for an hour yet, '
      'when a device watches its issues, '
      'then it\'s told #5, as GraphQL gives it.',
      () async {
        final harbor = await harborPulls(sessionBuilder);
        harbor.putRepoIssue(
          issue(
            5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
          ),
          comments: const [],
        );
        // An hour that has ended holds nothing: this one has an hour to go.
        harbor.github
          ..remaining = 0
          ..reset = DateTime.now().add(const Duration(hours: 1));

        final events = await harbor.watchIssues();

        expect(
          [
            for (final row in issueRowsHeld(events).values)
              (row.number, row.title),
          ],
          [(5, 'Dredge the channel')],
        );
      },
    );

    test(
      'Given harbor\'s open issue #5 "Dredge the channel", never read, and none of GraphQL\'s hour left at 12:00 until 12:30, a device watching harbor\'s issues since 12:00, '
      'when the hour starts again at 12:30, and nobody presses anything, '
      'then the device is told #5.',
      () async {
        var clock = DateTime.utc(2026, 12, 24, 12);
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 200),
          gitHubNow: () => clock,
        );
        harbor.putRepoIssue(
          issue(
            5,
            title: 'Dredge the channel',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
          ),
          comments: const [],
        );
        harbor.github
          ..points = 0
          ..pointsReset = DateTime.utc(2026, 12, 24, 12, 30);
        final events = await harbor.watchIssues();

        harbor.github
          ..points = 5000
          ..pointsReset = DateTime.utc(2026, 12, 24, 13, 30);
        clock = DateTime.utc(2026, 12, 24, 12, 30);
        await until(
          () => issueRowsHeld(events).isNotEmpty,
          what: 'harbor\'s issues read as the hour starts again',
        );

        expect(
          [
            for (final row in issueRowsHeld(events).values)
              (row.number, row.title),
          ],
          [(5, 'Dredge the channel')],
        );
      },
    );

    group('Given harbor with no open issue on GitHub,', () {
      late HarborPulls harbor;

      setUp(() async {
        harbor = await harborPulls(sessionBuilder);
        harbor.github.putRepository(repository);
      });

      test(
        'when a device watches its issues, then the list is empty, and GitHub was reached.',
        () async {
          final events = await harbor.watchIssues();

          expect(
            [issueRowsHeld(events), reachHeld(events).reached],
            [<int, IssueRow>{}, true],
          );
        },
      );
    });

    group('Given harbor, whose repository GitHub doesn\'t let you read,', () {
      late HarborPulls harbor;

      setUp(() async {
        harbor = await harborPulls(sessionBuilder);
      });

      test(
        'when a device watches its issues, then it\'s refused as the PRs\' view is: GitHub can\'t read them.',
        () async {
          final refused = await untilDone(
            harbor.world.reviews
                .openIssues(harbor.projectId)
                .first
                .then<Object>((event) => event, onError: (Object e) => e),
            'the watch refused',
          );

          expect(
            refused,
            isA<AgentException>()
                .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                .having(
                  (error) => error.message,
                  'message',
                  'GitHub can\'t read project ${harbor.projectId}\'s issues: '
                      'GitHub has no repository $repository you can read',
                ),
          );
        },
      );
    });

    group('Given tide, a project with no repository on GitHub,', () {
      late HarborPulls harbor;
      late int tide;

      setUp(() async {
        harbor = await harborPulls(sessionBuilder);
        tide = (await harbor.world.projects.make(
          await gitRepository(name: 'tide'),
          name: 'tide',
        )).id;
      });

      test(
        'when a device watches its issues, then it\'s refused as the PRs\' view is: it has no repository on GitHub.',
        () async {
          final refused = await untilDone(
            harbor.world.reviews
                .openIssues(tide)
                .first
                .then<Object>((event) => event, onError: (Object e) => e),
            'the watch refused',
          );

          expect(
            refused,
            isA<AgentException>()
                .having((error) => error.kind, 'kind', AgentErrorKind.invalid)
                .having(
                  (error) => error.message,
                  'message',
                  'project $tide has no repository on GitHub',
                ),
          );
        },
      );
    });

    test(
      'Given harbor on harbor-dev/harbor, and your fork Sam/Harbor of it with its own open issue #5 "Sand the deck", its folder\'s remote fork, '
      'when a device watches harbor\'s issues, and you pick Sam/Harbor, '
      'then each snapshot it\'s sent names its repository, letter for letter as harbor names the one it reads then (A493).',
      () async {
        const fork = 'Sam/Harbor';
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(hours: 1),
        );
        await harbor.addFork(fork, remote: 'fork', updated: december(1));
        harbor.github.putRepoIssue(
          // Asked for by its name in lower case, as the copy keeps it.
          fork.toLowerCase(),
          issue(
            5,
            title: 'Sand the deck',
            author: 'mira',
            association: 'NONE',
            at: december(1),
          ),
        );

        final events = await harbor.watchIssues();
        await harbor.world.projects.pickGitHub(harbor.projectId, fork);
        await until(
          () => issueRowsHeld(events)[5]?.title == 'Sand the deck',
          what: 'Sam/Harbor\'s #5 on the device',
        );

        expect(
          [
            for (final event in events)
              if (event.kind == IssuesEventKind.snapshot) event.repository,
          ],
          [HarborPulls.repository, fork],
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel" by mira, whom you put among its Collaborators, '
      'and your fork sam/harbor of it, its folder\'s remote fork, with its own open issue #5 "Sand the deck" by mira, '
      'and GitHub read again every hour,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            pullEvery: const Duration(hours: 1),
            typesNotes: true,
          );
          await harbor.addFork(
            HarborPulls.other,
            remote: 'fork',
            updated: december(1),
          );
          harbor
            ..putRepoIssue(
              issue(
                5,
                title: 'Dredge the channel',
                author: 'mira',
                association: 'NONE',
                at: december(1),
              ),
            )
            ..github.putRepoIssue(
              HarborPulls.other,
              issue(
                5,
                title: 'Sand the deck',
                author: 'mira',
                association: 'NONE',
                at: december(1),
              ),
            );
          await harbor.world.reviews.addCollaborator(harbor.projectId, 'mira');
        });

        test(
          'when a device watches harbor\'s issues, and you pick sam/harbor, '
          'then the device holds sam/harbor\'s #5 alone at once, among its Collaborators\'.',
          () async {
            final events = await harbor.watchIssues();
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              HarborPulls.other,
            );
            await until(
              () => issueRowsHeld(events)[5]?.title == 'Sand the deck',
              what: 'sam/harbor\'s #5 on the device',
            );

            expect(
              [
                for (final row in issueRowsHeld(events).values)
                  (row.number, row.title, row.group),
              ],
              [(5, 'Sand the deck', IssueGroup.collaborators)],
            );
          },
        );

        test(
          'when you pick sam/harbor while harbor\'s issues are first read for a device, '
          'then the device\'s snapshot is sam/harbor\'s, its #5 alone.',
          () async {
            final held = Completer<void>();
            harbor.github
              ..holdsOnly = ((path) => path == '/graphql')
              ..holdsAnswers = held.future;
            final events = <IssuesEvent>[];
            final watching = harbor.world.reviews
                .openIssues(harbor.projectId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(
              () => harbor.github.requestsOf('/graphql').isNotEmpty,
              what: 'harbor\'s issues asked for',
            );
            await harbor.world.projects.pickGitHub(
              harbor.projectId,
              HarborPulls.other,
            );
            held.complete();
            await until(() => events.isNotEmpty, what: 'the snapshot');

            expect(
              [for (final row in events.first.rows!) (row.number, row.title)],
              [(5, 'Sand the deck')],
            );
          },
        );

        group('and harbor\'s coordinator, a device on harbor\'s issues,', () {
          late Teammate coordinator;
          late List<IssuesEvent> events;

          setUp(() async {
            coordinator = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            events = await harbor.watchIssues();
          });

          /// Starts #5 of the repository harbor reads in the coordinator,
          /// asking "Work on #5."; the messages its agent got of it.
          Future<List<String>> startFive() async {
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on #5.',
            );
            List<String> aboutFive() => [
              for (final text in harbor.world.typedInto(coordinator.agent.id))
                if (text.contains('/issues/5')) text,
            ];
            await until(
              () => aboutFive().isNotEmpty,
              what: '#5 typed into the coordinator',
            );
            return aboutFive();
          }

          test(
            'when you start harbor\'s #5 in the coordinator, '
            'then its message says the pull request closes it by its number alone.',
            () async {
              final typed = await startFive();

              expect(typed, [
                askTyped('Work on #5.', [
                  '#5 · Dredge the channel\n'
                      'https://github.com/harbor-dev/harbor/issues/5\n'
                      'Its pull request says Closes #5.',
                ]),
              ]);
            },
          );

          test(
            'and gh opening pull requests on sam/harbor, as gh repo set-default chose, '
            'when you start harbor\'s #5 in the coordinator, '
            'then its message says the pull request closes harbor-dev/harbor#5.',
            () async {
              await gitIn(harbor.checkout, [
                'config',
                'remote.fork.gh-resolved',
                'base',
              ]);

              final typed = await startFive();

              expect(typed, [
                askTyped('Work on #5.', [
                  '#5 · Dredge the channel\n'
                      'https://github.com/harbor-dev/harbor/issues/5\n'
                      'Its pull request says Closes harbor-dev/harbor#5.',
                ]),
              ]);
            },
          );

          test(
            'and sam/harbor picked for the view, gh opening pull requests on harbor-dev/harbor still, '
            'when you start sam/harbor\'s #5 in the coordinator, '
            'then its message says the pull request closes sam/harbor#5.',
            () async {
              await harbor.world.projects.pickGitHub(
                harbor.projectId,
                HarborPulls.other,
              );
              await until(
                () => issueRowsHeld(events)[5]?.title == 'Sand the deck',
                what: 'sam/harbor\'s #5 on the device',
              );

              final typed = await startFive();

              expect(typed, [
                askTyped('Work on #5.', [
                  '#5 · Sand the deck\n'
                      'https://github.com/sam/harbor/issues/5\n'
                      'Its pull request says Closes sam/harbor#5.',
                ]),
              ]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
