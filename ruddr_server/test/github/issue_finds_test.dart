import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// Find over a project's open issues (S1020; github.md, *Issues*, *The list*;
/// issue-agents/p1 A; design page 157, *What Find looks through*): each word by
/// itself, anywhere in the issue, with where one is that its row doesn't show,
/// and what matches in the other tabs; and the same for an app built before,
/// which knows fewer places. GitHub is a stand-in signed in as sam, you, with
/// made-up issues and pull requests of harbor-dev/harbor.
void main() {
  withServerpod(
    'Find over a project\'s open issues',
    (sessionBuilder, _) {
      const repository = HarborPulls.repository;

      /// Noon of [day], December 2026.
      DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

      group(
        'Given harbor\'s open issue #5 "Dredge the channel" by mira, a MEMBER, its post "Silt fills the north basin.", where tove commented "The dredger is booked." and mira, last, "It comes in on Monday.", '
        'and the open PRs #11 and #12, which close it, their reviews held by the chats Harbormaster and, made after it, Pilot, '
        'and #6 "Paint the hull" and, later, #8 "Chart the reef", both by tove, a CONTRIBUTOR, #6 labelled drydock, #8 assigned to you and to wren,',
        () {
          late HarborPulls harbor;
          late Teammate harbormaster;
          late Teammate pilot;

          /// A coordinator of harbor's, its chat named [name], given the review of
          /// PR [number] (mechanics only).
          Future<Teammate> reviewerOf(int number, String name) async {
            final chat = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            await harbor.world.chats.agents.rename(chat.chatId, name);
            await until(
              () => harbor.world.chats.list.rowOf(chat.chatId)?.name == name,
              what: 'the chat named $name on the list',
            );
            final page = await harbor.world.reviews.openPull(
              harbor.projectId,
              number,
            );
            await harbor.world.reviews.giveTo(
              page.id!,
              chat.chatId,
              'Review it.',
            );
            return chat;
          }

          setUpAll(() async {
            harbor = await harborPulls(sessionBuilder, typesNotes: true);
            harbor
              ..putIssueWhole(
                issueShape(
                  repository: repository,
                  number: 5,
                  title: 'Dredge the channel',
                  author: 'mira',
                  association: 'MEMBER',
                  at: december(1),
                  updated: december(3),
                  comments: 2,
                  body: 'Silt fills the north basin.',
                ),
                comments: [
                  for (final (id, author, day, body) in [
                    (501, 'tove', 2, 'The dredger is booked.'),
                    (502, 'mira', 3, 'It comes in on Monday.'),
                  ])
                    issueCommentShape(
                      repository: repository,
                      number: 5,
                      id: id,
                      author: author,
                      at: december(day),
                      body: body,
                    ),
                ],
              )
              ..putIssueWhole(
                issueShape(
                  repository: repository,
                  number: 6,
                  title: 'Paint the hull',
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  at: december(4),
                  labels: ['drydock'],
                ),
              )
              ..putIssueWhole(
                issueShape(
                  repository: repository,
                  number: 8,
                  title: 'Chart the reef',
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  at: december(6),
                  assignees: ['sam', 'wren'],
                ),
              );
            await harbor.put([
              for (final number in [11, 12])
                HarborPull(
                  number,
                  title: 'Dredge it',
                  author: 'tove',
                  association: 'CONTRIBUTOR',
                  body: 'Closes #5.',
                  at: december(5),
                  writes: {'lib/dredger_$number.dart': 'dredge\n'},
                ),
            ], updated: december(5));
            final events = await harbor.watchIssues();
            harbormaster = await reviewerOf(11, 'Harbormaster');
            pilot = await reviewerOf(12, 'Pilot');
            await until(
              () => issueRowsHeld(events)[5]?.agents?.length == 2,
              what: 'both chats on #5',
            );
          });

          /// What `issues.findAll` answers to [words] in [tab].
          Future<IssuesFound> findAll(IssueTab tab, String words) =>
              harbor.world.reviews.findAllIssues(harbor.projectId, tab, words);

          /// Where each issue of Collaborators matched [words], as
          /// `issues.findAll` tells it: its number, where, whose it is, and the
          /// comment, the pull request or the chat (mechanics only).
          Future<List<(int, IssueFoundIn, String?, int?)>> inCollaborators(
            String words,
          ) async => [
            for (final each in (await findAll(
              IssueTab.collaborators,
              words,
            )).found)
              (
                each.number,
                each.where,
                each.login,
                each.comment ?? each.pull ?? each.chatId,
              ),
          ];

          /// What `issues.find` answers an app built before to [words] in [tab].
          Future<List<(int, IssueFoundIn, int?)>> findBefore(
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
            'when you find "channel dredge", '
            'then it answers #5, whose title holds both, whatever their order, and says nothing more.',
            () async {
              expect(await inCollaborators('channel dredge'), [
                (5, IssueFoundIn.shown, null, null),
              ]);
            },
          );

          test(
            'when you find "\\"channel dredge\\"", in quotes, '
            'then it answers none, as no issue holds the words so.',
            () async {
              expect(await inCollaborators('"channel dredge"'), isEmpty);
            },
          );

          test(
            'when you find "channel hull", '
            'then it answers none, as no issue holds both.',
            () async {
              expect(await inCollaborators('channel hull'), isEmpty);
            },
          );

          test(
            'when you find "tove channel", '
            'then it answers #5, as tove answered, by the last comment tove wrote.',
            () async {
              expect(await inCollaborators('tove channel'), [
                (5, IssueFoundIn.answered, 'tove', 501),
              ]);
            },
          );

          test(
            'when you find "mira booked", '
            'then it answers #5, in tove\'s comment, as its row shows mira.',
            () async {
              expect(await inCollaborators('mira booked'), [
                (5, IssueFoundIn.comment, 'tove', 501),
              ]);
            },
          );

          test(
            'when you find "in monday", '
            'then it answers #5, in mira\'s comment, which holds both, though its post holds the first.',
            () async {
              expect(await inCollaborators('in monday'), [
                (5, IssueFoundIn.comment, 'mira', 502),
              ]);
            },
          );

          test(
            'when you find "silt monday", which no one text holds, '
            'then it answers #5, by its post, where the first is.',
            () async {
              expect(await inCollaborators('silt monday'), [
                (5, IssueFoundIn.post, null, null),
              ]);
            },
          );

          test(
            'when you find "silt", then it answers #5, by its post.',
            () async {
              expect(await inCollaborators('silt'), [
                (5, IssueFoundIn.post, null, null),
              ]);
            },
          );

          test(
            'when you find "12", the newest pull request that closes it, '
            'then it answers #5, whose row shows it.',
            () async {
              expect(await inCollaborators('12'), [
                (5, IssueFoundIn.shown, null, null),
              ]);
            },
          );

          test(
            'when you find "#11", the other that closes it, '
            'then it answers #5, by that pull request.',
            () async {
              expect(await inCollaborators('#11'), [
                (5, IssueFoundIn.pull, null, 11),
              ]);
            },
          );

          test(
            'when you find "pilot", the newest chat on it, '
            'then it answers #5, whose row shows it, and names that chat.',
            () async {
              expect(await inCollaborators('pilot'), [
                (5, IssueFoundIn.shown, null, pilot.chatId),
              ]);
            },
          );

          test(
            'when you find "channel pilot", a word of its title and its newest chat, '
            'then it answers #5, whose row shows both, and names that chat.',
            () async {
              expect(await inCollaborators('channel pilot'), [
                (5, IssueFoundIn.shown, null, pilot.chatId),
              ]);
            },
          );

          test(
            'when you find "harbormaster", the other chat on it, '
            'then it answers #5, by that chat.',
            () async {
              expect(await inCollaborators('harbormaster'), [
                (5, IssueFoundIn.chat, null, harbormaster.chatId),
              ]);
            },
          );

          test(
            'when you find "wren" in Yours, '
            'then it answers #8, as it\'s assigned to wren.',
            () async {
              final answer = await findAll(IssueTab.yours, 'wren');

              expect(
                [
                  for (final each in answer.found)
                    (each.number, each.where, each.login),
                ],
                [(8, IssueFoundIn.assignee, 'wren')],
              );
            },
          );

          test(
            'when you find "tove" in Collaborators, '
            'then it says that #8 and #6 match elsewhere, the latest first.',
            () async {
              final answer = await findAll(IssueTab.collaborators, 'tove');

              expect(
                [
                  [for (final each in answer.found) each.number],
                  answer.elsewhere,
                ],
                [
                  [5],
                  [8, 6],
                ],
              );
            },
          );

          test(
            'when you find "reef" in Yours, '
            'then it answers #8 and none elsewhere, though it stands in Community too.',
            () async {
              final answer = await findAll(IssueTab.yours, 'reef');

              expect(
                [
                  [for (final each in answer.found) each.number],
                  answer.elsewhere,
                ],
                [
                  [8],
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when you find blank words, then it answers none, and none elsewhere.',
            () async {
              final answer = await findAll(IssueTab.collaborators, '  ');

              expect([answer.found, answer.elsewhere], [isEmpty, isEmpty]);
            },
          );

          test(
            'when an app built before finds "tove channel", '
            'then it answers #5 in a comment, tove\'s.',
            () async {
              expect(await findBefore(IssueTab.collaborators, 'tove channel'), [
                (5, IssueFoundIn.comment, 501),
              ]);
            },
          );

          test(
            'when an app built before finds "#11", '
            'then it answers #5 as by its title, of which its row says nothing.',
            () async {
              expect(await findBefore(IssueTab.collaborators, '#11'), [
                (5, IssueFoundIn.title, null),
              ]);
            },
          );

          test(
            'when an app built before finds "harbormaster", '
            'then it answers #5 as by its title, of which its row says nothing.',
            () async {
              expect(await findBefore(IssueTab.collaborators, 'harbormaster'), [
                (5, IssueFoundIn.title, null),
              ]);
            },
          );

          test(
            'when an app built before finds "wren" in Community, '
            'then it answers #8 as by its title, of which its row says nothing.',
            () async {
              expect(await findBefore(IssueTab.community, 'wren'), [
                (8, IssueFoundIn.title, null),
              ]);
            },
          );
        },
      );

      group(
        'Given harbor\'s open issue #5 "Dredge the channel" by mira, a MEMBER, on a device\'s list, and its project\'s folder off the disk since,',
        () {
          late HarborPulls harbor;

          setUp(() async {
            harbor = await harborPulls(sessionBuilder);
            harbor.putIssueWhole(
              issueShape(
                repository: repository,
                number: 5,
                title: 'Dredge the channel',
                author: 'mira',
                association: 'MEMBER',
                at: december(1),
              ),
            );
            final events = await harbor.watchIssues();
            await until(
              () => issueRowsHeld(events).containsKey(5),
              what: '#5 on the list',
            );
            await Directory(harbor.checkout).rename('${harbor.checkout}-away');
            addTearDown(
              () =>
                  Directory('${harbor.checkout}-away').rename(harbor.checkout),
            );
          });

          group('when you find "dredge",', () {
            late IssuesFound answer;
            late int asked;

            setUp(() async {
              final before = harbor.github.requests.length;
              answer = await harbor.world.reviews.findAllIssues(
                harbor.projectId,
                IssueTab.collaborators,
                'dredge',
              );
              asked = harbor.github.requests.length - before;
            });

            test('then it answers #5, as the list holds it.', () {
              expect(
                [for (final each in answer.found) (each.number, each.where)],
                [(5, IssueFoundIn.shown)],
              );
            });

            test('then GitHub is asked nothing.', () {
              expect(asked, 0);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
