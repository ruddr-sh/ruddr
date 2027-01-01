import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueButton;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueChatButton;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show MoreBadges;
import 'package:ruddr_flutter/src/shell/project_issues.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart' show WorkChip;
import 'package:ruddr_flutter/src/shell/rail_choices.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;

import '../support/app.dart' show showProject;
import '../support/calls.dart' show containerOf;
import '../support/chat_filter.dart' show KeptRailChoices;
import '../support/fixtures.dart' show MadeUp;
import '../support/issue_agents.dart';
import '../support/issue_threads.dart'
    show askInStart, noteOnWords, sendInMargin;
import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/pull_requests.dart' show inIssue;
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'page_bar_test.dart' show menuItems;

// A project's Issues with your agents on some (A795; github.md, *Issues*; design page
// 157): their section between what's new and the rest, which folds, the pull request
// and the agent in a column each, the filter by the first's name, and what Find looks
// through.

/// What issue [number]'s row draws of its pull requests and its agents: each badge's
/// words, then the chat it names.
String workOn(WidgetTester tester, int number) => [
  for (final chip in tester.widgetList<WorkChip>(
    inIssueRow(number, find.byType(WorkChip)),
  ))
    chip.label,
  for (final chat in AgentIssues.chats)
    if (inIssueRow(number, find.text(chat.name)).evaluate().isNotEmpty)
      chat.name,
].join(' / ');

/// What issue [number]'s row says after its number and its author.
String saidAfterAuthor(WidgetTester tester, int number, String author) {
  final byline = tester
      .widgetList<Text>(inIssueRow(number, find.byType(Text)))
      .map((text) => text.textSpan?.toPlainText() ?? '')
      .firstWhere((words) => words.startsWith('#$number · $author'));
  return byline.substring('#$number · $author'.length);
}

