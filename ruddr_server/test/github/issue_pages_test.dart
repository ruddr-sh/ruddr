import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/chats/place_drafts.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_pages.dart';
import 'package:test/test.dart';

import '../chats/support/sends.dart' show answerLost, stoppedBeforeTyped;
import '../decisions/support/asks.dart';
import '../decisions/support/decision_world.dart' show pngImage;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/fake_github.dart' show gitHubTime;
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// An issue opened in its project (S591; github.md, *An issue, opened*):
/// your notes on its words, each a thread, before an agent joins and after;
/// your agent's draft of a reply, which only your Post sends; how far you've
/// read it; and the words left in its box. GitHub is a stand-in signed in as
/// sam, you, with made-up issues of harbor-dev/harbor.
void main() {
  withServerpod('An issue, opened', (sessionBuilder, _) {
    const repository = HarborPulls.repository;
    const url = 'https://github.com/$repository/issues/5';
    const changesLine =
        'Where a note explicitly asks for a change, make it. Otherwise, '
        'discuss it with me before changing anything.';

    /// Noon of [day], December 2026.
    DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

    /// Issue #5 "Dredge the channel" by mira as GitHub gives it, [state],
    /// its post [post], updated at [updated] with [comments] of them, and
    /// closed at [closed] (mechanics only).
    Map<String, Object?> five({
      required String post,
      required int comments,
      required DateTime updated,
      String state = 'open',
      DateTime? closed,
    }) => {
      ...issueShape(
        repository: repository,
        number: 5,
        title: 'Dredge the channel',
        author: 'mira',
        association: 'MEMBER',
        at: december(1),
        updated: updated,
        comments: comments,
        body: post,
        state: state,
      ),
      if (closed != null) 'closed_at': gitHubTime(closed),
    };

    /// Comment [id] on #5 by tove, saying [words], updated at [updated]
    /// (mechanics only).
    Map<String, Object?> byTove(int id, String words, {DateTime? updated}) =>
        issueCommentShape(
          repository: repository,
          number: 5,
          id: id,
          author: 'tove',
          at: december(2),
          updated: updated,
          body: words,
        );

    /// GitHub gives #5 as [issue] with [comments], among harbor's issues and
    /// by itself, last modified at [at] (mechanics only).
    void putFive(
      HarborPulls harbor,
      Map<String, Object?> issue,
      List<Map<String, Object?>> comments, {
      required DateTime at,
    }) => harbor
      ..putRepoIssue(issue, comments: comments)
      ..putIssue(issue, comments: comments, modified: at);

    /// Harbor with #5 "Dredge the channel" open on GitHub, its post by mira
    /// [post], tove's comments [comments] on it by their ids, and a device
    /// on its Issues view; what goes to an agent is typed into it.
    Future<({HarborPulls harbor, List<IssuesEvent> issues})> harborWithFive({
      required String post,
      Map<int, String> comments = const {},
    }) async {
      final harbor = await harborPulls(sessionBuilder, typesNotes: true);
      putFive(
        harbor,
        five(post: post, comments: comments.length, updated: december(2)),
        [
          for (final MapEntry(key: id, value: words) in comments.entries)
            byTove(id, words),
        ],
        at: december(2),
      );
      return (harbor: harbor, issues: await harbor.watchIssues());
    }

    /// Your note [text] on #5's page [page], on [element], and on [words]
    /// of [said], its element's text, when given.
    Future<PageEntry> noteOn(
      HarborPulls harbor,
      Page page,
      String element,
      String text, {
      String? words,
      String said = '',
      String? sendId,
    }) => harbor.world.pages.note(
      page.id!,
      version: 1,
      path: element,
      element: element,
      words: words == null
          ? null
          : QuotedWords(text: words, start: said.indexOf(words)),
      text: text,
      sendId: sendId,
    );

    /// The messages typed into [chatId]'s agent [agentId] that name #5 or
    /// its page.
    List<String> aboutFive(HarborPulls harbor, String agentId) => [
      for (final text in harbor.world.typedInto(agentId))
        if (text.contains(url) || text.contains('issue-harbor-5')) text,
    ];

    /// Once [count] messages about #5 were typed into [agentId], they.
    Future<List<String>> typedAboutFive(
      HarborPulls harbor,
      String agentId, {
      required int count,
    }) async {
      await until(
        () => aboutFive(harbor, agentId).length >= count,
        what: '$count messages about #5 typed',
      );
      return aboutFive(harbor, agentId);
    }

    /// The notes in [events], a page's, as they stand after the last, by
    /// their ids.
    Map<String, PageEntry> notesIn(List<PageViewEvent> events) => {
      for (final entry in [
        ...?events.first.thread,
        for (final event in events.skip(1)) ?event.entry,
      ])
        if (entry.kind == PageEntryKind.note) entry.id!: entry,
    };

    group(
      'Given harbor\'s open issue #5 by mira, its page never opened,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = (await harborWithFive(
            post: 'Silt fills the north basin.',
          )).harbor;
        });

        test(
          'when you open it twice, '
          'then both open one page, harbor\'s, issue #5\'s, held by no chat.',
          () async {
            final first = await harbor.world.reviews.openIssue(
              harbor.projectId,
              5,
            );
            final second = await harbor.world.reviews.openIssue(
              harbor.projectId,
              5,
            );

            expect(
              (
                second.id,
                first.projectId,
                first.topic,
                first.kind,
                first.issue,
                first.chatId,
              ),
              (
                first.id,
                harbor.projectId,
                'issue-harbor-5',
                PageKind.issue,
                5,
                noChat,
              ),
            );
          },
        );

        test(
          'when you open issue #9, which GitHub doesn\'t have, '
          'then it\'s refused as not found.',
          () async {
            await expectLater(
              harbor.world.reviews.openIssue(harbor.projectId, 9),
              throwsA(
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                    .having(
                      (e) => e.message,
                      'message',
                      'harbor-dev/harbor has no issue #9',
                    ),
              ),
            );
          },
        );
      },
    );

    group('Given harbor\'s issue #5, its page opened,', () {
      late HarborPulls harbor;
      late Page page;

      setUpAll(() async {
        harbor = (await harborWithFive(
          post: 'Silt fills the north basin.',
        )).harbor;
        page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
      });

      test(
        'when an app from before the issues\' pages watches the pages, '
        'then its snapshot leaves it out.',
        () async {
          final snapshot = await untilDone(
            harbor.world.pages.watch(holdsNone: true).first,
            'the pages snapshot',
          );

          expect(
            [for (final row in snapshot.pages!) row.id],
            isNot(contains(page.id)),
          );
        },
      );

      test(
        'when an app that takes the issues\' pages watches the pages, '
        'then its snapshot holds it, by its issue\'s number and title.',
        () async {
          final snapshot = await untilDone(
            harbor.world.pages.watch(holdsNone: true, issues: true).first,
            'the pages snapshot',
          );

          expect(
            [
              for (final row in snapshot.pages!)
                (row.id, row.kind, row.issue, row.title),
            ],
            contains((
              page.id,
              PageKind.issue,
              5,
              '#5 Dredge the channel',
            )),
          );
        },
      );

      test(
        'when you note comment 999, which #5 doesn\'t have, '
        'then it\'s refused as not found.',
        () async {
          await expectLater(
            noteOn(harbor, page, 'comment-999', 'Who said so?'),
            throwsA(
              isA<AgentException>()
                  .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                  .having(
                    (e) => e.message,
                    'message',
                    '#5 has no comment-999',
                  ),
            ),
          );
        },
      );
    });

    group(
      'Given tove\'s comment 501 on #5, "The dredger is booked for May.", and your note "Why May?" on its words "booked for May",',
      () {
        const said = 'The dredger is booked for May.';
        late HarborPulls harbor;
        late List<IssuesEvent> issues;
        late Page page;
        late PageEntry note;

        /// GitHub gives #5 with [comments], updated [at], and the server
        /// reads it: what a device on its page holds of your note then, once
        /// [holds] is so of it.
        Future<PageEntry> noteAfter(
          List<Map<String, Object?>> comments, {
          required DateTime at,
          required bool Function(PageEntry note) holds,
        }) async {
          final viewing = await harbor.world.pageViewing(page.id!);
          await harbor.watchIssue(5);
          putFive(
            harbor,
            five(
              post: 'Silt fills the north basin.',
              comments: comments.length,
              updated: at,
            ),
            comments,
            at: at,
          );
          await harbor.readIssuesAgain(issues);
          await until(
            () => holds(notesIn(viewing)[note.id]!),
            what: 'your note told again',
          );
          return notesIn(viewing)[note.id]!;
        }

        setUp(() async {
          (:harbor, :issues) = await harborWithFive(
            post: 'Silt fills the north basin.',
            comments: {501: said},
          );
          page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
          note = await noteOn(
            harbor,
            page,
            'comment-501',
            'Why May?',
            words: 'booked for May',
            said: said,
          );
        });

        test(
          'when the server restarts, '
          'then #5\'s page holds it, on those words.',
          () async {
            await harbor.restart();

            final held = notesIn(await harbor.world.pageViewing(page.id!));

            expect(
              [
                for (final note in held.values)
                  (
                    note.element,
                    note.words?.text,
                    note.words?.start,
                    note.text,
                    note.movedTo,
                    note.goneAt,
                  ),
              ],
              [
                (
                  'comment-501',
                  'booked for May',
                  said.indexOf('booked for May'),
                  'Why May?',
                  null,
                  null,
                ),
              ],
            );
          },
        );

        test(
          'when tove puts "Good news: " before those words on GitHub, '
          'then it\'s on them where they start now.',
          () async {
            const edited = 'Good news: the dredger is booked for May.';

            final now = await noteAfter(
              [
                byTove(501, edited, updated: december(20)),
              ],
              at: december(20),
              holds: (note) => note.movedTo != null,
            );

            expect(
              (now.movedTo, now.goneAt, now.words?.text),
              (edited.indexOf('booked for May'), null, 'booked for May'),
            );
          },
        );

        test(
          'when tove edits those words away on GitHub, and the server restarts, '
          'then it says they\'re gone, its thread kept.',
          () async {
            await noteAfter(
              [
                byTove(501, 'The dredger is late.', updated: december(20)),
              ],
              at: december(20),
              holds: (note) => note.goneAt != null,
            );
            await harbor.restart();

            final held = notesIn(await harbor.world.pageViewing(page.id!));

            expect(
              [
                for (final note in held.values)
                  (note.text, note.goneAt != null, note.movedTo),
              ],
              [('Why May?', true, null)],
            );
          },
        );

        group(
          'and your note "How deep?" on "north basin" in its post after it, '
          'when tove cuts the comment down to "Cancelled.", shorter than where those words started, and mira puts "Now " before the post\'s,',
          () {
            const post = 'Silt fills the north basin.';
            late Map<String, PageEntry> held;
            late PageEntry after;

            setUp(() async {
              after = await noteOn(
                harbor,
                page,
                'post',
                'How deep?',
                words: 'north basin',
                said: post,
              );
              final viewing = await harbor.world.pageViewing(page.id!);
              await harbor.watchIssue(5);
              putFive(
                harbor,
                five(post: 'Now $post', comments: 1, updated: december(20)),
                [byTove(501, 'Cancelled.', updated: december(20))],
                at: december(20),
              );
              await harbor.readIssuesAgain(issues);
              await until(
                () => notesIn(viewing)[after.id]!.movedTo != null,
                what: 'the later note told again',
              );
              held = notesIn(viewing);
            });

            test('then the comment\'s note says its words are gone.', () {
              expect(
                (held[note.id]!.goneAt != null, held[note.id]!.movedTo),
                (true, null),
              );
            });

            test('then the post\'s is on them where they start now.', () {
              expect(
                held[after.id]!.movedTo,
                'Now $post'.indexOf('north basin'),
              );
            });
          },
        );

        test(
          'when tove edits those words away on GitHub, then puts them back, '
          'then it\'s on them as you wrote it.',
          () async {
            await noteAfter(
              [
                byTove(501, 'The dredger is late.', updated: december(20)),
              ],
              at: december(20),
              holds: (note) => note.goneAt != null,
            );

            final now = await noteAfter(
              [
                byTove(501, said, updated: december(21)),
              ],
              at: december(21),
              holds: (note) => note.goneAt == null,
            );

            expect((now.goneAt, now.movedTo), (null, null));
          },
        );

        test(
          'when tove deletes the comment on GitHub, '
          'then it says its words are gone.',
          () async {
            final now = await noteAfter(
              [],
              at: december(20),
              holds: (note) => note.goneAt != null,
            );

            expect((now.goneAt != null, now.text), (true, 'Why May?'));
          },
        );
      },
    );

    group(
      'Given your notes "How deep?" on the words "north basin" of #5\'s post, and "Who books it?" on the whole issue, no agent on it, and harbor\'s coordinator,',
      () {
        const post = 'Silt fills the north basin.';
        late HarborPulls harbor;
        late Page page;
        late Teammate coordinator;

        setUp(() async {
          harbor = (await harborWithFive(post: post)).harbor;
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
          await noteOn(
            harbor,
            page,
            'post',
            'How deep?',
            words: 'north basin',
            said: post,
          );
          await noteOn(harbor, page, 'issue', 'Who books it?');
        });

        test(
          'when you leave "Answer both." after your notes on #5 and start it in the coordinator with "Work on it.", '
          'then your words are "Work on it." and your line, and all the rest is Ruddr\'s, your notes its last (A675).',
          () async {
            await harbor.world.pages.setNotesLine(page.id!, 'Answer both.');
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
            );

            final typed = await typedAboutFive(
              harbor,
              coordinator.agent.id,
              count: 1,
            );
            expect(
              typed.single,
              allOf(
                startsWith(
                  'Work on it.${typedBlank}Answer both.$typedBlank<ruddr-ask>\n',
                ),
                endsWith('“Who books it?”\n</ruddr-ask>'),
              ),
            );
          },
        );

        test(
          'when you empty the line after your notes on #5 and start it in the coordinator with "Work on it.", '
          'then its message ends with your notes (A675).',
          () async {
            await harbor.world.pages.setNotesLine(page.id!, '');
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
            );

            final typed = await typedAboutFive(
              harbor,
              coordinator.agent.id,
              count: 1,
            );
            expect(
              typed.single,
              endsWith('“Who books it?”\n</ruddr-ask>'),
            );
          },
        );

        group('when you start #5 in the coordinator with "Work on it.",', () {
          late List<String> typed;

          setUp(() async {
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
            );
            typed = await typedAboutFive(
              harbor,
              coordinator.agent.id,
              count: 1,
            );
          });

          test('then its one message holds the ask, #5 and both notes.', () {
            expect(typed, [
              askTyped('Work on it.', [
                '#5 · Dredge the channel\n$url\n'
                    'Its pull request says Closes #5.',
                post,
                'issue-harbor-5 page note n1 on the words “north basin” in its '
                    'post, by mira · “How deep?”\n'
                    'issue-harbor-5 page note n2 on the issue · '
                    '“Who books it?”',
                changesLine,
              ]),
            ]);
          });

          test('then the coordinator\'s chat holds #5\'s page.', () {
            expect(
              harbor.world.pages.rowOf(page.id!)!.chatId,
              coordinator.chatId,
            );
          });
        });

        test(
          'and a second chat beside the coordinator, '
          'when you start #5 in the coordinator, then note "Is it May?" on the whole issue, '
          'then the coordinator gets that note alone, and the second chat nothing.',
          () async {
            final second = await harbor.world.coordinatorBeside(coordinator);
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
            );

            await noteOn(harbor, page, 'issue', 'Is it May?');
            final watched = await harbor.world.nextWatch(coordinator);

            expect(
              [watched, ...aboutFive(harbor, second.agent.id)],
              ['issue-harbor-5 page note n3 on the issue · “Is it May?”'],
            );
          },
        );

        test(
          'and the coordinator\'s page "tides", harbor\'s pages kept for a device that names cards and one that names none (S1007), '
          'when you start #5 in the coordinator, and two such devices ask for them after, '
          'then each holds "tides" alone, as an app from before the issues\' pages would read #5\'s as a file\'s.',
          () async {
            final file = '${harbor.checkout}/tides.html';
            await File(file).writeAsString('<p>High at noon</p>');
            await harbor.world.pages.open(
              coordinator.token,
              file: file,
              topic: 'tides',
            );
            final decisions = harbor.world.decisions;
            final before = ProjectPages(decisions, cards: true);
            final wholeBefore = ProjectPages(decisions, cards: false);
            await before.read(harbor.projectId);
            await wholeBefore.read(harbor.projectId);

            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
            );
            final after = ProjectPages(decisions, cards: true);
            final wholeAfter = ProjectPages(decisions, cards: false);
            await after.read(harbor.projectId);
            await wholeAfter.read(harbor.projectId);
            // Each ends once what moved it was read.
            await before.close();
            await wholeBefore.close();
            await after.close();
            await wholeAfter.close();

            expect(
              [
                for (final kept in [before, wholeBefore, after, wholeAfter])
                  [
                    for (final page in kept.pagesOf(harbor.projectId))
                      page.page.topic,
                  ],
              ],
              [
                ['tides'],
                ['tides'],
                ['tides'],
                ['tides'],
              ],
            );
          },
        );

        group(
          'when you start #5 in the coordinator under one id, hc types it and loses its connection before it answers, and the same Start goes again under that id once hc is back,',
          () {
            late AgentErrorKind? lost;
            late List<String> typed;
            late int? holder;

            setUp(() async {
              Future<void> start() => harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                5,
                coordinator.chatId,
                'Work on it.',
                sendId: 'lost-${harbor.projectId}',
              );
              lost = await answerLost(
                harbor.world.chats,
                'Work on it.',
                start,
              );
              await start();
              typed = aboutFive(harbor, coordinator.agent.id);
              holder = harbor.world.pages.rowOf(page.id!)!.holder;
            });

            test('then the first Start fails, hc out of reach.', () {
              expect(lost, AgentErrorKind.unavailable);
            });

            test('then the coordinator gets #5 once.', () {
              expect(typed, hasLength(1));
            });

            test('then #5\'s page is the coordinator\'s.', () {
              expect(holder, coordinator.chatId);
            });
          },
        );

        test(
          'when you start #5 in the coordinator under one id, and the server stops before hc types it, '
          'then #5\'s page is still the coordinator\'s, for the message its next start types.',
          () async {
            await stoppedBeforeTyped(
              harbor.world.chats,
              coordinator.agent,
              () => harbor.world.reviews.giveIssueTo(
                harbor.projectId,
                5,
                coordinator.chatId,
                'Work on it.',
                sendId: 'stopped-${harbor.projectId}',
              ),
            );

            expect(
              harbor.world.pages.rowOf(page.id!)!.holder,
              coordinator.chatId,
            );
          },
        );

        test(
          'when you start #5 in the coordinator under one id, note "Is it May?", then "Which tide?" as the first goes into its agent, and the same Start goes again under that id, '
          'then the coordinator gets #5 once, and each note after it.',
          () async {
            Future<void> start() => harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
              sendId: 'again-${harbor.projectId}',
            );
            final agentId = coordinator.agent.id;
            await start();
            await typedAboutFive(harbor, agentId, count: 1);
            final release = harbor.world.holdTypingInto(coordinator);
            await noteOn(harbor, page, 'issue', 'Is it May?');
            await typedAboutFive(harbor, agentId, count: 2);
            await noteOn(harbor, page, 'issue', 'Which tide?');
            await start();
            release.complete();
            final notes = [
              await harbor.world.nextWatch(coordinator),
              await harbor.world.nextWatch(coordinator),
            ];

            expect(
              [
                for (final text in aboutFive(harbor, agentId))
                  if (text.contains(url)) text.split(typedBlank).first,
                ...notes,
              ],
              [
                'Work on it.',
                'issue-harbor-5 page note n3 on the issue · “Is it May?”',
                'issue-harbor-5 page note n4 on the issue · “Which tide?”',
              ],
            );
          },
        );

        test(
          'when you delete the first and start #5 in the coordinator, '
          'then its message holds the second alone.',
          () async {
            await harbor.world.pages.delete(page.id!, 'n1');
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              '',
            );

            final typed = await typedAboutFive(
              harbor,
              coordinator.agent.id,
              count: 1,
            );

            expect(
              typed.single,
              allOf(
                contains('“Who books it?”'),
                isNot(contains('“How deep?”')),
              ),
            );
          },
        );

        test(
          'and a second chat beside the coordinator, '
          'when you start #5 in the coordinator, undo it, and start it in the second chat, '
          'then the second chat\'s message holds both notes too.',
          () async {
            final second = await harbor.world.coordinatorBeside(coordinator);
            final reviews = harbor.world.reviews;
            await reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              '',
            );
            await reviews.takeIssueBack(harbor.projectId, 5);
            await reviews.giveIssueTo(harbor.projectId, 5, second.chatId, '');

            final typed = await typedAboutFive(
              harbor,
              second.agent.id,
              count: 1,
            );

            expect(
              typed.single,
              allOf(contains('“How deep?”'), contains('“Who books it?”')),
            );
          },
        );
      },
    );

    group('Given #5 with tove\'s comment 501, and no agent on it,', () {
      late HarborPulls harbor;
      late List<IssuesEvent> issues;

      setUp(() async {
        (:harbor, :issues) = await harborWithFive(
          post: 'Silt fills the north basin.',
          comments: {501: 'The dredger is booked for May.'},
        );
      });

      test(
        'and harbor\'s coordinator, '
        'when mira closes #5 on GitHub, and your first note, "Who books it?" on the whole issue, goes to the coordinator then, '
        'then it\'s refused, and #5\'s page keeps no note.',
        () async {
          final coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          final page = await harbor.world.reviews.openIssue(
            harbor.projectId,
            5,
          );
          putFive(
            harbor,
            five(
              post: 'Silt fills the north basin.',
              comments: 0,
              updated: december(20),
              state: 'closed',
              closed: december(20),
            ),
            const [],
            at: december(20),
          );
          await harbor.readIssuesAgain(issues);

          final refused = await failureOf(
            () => harbor.world.reviews.noteIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              const FirstNote(element: 'issue', text: 'Who books it?'),
            ),
          );
          final held = notesIn(await harbor.world.pageViewing(page.id!));

          expect(
            refused,
            agentError(
              AgentErrorKind.notFound,
              'harbor-dev/harbor has no open issue #5',
            ),
          );
          expect(held, isEmpty);
        },
      );

      group(
        'and harbor\'s coordinator, '
        'when your first note, "Who books it?" on the whole issue, goes to the coordinator, sent twice under one id,',
        () {
          late Teammate coordinator;
          late List<PageEntry> notes;

          setUp(() async {
            coordinator = await harbor.world.coordinatorInRepository(
              harbor.checkout,
            );
            notes = [
              for (var sent = 0; sent < 2; sent++)
                await harbor.world.reviews.noteIssueTo(
                  harbor.projectId,
                  5,
                  coordinator.chatId,
                  const FirstNote(element: 'issue', text: 'Who books it?'),
                  sendId: 'note-1',
                ),
            ];
          });

          test('then both answer with one note.', () {
            expect([for (final note in notes) note.id], ['n1', 'n1']);
          });

          test(
            'then the coordinator gets one message, #5 with the note.',
            () async {
              expect(
                await typedAboutFive(
                  harbor,
                  coordinator.agent.id,
                  count: 1,
                ),
                [
                  askTyped('', [
                    '#5 · Dredge the channel\n$url\n'
                        'Its pull request says Closes #5.',
                    'Silt fills the north basin.',
                    'issue-harbor-5 page note n1 on the issue · '
                        '“Who books it?”',
                    changesLine,
                  ]),
                ],
              );
            },
          );
        },
      );

      group(
        'when you start a new coordinator on it with your first note, "Why May?" on "booked for May" in tove\'s comment,',
        () {
          late AgentView started;
          late Page page;

          setUp(() async {
            page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
            started = await harbor.world.reviews.startIssueCoordinator(
              harbor.projectId,
              5,
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: '',
                task: 'Work on it.',
              ),
              note: FirstNote(
                element: 'comment-501',
                text: 'Why May?',
                words: QuotedWords(text: 'booked for May', start: 15),
              ),
            );
            // Its first word, which its message waits for (S899).
            await harbor.world.chats.report(started.id, 'idle');
          });

          test(
            'then the new agent\'s first message holds the ask, #5 and the note.',
            () async {
              expect(await typedAboutFive(harbor, started.id, count: 1), [
                askTyped('Work on it.', [
                  '#5 · Dredge the channel\n$url\n'
                      'Its pull request says Closes #5.',
                  'Silt fills the north basin.',
                  'issue-harbor-5 page note n1 on the words “booked for May” '
                      'in tove\'s comment · “Why May?”',
                  changesLine,
                ]),
              ]);
            },
          );

          test('then the new chat holds #5\'s page.', () {
            expect(
              harbor.world.pages.rowOf(page.id!)!.chatId,
              started.chatId,
            );
          });
        },
      );

      test(
        'when you start a new coordinator on it with your first note, "Why May?", and undo it, '
        'then its chat is deleted, and #5\'s page is held by no chat, with no note.',
        () async {
          final page = await harbor.world.reviews.openIssue(
            harbor.projectId,
            5,
          );
          final started = await harbor.world.reviews.startIssueCoordinator(
            harbor.projectId,
            5,
            LaunchRequest(kind: AgentKind.claude, cwd: ''),
            note: const FirstNote(element: 'issue', text: 'Why May?'),
          );
          await harbor.world.reviews.takeIssueBack(harbor.projectId, 5);
          final chat = await Chat.db.findById(
            sessionBuilder.build(),
            started.chatId,
          );
          final thread = harbor.world.threadAt(page.folder);

          expect(
            [
              chat!.deletedAt != null,
              harbor.world.pages.rowOf(page.id!)!.chatId,
              [for (final entry in thread) entry['kind']],
            ],
            [
              true,
              noChat,
              ['note', 'delete'],
            ],
          );
        },
      );

      group(
        'when you start a new coordinator on it with your first note, "Why May?", under one id, its agent rests, hc types its message and loses its connection before it answers, and the same Start goes again under that id once hc is back,',
        () {
          late AgentView first;
          late Page page;
          late int? holder;
          late AgentView started;

          setUp(() async {
            page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
            Future<AgentView> start() =>
                harbor.world.reviews.startIssueCoordinator(
                  harbor.projectId,
                  5,
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: '',
                    task: 'Work on it.',
                  ),
                  note: const FirstNote(element: 'issue', text: 'Why May?'),
                  sendId: 'lost-start-${harbor.projectId}',
                );
            first = await start();
            await answerLost(
              harbor.world.chats,
              'Work on it.',
              () => harbor.world.chats.report(first.id, 'idle'),
            );
            holder = harbor.world.pages.rowOf(page.id!)!.holder;
            started = await start();
          });

          test(
            'then the second answers with the coordinator the first started, which held #5\'s page meanwhile.',
            () {
              expect((first.chatId, holder), (started.chatId, started.chatId));
            },
          );

          test('then your first note stands once.', () {
            expect(
              [
                for (final entry in harbor.world.threadAt(page.folder))
                  entry['text'],
              ],
              ['Why May?'],
            );
          });
        },
      );

      group(
        'when a new coordinator is started on it under one id, then again once the server restarted,',
        () {
          late AgentView first;
          late AgentView second;

          setUp(() async {
            Future<AgentView> start() =>
                harbor.world.reviews.startIssueCoordinator(
                  harbor.projectId,
                  5,
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: '',
                    task: 'Work on it.',
                  ),
                  note: const FirstNote(element: 'issue', text: 'Why May?'),
                  // Its own in every run: chats outlive each test here.
                  sendId: 'start-${harbor.projectId}',
                );
            first = await start();
            await harbor.restart();
            await harbor.watchIssues();
            second = await start();
          });

          test('then both answer with one chat.', () {
            expect(second.chatId, first.chatId);
          });

          test('then your first note stands once.', () async {
            final page = await harbor.world.reviews.openIssue(
              harbor.projectId,
              5,
            );

            expect(
              [
                for (final entry in harbor.world.threadAt(page.folder))
                  entry['text'],
              ],
              ['Why May?'],
            );
          });
        },
      );

      test(
        'and harbor\'s coordinator, '
        'when it\'s given #5 twice under one id, '
        'then it gets one message.',
        () async {
          final coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          for (var sent = 0; sent < 2; sent++) {
            await harbor.world.reviews.giveIssueTo(
              harbor.projectId,
              5,
              coordinator.chatId,
              'Work on it.',
              sendId: 'start-${harbor.projectId}',
            );
          }
          // What's typed after it says no second one came between.
          final page = await harbor.world.reviews.openIssue(
            harbor.projectId,
            5,
          );
          await noteOn(harbor, page, 'issue', 'Who books it?');
          await harbor.world.nextWatch(coordinator);

          expect(
            [
              for (final text in aboutFive(harbor, coordinator.agent.id))
                if (text.contains(url)) text.split(typedBlank).first,
            ],
            ['Work on it.'],
          );
        },
      );
    });

    group(
      'Given #5 worked on by harbor\'s coordinator, its note n1 yours, "When?", on the whole issue,',
      () {
        late HarborPulls harbor;
        late List<IssuesEvent> issues;
        late Teammate coordinator;
        late Page page;
        late List<IssueGlance> glances;

        setUp(() async {
          (:harbor, :issues) = await harborWithFive(
            post: 'Silt fills the north basin.',
          );
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.reviews.noteIssueTo(
            harbor.projectId,
            5,
            coordinator.chatId,
            const FirstNote(element: 'issue', text: 'When?'),
          );
          // The issue, with that note on it.
          await harbor.world.nextWatch(coordinator);
          page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
          glances = await harbor.watchIssue(5);
        });

        test(
          'when its agent replies "In May." to n1, '
          'then its answer is in n1\'s thread, and nothing goes to GitHub.',
          () async {
            await harbor.world.pages.reply(
              coordinator.token,
              'issue-harbor-5/n1',
              'In May.',
            );

            final snapshot = (await harbor.world.pageViewing(page.id!)).first;

            expect(
              [
                for (final entry in snapshot.thread!)
                  if (entry.kind == PageEntryKind.reply)
                    [entry.note, entry.text],
                ...harbor.github.writes,
              ],
              [
                ['n1', 'In May.'],
              ],
            );
          },
        );

        test(
          'when its agent replies "In May." to n1, '
          "then the coordinator's chat names the answer's place #5 (A755).",
          () async {
            await harbor.world.pages.reply(
              coordinator.token,
              'issue-harbor-5/n1',
              'In May.',
            );

            final named = [
              for (final thread in harbor.world.decisions.answeredIn(
                coordinator.chatId,
              ))
                (thread.title, thread.pageId, thread.note),
            ];

            expect(named, [('#5', page.id, 'n1')]);
          },
        );

        group('when its agent drafts over words of yours (A620),', () {
          /// Its agent's draft [words] on n1, and what it's refused with, if it
          /// is.
          Future<Object?> drafts(String words) => failureOf(
            () => harbor.world.pages.draft(
              coordinator.token,
              'issue-harbor-5/n1',
              words,
            ),
          );

          /// The words of #5's reply that waits, as a device opens it now.
          Future<String?> waiting() async =>
              (await harbor.watchIssue(5)).last.reply?.words;

          test(
            'and your reply "On it." waits, '
            'then the draft is refused, and yours stays.',
            () async {
              await harbor.world.reviews.replyToIssue(
                harbor.projectId,
                5,
                'On it.',
              );

              final refusal = await drafts('We dredge in May.');

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'the owner\'s own reply to #5 waits for Post, and no draft '
                  'replaces that: say yours in your chat',
                ),
              );
              expect(await waiting(), 'On it.');
            },
          );

          test(
            'and "Is it May?" stands in #5\'s box, on its Note side, '
            'then the draft is refused, and none waits.',
            () async {
              await harbor.world.reviews.setIssueDraft(
                harbor.projectId,
                5,
                'Is it May?',
                note: true,
              );

              final refusal = await drafts('We dredge in May.');

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'the owner is writing on #5, and no draft replaces that: say '
                  'yours in your chat',
                ),
              );
              expect(await waiting(), isNull);
            },
          );

          test(
            'and you asked n1 for a draft with your reply "On it." waiting, '
            'then its draft stands in that one\'s place.',
            () async {
              await harbor.world.reviews.replyToIssue(
                harbor.projectId,
                5,
                'On it.',
              );
              await harbor.world.reviews.askIssueDraft(
                harbor.projectId,
                5,
                'n1',
                'Say which day.',
              );

              final refusal = await drafts('We dredge on May 4.');

              expect(refusal, isNull);
              expect(await waiting(), 'We dredge on May 4.');
            },
          );

          test(
            'and you changed your reply since you asked n1 for a draft, to "On it, in May.", '
            'then the draft is refused, and yours stays.',
            () async {
              await harbor.world.reviews.replyToIssue(
                harbor.projectId,
                5,
                'On it.',
              );
              await harbor.world.reviews.askIssueDraft(
                harbor.projectId,
                5,
                'n1',
                'Say which day.',
              );
              await harbor.world.reviews.replyToIssue(
                harbor.projectId,
                5,
                'On it, in May.',
              );

              final refusal = await drafts('We dredge on May 4.');

              expect(refusal, isA<AgentException>());
              expect(await waiting(), 'On it, in May.');
            },
          );
        });

        group('when its agent drafts "We dredge in May." on n1,', () {
          late IssueReply reply;

          setUp(() async {
            await harbor.world.pages.draft(
              coordinator.token,
              'issue-harbor-5/n1',
              'We dredge in May.',
            );
            await until(
              () => glances.last.reply != null,
              what: 'its draft on #5\'s glance',
            );
            reply = glances.last.reply!;
          });

          test('then #5\'s reply is those words, drafted by its chat.', () {
            expect(
              (reply.words, reply.byChatId, reply.by),
              (
                'We dredge in May.',
                coordinator.chatId,
                harbor.world.chats.list.rowOf(coordinator.chatId)!.name,
              ),
            );
          });

          test('then nothing goes to GitHub.', () {
            expect(harbor.github.writes, isEmpty);
          });
        });

        group(
          'when its agent drafts "We dredge in May.", and you change it to "We dredge on May 4." and post it,',
          () {
            late IssueReply changed;

            setUp(() async {
              await harbor.world.pages.draft(
                coordinator.token,
                'issue-harbor-5/n1',
                'We dredge in May.',
              );
              await harbor.world.reviews.replyToIssue(
                harbor.projectId,
                5,
                'We dredge on May 4.',
              );
              await until(
                () => glances.last.reply?.words == 'We dredge on May 4.',
                what: 'your words on #5\'s glance',
              );
              changed = glances.last.reply!;
              await harbor.world.reviews.postIssueReply(
                harbor.projectId,
                5,
                words: 'We dredge on May 4.',
              );
              await until(
                () => glances.last.reply == null,
                what: 'the reply gone from #5\'s glance',
              );
            });

            test('then the reply you changed was yours.', () {
              expect(changed.byChatId, isNull);
            });

            test('then GitHub got your words, once.', () {
              expect(
                [for (final write in harbor.github.writes) write.body],
                [
                  {'body': 'We dredge on May 4.'},
                ],
              );
            });
          },
        );

        group(
          'when its agent drafts "We dredge in May.", you ask n1 for a draft again, "Say which day.", and it drafts "We dredge on May 4.",',
          () {
            late String asked;

            setUp(() async {
              Future<void> drafts(String words) => harbor.world.pages.draft(
                coordinator.token,
                'issue-harbor-5/n1',
                words,
              );
              await drafts('We dredge in May.');
              await harbor.world.reviews.askIssueDraft(
                harbor.projectId,
                5,
                'n1',
                'Say which day.',
              );
              asked = await harbor.world.nextWatch(coordinator);
              await drafts('We dredge on May 4.');
              await until(
                () => glances.last.reply?.words == 'We dredge on May 4.',
                what: 'its second draft on #5\'s glance',
              );
            });

            test(
              'then the ask names the call that drafts it, and the words it\'s to write again.',
              () {
                expect(
                  asked,
                  'issue-harbor-5 page note n2 in n1 · “Say which day.”\n'
                  '  Draft reply: draft it for GitHub with `ruddr note draft '
                  'issue-harbor-5/n1`; it waits for the owner\'s Post reply.\n'
                  '  It takes the place of the one that waits:\n'
                  '  > We dredge in May.',
                );
              },
            );

            test('then one reply waits, the second.', () async {
              final kept = await IssueReplyDraft.db.find(
                sessionBuilder.build(),
                where: (t) => t.projectId.equals(harbor.projectId),
              );

              expect(
                [for (final draft in kept) draft.words],
                ['We dredge on May 4.'],
              );
            });
          },
        );

        test(
          'when its agent drops #5\'s page, '
          'then it\'s refused, and the chat keeps it.',
          () async {
            AgentException? refusal;
            try {
              await harbor.world.pages.drop(
                coordinator.token,
                topic: 'issue-harbor-5',
              );
            } on AgentException catch (error) {
              refusal = error;
            }

            expect(
              (refusal?.kind, harbor.world.pages.rowOf(page.id!)!.chatId),
              (AgentErrorKind.invalid, coordinator.chatId),
            );
          },
        );

        test(
          'when its agent drafts a reply and mira closes #5 on GitHub, '
          'then its reply still waits, saying #5 closed, and n1 stands.',
          () async {
            await harbor.world.pages.draft(
              coordinator.token,
              'issue-harbor-5/n1',
              'We dredge in May.',
            );
            final closed = DateTime.now().toUtc().add(const Duration(days: 1));
            putFive(
              harbor,
              five(
                post: 'Silt fills the north basin.',
                comments: 0,
                updated: closed,
                state: 'closed',
                closed: closed,
              ),
              [],
              at: closed,
            );
            await harbor.readIssuesAgain(issues);
            await until(
              () => !glances.last.open,
              what: '#5 closed on its glance',
            );
            final notes = notesIn(await harbor.world.pageViewing(page.id!));

            expect(
              [
                glances.last.reply?.words,
                glances.last.reply?.closed,
                [for (final note in notes.values) (note.text, note.goneAt)],
              ],
              [
                'We dredge in May.',
                true,
                [('When?', null)],
              ],
            );
          },
        );
      },
    );

    group(
      'Given #5 with tove\'s comment 501, read up to it, your note "Why May?" on the whole issue, your reply "On it." waiting and "Soon." left in its box, and sam/harbor\'s own #5, "Sand the deck",',
      () {
        late HarborPulls harbor;
        late Page page;

        setUp(() async {
          harbor = (await harborWithFive(
            post: 'Silt fills the north basin.',
            comments: {501: 'The dredger is booked.'},
          )).harbor;
          final deck = issueShape(
            repository: HarborPulls.other,
            number: 5,
            title: 'Sand the deck',
            author: 'mira',
            association: 'MEMBER',
            at: december(1),
            updated: december(1),
            comments: 0,
            body: 'Splinters by the hatch.',
          );
          harbor
            ..github.putRepoIssue(HarborPulls.other, deck)
            ..putIssue(
              deck,
              modified: december(1),
              repository: HarborPulls.other,
            );
          page = await harbor.world.reviews.openIssue(harbor.projectId, 5);
          await noteOn(harbor, page, 'issue', 'Why May?');
          await harbor.world.reviews.seenIssue(harbor.projectId, 5, 501);
          await harbor.world.reviews.replyToIssue(
            harbor.projectId,
            5,
            'On it.',
          );
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            5,
            'Soon.',
            note: false,
          );
        });

        group(
          'when harbor\'s folder names sam/harbor as its remote, and you open #5,',
          () {
            late Page forks;
            late IssueGlance glance;

            setUp(() async {
              await harbor.remoteNames(HarborPulls.other);
              forks = await harbor.world.reviews.openIssue(
                harbor.projectId,
                5,
              );
              glance = (await harbor.watchIssue(5)).last;
            });

            test(
              'then it opens a page of its own, sam/harbor\'s, under its owner\'s name, with no note.',
              () {
                expect(
                  [
                    forks.topic,
                    forks.repository,
                    forks.issue,
                    harbor.world.threadAt(forks.folder),
                  ],
                  ['issue-sam-harbor-5', HarborPulls.other, 5, isEmpty],
                );
              },
            );

            test(
              'then its glance is "Sand the deck", with nothing seen, no reply and an empty box.',
              () {
                expect(
                  [
                    glance.title,
                    glance.seenUpTo,
                    glance.reply?.words,
                    glance.draft?.text,
                  ],
                  ['Sand the deck', null, null, ''],
                );
              },
            );
          },
        );

        group(
          'when harbor\'s folder names sam/harbor, you open its #5, and the folder names harbor-dev/harbor again,',
          () {
            late Page again;
            late IssueGlance glance;

            setUp(() async {
              await harbor.remoteNames(HarborPulls.other);
              await harbor.world.reviews.openIssue(harbor.projectId, 5);
              await harbor.remoteNames(repository);
              again = await harbor.world.reviews.openIssue(
                harbor.projectId,
                5,
              );
              glance = (await harbor.watchIssue(5)).last;
            });

            test('then #5 opens its own page again, with your note.', () {
              expect(
                [
                  again.topic,
                  for (final entry in harbor.world.threadAt(again.folder))
                    entry['text'],
                ],
                [page.topic, 'Why May?'],
              );
            });

            test(
              'then its glance is "Dredge the channel", seen up to 501, with your reply and your words in its box.',
              () {
                expect(
                  [
                    glance.title,
                    glance.seenUpTo,
                    glance.reply?.words,
                    glance.draft?.text,
                  ],
                  ['Dredge the channel', 501, 'On it.', 'Soon.'],
                );
              },
            );
          },
        );
      },
    );

    group('Given #5 with tove\'s comments 501 and 502, never read,', () {
      late HarborPulls harbor;
      late List<IssueGlance> glances;

      setUp(() async {
        harbor = (await harborWithFive(
          post: 'Silt fills the north basin.',
          comments: {501: 'The dredger is booked.', 502: 'For May.'},
        )).harbor;
        glances = await harbor.watchIssue(5);
      });

      test(
        'when a device opens it, '
        'then its glance names nothing seen.',
        () {
          expect(glances.last.seenUpTo, isNull);
        },
      );

      test(
        'when you read it up to 502, then up to 501 on another device, and the server restarts, '
        'then its glance says 502.',
        () async {
          await harbor.world.reviews.seenIssue(harbor.projectId, 5, 502);
          await harbor.world.reviews.seenIssue(harbor.projectId, 5, 501);
          await harbor.restart();

          final after = await harbor.watchIssue(5);

          expect(after.last.seenUpTo, 502);
        },
      );

      test(
        'when you read it up to 501, '
        'then a device showing it is told 501.',
        () async {
          await harbor.world.reviews.seenIssue(harbor.projectId, 5, 501);
          await until(
            () => glances.last.seenUpTo != null,
            what: 'your place on #5\'s glance',
          );

          expect(glances.last.seenUpTo, 501);
        },
      );
    });

    group(
      'Given "Look at " and gauge.png left in #5\'s box, on its Note side, two days ago,',
      () {
        late HarborPulls harbor;
        late File picture;
        late String id;

        setUp(() async {
          harbor = (await harborWithFive(
            post: 'Silt fills the north basin.',
          )).harbor;
          final images = harbor.world.images;
          id = images.putUp(pngImage('gauge.png'));
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            5,
            'Look at ',
            note: true,
            images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
          );
          picture = File(images.pathIn(ImageFolder.drafts, id));
          await picture.setLastModified(
            DateTime.now().subtract(const Duration(days: 2)),
          );
        });

        test(
          'when the server restarts, '
          'then its box holds the picture in its place.',
          () async {
            await harbor.restart();

            final after = await harbor.watchIssue(5);

            final held = after.last.draft!.images!.single;
            expect((held.id, held.at), (id, 8));
          },
        );

        test(
          'when you turn it to Comment and it becomes your reply, for Post, '
          'then it\'s refused, and the box holds them still (A620).',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Look at ',
              note: false,
              images: [DraftImage(id: id, name: 'gauge.png', at: 8)],
            );

            final refusal = await failureOf(
              () => reviews.replyToIssueFromBox(harbor.projectId, 5),
            );

            final glance = (await harbor.watchIssue(5)).last;
            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'GitHub takes no pictures from here. Remove the picture, then post.',
              ),
            );
            expect(
              (glance.reply, glance.draft!.text, glance.draft!.images!.length),
              (null, 'Look at ', 1),
            );
          },
        );

        test(
          'when the pictures no draft holds are removed, '
          'then its own stays.',
          () async {
            final drafts = PlaceDrafts(
              withSession: harbor.world.chats.withSession,
              agents: harbor.world.chats.agents,
              chatOfThread: (_) => null,
              issuePictures: harbor.world.reviews.issuePictures,
              images: harbor.world.images,
            );
            addTearDown(drafts.close);
            await drafts.start();

            await drafts.clean();

            expect(picture.existsSync(), isTrue);
          },
        );
      },
    );

    group(
      'Given "Is it May?" left in #5\'s box, on its Note side, and a device showing #5,',
      () {
        late HarborPulls harbor;
        late List<IssueGlance> glances;

        setUp(() async {
          harbor = (await harborWithFive(
            post: 'Silt fills the north basin.',
          )).harbor;
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            5,
            'Is it May?',
            note: true,
          );
          glances = await harbor.watchIssue(5);
        });

        test(
          'when the server restarts, '
          'then its box holds them, on its Note side.',
          () async {
            await harbor.restart();

            final after = await harbor.watchIssue(5);

            expect(
              (
                after.last.draft?.text,
                after.last.draft?.version,
                after.last.draftNote,
              ),
              ('Is it May?', 1, true),
            );
          },
        );

        test(
          'when you move them to its Comment side on another device, '
          'then the first is told them there, numbered 2.',
          () async {
            await harbor.world.reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Is it May?',
              note: false,
            );
            await until(
              () => glances.last.draft?.version == 2,
              what: 'the box\'s words told again',
            );

            expect(
              (glances.last.draft?.text, glances.last.draftNote),
              ('Is it May?', false),
            );
          },
        );

        test(
          'when you move them to its Comment side and keep them as your reply, naming that draft, and nothing more comes from your device, '
          'then its box is empty on every device, and your reply waits for Post (A784).',
          () async {
            final reviews = harbor.world.reviews;
            final typed = await reviews.setIssueDraft(
              harbor.projectId,
              5,
              'Is it May?',
              note: false,
            );
            await reviews.replyToIssue(
              harbor.projectId,
              5,
              'Is it May?',
              joins: true,
              takes: typed.version,
            );
            await until(
              () => glances.last.draft?.version == 3,
              what: 'the box told again',
            );

            expect(
              (glances.last.draft?.text, glances.last.reply?.words),
              ('', 'Is it May?'),
            );
          },
        );

        test(
          'when you note them on the whole issue, '
          'then its box is empty on every device.',
          () async {
            final page = await harbor.world.reviews.openIssue(
              harbor.projectId,
              5,
            );
            await noteOn(harbor, page, 'issue', 'Is it May?');
            await until(
              () => glances.last.draft?.version == 2,
              what: 'the box\'s words told again',
            );

            expect(
              (glances.last.draft?.text, glances.last.draftNote),
              ('', false),
            );
          },
        );

        test(
          'when you note its post, "How deep?", '
          'then its box keeps them.',
          () async {
            final page = await harbor.world.reviews.openIssue(
              harbor.projectId,
              5,
            );
            await noteOn(harbor, page, 'post', 'How deep?');

            final after = await harbor.watchIssue(5);

            expect(after.last.draft?.text, 'Is it May?');
          },
        );

        test(
          'when you post another reply, "On it.", '
          'then its box keeps them, as they\'re for your agent.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(harbor.projectId, 5, 'On it.');
            await reviews.postIssueReply(harbor.projectId, 5, words: 'On it.');

            final after = await harbor.watchIssue(5);

            expect(after.last.draft?.text, 'Is it May?');
          },
        );
      },
    );

    group(
      'Given "We dredge in May." left in #5\'s box, on its Comment side,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = (await harborWithFive(
            post: 'Silt fills the north basin.',
          )).harbor;
          await harbor.world.reviews.setIssueDraft(
            harbor.projectId,
            5,
            'We dredge in May.',
            note: false,
          );
        });

        test(
          'when you post them, '
          'then its box is empty, and no reply waits.',
          () async {
            final reviews = harbor.world.reviews;
            await reviews.replyToIssue(
              harbor.projectId,
              5,
              'We dredge in May.',
            );
            await reviews.postIssueReply(
              harbor.projectId,
              5,
              words: 'We dredge in May.',
            );

            final after = await harbor.watchIssue(5);

            expect((after.last.draft?.text, after.last.reply), ('', null));
          },
        );
      },
    );

    test(
      'Given #5 worked on by harbor\'s coordinator, whose agent drafted "In spring.", and "We dredge in May." left in #5\'s box since, on its Comment side, '
      'when you post its draft, '
      'then its box keeps your own words, which you didn\'t post.',
      () async {
        final harbor = (await harborWithFive(
          post: 'Silt fills the north basin.',
        )).harbor;
        final coordinator = await harbor.world.coordinatorInRepository(
          harbor.checkout,
        );
        final reviews = harbor.world.reviews;
        await reviews.noteIssueTo(
          harbor.projectId,
          5,
          coordinator.chatId,
          const FirstNote(element: 'post', text: 'When?'),
        );
        await harbor.world.pages.draft(
          coordinator.token,
          'issue-harbor-5/n1',
          'In spring.',
        );
        await reviews.setIssueDraft(
          harbor.projectId,
          5,
          'We dredge in May.',
          note: false,
        );

        await reviews.postIssueReply(harbor.projectId, 5, words: 'In spring.');

        final after = await harbor.watchIssue(5);
        expect(after.last.draft?.text, 'We dredge in May.');
      },
    );

    group(
      'Given "We dredge" typed in the box of harbor\'s issue #5 on the phone and held by a network that went silent, and "We dredge in May." typed on ten minutes ago,',
      () {
        late HarborPulls harbor;

        setUp(() async {
          harbor = (await harborWithFive(
            post: 'Silt fills the north basin.',
          )).harbor;
        });

        Future<ChatDraft> firstComes() => harbor.world.reviews.setIssueDraft(
          harbor.projectId,
          5,
          'We dredge',
          note: false,
          typed: (
            ago: null,
            over: null,
            write: DraftWrite(device: 'phone', count: 1),
          ),
        );

        Future<ChatDraft> secondComes() => harbor.world.reviews.setIssueDraft(
          harbor.projectId,
          5,
          'We dredge in May.',
          note: false,
          typed: (
            ago: const Duration(minutes: 10),
            over: null,
            write: DraftWrite(device: 'phone', count: 2),
          ),
        );

        test(
          'when the first comes, the server restarts, and the second comes, '
          'then the box holds "We dredge in May.".',
          () async {
            await firstComes();
            await harbor.restart();
            await secondComes();

            final after = await harbor.watchIssue(5);
            expect(after.last.draft?.text, 'We dredge in May.');
          },
        );

        test(
          'when the second comes, and then the first, '
          'then the box holds "We dredge in May.".',
          () async {
            await secondComes();
            await firstComes();

            final after = await harbor.watchIssue(5);
            expect(after.last.draft?.text, 'We dredge in May.');
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
