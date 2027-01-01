import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt, claudeReply;
import '../chats/support/fake_clock.dart';
import '../chats/support/link_lines.dart';
import '../github/support/fake_github.dart' show gitHubTime;
import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/disk_folders.dart' show scratchFolder;
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_ons.dart';
import 'support/review_repos.dart' show gitIn;

/// What a chat is on, on GitHub (S1027; review.md, *What a chat is on*; design
/// page 161, `#what`): its pull requests, each with the issues it closes, and its
/// other issues, newest first, each once. GitHub is a stand-in signed in as sam,
/// you, with made-up issues and pull requests of harbor-dev/harbor.
void main() {
  withServerpod('What a chat is on', (sessionBuilder, _) {
    /// Noon of [day], December 2026.
    DateTime december(int day) => DateTime.utc(2026, 12, day, 12);

    /// harbor, its chats' services on, on the clock [now] when given, GitHub asked
    /// again every [pullEvery] (mechanics only).
    Future<HarborPulls> harborOn({
      DateTime Function()? now,
      Duration pullEvery = const Duration(hours: 1),
    }) => harborPulls(
      sessionBuilder,
      typesNotes: true,
      now: now,
      pullEvery: pullEvery,
    );

    /// Puts issue [number] of harbor, [title], opened by [author], mira unless
    /// given, on [at], on GitHub, closed at [closed] when given (mechanics only).
    void putIssue(
      HarborPulls harbor,
      int number,
      String title, {
      required DateTime at,
      DateTime? closed,
      String author = 'mira',
    }) => harbor.putIssueWhole({
      ...issueShape(
        repository: HarborPulls.repository,
        number: number,
        title: title,
        author: author,
        association: 'MEMBER',
        state: closed == null ? 'open' : 'closed',
        at: at,
        updated: closed,
      ),
      'closed_at': closed == null ? null : gitHubTime(closed),
    });

    /// Your open PR [number] of harbor, [title], from the branch pr-[number],
    /// opened on [at], described by [body].
    HarborPull yours(
      int number,
      String title, {
      required DateTime at,
      String? body,
    }) => HarborPull(
      number,
      title: title,
      author: 'sam',
      association: 'OWNER',
      body: body,
      at: at,
      writes: {'lib/pull_$number.dart': 'moor\n'},
    );

    /// tove's open PR [number] of harbor, [title], opened on [at].
    HarborPull toves(int number, String title, {required DateTime at}) =>
        HarborPull(
          number,
          title: title,
          author: 'tove',
          association: 'CONTRIBUTOR',
          at: at,
          writes: {'lib/pull_$number.dart': 'moor\n'},
        );

    /// A chat in harbor's own folder, its record holding [lines], and that
    /// record's path (mechanics only).
    Future<({Teammate chat, String record})> chatWith(
      HarborPulls harbor,
      List<String> lines, {
      required String session,
    }) async {
      final chat = await harbor.world.coordinatorInRepository(harbor.checkout);
      final record = await harbor.world.recordFor(
        chat,
        lines,
        session: session,
      );
      return (chat: chat, record: record);
    }

    /// harbor's folder on main, with nothing of its chats' there (mechanics
    /// only).
    Future<void> onMain(HarborPulls harbor) =>
        gitIn(harbor.checkout, ['checkout', '-q', 'main']);

    group(
      'Given your open PR #11 "Dredge it", from the branch that a chat\'s folder is on, and harbor\'s pull requests as they were last read,',
      () {
        late HarborPulls harbor;
        late Teammate chat;
        late String record;

        setUp(() async {
          harbor = await harborOn();
          await harbor.put([
            yours(11, 'Dredge it', at: december(2)),
          ], updated: december(2));
          await harbor.readOnce();
          (:chat, :record) = await chatWith(
            harbor,
            const [],
            session: 's1027-wrote',
          );
        });

        test(
          'when a device shows the chat, '
          'then it is on #11, which leads.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [11]);

            expect(linesOn(told.last), ['#11 Dredge it · open · leads']);
          },
        );

        test(
          'when a device shows the chat, and its folder moves to main as its turn ends, '
          'then it is on nothing.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [11]);
            await onMain(harbor);
            await harbor.world.working(chat, record, 'Back to main.');
            await harbor.world.turnEnds(chat, record);
            await untilOn(told);

            expect(linesOn(told.last), isEmpty);
          },
        );
      },
    );

    group(
      'Given tove\'s open PR #12 "Moor the ferry" under review in a chat,',
      () {
        late HarborPulls harbor;
        late Teammate chat;
        late Page review;

        setUp(() async {
          harbor = await harborOn();
          await harbor.put([
            toves(12, 'Moor the ferry', at: december(3)),
          ], updated: december(3));
          await onMain(harbor);
          (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-reviews',
          );
          review = await harbor.world.reviews.openPull(harbor.projectId, 12);
          await harbor.world.reviews.giveTo(
            review.id!,
            chat.chatId,
            'Review #12.',
          );
        });

        test(
          'when a device shows the chat, '
          'then it is on #12, which opens that review.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [12]);
            final pull = told.last.pulls.single;

            expect(
              [pull.title, pull.pageId, pull.linked],
              ['Moor the ferry', review.id, false],
            );
          },
        );

        test(
          'when a device shows the chat, and you undo the review there, '
          'then it is on nothing.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [12]);
            await harbor.world.reviews.takeBack(review.id!);
            await untilOn(told);

            expect(linesOn(told.last), isEmpty);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #6 "Paint the hull", which you started in a chat,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 6, 'Paint the hull', at: december(1));
          await harbor.put(const [], updated: december(1));
          (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-started',
          );
          await harbor.watchIssues();
          await harbor.world.reviews.giveIssueTo(
            harbor.projectId,
            6,
            chat.chatId,
            'Work on #6.',
          );
        });

        test(
          'when a device shows the chat, '
          'then it is on #6, and is the one on it.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, issues: [6]);
            final issue = told.last.issues.single;

            expect(
              [issueLine(issue), issue.onChatId],
              ['#6 Paint the hull · open', chat.chatId],
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", and your open PR #11 "Dredge it", which closes it, from the branch that a chat\'s folder is on,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 5, 'Dredge the channel', at: december(1));
          await harbor.put([
            yours(11, 'Dredge it', at: december(2), body: 'Closes #5.'),
          ], updated: december(2));
          await harbor.readOnce();
          (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-closes',
          );
        });

        test(
          'when a device shows the chat, '
          'then #5 hangs from #11, and stands nowhere else.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open != null,
              what: '#5 as it stands',
            );

            expect(linesOn(told.last), [
              '#11 Dredge it · open · leads',
              '  #5 Dredge the channel · open',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat in which you wrote the addresses of harbor\'s open issue #7 "Mend the pier" and of tove\'s open PR #12 "Moor the ferry",',
      () {
        late HarborPulls harbor;
        late Teammate chat;
        late String record;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          await harbor.put([
            toves(12, 'Moor the ferry', at: december(3)),
          ], updated: december(3));
          await onMain(harbor);
          (:chat, :record) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'Look at https://github.com/harbor-dev/harbor/issues/7, and at '
                  'https://github.com/harbor-dev/harbor/pull/12.',
              december(4),
            ),
          ], session: 's1027-links');
        });

        test(
          'when a device shows the chat, '
          'then it is on both, linked by you, each as GitHub has it.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [12], issues: [7]);

            expect(linesOn(told.last), [
              '#12 Moor the ferry · open · leads · linked by you',
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );

        group('when you take #7 off it,', () {
          late List<ChatOn> told;
          late List<ChatOn> next;

          setUp(() async {
            told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [12], issues: [7]);
            await harbor.world.reviews.unlink(
              chat.chatId,
              HarborPulls.repository,
              7,
            );
            await untilOn(told, pulls: [12]);
            next = await followingOn(harbor.world, chat.chatId);
          });

          test('then it is on #12 alone.', () {
            expect(linesOn(told.last), [
              '#12 Moor the ferry · open · leads · linked by you',
            ]);
          });

          test('then a device that shows it next finds #12 alone.', () {
            expect(linesOn(next.first), [
              '#12 Moor the ferry · open · leads · linked by you',
            ]);
          });
        });

        test(
          'when you take #7 off it, and write its address there again, '
          'then it is on #7 again.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [12], issues: [7]);
            await harbor.world.reviews.unlink(
              chat.chatId,
              HarborPulls.repository,
              7,
            );
            await untilOn(told, pulls: [12]);
            await appendLines(record, [
              claudePrompt(
                'again',
                'Back to https://github.com/harbor-dev/harbor/issues/7.',
                DateTime.now().toUtc().add(const Duration(minutes: 1)),
              ),
            ]);
            await untilOn(told, pulls: [12], issues: [7]);

            expect(
              issueLine(told.last.issues.single),
              '#7 Mend the pier · open · linked by you',
            );
          },
        );
      },
    );

    group(
      'Given a chat in which you linked harbor\'s open issue #7, which a device showed on it,',
      () {
        late HarborPulls harbor;
        late Teammate chat;
        late StreamSubscription<ChatOn> watching;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
          ], session: 's1027-off');
          final told = <ChatOn>[];
          watching = harbor.world.reviews.chatOn(chat.chatId).listen(told.add);
          addTearDown(watching.cancel);
          await until(
            () => told.lastOrNull?.issues.isNotEmpty ?? false,
            what: '#7 on the chat',
          );
        });

        test(
          'when you take #7 off it, and the device leaves at once, '
          'then the first that the next device is told has none.',
          () async {
            await harbor.world.reviews.unlink(
              chat.chatId,
              HarborPulls.repository,
              7,
            );
            await watching.cancel();
            final next = await followingOn(harbor.world, chat.chatId);

            expect(linesOn(next.first), isEmpty);
          },
        );

        test(
          'when the device leaves, and you take #7 off the chat, '
          'then the first that the next device is told has none.',
          () async {
            await watching.cancel();
            await harbor.world.reviews.unlink(
              chat.chatId,
              HarborPulls.repository,
              7,
            );
            final next = await followingOn(harbor.world, chat.chatId);

            expect(linesOn(next.first), isEmpty);
          },
        );
      },
    );

    group(
      'Given your open PR #11 "Dredge it", from the branch that a chat\'s folder is on, and harbor\'s open issue #7 "Mend the pier", which you linked in that chat, whose record is long to read,',
      () {
        late HarborPulls harbor;
        late Teammate chat;
        late Completer<void> isRead;

        setUp(() async {
          harbor = await harborOn();
          await harbor.put([
            yours(11, 'Dredge it', at: december(2)),
          ], updated: december(2));
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          await harbor.readOnce();
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
          ], session: 's1050-long');
          isRead = longToRead(harbor.world);
        });

        test(
          'when a device shows the chat, that record still being read, '
          'then it is on #11 already.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [11]);

            expect(linesOn(told.last), ['#11 Dredge it · open · leads']);
          },
        );

        test(
          'when a device shows the chat, and that record is read, '
          'then it is on both.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [11]);
            isRead.complete();
            await untilOn(told, pulls: [11], issues: [7]);

            expect(linesOn(told.last), [
              '#11 Dredge it · open · leads',
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat on harbor\'s open issue #7 "Mend the pier", which you linked and a device showed on it, whose record is long to read since, with the address of #8 "Oil the crane" in it,',
      () {
        late HarborPulls harbor;
        late Teammate chat;
        late Completer<void> isRead;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          putIssue(harbor, 8, 'Oil the crane', at: december(2));
          final String record;
          (:chat, :record) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
          ], session: 's1050-off');
          final before = <ChatOn>[];
          final watching = harbor.world.reviews
              .chatOn(chat.chatId)
              .listen(before.add);
          addTearDown(watching.cancel);
          await until(
            () => before.lastOrNull?.issues.isNotEmpty ?? false,
            what: '#7 on the chat',
          );
          await watching.cancel();
          isRead = longToRead(harbor.world);
          await appendLines(record, [
            claudePrompt(
              'links-another',
              'https://github.com/harbor-dev/harbor/issues/8',
              december(5),
            ),
          ]);
        });

        /// What a device that shows the chat is told, #7 taken off it at once
        /// (mechanics only).
        Future<List<ChatOn>> takenOff() async {
          final told = await followingOn(harbor.world, chat.chatId);
          await untilDone(
            harbor.world.reviews.unlink(
              chat.chatId,
              HarborPulls.repository,
              7,
            ),
            '#7 to be taken off',
          );
          return told;
        }

        test(
          'when a device shows the chat, and you take #7 off it with that record still being read, '
          'then it was on #7, and is on nothing.',
          () async {
            final told = await takenOff();

            expect(
              [linesOn(told.first), linesOn(told.last)],
              [
                ['#7 Mend the pier · open · linked by you'],
                isEmpty,
              ],
            );
          },
        );

        test(
          'when a device shows the chat, you take #7 off it, and that record is read after, '
          'then it is on #8 alone.',
          () async {
            final told = await takenOff();
            isRead.complete();
            await untilOn(told, issues: [8]);

            expect(linesOn(told.last), [
              '#8 Oil the crane · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat of no project in which you linked harbor\'s open issue #7 "Mend the pier" and tove\'s open PR #12 "Moor the ferry",',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborPulls(
            sessionBuilder,
            typesNotes: true,
            home: await scratchFolder('home'),
          );
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          await harbor.put([
            toves(12, 'Moor the ferry', at: december(3)),
          ], updated: december(3));
          chat = await harbor.world.coordinatorInNoProject();
          await harbor.world.recordFor(chat, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7 and '
                  'https://github.com/harbor-dev/harbor/pull/12',
              december(4),
            ),
          ], session: 's1027-no-project');
        });

        test(
          'when a device shows it, '
          'then it is on both, each as GitHub has it.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.isNotEmpty && on.issues.isNotEmpty,
              what: 'both on the chat',
            );

            expect(linesOn(told.last), [
              '#12 Moor the ferry · open · leads · linked by you',
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given your open PR #11 "Dredge it" of harbor, which closes sam/harbor\'s open issue #5 "Chart the reef", from the branch that a chat\'s folder is on,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          harbor.putIssueWhole(
            issueShape(
              repository: HarborPulls.other,
              number: 5,
              title: 'Chart the reef',
              at: december(1),
            ),
            repository: HarborPulls.other,
          );
          await harbor.put([
            yours(
              11,
              'Dredge it',
              at: december(2),
              body: 'Closes sam/harbor#5.',
            ),
          ], updated: december(2));
          await harbor.readOnce();
          (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-elsewhere',
          );
        });

        test(
          'when a device shows the chat, '
          'then that #5 hangs from #11, by its repository.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open != null,
              what: '#5 as it stands',
            );
            final issue = told.last.pulls.single.issues.single;

            expect(
              [issue.repository, issueLine(issue)],
              ['sam/harbor', '#5 Chart the reef · open'],
            );
          },
        );

        test(
          'when a device shows the chat, and you give it #11\'s review, '
          'then that #5 hangs from #11 still.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            final review = await harbor.world.reviews.openPull(
              harbor.projectId,
              11,
            );
            await harbor.world.reviews.giveTo(
              review.id!,
              chat.chatId,
              'Review #11.',
            );
            await untilTold(
              told,
              (on) => switch (on.pulls.firstOrNull) {
                ChatPull(pageId: _?, issues: [final issue]) =>
                  issue.open != null,
                _ => false,
              },
              what: '#5 under #11, whose review is open',
            );

            expect(
              told.last.pulls.single.issues.single.repository,
              'sam/harbor',
            );
          },
        );
      },
    );

    group(
      'Given a chat whose agent opened harbor\'s issue #8 "Oil the crane" with gh, and PR #13 "Oil it", which no list here was read since,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(
            harbor,
            8,
            'Oil the crane',
            at: december(4),
            author: 'sam',
          );
          await harbor.put([
            yours(13, 'Oil it', at: december(5)),
          ], updated: december(5));
          await onMain(harbor);
          (:chat, record: _) = await chatWith(harbor, [
            claudeToolUse('toolu_issue', 'Bash', {
              'command':
                  'cd lib\ngh issue create --title "Oil the crane" --body ""',
            }, december(4)),
            claudeOutput(
              'issue-made',
              'toolu_issue',
              'https://github.com/harbor-dev/harbor/issues/8',
              december(4),
            ),
            claudeToolUse('toolu_pull', 'Bash', {
              'command': 'gh pr create --title "Oil it" --body ""',
            }, december(5)),
            claudeOutput(
              'pull-made',
              'toolu_pull',
              'https://github.com/harbor-dev/harbor/pull/13',
              december(5),
            ),
          ], session: 's1027-opened');
        });

        test(
          'when a device shows the chat, '
          'then it is on both, #8 as opened there.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, pulls: [13], issues: [8]);

            expect(linesOn(told.last), [
              '#13 Oil it · open · leads',
              '#8 Oil the crane · open · opened here',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat whose agent, in one call at noon on December 4, opened harbor\'s issue #8 "Oil the crane" with gh, then read #9 "Sweep the quay", which you opened on December 1,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(
            harbor,
            8,
            'Oil the crane',
            at: december(4),
            author: 'sam',
          );
          putIssue(
            harbor,
            9,
            'Sweep the quay',
            at: december(1),
            author: 'sam',
          );
          (:chat, record: _) = await chatWith(harbor, [
            claudeToolUse('toolu_both', 'Bash', {
              'command':
                  'gh issue create --title "Oil the crane" --body "" && '
                  'gh issue view 9 --json url -q .url',
            }, december(4)),
            claudeOutput(
              'both',
              'toolu_both',
              'https://github.com/harbor-dev/harbor/issues/8\n'
                  'https://github.com/harbor-dev/harbor/issues/9',
              december(4),
            ),
          ], session: 's1027-opened-then-read');
        });

        test(
          'when a device shows the chat, '
          'then it is on #8 alone.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.issues.isNotEmpty,
              what: 'what its agent opened',
            );

            expect(linesOn(told.last), [
              '#8 Oil the crane · open · opened here',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat whose agent, in one call at noon on December 4, read harbor\'s issue #9 "Sweep the quay", which you opened on December 1, then opened #8 "Oil the crane" with gh,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(
            harbor,
            8,
            'Oil the crane',
            at: december(4),
            author: 'sam',
          );
          putIssue(
            harbor,
            9,
            'Sweep the quay',
            at: december(1),
            author: 'sam',
          );
          (:chat, record: _) = await chatWith(harbor, [
            claudeToolUse('toolu_both', 'Bash', {
              'command':
                  'gh issue view 9 --json url -q .url && '
                  'gh issue create --title "Oil the crane" --body ""',
            }, december(4)),
            claudeOutput(
              'both',
              'toolu_both',
              'https://github.com/harbor-dev/harbor/issues/9\n'
                  'https://github.com/harbor-dev/harbor/issues/8',
              december(4),
            ),
          ], session: 's1027-read-then-opened');
        });

        test(
          'when a device shows the chat, '
          'then it is on #8 alone.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.issues.isNotEmpty,
              what: 'what its agent opened',
            );

            expect(linesOn(told.last), [
              '#8 Oil the crane · open · opened here',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat in which you linked harbor\'s issue #7 "Mend the pier", and whose agent\'s gh issue create failed at noon on December 4, in a call that then read #9 "Sweep the quay", which you opened an hour before,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          putIssue(
            harbor,
            9,
            'Sweep the quay',
            at: december(4).subtract(const Duration(hours: 1)),
            author: 'sam',
          );
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
            claudeToolUse('toolu_failed', 'Bash', {
              'command':
                  'gh issue create --title "Oil the crane" --body ""; '
                  'gh issue view 9 --json url -q .url',
            }, december(4)),
            claudeOutput(
              'failed',
              'toolu_failed',
              'GraphQL: something went wrong\n'
                  'https://github.com/harbor-dev/harbor/issues/9',
              december(4),
            ),
          ], session: 's1027-failed');
        });

        test(
          'when a device shows the chat, '
          'then it is on #7 alone.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.issues.any((issue) => issue.title != null),
              what: '#7 as GitHub has it',
            );

            expect(linesOn(told.last), [
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat in which you linked harbor\'s issue #7 "Mend the pier", and whose agent\'s call at noon on December 4, with gh issue create in it, printed #9 "Sweep the quay", which tove opened as it ran,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          putIssue(
            harbor,
            9,
            'Sweep the quay',
            at: december(4),
            author: 'tove',
          );
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
            claudeToolUse('toolu_other', 'Bash', {
              'command':
                  'gh issue create --title "Oil the crane" --body ""; '
                  'gh issue list --json url -q ".[].url"',
            }, december(4)),
            claudeOutput(
              'other',
              'toolu_other',
              'https://github.com/harbor-dev/harbor/issues/9',
              december(4),
            ),
          ], session: 's1027-another-login');
        });

        test(
          'when a device shows the chat, '
          'then it is on #7 alone.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.issues.any((issue) => issue.title != null),
              what: '#7 as GitHub has it',
            );

            expect(linesOn(told.last), [
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given a Codex chat whose turn began at noon on December 4, in which one command opened harbor\'s issue #8 "Oil the crane" with gh a minute in and ran on for five more, while another, whose own gh issue create failed, began after it, ended first and printed #9 "Sweep the quay", which you opened on December 1,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          /// [minutes] after noon of December 4.
          DateTime past(int minutes) =>
              december(4).add(Duration(minutes: minutes));
          harbor = await harborOn();
          putIssue(harbor, 8, 'Oil the crane', at: past(1), author: 'sam');
          putIssue(
            harbor,
            9,
            'Sweep the quay',
            at: december(1),
            author: 'sam',
          );
          chat = await coordinatorIn(
            harbor.world.chats,
            cwd: harbor.checkout,
            kind: AgentKind.codex,
          );
          const opens =
              'gh issue create --title "Oil the crane" --body "" && make docs';
          const fails =
              'gh issue create --title "Oil it"; '
              'gh issue view 9 --json url -q .url';
          await harbor.world.recordFor(chat, [
            codexTurn(past(0)),
            codexCall('call_opens', opens, past(1)),
            codexCall('call_fails', fails, past(4)),
            codexCommand(
              'exec-fails',
              fails,
              'https://github.com/harbor-dev/harbor/issues/9\n',
              past(5),
              session: '40102',
            ),
            codexCommand(
              'exec-opens',
              opens,
              'https://github.com/harbor-dev/harbor/issues/8\n',
              past(6),
              session: '40101',
            ),
          ], session: 's1027-codex-at-once');
        });

        test(
          'when a device shows the chat, '
          'then it is on #8 alone.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.issues.isNotEmpty,
              what: 'what its agent opened',
            );

            expect(linesOn(told.last), [
              '#8 Oil the crane · open · opened here',
            ]);
          },
        );
      },
    );

    group(
      'Given a chat whose agent opened harbor\'s issues #8 "Oil the crane" and #10 "Tar the ropes" with gh in one call at noon on December 4,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(
            harbor,
            8,
            'Oil the crane',
            at: december(4),
            author: 'sam',
          );
          putIssue(
            harbor,
            10,
            'Tar the ropes',
            at: december(4),
            author: 'sam',
          );
          (:chat, record: _) = await chatWith(harbor, [
            claudeToolUse('toolu_two', 'Bash', {
              'command':
                  'gh issue create --title "Oil the crane" --body ""\n'
                  'gh issue create --title "Tar the ropes" --body ""',
            }, december(4)),
            claudeOutput(
              'two',
              'toolu_two',
              'https://github.com/harbor-dev/harbor/issues/8\n'
                  'https://github.com/harbor-dev/harbor/issues/10',
              december(4),
            ),
          ], session: 's1027-opened-two');
        });

        test(
          'when a device shows the chat, '
          'then it is on both, as opened there.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.issues.isNotEmpty,
              what: 'what its agent opened',
            );

            expect(linesOn(told.last), [
              '#10 Tar the ropes · open · opened here',
              '#8 Oil the crane · open · opened here',
            ]);
          },
        );
      },
    );

    group(
      'Given it is noon on December 10, and a chat on tove\'s open PR #12 "Moor the ferry", which you linked, whose agent opened harbor\'s issue #8 "Oil the crane" with gh, shown on a device while GitHub answers no question,',
      () {
        late DateTime clock;
        late HarborPulls harbor;
        late List<ChatOn> told;

        setUp(() async {
          clock = december(10);
          harbor = await harborOn(
            now: () => clock,
            pullEvery: const Duration(milliseconds: 200),
          );
          putIssue(
            harbor,
            8,
            'Oil the crane',
            at: december(4),
            author: 'sam',
          );
          await harbor.put([
            toves(12, 'Moor the ferry', at: december(3)),
          ], updated: december(3));
          await onMain(harbor);
          final (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/pull/12',
              december(4),
            ),
            claudeToolUse('toolu_issue', 'Bash', {
              'command': 'gh issue create --title "Oil the crane" --body ""',
            }, december(4)),
            claudeOutput(
              'issue-made',
              'toolu_issue',
              'https://github.com/harbor-dev/harbor/issues/8',
              december(4),
            ),
          ], session: 's1027-no-answer');
          harbor.github.stops = (question, _) => question == 'PullCards';
          told = await followingOn(harbor.world, chat.chatId);
          await untilOn(told, pulls: [12]);
        });

        test('then it is not on #8 yet.', () {
          expect(told.last.issues, isEmpty);
        });

        test(
          'when GitHub answers again, and a minute goes by, '
          'then it is on #8 too, as opened there.',
          () async {
            harbor.github.stops = null;
            clock = clock.add(const Duration(minutes: 1));
            await untilOn(told, pulls: [12], issues: [8]);

            expect(
              issueLine(told.last.issues.single),
              '#8 Oil the crane · open · opened here',
            );
          },
        );
      },
    );

    group(
      'Given harbor\'s open issues #5 "Dredge the channel" and #6 "Chart the reef", and your open PR #11 into the branch "next", from the branch that a chat\'s folder is on, whose description closes #5, and to which #6 is linked by hand on GitHub,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 5, 'Dredge the channel', at: december(1));
          putIssue(harbor, 6, 'Chart the reef', at: december(1));
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'sam',
              association: 'OWNER',
              body: 'Closes #5.',
              into: 'next',
              linked: const ['harbor-dev/harbor#6'],
              at: december(2),
            ),
          ], updated: december(2));
          await harbor.readOnce();
          (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-by-hand',
          );
        });

        test(
          'when a device shows the chat, '
          'then #6 alone hangs from #11, as GitHub has it.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open != null,
              what: 'what #11 closes',
            );

            expect(linesOn(told.last), [
              '#11 Dredge it · open · leads',
              '  #6 Chart the reef · open',
            ]);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issues #7 and #9, and a chat in which you linked #7, and whose agent wrote #9\'s number and its address, and listed it with gh,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          putIssue(harbor, 9, 'Sweep the quay', at: december(1));
          await harbor.put(const [], updated: december(1));
          (:chat, record: _) = await chatWith(harbor, [
            claudeReply(
              'mentions',
              'It is like #9, https://github.com/harbor-dev/harbor/issues/9.',
              december(4),
              tokens: 20000,
            ),
            claudeToolUse('toolu_list', 'Bash', {
              'command': 'gh issue view 9 --json url -q .url',
            }, december(4)),
            claudeOutput(
              'listed',
              'toolu_list',
              'https://github.com/harbor-dev/harbor/issues/9',
              december(4),
            ),
            claudePrompt(
              'links',
              'No, see https://github.com/harbor-dev/harbor/issues/7.',
              december(5),
            ),
          ], session: 's1027-mentions');
        });

        test(
          'when a device shows the chat, '
          'then it is on #7 alone.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, issues: [7]);

            expect(linesOn(told.last), [
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issue #5, your open PR #11, which closes it, from the branch that a chat\'s folder is on, and a chat that has #11\'s review and #5 from you, in which you wrote both addresses,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 5, 'Dredge the channel', at: december(1));
          await harbor.put([
            yours(11, 'Dredge it', at: december(2), body: 'Closes #5.'),
          ], updated: december(2));
          await harbor.readOnce();
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/pull/11 closes '
                  'https://github.com/harbor-dev/harbor/issues/5.',
              december(4),
            ),
          ], session: 's1027-twice');
          await harbor.watchIssues();
          await harbor.world.reviews.giveIssueTo(
            harbor.projectId,
            5,
            chat.chatId,
            'Work on #5.',
          );
          final review = await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          );
          await harbor.world.reviews.giveTo(
            review.id!,
            chat.chatId,
            'Review #11.',
          );
        });

        test(
          'when a device shows the chat, '
          'then each is there once, and neither is yours to take off.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open != null,
              what: '#5 as it stands',
            );

            expect(
              [
                for (final pull in told.last.pulls)
                  (
                    pull.number,
                    pull.linked,
                    pull.issues.single.number,
                    pull.issues.single.linked,
                  ),
                for (final issue in told.last.issues) issue.number,
              ],
              [(11, false, 5, false)],
            );
          },
        );
      },
    );

    group(
      'Given a chat on tove\'s open PRs #11 "Dredge it", which you linked, and #12 "Moor the ferry", opened since, which you were asked to review,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'tove',
              association: 'CONTRIBUTOR',
              requested: const ['sam'],
              at: december(2),
            ),
            toves(12, 'Moor the ferry', at: december(3)),
          ], updated: december(3));
          await onMain(harbor);
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'first',
              'https://github.com/harbor-dev/harbor/pull/11',
              december(4),
            ),
            claudePrompt(
              'second',
              'https://github.com/harbor-dev/harbor/pull/12',
              december(5),
            ),
          ], session: 's1027-leads');
        });

        test(
          'when a device shows the chat, '
          'then #12 comes first, and #11 leads, as it waits on you.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) =>
                  on.pulls.length == 2 &&
                  on.pulls.any((pull) => pull.waitsOnYou),
              what: 'both, one that waits on you',
            );

            expect(linesOn(told.last), [
              '#12 Moor the ferry · open · linked by you',
              '#11 Dredge it · open · leads · waits on you · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given it is noon on December 30, and a chat on your PR #11 "Dredge it", which closes #5 "Dredge the channel", shown on a device,',
      () {
        late SleepingClock clock;
        late HarborPulls harbor;
        late List<ChatOn> told;

        setUp(() async {
          clock = SleepingClock.linux(DateTime(2026, 12, 30, 12))
            ..isTheServers();
          harbor = await harborOn(
            now: clock.now,
            pullEvery: const Duration(milliseconds: 200),
          );
          putIssue(harbor, 5, 'Dredge the channel', at: december(1));
          await harbor.put([
            yours(11, 'Dredge it', at: december(2), body: 'Closes #5.'),
          ], updated: december(2));
          await harbor.readOnce();
          final (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-ends',
          );
          told = await followingOn(harbor.world, chat.chatId);
          await untilTold(
            told,
            (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open != null,
            what: '#5 as it stands',
          );
        });

        /// #11 merges at 11:00, closing #5, harbor's list is read again, and a
        /// minute passes, which asks for #5 (mechanics only).
        Future<void> merges() async {
          final merged = DateTime(2026, 12, 30, 11).toUtc();
          putIssue(
            harbor,
            5,
            'Dredge the channel',
            at: december(1),
            closed: merged,
          );
          harbor.closeWhole(11, at: merged, merged: true);
          await harbor.readOnce();
          await untilTold(
            told,
            (on) =>
                on.pulls.firstOrNull?.pull?.state == PullRequestState.merged,
            what: '#11 merged',
          );
          await clock.runsFor(const Duration(minutes: 1));
          await untilTold(
            told,
            (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open == false,
            what: '#11 merged, and #5 closed',
          );
        }

        test(
          'when #11 merges at 11:00, closing #5, '
          'then it stays, merged then, its issue with it.',
          () async {
            await merges();
            final pull = told.last.pulls.single;

            expect(
              [
                pullLine(pull),
                pull.endedAt!.toLocal(),
                issueLine(pull.issues.single),
              ],
              [
                '#11 Dredge it · merged',
                DateTime(2026, 12, 30, 11),
                '#5 Dredge the channel · closed',
              ],
            );
          },
        );

        test(
          'when #11 merges at 11:00, closing #5, and the day turns, '
          'then the chat is on nothing.',
          () async {
            await merges();
            await clock.runsFor(const Duration(hours: 13));
            await untilOn(told);

            expect(linesOn(told.last), isEmpty);
          },
        );
      },
    );

    group(
      'Given it is noon on December 30, and tove\'s PR #12 "Moor the ferry", which closes #5 "Dredge the channel", under review in a chat that no device showed, merged at 11:00, its review closed since with no words of yours,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn(
            now: () => DateTime(2026, 12, 30, 12),
            pullEvery: const Duration(milliseconds: 200),
          );
          putIssue(harbor, 5, 'Dredge the channel', at: december(1));
          await harbor.put([
            HarborPull(
              12,
              title: 'Moor the ferry',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              at: december(3),
            ),
          ], updated: december(3));
          await onMain(harbor);
          (:chat, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-merged',
          );
          final review = await harbor.world.reviews.openPull(
            harbor.projectId,
            12,
          );
          await harbor.world.reviews.giveTo(
            review.id!,
            chat.chatId,
            'Review #12.',
          );
          final merged = DateTime(2026, 12, 30, 11).toUtc();
          putIssue(
            harbor,
            5,
            'Dredge the channel',
            at: december(1),
            closed: merged,
          );
          harbor.closeWhole(12, at: merged, merged: true);
          await harbor.readOnce();
          await until(
            () async =>
                (await Page.db.findById(
                  sessionBuilder.build(),
                  review.id!,
                ))?.droppedAt !=
                null,
            what: 'the review closed, and its page gone',
          );
        });

        test(
          'when a device shows the chat, '
          'then it is on #12, merged, with #5 closed.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open == false,
              what: '#5 closed, under #12',
            );

            expect(linesOn(told.last), [
              '#12 Moor the ferry · merged',
              '  #5 Dredge the channel · closed',
            ]);
          },
        );

        test(
          'when the server starts again, and a device shows the chat, '
          'then it is on #12, merged, with #5 closed.',
          () async {
            await harbor.restart();
            final told = await followingOn(harbor.world, chat.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.issues.firstOrNull?.open == false,
              what: '#5 closed, under #12',
            );

            expect(linesOn(told.last), [
              '#12 Moor the ferry · merged',
              '  #5 Dredge the channel · closed',
            ]);
          },
        );
      },
    );

    group(
      'Given it is noon on December 30, and a chat in which you linked harbor\'s open issue #7, and your PR #11, merged on December 28,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn(now: () => DateTime(2026, 12, 30, 12));
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          await harbor.put([
            yours(11, 'Dredge it', at: december(2)),
          ], updated: december(2));
          await onMain(harbor);
          harbor.closeWhole(11, at: december(28), merged: true);
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/pull/11 and '
                  'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
          ], session: 's1027-old');
        });

        test(
          'when a device shows the chat, '
          'then #11 is never told.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);
            await untilOn(told, issues: [7]);

            expect([for (final on in told) ...on.pulls], isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat on harbor\'s issue #7, which you linked, that a device showed, and the server started again, GitHub out of its reach,',
      () {
        late HarborPulls harbor;
        late Teammate chat;

        setUp(() async {
          harbor = await harborOn();
          putIssue(harbor, 7, 'Mend the pier', at: december(1));
          await harbor.put(const [], updated: december(1));
          (:chat, record: _) = await chatWith(harbor, [
            claudePrompt(
              'links',
              'https://github.com/harbor-dev/harbor/issues/7',
              december(4),
            ),
          ], session: 's1027-kept');
          final told = await followingOn(harbor.world, chat.chatId);
          await untilOn(told, issues: [7]);
          await harbor.restart();
          harbor.holdGitHub();
        });

        test(
          'when a device shows it, '
          'then the first it is told has #7, as it stood.',
          () async {
            final told = await followingOn(harbor.world, chat.chatId);

            expect(linesOn(told.first), [
              '#7 Mend the pier · open · linked by you',
            ]);
          },
        );
      },
    );

    group(
      'Given a team whose member "dredger" works in a folder of its own on your PR #11\'s branch, its coordinator\'s folder on main,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late Teammate dredger;

        setUp(() async {
          harbor = await harborOn();
          await harbor.put([
            yours(11, 'Dredge it', at: december(2)),
          ], updated: december(2));
          await onMain(harbor);
          await harbor.readOnce();
          (chat: coordinator, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-lead',
          );
          final folder = '${await scratchFolder('dredger')}/harbor';
          await gitIn(harbor.checkout, [
            'worktree',
            'add',
            '-q',
            folder,
            'pr-11',
          ]);
          dredger = await harbor.world.memberIn(
            coordinator,
            folder,
            name: 'dredger',
          );
          await harbor.world.recordFor(
            dredger,
            const [],
            session: 's1027-dredger',
          );
        });

        test(
          'when a device shows the coordinator\'s chat, '
          'then it is on #11, as dredger\'s.',
          () async {
            final told = await followingOn(harbor.world, coordinator.chatId);
            await untilOn(told, pulls: [11]);

            expect(told.last.pulls.single.memberChatId, dredger.chatId);
          },
        );

        test(
          'when a device shows dredger\'s chat, '
          'then it is on #11, as its own.',
          () async {
            final told = await followingOn(harbor.world, dredger.chatId);
            await untilOn(told, pulls: [11]);

            expect(told.last.pulls.single.memberChatId, isNull);
          },
        );
      },
    );

    group(
      'Given a team whose member "dredger" works in a folder of its own on your PR #11\'s branch, #11 under review in its coordinator\'s chat, and harbor\'s list of pull requests never read,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late Teammate dredger;

        setUp(() async {
          harbor = await harborOn();
          await harbor.put([
            yours(11, 'Dredge it', at: december(2)),
          ], updated: december(2));
          await onMain(harbor);
          (chat: coordinator, record: _) = await chatWith(
            harbor,
            const [],
            session: 's1027-lead-reviews',
          );
          final folder = '${await scratchFolder('dredger')}/harbor';
          await gitIn(harbor.checkout, [
            'worktree',
            'add',
            '-q',
            folder,
            'pr-11',
          ]);
          dredger = await harbor.world.memberIn(
            coordinator,
            folder,
            name: 'dredger',
          );
          final review = await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          );
          await harbor.world.reviews.giveTo(
            review.id!,
            coordinator.chatId,
            'Review #11.',
          );
        });

        test(
          'when a device shows the coordinator\'s chat, '
          'then it is on #11, as dredger\'s.',
          () async {
            final told = await followingOn(harbor.world, coordinator.chatId);
            await untilTold(
              told,
              (on) => on.pulls.firstOrNull?.memberChatId != null,
              what: 'whose #11 is',
            );

            expect(told.last.pulls.single.memberChatId, dredger.chatId);
          },
        );
      },
    );

    group('Given a chat with none,', () {
      late HarborPulls harbor;
      late Teammate chat;

      setUp(() async {
        harbor = await harborOn();
        (:chat, record: _) = await chatWith(
          harbor,
          const [],
          session: 's1027-none',
        );
      });

      test(
        'when a device shows it, '
        'then it is told that it is on nothing.',
        () async {
          final told = await followingOn(harbor.world, chat.chatId);

          expect(linesOn(told.first), isEmpty);
        },
      );
    });

    test(
      'Given no chat 999999, '
      'when a device asks what it is on, '
      'then it is refused, as not found.',
      () async {
        final harbor = await harborOn();

        await expectLater(
          harbor.world.reviews.chatOn(999999).first,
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
  }, rollbackDatabase: RollbackDatabase.disabled);
}