void main() {
  readsSemantics();

  Future<void> openCommunity(
    WidgetTester tester,
    FakeBackend backend, {
    KeptRailChoices? kept,
    Size? window,
  }) async {
    await startOnIssues(
      tester,
      backend,
      window: window,
      overrides: [
        if (kept != null) ...[
          railChoicesFileProvider.overrideWithValue(kept),
          railChoicesAtStartProvider.overrideWithValue(kept.now),
        ],
      ],
    );
    await showIssueTab(tester, IssueTab.community);
  }

  group(
    "Given harbor's Issues, one of your chats on #5712, new since you looked, and one on each of #5705, #5703 and #5661,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentIssues.backend());

      testWidgets(
        'when it opens on Community, '
        'then those three stand under With your agents, between what is new and Earlier (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          expect(issuesListed(tester), [
            'NEW SINCE YOU LAST LOOKED',
            '#5712',
            'WITH YOUR AGENTS',
            '#5705',
            '#5703',
            '#5661',
            'EARLIER',
            '#5545',
            '#5707',
            '#5696',
            '#5516',
          ]);
        },
      );

      testWidgets(
        'when it opens on Community, '
        'then each row names its pull request and the chat on it, and #5696 its pull request alone (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          expect(
            {
              for (final number in [5712, 5705, 5661, 5696])
                number: workOn(tester, number),
            },
            {
              5712: '#5713 / File types',
              5705: '#5706 / Upload strategies',
              5661: 'WASM on Safari',
              5696: '#5699',
            },
          );
        },
      );

      testWidgets("when Upload strategies is clicked on #5705's row, "
          'then that chat opens (issue-agents/p1 A).', (tester) async {
        await openCommunity(tester, backend);

        await tester.tap(inIssueRow(5705, find.text(AgentIssues.uploads.name)));
        await settle(tester);

        expect(
          containerOf(tester).read(openChatIdProvider),
          AgentIssues.uploads.id,
        );
      });

      testWidgets(
        'when With your agents is clicked, '
        'then its rows fold into its line, which draws the three chats, their count beside it (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          await clickAgents(tester);

          expect(
            (
              reads: issuesListed(tester).take(4).join(' '),
              faces: agentsFaces.evaluate().length,
              count: find
                  .descendant(of: agentsSection, matching: find.text('3'))
                  .evaluate()
                  .length,
            ),
            (
              reads: 'NEW SINCE YOU LAST LOOKED #5712 WITH YOUR AGENTS EARLIER',
              faces: 3,
              count: 1,
            ),
          );
        },
      );

      testWidgets('when With your agents is clicked twice, '
          'then its rows stand under it again, its line drawing no face.', (
        tester,
      ) async {
        await openCommunity(tester, backend);

        await clickAgents(tester);
        await clickAgents(tester);

        expect(
          (
            reads: issuesListed(tester).skip(2).take(4).join(' '),
            faces: agentsFaces.evaluate().length,
          ),
          (reads: 'WITH YOUR AGENTS #5705 #5703 #5661', faces: 0),
        );
      });

      testWidgets(
        'when With your agents is folded and the app starts again on this device, '
        'then it opens folded (issue-agents/p1 A).',
        (tester) async {
          final kept = KeptRailChoices();
          await openCommunity(tester, backend, kept: kept);
          await clickAgents(tester);

          await openCommunity(tester, AgentIssues.backend(), kept: kept);

          expect(issuesListed(tester).skip(2).take(2), [
            'WITH YOUR AGENTS',
            'EARLIER',
          ]);
        },
      );

      testWidgets(
        'when With your agents is clicked, '
        'then its chats open in beside its count a step a frame (motion.md).',
        (tester) async {
          await openCommunity(tester, backend);
          double wide() => agentsFaces.evaluate().isEmpty
              ? 0
              : tester.getRect(agentsFaces.last).right -
                    tester.getRect(agentsFaces.first).left;
          await clickAgents(tester);
          final whole = wide();
          await clickAgents(tester);
          await tester.tap(
            find.text(ProjectIssuesList.agentsLabel.toUpperCase()),
          );
          await tester.pump();

          final rows = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(find.text('EARLIER')).dy,
          );

          expect(
            (faces: wide(), rows: rows),
            isA<({double faces, List<double> rows})>()
                .having((seen) => seen.faces, 'the faces at rest', whole)
                .having(
                  (seen) => seen.rows,
                  'Earlier rising under the line',
                  stepsEachFrameTo(tester.getTopLeft(find.text('EARLIER')).dy),
                ),
          );
        },
      );

      testWidgets(
        'when With your agents is clicked under reduced motion, '
        'then the next frame shows it folded, and nothing moves (motion.md).',
        (tester) async {
          setReducedMotion(tester);
          await openCommunity(tester, backend);
          await tester.tap(
            find.text(ProjectIssuesList.agentsLabel.toUpperCase()),
          );
          await tester.pump();

          final rows = await eachFrame(
            tester,
            motionLimit,
            () => tester.getTopLeft(find.text('EARLIER')).dy,
          );

          expect(rows.toSet(), {tester.getTopLeft(find.text('EARLIER')).dy});
        },
      );

      testWidgets(
        'when an agent of yours starts on #5707, under Earlier, while the tab is open, '
        'then its row names it where it stands (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          final before = issuesListed(tester);

          backend.tellIssues(MadeUp.harbor.id, [
            for (final row in AgentIssues.all)
              row.number == 5707
                  ? row.copyWith(agents: [AgentIssues.wasm.id])
                  : row,
          ]);
          await settle(tester);

          expect(
            (
              names: workOn(tester, 5707),
              reads: issuesListed(tester).join(' '),
            ),
            (names: 'WASM on Safari', reads: before.join(' ')),
          );
        },
      );

      testWidgets(
        'when an agent of yours starts on #5707 and the tab is opened again, '
        'then #5707 stands under With your agents (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          backend.tellIssues(MadeUp.harbor.id, [
            for (final row in AgentIssues.all)
              row.number == 5707
                  ? row.copyWith(agents: [AgentIssues.wasm.id])
                  : row,
          ]);
          await settle(tester);

          await showIssueTab(tester, IssueTab.collaborators);
          await showIssueTab(tester, IssueTab.community);

          final reads = issuesListed(tester);
          expect(
            reads
                .skipWhile((words) => words != 'WITH YOUR AGENTS')
                .takeWhile((words) => words != 'EARLIER')
                .contains('#5707'),
            true,
          );
        },
      );

      testWidgets(
        'when the filter beside Pull request is clicked, '
        "then each section keeps the issues an open one closes, somebody else's too, and counts them (issue-agents/p1 A).",
        (tester) async {
          await openCommunity(tester, backend);

          await clickPullFilter(tester);

          expect(
            (
              reads: issuesListed(tester).join(' '),
              agents: find
                  .descendant(of: agentsSection, matching: find.text('2'))
                  .evaluate()
                  .length,
              tabs: issueTabsRead(tester),
              lit: filterLit(tester),
            ),
            (
              reads:
                  'NEW SINCE YOU LAST LOOKED #5712 WITH YOUR AGENTS #5705 #5703 EARLIER #5696',
              agents: 1,
              tabs: 'Yours / Collaborators 2 / Community 8',
              lit: true,
            ),
          );
        },
      );

      testWidgets(
        'when the filter is clicked and Yours chosen, which holds none, '
        'then it says No issues with a pull request, the filter lit over it (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await clickPullFilter(tester);

          await showIssueTab(tester, IssueTab.yours);

          expect(
            (
              reads: issuesListed(tester).join(' '),
              stands: pullFilter.hitTestable().evaluate().length,
              lit: filterLit(tester),
            ),
            (reads: 'No issues with a pull request', stands: 1, lit: true),
          );
        },
      );

      testWidgets('when the filter is clicked, then Escape pressed, '
          'then it stays lit (issue-agents/p1 A).', (tester) async {
        await openCommunity(tester, backend);
        await clickPullFilter(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(filterLit(tester), true);
      });

      testWidgets(
        'when the filter is clicked and Collaborators chosen, '
        'then it keeps the one there with a pull request (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await clickPullFilter(tester);

          await showIssueTab(tester, IssueTab.collaborators);

          expect(listedIssues(tester), [5630]);
        },
      );

      testWidgets(
        'when the filter is clicked, its PRs opened and its Issues again, '
        'then it is off (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await clickPullFilter(tester);

          await showProject(
            tester,
            MadeUp.harbor.id,
            page: ProjectPage.pullRequests,
          );
          await settle(tester);
          await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
          await settle(tester);

          expect(filterLit(tester), false);
        },
      );

      testWidgets(
        'when nielsen stream is typed in its Find, '
        'then the two that hold both words stand, each saying where, and how many more Collaborators holds (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          await findInIssues(tester, 'nielsen stream');

          expect(
            (
              reads: issuesListed(tester).join(' '),
              comment: saidAfterAuthor(tester, 5661, 'tvaldez'),
              answered: saidAfterAuthor(tester, 5516, 't-kiez'),
            ),
            (
              reads:
                  'WITH YOUR AGENTS #5661 EARLIER #5516 2 more in Collaborators',
              comment: " · in a comment of nielsen-k's",
              answered: ' · nielsen-k answered',
            ),
          );
        },
      );

      testWidgets(
        'when nielsen stream is typed in its Find and 2 more in Collaborators clicked, '
        'then Collaborators shows its two, Find holding the words (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await findInIssues(tester, 'nielsen stream');

          await tester.tap(find.textContaining('2 more', findRichText: true));
          await settle(tester);

          expect(
            (
              rows: issuesListed(tester).join(' '),
              find: issuesFindHolds(tester),
            ),
            (rows: '#5630 #5588 2 more in Community', find: 'nielsen stream'),
          );
        },
      );

      testWidgets(
        'when nielsen stream is typed in its Find with the filter on, '
        'then none stands here, and one more in Collaborators does (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await clickPullFilter(tester);

          await findInIssues(tester, 'nielsen stream');

          expect(issuesListed(tester), [
            ProjectIssuesList.nothingFoundLabel,
            '1 more in Collaborators',
          ]);
        },
      );

      testWidgets(
        'when With your agents is folded and safari is typed in Find, '
        'then #5661 stands under it (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await clickAgents(tester);

          await findInIssues(tester, 'safari');

          expect(issuesListed(tester), ['WITH YOUR AGENTS', '#5661']);
        },
      );

      testWidgets(
        'when safari is typed in Find and With your agents clicked, '
        "then its match folds into its line, that chat's face in it (issue-agents/p1 A).",
        (tester) async {
          await openCommunity(tester, backend);
          await findInIssues(tester, 'safari');

          await clickAgents(tester);

          expect(
            (
              reads: issuesListed(tester).join(' '),
              faces: agentsFaces.evaluate().length,
            ),
            (reads: 'WITH YOUR AGENTS', faces: 1),
          );
        },
      );

      testWidgets(
        'when safari is typed in Find, With your agents clicked, and Find cleared, '
        'then its rows stand under it as before Find (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await findInIssues(tester, 'safari');
          await clickAgents(tester);

          await findInIssues(tester, '');

          expect(issuesListed(tester).skip(2).take(4), [
            'WITH YOUR AGENTS',
            '#5705',
            '#5703',
            '#5661',
          ]);
        },
      );

      testWidgets(
        'when With your agents is folded, safari typed in Find, and Find cleared, '
        'then it is folded again (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          await clickAgents(tester);
          await findInIssues(tester, 'safari');

          await findInIssues(tester, '');

          expect(issuesListed(tester).skip(2).take(2), [
            'WITH YOUR AGENTS',
            'EARLIER',
          ]);
        },
      );
    },
  );

  group(
    "Given harbor's Issues opened for the first time, its pull requests still being read and nobody known on any,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = AgentIssues.backend(
          issues: [
            AgentIssues.uploadStrategy.copyWith(
              pulls: const [],
              agents: const [],
            ),
            AgentIssues.region,
          ],
        )..tellPullRequests(MadeUp.harbor.id, const [], read: false),
      );

      testWidgets('when they are read, Upload strategies on #5705 by one, '
          'then #5705 stands under With your agents (issue-agents/p1 A).', (
        tester,
      ) async {
        await openCommunity(tester, backend);

        backend.tellIssues(MadeUp.harbor.id, [
          AgentIssues.uploadStrategy,
          AgentIssues.region,
        ]);
        await tester.pump();
        backend.tellPullRequests(MadeUp.harbor.id, const []);
        await settle(tester);

        expect(issuesListed(tester).take(2), ['WITH YOUR AGENTS', '#5705']);
      });

      testWidgets(
        'when they are read with nobody on any, and Upload strategies comes on #5705 then, '
        'then #5705 names it where it stands, under no head (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          backend.tellPullRequests(MadeUp.harbor.id, const []);
          await settle(tester);

          backend.tellIssues(MadeUp.harbor.id, [
            AgentIssues.uploadStrategy,
            AgentIssues.region,
          ]);
          await settle(tester);

          expect(
            (
              names: workOn(tester, 5705),
              reads: issuesListed(tester).join(' '),
            ),
            (names: '#5706 / Upload strategies', reads: '#5707 #5705'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's Issues opened again, its pull requests last read an hour ago and being read anew, and nobody known on #5705, "
    'when they are read, Upload strategies on #5705 by one, '
    'then #5705 names it where it stands, under no head (issue-agents/p1 A).',
    (tester) async {
      final backend =
          AgentIssues.backend(
              issues: [
                AgentIssues.uploadStrategy.copyWith(
                  pulls: const [],
                  agents: const [],
                ),
                AgentIssues.region,
              ],
            )
            ..pullRequestsOutOfReach(
              MadeUp.harbor.id,
              readAt: HarborIssues.ago(const Duration(hours: 1)),
            )
            ..tellPullRequests(MadeUp.harbor.id, const [], read: false);
      await openCommunity(tester, backend);

      backend.tellIssues(MadeUp.harbor.id, [
        AgentIssues.uploadStrategy,
        AgentIssues.region,
      ]);
      await tester.pump();
      backend.tellPullRequests(MadeUp.harbor.id, const []);
      await settle(tester);

      expect(
        (names: workOn(tester, 5705), reads: issuesListed(tester).join(' ')),
        (names: '#5706 / Upload strategies', reads: '#5707 #5705'),
      );
    },
  );

  group(
    'Given #5703 assigned to nielsen-k, with an older pull request #5650 and an older chat, File types, on it too,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = AgentIssues.backend(
          issues: [
            AgentIssues.removedRow.copyWith(
              pulls: const [5650, 5704],
              agents: [AgentIssues.mergedRows.id, AgentIssues.fileTypes.id],
            ),
          ],
        )..issueAssignees[5703] = const ['nielsen-k'],
      );

      testWidgets(
        'when its Issues opens on Community, '
        'then its row names the newest of each, with how many more there are (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          expect(workOn(tester, 5703), '#5704 / +1 / +1 / Merged rows');
        },
      );

      testWidgets('when the +1 after its chat is clicked, '
          'then a menu names the other (issue-agents/p1 A).', (tester) async {
        await openCommunity(tester, backend);

        await tester.tap(inIssueRow(5703, find.byType(MoreBadges)).last);
        await settle(tester);

        expect(menuItems(tester), ['File types']);
      });

      testWidgets('when the +1 after its chat is clicked, then File types, '
          'then that chat opens (issue-agents/p1 A).', (tester) async {
        await openCommunity(tester, backend);
        await tester.tap(inIssueRow(5703, find.byType(MoreBadges)).last);
        await settle(tester);

        await tester.tap(find.text('File types').last);
        await settle(tester);

        expect(
          containerOf(tester).read(openChatIdProvider),
          AgentIssues.fileTypes.id,
        );
      });

      testWidgets('when the +1 after its badge is clicked, '
          'then a menu names the other pull request (issue-agents/p1 A).', (
        tester,
      ) async {
        await openCommunity(tester, backend);

        await tester.tap(inIssueRow(5703, find.byType(MoreBadges)).first);
        await settle(tester);

        expect(menuItems(tester), ['#5650']);
      });

      testWidgets('when #5650 is typed in Find, '
          'then its row says that #5650 closes it (issue-agents/p1 A).', (
        tester,
      ) async {
        await openCommunity(tester, backend);

        await findInIssues(tester, '#5650');

        expect(saidAfterAuthor(tester, 5703, 'vtorres'), ' · #5650 closes it');
      });

      testWidgets('when file types is typed in Find, '
          'then its row says it is with File types (issue-agents/p1 A).', (
        tester,
      ) async {
        await openCommunity(tester, backend);

        await findInIssues(tester, 'file types');

        expect(saidAfterAuthor(tester, 5703, 'vtorres'), ' · with File types');
      });

      testWidgets(
        'when nielsen is typed in Find, '
        'then its row says it is assigned to nielsen-k (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          await findInIssues(tester, 'nielsen');

          expect(
            saidAfterAuthor(tester, 5703, 'vtorres'),
            ' · assigned to nielsen-k',
          );
        },
      );

      testWidgets('when removed is typed in Find, which its title shows, '
          'then its row says nothing more (issue-agents/p1 A).', (
        tester,
      ) async {
        await openCommunity(tester, backend);

        await findInIssues(tester, 'removed');

        expect(saidAfterAuthor(tester, 5703, 'vtorres'), '');
      });
    },
  );

  testWidgets(
    "Given harbor's #5630, a collaborator's assigned to you, which nielsen-k answered, "
    'when nielsen stream is typed in Find in Community, '
    'then its foot counts it in Yours, and in Collaborators with the other there (issue-agents/p1 A).',
    (tester) async {
      await openCommunity(
        tester,
        AgentIssues.backend(
          issues: [
            for (final row in AgentIssues.all)
              row.number == 5630 ? row.copyWith(yours: true) : row,
          ],
        ),
      );

      await findInIssues(tester, 'nielsen stream');

      expect(issuesListed(tester).skip(4), [
        '1 more in Yours',
        '2 more in Collaborators',
      ]);
    },
  );

  group(
    'Given #5661, which Start gave to WASM on Safari, opened from its row,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = AgentIssues.backend()
          ..tellIssue(
            MadeUp.harbor.id,
            AgentIssues.glances.first.answeredBy(AgentIssues.wasm.id),
          ),
      );

      testWidgets(
        'when WASM on Safari is archived, '
        "then Start stands in its bar in the place of the chat's face (issue-agents/p1 A).",
        (tester) async {
          await openCommunity(tester, backend);
          await clickIssueRow(tester, AgentIssues.wasmStart.number);
          await settle(tester);
          final before = inIssue(
            find.byType(IssueChatButton),
          ).evaluate().length;

          await AgentIssues.archiveWasm(backend);
          await settle(tester);

          expect(
            (
              before: before,
              chat: inIssue(find.byType(IssueChatButton)).evaluate().length,
              start: inIssue(find.byType(StartIssueButton)).evaluate().length,
            ),
            (before: 1, chat: 0, start: 1),
          );
        },
      );

      testWidgets(
        'when WASM on Safari is archived and a note written on its words, '
        "then Start's sheet asks who answers it, with the note's words (issue-agents/p1 A).",
        (tester) async {
          await openCommunity(tester, backend);
          await clickIssueRow(tester, AgentIssues.wasmStart.number);
          await settle(tester);
          await AgentIssues.archiveWasm(backend);
          await settle(tester);

          await noteOnWords(
            tester,
            'each tide',
            text: inIssue(
              find.text('It happens on each tide.', findRichText: true),
            ),
          );
          await sendInMargin(tester, 'Try the module without the stream.');

          expect(askInStart(tester), 'Try the module without the stream.');
        },
      );
    },
  );

  testWidgets(
    "Given #5705, which Upload strategies wrote a pull request for, and which you started nobody on, "
    'when Start is clicked on its row, '
    'then its sheet opens (issue-agents/p1 A).',
    (tester) async {
      await openCommunity(tester, AgentIssues.backend());

      await openStart(tester, AgentIssues.uploadStrategy.number);

      expect(startSheet, findsOneWidget);
    },
  );

  group('Given seven issues in Community with an agent of yours each,', () {
    late FakeBackend backend;

    setUp(() => backend = AgentIssues.backend(issues: AgentIssues.many(7)));

    testWidgets(
      'when its Issues opens there, '
      'then five stand under With your agents, then 2 more (issue-agents/p1 A).',
      (tester) async {
        await openCommunity(tester, backend);

        expect(issuesListed(tester), [
          'WITH YOUR AGENTS',
          for (var at = 0; at < 5; at++) '#${5800 + at}',
          '2 more',
          'EARLIER',
          '#5707',
        ]);
      },
    );

    testWidgets('when 2 more is clicked, '
        'then the other two stand under it (issue-agents/p1 A).', (
      tester,
    ) async {
      await openCommunity(tester, backend);

      await tester.tap(find.text('2 more'));
      await settle(tester);

      expect(issuesListed(tester).skip(6).take(4), [
        '2 more',
        '#5805',
        '#5806',
        'EARLIER',
      ]);
    });
  });

  testWidgets(
    'Given Community with no issue that a pull request closes, '
    'when the filter is clicked, '
    'then it says No issues with a pull request, the filter still there to click off (issue-agents/p1 A).',
    (tester) async {
      await openCommunity(
        tester,
        AgentIssues.backend(issues: [AgentIssues.region]),
      );

      await clickPullFilter(tester);

      expect(
        (
          reads: issuesListed(tester).join(' '),
          filters: pullFilter.hitTestable().evaluate().length,
        ),
        (reads: 'No issues with a pull request', filters: 1),
      );
    },
  );

  group("Given harbor's Issues in a window that gets narrower,", () {
    late FakeBackend backend;

    setUp(() => backend = AgentIssues.backend());

    testWidgets('when its list stands 1300 points wide, '
        'then Find says what it looks through (issue-agents/p1 A).', (
      tester,
    ) async {
      await openCommunity(tester, backend, window: const Size(1700, 900));

      expect(find.text(IssuesFind.wideHint), findsOneWidget);
    });

    testWidgets(
      'when the room left it holds fewer words, '
      'then Find is narrower and says Find an issue, the tabs and Collaborators list whole beside it (issue-agents/p1 A).',
      (tester) async {
        await openCommunity(tester, backend, window: const Size(1700, 900));
        final wide = tester.getSize(find.byType(IssuesFind)).width;
        final tabs = tester.getSize(find.byType(IssueTabSwitch)).width;

        await openCommunity(tester, backend, window: const Size(1200, 900));

        expect(
          (
            narrower: tester.getSize(find.byType(IssuesFind)).width < wide,
            short: find.text(IssuesFind.hint).evaluate().length,
            tabs: tester.getSize(find.byType(IssueTabSwitch)).width,
            list: find.text('Collaborators list').evaluate().length,
          ),
          (narrower: true, short: 1, tabs: tabs, list: 1),
        );
      },
    );

    testWidgets(
      "when it has no room for a chat's name and strategies is typed in Find, which that name alone holds, "
      "then #5705's row says it is with Upload strategies (issue-agents/p1 A).",
      (tester) async {
        await openCommunity(tester, backend, window: const Size(1100, 900));

        await tester.tap(findTip(IssuesFind.hint));
        await settle(tester);
        await findInIssues(tester, 'strategies');

        expect(
          saidAfterAuthor(tester, 5705, 'vtorres'),
          ' · with Upload strategies',
        );
      },
    );

    testWidgets(
      "when it has room for a chat's name and strategies is typed in Find, "
      "then #5705's row, which names it, says nothing more (issue-agents/p1 A).",
      (tester) async {
        await openCommunity(tester, backend, window: const Size(1700, 900));

        await findInIssues(tester, 'strategies');

        expect(saidAfterAuthor(tester, 5705, 'vtorres'), '');
      },
    );

    testWidgets("when its list has no room for a chat's name beside its title, "
        'then the row draws its face alone (issue-agents/p1 A).', (
      tester,
    ) async {
      await openCommunity(tester, backend, window: const Size(1100, 900));

      expect(
        (
          work: workOn(tester, 5705),
          faces: inIssueRow(5705, chatFaces).evaluate().length,
        ),
        (work: '#5706', faces: 1),
      );
    });
  });

  testWidgets(
    "Given harbor's Issues from a server that says only which chat each was started in, "
    'when its Issues opens, '
    'then #5921 names Docs pass where it stands, under no head (issue-agents/p1 A).',
    (tester) async {
      await startOnIssues(tester, HarborIssues.backend());

      expect(
        (
          reads: issuesListed(tester).join(' '),
          names: inIssueRow(
            5921,
            find.text(MadeUp.docsPass.name),
          ).evaluate().length,
        ),
        (reads: '#6021 #5921 #5940 #5877', names: 1),
      );
    },
  );
}
