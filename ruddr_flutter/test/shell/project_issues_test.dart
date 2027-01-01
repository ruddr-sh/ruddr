import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText, Text, TextSpan;
import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart' show PullRequestLane;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show ListSection;
import 'package:ruddr_flutter/src/shell/ask_agent.dart'
    show StartIssueSheet, issueAskDraft, issueAskOf;
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/chat_name.dart' show ChatNameWithIssues;
import 'package:ruddr_flutter/src/shell/composer.dart'
    show composerDraftsProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/github_reach.dart';
import 'package:ruddr_flutter/src/shell/project_issues.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart' show ProjectViewRow;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/theme/tokens.dart' show Fonts;

import '../support/fixtures.dart';
import '../support/app.dart' show deliver, showChat, showProject, turnWheel;
import '../support/calls.dart' show containerOf;
import '../support/keys.dart' show findTip;
import '../support/links.dart';
import '../support/long_lists.dart';
import '../support/project_terminals.dart'
    show projectViewNamed, viewReading, viewsRead, waitOutMotion;
import '../support/pull_asks.dart'
    show HarborAsk, pickRoleInAsk, pullReview, startedOn;
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pull_requests.dart'
    show clickInPlace, inGlance, inIssue, issueGlance, issueView;
import '../support/semantics.dart';
import '../support/wait_faces.dart';
import 'issue_view_test.dart' show clickBack;

// A project's Issues view (A400; github.md, *Issues*, *The list*; design
// page 106, The list): what changed since you last looked at a tab stands
// first, under New since you last looked with its count, the rest under
// Earlier, the latest on top; the rows stay where they stand while the tab
// is open.

/// How many the list's New since you last looked counts.
int? newCount(WidgetTester tester) => tester
    .widget<ListSection>(
      find.byWidgetPredicate(
        (widget) =>
            widget is ListSection && widget.name == 'New since you last looked',
      ),
    )
    .count;

/// What a new chat's row and its button read in Start's sheet, of what they can
/// by the role picked.
List<String> _namesInStart() => [
  for (final name in [
    'New chat',
    'New coordinator',
    'New reviewer',
    'Start chat',
    'Start coordinator',
    'Start reviewer',
  ])
    if (inStartSheet(find.text(name)).evaluate().isNotEmpty) name,
];

void main() {
  testWidgets("Given forty of harbor's issues in Community, "
      "when Start on the lowest row in view is clicked, "
      'then its sheet stands whole over the button.', (tester) async {
    await startOnIssues(
      tester,
      HarborIssues.backend(issues: HarborIssues.many(40)),
    );
    await showIssueTab(tester, IssueTab.community);
    final lowest = lastIssueInView(tester);

    await openStart(tester, lowest);

    final sheet = tester.getRect(startSheet);
    final row = tester.getRect(issueRow(lowest));
    expect(
      (over: sheet.bottom < row.center.dy, inWindow: sheet.top >= 0),
      (over: true, inWindow: true),
    );
  });

  readsSemantics();

  group(
    "Given harbor's open issues, your last look at each of its tabs a day ago, on the desktop,",
    () {
      testWidgets(
        'when its Issues opens on Community, '
        'then what came since you looked stands first under New since you last looked, the latest first, then Earlier.',
        (tester) async {
          await startOnIssues(tester, HarborIssues.backend());

          await showIssueTab(tester, IssueTab.community);

          expect(issuesListed(tester), [
            'NEW SINCE YOU LAST LOOKED',
            '#6158',
            '#5983',
            'EARLIER',
            '#6115',
            '#6150',
          ]);
        },
      );

      testWidgets('when its Issues opens on Community, '
          'then New since you last looked counts the 2 under it.', (
        tester,
      ) async {
        await startOnIssues(tester, HarborIssues.backend());

        await showIssueTab(tester, IssueTab.community);

        expect(newCount(tester), 2);
      });
    },
  );

  testWidgets(
    "Given harbor's open issues, and no look of yours at its tabs yet, "
    'when its Issues opens on Community, '
    'then its rows stand the latest first, under no head.',
    (tester) async {
      await startOnIssues(
        tester,
        HarborIssues.backend(looks: const IssueLooks()),
      );

      await showIssueTab(tester, IssueTab.community);

      expect(issuesListed(tester), ['#6158', '#5983', '#6115', '#6150']);
    },
  );

  group(
    "Given harbor's open issues, your last look at each of its tabs a day ago,",
    () {
      testWidgets(
        'when its Issues opens, '
        "then it shows Collaborators', the latest first, under no head, as none is new (A400's answer 3).",
        (tester) async {
          await startOnIssues(tester, HarborIssues.backend());

          expect(issuesListed(tester), ['#6021', '#5921', '#5940', '#5877']);
        },
      );

      testWidgets('when its Issues opens, '
          "then #5921's Work names Docs pass, the chat it was started in.", (
        tester,
      ) async {
        await startOnIssues(tester, HarborIssues.backend());

        expect(
          inIssueRow(
            HarborIssues.testBerths.number,
            find.text(MadeUp.docsPass.name),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its Issues opens on Community, '
        "then #5983's Last word names coppercleric, and #6158's says No reply yet.",
        (tester) async {
          await startOnIssues(tester, HarborIssues.backend());

          await showIssueTab(tester, IssueTab.community);

          expect(
            (
              answered: inIssueRow(
                5983,
                find.text('coppercleric'),
              ).evaluate().length,
              unanswered: inIssueRow(
                6158,
                find.text('No reply yet'),
              ).evaluate().length,
            ),
            (answered: 1, unanswered: 1),
          );
        },
      );

      testWidgets(
        'when Yours is chosen, '
        'then nothing stands under New since you last looked, your reply in #5940 2 h ago never new to you.',
        (tester) async {
          await startOnIssues(tester, HarborIssues.backend());

          await showIssueTab(tester, IssueTab.yours);

          expect(issuesListed(tester), ['#6021', '#5940']);
        },
      );
    },
  );

  group(
    "Given harbor's open issues, your last look at each of its tabs a day ago, Community open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborIssues.backend());

      Future<void> openCommunity(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.community);
      }

      /// mbaker's comment on #6150 an hour before the drawing, told.
      void commentOnLocalDatabase() => backend.tellIssues(MadeUp.harbor.id, [
        for (final row in HarborIssues.all)
          row.number == HarborIssues.localDatabase.number
              ? row.copyWith(
                  lastWord: IssueWord(
                    login: 'mbaker',
                    at: HarborIssues.ago(const Duration(hours: 1)),
                  ),
                  othersAt: HarborIssues.ago(const Duration(hours: 1)),
                )
              : row,
      ]);

      testWidgets("when mbaker comments on #6150, under Earlier, "
          'then its rows stand where they stood (A400).', (tester) async {
        await openCommunity(tester);

        commentOnLocalDatabase();
        await settle(tester);

        expect(listedIssues(tester), [6158, 5983, 6115, 6150]);
      });

      testWidgets(
        "when mbaker comments on #6150, under Earlier, "
        "then a line over its rows says 1 new since you opened it (A400's answer 1).",
        (tester) async {
          await openCommunity(tester);

          commentOnLocalDatabase();
          await settle(tester);

          expect(find.text(ProjectIssuesList.cameInLabel(1)), findsOneWidget);
        },
      );

      testWidgets(
        "when mbaker comments on #6150 and the line over its rows is clicked, "
        "then #6150 stands first under New since you last looked (A400's answer 1).",
        (tester) async {
          await openCommunity(tester);
          commentOnLocalDatabase();
          await settle(tester);

          await tester.tap(find.text(ProjectIssuesList.cameInLabel(1)));
          await settle(tester);

          expect(issuesListed(tester).take(2), [
            'NEW SINCE YOU LAST LOOKED',
            '#6150',
          ]);
        },
      );

      testWidgets(
        'when Yours is chosen, '
        "then Community's look moves to the latest you were shown there, #6158's opening.",
        (tester) async {
          await openCommunity(tester);

          await showIssueTab(tester, IssueTab.yours);

          expect(backend.issueLooksAsked, [
            (MadeUp.harbor.id, IssueTab.community, HarborIssues.grpc.othersAt),
          ]);
        },
      );

      testWidgets('when its PRs are opened, then its Issues again, '
          'then it shows Community, the tab you left it on.', (tester) async {
        await openCommunity(tester);

        await showProject(
          tester,
          MadeUp.harbor.id,
          page: ProjectPage.pullRequests,
        );
        await settle(tester);
        await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
        await settle(tester);

        expect(listedIssues(tester), [6158, 5983, 6115, 6150]);
      });

      testWidgets(
        'when socket is typed in its Find, '
        "then the tab holds #6150 alone, its line saying it's in a comment (A400's answer 5).",
        (tester) async {
          await openCommunity(tester);

          await tester.enterText(
            find.descendant(
              of: find.byType(IssuesFind),
              matching: find.byType(EditableText),
            ),
            'socket',
          );
          await settle(tester);

          expect(
            (
              rows: listedIssues(tester).join(', '),
              where: inIssueRow(
                HarborIssues.localDatabase.number,
                find.textContaining('in a comment', findRichText: true),
              ).evaluate().length,
            ),
            (rows: '6150', where: 1),
          );
        },
      );

      testWidgets('when berth is typed in its Find, then Escape pressed, '
          'then the tab holds its four rows again.', (tester) async {
        await openCommunity(tester);
        await tester.enterText(
          find.descendant(
            of: find.byType(IssuesFind),
            matching: find.byType(EditableText),
          ),
          'berth',
        );
        await settle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(listedIssues(tester), [6158, 5983, 6115, 6150]);
      });

      testWidgets('when berth is typed in its Find, '
          'then the tab holds #5983 and #6150, whose titles hold it.', (
        tester,
      ) async {
        await openCommunity(tester);

        await tester.enterText(
          find.descendant(
            of: find.byType(IssuesFind),
            matching: find.byType(EditableText),
          ),
          'berth',
        );
        await settle(tester);

        expect(listedIssues(tester), [5983, 6150]);
      });

      testWidgets(
        "when #6150's row is clicked, "
        "then #6150 stands in the list's place, the list out of sight and no glance over it (github.md, *An issue, opened*).",
        (tester) async {
          await openCommunity(tester);

          await tester.tap(issueRow(HarborIssues.localDatabase.number));
          await settle(tester);

          expect(
            (
              issue: inIssue(
                find.text(HarborIssues.localDatabase.title),
              ).evaluate().isNotEmpty,
              glance: issueGlance.evaluate().length,
              list: issuesList.hitTestable().evaluate().length,
            ),
            (issue: true, glance: 0, list: 0),
          );
        },
      );

      testWidgets("when #6150's row is clicked, then its ‹, "
          'then the list stands again, no issue over it.', (tester) async {
        await openCommunity(tester);
        await tester.tap(issueRow(HarborIssues.localDatabase.number));
        await settle(tester);

        await clickBack(tester);

        expect(
          (
            issue: issueView.evaluate().length,
            list: issuesList.hitTestable().evaluate().length,
          ),
          (issue: 0, list: 1),
        );
      });

      testWidgets("when #6150's row is clicked with Shift, "
          'then its issue opens at a glance over the list.', (tester) async {
        await openCommunity(tester);

        await shiftClickIssueRow(tester, HarborIssues.localDatabase.number);
        await settle(tester);

        expect(
          inGlance(find.text(HarborIssues.localDatabase.title)),
          findsWidgets,
        );
      });

      testWidgets(
        "when #6150's row is clicked with Shift, then its glance's ⤢, "
        "then #6150 stands in the list's place, the glance gone and the list out of sight.",
        (tester) async {
          await openCommunity(tester);
          await shiftClickIssueRow(tester, HarborIssues.localDatabase.number);
          await settle(tester);

          await clickInPlace(tester);

          expect(
            (
              issue: issueView.evaluate().length,
              glance: issueGlance.evaluate().length,
              list: issuesList.hitTestable().evaluate().length,
            ),
            (issue: 1, glance: 0, list: 0),
          );
        },
      );

      testWidgets(
        "when #6150's row is clicked with Shift, then its glance's ⤢, then the issue's ‹, "
        'then the list stands again with no glance over it, rather than the PRs.',
        (tester) async {
          await openCommunity(tester);
          await shiftClickIssueRow(tester, HarborIssues.localDatabase.number);
          await settle(tester);
          await clickInPlace(tester);

          await clickBack(tester);

          expect(
            (
              issue: issueView.evaluate().length,
              glance: issueGlance.evaluate().length,
              list: issuesList.hitTestable().evaluate().length,
            ),
            (issue: 0, glance: 0, list: 1),
          );
        },
      );

      testWidgets(
        'when its PRs are opened, mbaker comments on #6150, and its Issues opens again, '
        "then #6150 stands first under New since you last looked, the tab taking its next look as it opens (A400's early read, 1).",
        (tester) async {
          await openCommunity(tester);
          await showProject(
            tester,
            MadeUp.harbor.id,
            page: ProjectPage.pullRequests,
          );
          await settle(tester);

          commentOnLocalDatabase();
          await settle(tester);
          await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
          await settle(tester);

          expect(issuesListed(tester), [
            'NEW SINCE YOU LAST LOOKED',
            '#6150',
            'EARLIER',
            '#6158',
            '#5983',
            '#6115',
          ]);
        },
      );

      testWidgets(
        'when berth is typed in its Find, then berths while its answer is on its way, '
        "then the tab still holds #5983 and #6150, Find's last answer (A400's early read, 4).",
        (tester) async {
          await openCommunity(tester);
          await tester.enterText(
            find.descendant(
              of: find.byType(IssuesFind),
              matching: find.byType(EditableText),
            ),
            'berth',
          );
          await settle(tester);
          backend.issueFindHeld = Completer();
          addTearDown(() => backend.issueFindHeld!.complete());

          await tester.enterText(
            find.descendant(
              of: find.byType(IssuesFind),
              matching: find.byType(EditableText),
            ),
            'berths',
          );
          await settle(tester);

          expect(listedIssues(tester), [5983, 6150]);
        },
      );

      testWidgets(
        'when berth is typed in its Find and the server refuses it, '
        "then the tab says it couldn't find berth, with no row (A400's early read, 4).",
        (tester) async {
          await openCommunity(tester);
          backend.issueFindRefusal = 'GitHub is out of reach';

          await tester.enterText(
            find.descendant(
              of: find.byType(IssuesFind),
              matching: find.byType(EditableText),
            ),
            'berth',
          );
          await settle(tester);

          expect(
            (
              said: find
                  .textContaining("Couldn't find “berth” in harbor's issues")
                  .evaluate()
                  .length,
              rows: listedIssues(tester).length,
            ),
            (said: 1, rows: 0),
          );
        },
      );

      testWidgets('when quay is typed in its Find, which no issue holds, '
          'then the tab says No results (github.md).', (tester) async {
        await openCommunity(tester);

        await tester.enterText(
          find.descendant(
            of: find.byType(IssuesFind),
            matching: find.byType(EditableText),
          ),
          'quay',
        );
        await settle(tester);

        expect(issuesListed(tester), ['No results']);
      });

      testWidgets(
        "when #6150's row is clicked with Shift and its PRs are opened, "
        "then no glance stands over the PRs (A400's early read, fix 3).",
        (tester) async {
          await openCommunity(tester);
          await shiftClickIssueRow(tester, HarborIssues.localDatabase.number);
          await settle(tester);

          await showProject(
            tester,
            MadeUp.harbor.id,
            page: ProjectPage.pullRequests,
          );
          await settle(tester);

          expect(
            inGlance(find.text(HarborIssues.localDatabase.title)),
            findsNothing,
          );
        },
      );

      testWidgets(
        'when Yours is chosen, '
        "then the tabs swap as another view comes, both drawn midway and one at rest by motion.md's limit (A400's early read, fix 2).",
        (tester) async {
          await openCommunity(tester);

          await tester.tap(
            find
                .descendant(
                  of: find.byType(IssueTabSwitch),
                  matching: find.textContaining(IssueTab.yours.label),
                )
                .first,
          );
          await tester.pump();
          await tester.pump(midMotion);
          final midway = find.byType(IssuesTabList).evaluate().length;
          await tester.pump(motionLimit - midMotion);
          await tester.pump();

          expect(
            (
              midway: midway,
              atLimit: find.byType(IssuesTabList).evaluate().length,
            ),
            (midway: 2, atLimit: 1),
          );
        },
      );
    },
  );

  group(
    "Given harbor's open issues, your last look at each of its tabs a day ago, Collaborators open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborIssues.backend());

      testWidgets(
        'when you open #6200 in harbor on GitHub, '
        'then a line over its rows says 1 new since you opened it, none of them moving (A400, round 2, answer 2).',
        (tester) async {
          await startOnIssues(tester, backend);

          backend.tellIssues(MadeUp.harbor.id, [
            ...HarborIssues.all,
            HarborIssues.opened(
              6200,
              'Opened by you a moment ago',
              at: HarborIssues.ago(const Duration(minutes: 5)),
            ),
          ]);
          await settle(tester);

          expect(issuesListed(tester), [
            '1 new since you opened it',
            '#6021',
            '#5921',
            '#5940',
            '#5877',
          ]);
        },
      );

      testWidgets(
        'when you open #6200 in harbor on GitHub and the line of what came in is clicked, '
        'then #6200 stands first, under no head, as your own words are never new to you (A400, round 2, answer 2).',
        (tester) async {
          await startOnIssues(tester, backend);

          backend.tellIssues(MadeUp.harbor.id, [
            ...HarborIssues.all,
            HarborIssues.opened(
              6200,
              'Opened by you a moment ago',
              at: HarborIssues.ago(const Duration(minutes: 5)),
            ),
          ]);
          await settle(tester);
          await tester.tap(find.text(ProjectIssuesList.cameInLabel(1)));
          await settle(tester);

          expect(issuesListed(tester), [
            '#6200',
            '#6021',
            '#5921',
            '#5940',
            '#5877',
          ]);
        },
      );

      testWidgets(
        'when you answer #6021 on GitHub, '
        "then no line says it came in, as your own words never count (A400's early read, 3).",
        (tester) async {
          await startOnIssues(tester, backend);

          backend.tellIssues(MadeUp.harbor.id, [
            for (final row in HarborIssues.all)
              row.number == HarborIssues.cliFlag.number
                  ? row.copyWith(
                      lastWord: IssueWord(
                        login: 'harbor-owner',
                        byYou: true,
                        at: HarborIssues.ago(const Duration(minutes: 5)),
                      ),
                    )
                  : row,
          ]);
          await settle(tester);

          expect(issuesListed(tester), ['#6021', '#5921', '#5940', '#5877']);
        },
      );

      testWidgets(
        "when #6115's author joins the collaborators, its issue moving into the tab, "
        "then no line says it came in, as nobody wrote (A400's early read, 3).",
        (tester) async {
          await startOnIssues(tester, backend);

          backend.tellIssues(MadeUp.harbor.id, [
            for (final row in HarborIssues.all)
              row.number == HarborIssues.tideSchema.number
                  ? row.copyWith(group: PullRequestLane.collaborators)
                  : row,
          ]);
          await settle(tester);

          expect(issuesListed(tester), ['#6021', '#5921', '#5940', '#5877']);
        },
      );
    },
  );

  testWidgets(
    "Given harbor's first read of GitHub going, no issue told yet, your last look at each of its tabs a day ago, Community open, "
    'when the read ends with its issues, '
    "then Community lists what came since you looked first, with no line of what came in (A400's early read, 2).",
    (tester) async {
      final backend = HarborIssues.backend(issues: const []);
      backend.tellIssues(MadeUp.harbor.id, const [], read: false);
      await startOnIssues(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      backend.tellIssues(MadeUp.harbor.id, HarborIssues.all);
      await settle(tester);

      expect(issuesListed(tester), [
        'NEW SINCE YOU LAST LOOKED',
        '#6158',
        '#5983',
        'EARLIER',
        '#6115',
        '#6150',
      ]);
    },
  );

  group("Given harbor's open issues, none of them yours,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborIssues.backend(issues: [HarborIssues.grpc]));

    testWidgets(
      'when Yours is chosen, '
      'then its face says No open issues and harbor-dev/harbor, at rest (github.md; A470).',
      (tester) async {
        await startOnIssues(tester, backend);

        await showIssueTab(tester, IssueTab.yours);

        expect(faceRead(tester, issuesList), [
          'No open issues',
          'harbor-dev/harbor',
        ]);
        expect(faceWorks(tester, issuesList), isFalse);
      },
    );

    testWidgets(
      'when Yours is chosen and its Issues opened again from Overview, their reading going on, and the frames that follow are watched for a second, '
      'then each still says No open issues (A470).',
      (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);
        await tester.tap(projectViewNamed('Overview'));
        await waitOutMotion(tester);
        backend.tellIssues(MadeUp.harbor.id, [HarborIssues.grpc], read: false);

        await tester.tap(projectViewNamed('Issues'));
        final said = await eachFrame(
          tester,
          const Duration(seconds: 1),
          () => find
              .descendant(of: issuesList, matching: find.text('No open issues'))
              .evaluate()
              .length,
        );

        expect(said, everyElement(1));
      },
    );

    testWidgets(
      "when Yours is chosen and #6021, yours, comes in with quayside's comment an hour ago, "
      "then a line says 1 new since you opened it, where the face stood (A400's answer 1; A470).",
      (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        backend.tellIssues(MadeUp.harbor.id, [
          HarborIssues.grpc,
          HarborIssues.cliFlag.copyWith(
            lastWord: IssueWord(
              login: 'quayside',
              at: HarborIssues.ago(const Duration(hours: 1)),
            ),
            othersAt: HarborIssues.ago(const Duration(hours: 1)),
          ),
        ]);
        await settle(tester);

        expect(
          (
            line: find.text(ProjectIssuesList.cameInLabel(1)).evaluate().length,
            face: ruddrFaceIn(issuesList).evaluate().length,
          ),
          (line: 1, face: 0),
        );
      },
    );

    testWidgets(
      'when Yours is chosen and you open #6300 in harbor on GitHub, '
      'then #6300 stands in Yours at once, where the face stood (A400, round 2, answer 2).',
      (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        backend.tellIssues(MadeUp.harbor.id, [
          HarborIssues.grpc,
          HarborIssues.opened(
            6300,
            'Quay lamp',
            at: HarborIssues.ago(const Duration(minutes: 5)),
          ),
        ]);
        await settle(tester);

        expect(issuesListed(tester), ['#6300']);
        expect(ruddrFaceIn(issuesList), findsNothing);
      },
    );
  });

  testWidgets(
    "Given harbor's open issues, "
    'when its Issues opens, '
    "then the columns' names stand over its rows: Issue, Pull request, Agent and Last word (issue-agents/p1 A).",
    (tester) async {
      await startOnIssues(tester, HarborIssues.backend());

      expect(
        [
          for (final text in tester.widgetList<Text>(
            find.descendant(
              of: find.byType(IssueColumnsHead),
              matching: find.byType(Text),
            ),
          ))
            ?text.data,
        ],
        ['Issue', 'Pull request', 'Agent', 'Last word'],
      );
    },
  );

  testWidgets(
    'Given harbor on GitHub as harbor-dev/harbor, '
    'when its Issues opens, '
    "then its head reads Issues, then harbor-dev/harbor alone (page 106; A400's early read, fix 4).",
    (tester) async {
      await startOnIssues(tester, HarborIssues.backend());

      expect(
        (
          title: viewReading('Issues').evaluate().length,
          detail: viewReading('harbor-dev/harbor').evaluate().length,
        ),
        (title: 1, detail: 1),
      );
    },
  );

  group(
    "Given harbor's 200 open issues in Community and 200 in Collaborators, Community open, taken down 1,000 points,",
    () {
      late FakeBackend backend;

      setUp(() {
        final many = HarborIssues.many(200);
        backend = HarborIssues.backend(
          issues: [
            ...many,
            for (final row in many)
              ProjectIssue(
                number: row.number + 1000,
                title: row.title,
                author: 'quayside',
                group: PullRequestLane.collaborators,
                openedAt: row.openedAt,
                lastWord: row.lastWord,
                othersAt: row.othersAt,
              ),
          ],
        );
      });

      Future<int> openDown(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await turnWheel(tester, tester.getCenter(issuesList), 1000);
        await settle(tester);
        return firstIssueInView(tester);
      }

      testWidgets(
        'when Collaborators is chosen, then Community again, '
        "then Community stands on the row it was left on (A400's early read, fix 1).",
        (tester) async {
          final left = await openDown(tester);

          await showIssueTab(tester, IssueTab.collaborators);
          await showIssueTab(tester, IssueTab.community);

          expect(firstIssueInView(tester), left);
        },
      );

      testWidgets("when the first row in view is clicked, then its issue's ‹, "
          'then Community stands on the row it was left on.', (tester) async {
        final left = await openDown(tester);
        await tester.tap(issueRow(left));
        await settle(tester);

        await clickBack(tester);

        expect(firstIssueInView(tester), left);
      });

      testWidgets(
        'when its PRs are opened, then its Issues again, '
        "then Community stands on the row it was left on (A400's early read, fix 1).",
        (tester) async {
          final left = await openDown(tester);

          await showProject(
            tester,
            MadeUp.harbor.id,
            page: ProjectPage.pullRequests,
          );
          await settle(tester);
          await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
          await settle(tester);

          expect(firstIssueInView(tester), left);
        },
      );
    },
  );

  testWidgets(
    "Given harbor's open issues, "
    'when Yours is chosen in its Issues, '
    'then it holds those you opened or are assigned to, the latest first, not #5877, which you only answered.',
    (tester) async {
      await startOnIssues(tester, HarborIssues.backend());

      await showIssueTab(tester, IssueTab.yours);

      expect(listedIssues(tester), [6021, 5940]);
    },
  );

  testWidgets(
    "Given harbor's open issues, GitHub out of reach since it read them 2 h before the drawing, "
    'when its Issues opens, '
    "then a line over its rows says GitHub is out of reach, as read 2 h ago (A400's answer 2).",
    (tester) async {
      final backend = HarborIssues.backend()
        ..issuesOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborIssues.ago(const Duration(hours: 2)),
        );

      await startOnIssues(tester, backend);

      expect(find.text(GitHubOutOfReach.labelOf('2 h')), findsOneWidget);
    },
  );

  testWidgets(
    "Given harbor's Issues open, its one issue 4 days old and GitHub out of reach since it read it 2 minutes before, "
    'when 3 hours pass, '
    'then the line over its rows says it was read 3 h ago.',
    (tester) async {
      final backend = HarborIssues.backend(issues: [HarborIssues.localDatabase])
        ..issuesOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborIssues.ago(const Duration(minutes: 2)),
        );
      await startOnIssues(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      await tester.pump(const Duration(hours: 3));
      await tester.pump();

      expect(find.text(GitHubOutOfReach.labelOf('3 h')), findsOneWidget);
    },
  );

  testWidgets(
    "Given harbor's Issues open, GitHub out of reach since it read them 2 h before, "
    'when GitHub is reached again, '
    'then its rows stand with no line over them.',
    (tester) async {
      final backend = HarborIssues.backend()
        ..issuesOutOfReach(
          MadeUp.harbor.id,
          readAt: HarborIssues.ago(const Duration(hours: 2)),
        );
      await startOnIssues(tester, backend);

      backend.tellIssues(MadeUp.harbor.id, HarborIssues.all);
      await deliver(tester);
      await waitOutMotion(tester);

      expect(
        (
          line: find.byType(GitHubOutOfReach).evaluate().length,
          rows: listedIssues(tester).isNotEmpty,
        ),
        (line: 0, rows: true),
      );
    },
  );

  group(
    "Given harbor's open issues, none of them yours, as GitHub was read 5 minutes before, and GitHub out of reach since,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend(issues: [HarborIssues.grpc])
          ..issuesOutOfReach(
            MadeUp.harbor.id,
            readAt: HarborIssues.ago(const Duration(minutes: 5)),
          ),
      );

      testWidgets(
        'when Yours is chosen, '
        'then a line says as read 5 min ago, over the face that says No open issues and harbor-dev/harbor.',
        (tester) async {
          await startOnIssues(tester, backend);

          await showIssueTab(tester, IssueTab.yours);

          expect(faceRead(tester, issuesList), [
            'No open issues',
            'harbor-dev/harbor',
          ]);
          expect(
            tester.getRect(find.text(GitHubOutOfReach.labelOf('5 min'))).bottom,
            lessThan(tester.getRect(ruddrFaceIn(issuesList)).top),
          );
        },
      );

      testWidgets('when Yours is chosen and GitHub is reached again, '
          'then its face says No open issues with no line over it.', (
        tester,
      ) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);

        backend.tellIssues(MadeUp.harbor.id, [HarborIssues.grpc]);
        await deliver(tester);
        await waitOutMotion(tester);

        expect(issuesWaitRead(tester), ['No open issues', 'harbor-dev/harbor']);
      });
    },
  );

  testWidgets(
    'Given harbor with one open issue, #6300, yours, which nobody answered yet, and none of its tabs looked at before, '
    'when Yours is opened and left, quayside answers #6300, and Yours is opened again, '
    'then #6300 stands under New since you last looked.',
    (tester) async {
      final own = HarborIssues.opened(
        6300,
        'Quay lamp',
        at: HarborIssues.ago(const Duration(days: 3)),
      );
      final backend = HarborIssues.backend(
        issues: [own],
        looks: const IssueLooks(),
      );
      await startOnIssues(tester, backend);

      await showIssueTab(tester, IssueTab.yours);
      await showIssueTab(tester, IssueTab.collaborators);
      backend.tellIssues(MadeUp.harbor.id, [
        own.copyWith(
          lastWord: IssueWord(
            login: 'quayside',
            at: HarborIssues.ago(const Duration(hours: 1)),
          ),
          othersAt: HarborIssues.ago(const Duration(hours: 1)),
        ),
      ]);
      await showIssueTab(tester, IssueTab.yours);

      expect(issuesListed(tester), [
        'NEW SINCE YOU LAST LOOKED',
        '#6300',
        'EARLIER',
      ]);
    },
  );

  testWidgets(
    "Given harbor's open issues, #5921 titled \"Fix __init__ when `--berth` is *unset*\", "
    'when the list is read, '
    'then its row draws --berth as code, and its other marks as typed, as GitHub does.',
    (tester) async {
      final backend = HarborIssues.backend(
        issues: [
          for (final row in HarborIssues.all)
            row.number == 5921
                ? row.copyWith(title: 'Fix __init__ when `--berth` is *unset*')
                : row,
        ],
      );

      await startOnIssues(tester, backend);

      final title = tester.widget<Text>(
        inIssueRow(5921, find.textContaining('__init__')),
      );
      expect(
        [
          for (final span in (title.textSpan! as TextSpan).children!)
            (
              (span as TextSpan).text,
              code: span.style?.fontFamily == Fonts.code,
            ),
        ],
        [
          ('Fix __init__ when ', code: false),
          ('--berth', code: true),
          (' is *unset*', code: false),
        ],
      );
    },
  );

  group(
    "Given harbor's open issues, Yours open, the pointer resting on #6021's row, which no chat holds,",
    () {
      late FakeBackend backend;

      setUp(() => backend = HarborIssues.backend());

      /// Opens #6021's Start, and gives the mouse resting on its row.
      Future<TestGesture> openStartOn6021(WidgetTester tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.yours);
        return openStart(tester, HarborIssues.cliFlag.number);
      }

      /// Starts a new chat on #6021 from its Start's sheet, and gives the
      /// mouse resting on its row.
      Future<TestGesture> startNewChat(WidgetTester tester) async {
        final mouse = await openStartOn6021(tester);
        await clickInStart(tester, 'New chat');
        await clickInStart(tester, 'Start chat');
        return mouse;
      }

      testWidgets(
        'when its Start is clicked, '
        "then its sheet holds #6021's ask, then New chat, then harbor's chats.",
        (tester) async {
          await openStartOn6021(tester);

          expect(
            (
              ask: inStartSheet(
                find.text(issueAskOf(6021), findRichText: true),
              ).evaluate().length,
              newChat: inStartSheet(find.text('New chat')).evaluate().length,
              docsPass: inStartSheet(find.text('Docs pass')).evaluate().length,
              releaseNotes: inStartSheet(
                find.text('Release notes'),
              ).evaluate().length,
            ),
            (ask: 1, newChat: 1, docsPass: 1, releaseNotes: 1),
          );
        },
      );

      testWidgets(
        'when its Start, then Release notes, are clicked, '
        'then Release notes is given #6021 with its ask, nothing written on GitHub.',
        (tester) async {
          await openStartOn6021(tester);

          await clickInStart(tester, 'Release notes');

          expect(backend.issuesGiven, [
            (
              MadeUp.harbor.id,
              6021,
              HarborAsk.releaseNotes.id,
              issueAskOf(6021),
            ),
          ]);
        },
      );

      testWidgets(
        'when its Start, New chat and Start chat are clicked, '
        "then a chat with no role starts in harbor on #6021, its ask its first message's start (A806).",
        (tester) async {
          await startNewChat(tester);

          expect(
            (
              started: [
                for (final (project, number, _)
                    in backend.issueCoordinatorsStarted)
                  (project, number),
              ].singleOrNull,
              task: backend.launched.last.$3.startsWith(issueAskOf(6021)),
              role: backend.launched.last.$5,
            ),
            (started: (MadeUp.harbor.id, 6021), task: true, role: null),
          );
        },
      );

      testWidgets('when its Start is clicked, '
          'then its box asks for a plan before implementing (A806).', (
        tester,
      ) async {
        await openStartOn6021(tester);

        expect(
          inStartSheet(
            find.text(
              'Work on #6021: read it and its comments, then show me your plan before implementing.',
              findRichText: true,
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when its Start is clicked, its box kept with the words it came with before A806, '
        'then it holds the words it comes with now (A806).',
        (tester) async {
          await startOnIssues(tester, backend);
          await showIssueTab(tester, IssueTab.yours);
          containerOf(tester)
              .read(composerDraftsProvider.notifier)
              .write(
                issueAskDraft((MadeUp.harbor.id, 6021)),
                'Work on #6021: read it and its comments, then show me your plan '
                'before you change anything.',
              );

          await openStart(tester, HarborIssues.cliFlag.number);

          expect(
            inStartSheet(find.text(issueAskOf(6021), findRichText: true)),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its Start and New chat are clicked and Coordinator is picked in its card, '
        'then its row reads New coordinator and its button Start coordinator (A806).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New chat');

          await pickRoleInAsk(tester, 'Coordinator');

          expect(_namesInStart(), ['New coordinator', 'Start coordinator']);
        },
      );

      testWidgets(
        'when its Start and New chat are clicked, Coordinator is picked in its card and No role after it, '
        'then its row reads New chat and its button Start chat (A806).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New chat');
          await pickRoleInAsk(tester, 'Coordinator');

          await pickRoleInAsk(tester, 'No role');

          expect(_namesInStart(), ['New chat', 'Start chat']);
        },
      );

      testWidgets(
        'when its Start and New chat are clicked, Coordinator is picked in its card and Reviewer after it, '
        'then its row reads New reviewer and its button Start reviewer (A806).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New chat');
          await pickRoleInAsk(tester, 'Coordinator');

          await pickRoleInAsk(tester, 'Reviewer');

          expect(_namesInStart(), ['New reviewer', 'Start reviewer']);
        },
      );

      testWidgets(
        'when its Start and New chat are clicked, Coordinator is picked in its card, whose file names Claude on Opus · max, and No role after it, and Start chat is clicked, '
        'then a chat with no role starts on #6021, still on Claude, on its own Opus · high (A806).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New chat');
          await pickRoleInAsk(tester, 'Coordinator');
          await pickRoleInAsk(tester, 'No role');

          await clickInStart(tester, 'Start chat');

          final (_, issue, chat) = backend.issueCoordinatorsStarted.single;
          expect(
            (issue, startedOn(backend, chat)),
            (
              6021,
              (role: null, agent: AgentKind.claude, runsOn: 'Opus · high'),
            ),
          );
        },
      );

      testWidgets(
        'when its Start and New chat are clicked, Coordinator is picked in its card, whose file names Claude on Opus · max, and Start coordinator is clicked, '
        'then a coordinator starts on #6021, on Claude, Opus · max (A806).',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New chat');
          await pickRoleInAsk(tester, 'Coordinator');

          await clickInStart(tester, 'Start coordinator');

          final (_, issue, chat) = backend.issueCoordinatorsStarted.single;
          expect(
            (issue, startedOn(backend, chat)),
            (
              6021,
              (
                role: 'coordinator',
                agent: AgentKind.claude,
                runsOn: 'Opus · max',
              ),
            ),
          );
        },
      );

      testWidgets(
        'when its Start and New chat are clicked, Claude on Opus · high by itself, then Sonnet in its card and Start chat, '
        'then the new chat starts on Sonnet · high, as its card shows it.',
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'New chat');
          await clickInStart(tester, 'Sonnet');

          await clickInStart(tester, 'Start chat');

          expect(backend.launchedOn, [('Sonnet', 'high')]);
        },
      );

      testWidgets(
        'when its Start, New chat and Start chat are clicked, '
        "then you stay on the list, #6021's row naming the chat after the issue, without its title's backticks.",
        (tester) async {
          await startNewChat(tester);

          // The row's title is drawn with its code spans, as rich text;
          // the chat's name, in its Work, is plain.
          expect(
            (
              list: issuesList.evaluate().length,
              chat: inIssueRow(
                6021,
                find.byWidgetPredicate(
                  (widget) =>
                      widget is Text &&
                      widget.data == 'The CLI forgets --berth on restart',
                ),
              ).evaluate().length,
            ),
            (list: 1, chat: 1),
          );
        },
      );

      testWidgets('when its Start, New chat and Start chat are clicked, '
          "then the toast says where it went, by the chat's name, with Undo.", (
        tester,
      ) async {
        await startNewChat(tester);

        expect(
          (
            head: find
                .text('Sent to The CLI forgets --berth on restart')
                .evaluate()
                .length,
            undo: find.text('Undo').evaluate().length,
          ),
          (head: 1, undo: 1),
        );
      });

      testWidgets("when a chat is started on it and the toast's Undo clicked, "
          "then that chat goes, and #6021's hover holds Start again.", (
        tester,
      ) async {
        final mouse = await startNewChat(tester);

        await tester.tap(find.text('Undo'));
        await settle(tester);
        await mouse.moveTo(
          tester.getCenter(issueRow(6021)) + const Offset(2, 0),
        );
        await settle(tester);

        expect(
          (
            taken: backend.issuesTakenBack.singleOrNull,
            start: inIssueRow(
              6021,
              find.text(StartIssueSheet.head),
            ).evaluate().length,
          ),
          (taken: (MadeUp.harbor.id, 6021), start: 1),
        );
      });

      testWidgets(
        'when Release notes is given it by its Start, and Release notes opened, '
        "then its head names #6021 after its name (A400's answer 4).",
        (tester) async {
          await openStartOn6021(tester);
          await clickInStart(tester, 'Release notes');

          await showChat(tester, HarborAsk.releaseNotes.id);
          await settle(tester);

          expect(
            find.descendant(
              of: find.descendant(
                of: find.byType(ChatArea),
                matching: find.byType(ChatNameWithIssues),
              ),
              matching: find.text('#6021'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group("Given harbor's open issues, #5921 started in Docs pass,", () {
    testWidgets('when the pointer rests on its row, '
        'then its hover holds no Start, its Work naming Docs pass.', (
      tester,
    ) async {
      await startOnIssues(tester, HarborIssues.backend());

      await restOnIssue(tester, 5921);

      expect(
        (
          start: inIssueRow(
            5921,
            find.text(StartIssueSheet.head),
          ).evaluate().length,
          chat: inIssueRow(5921, find.text('Docs pass')).evaluate().length,
        ),
        (start: 0, chat: 1),
      );
    });

    testWidgets('when Docs pass is clicked in its Work, '
        'then Docs pass opens.', (tester) async {
      await startOnIssues(tester, HarborIssues.backend());

      await tester.tap(inIssueRow(5921, find.text('Docs pass')));
      await settle(tester);

      expect(containerOf(tester).read(openChatIdProvider), MadeUp.docsPass.id);
    });
  });

  group(
    "Given harbor's open issues, Community open, #5983 closed by PR #5602,",
    () {
      testWidgets("when #5602's badge in #5983's row is clicked, "
          "then PR #5602's review stands beside the list (A659).", (
        tester,
      ) async {
        await startOnIssues(tester, HarborIssues.backend());
        await showIssueTab(tester, IssueTab.community);

        await tester.tap(inIssueRow(5983, find.text('#5602')));
        await settle(tester);

        expect(
          (
            review: pullReview.evaluate().length,
            row: issueRow(5983).hitTestable().evaluate().length,
          ),
          (review: 1, row: 1),
        );
      });

      testWidgets(
        "when #5602's badge in #5983's row is clicked, then its review's ‹, "
        "then the list stands again, #5983's row in it.",
        (tester) async {
          await startOnIssues(tester, HarborIssues.backend());
          await showIssueTab(tester, IssueTab.community);
          await tester.tap(inIssueRow(5983, find.text('#5602')));
          await settle(tester);

          await tester.tap(findTip('Back to Issues'));
          await settle(tester);

          expect(issueRow(5983), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given harbor's open issues, Community open, #5983 closed by PR #5602, and its text read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend()
          ..tellIssue(
            MadeUp.harbor.id,
            HarborIssues.glanceOf(HarborIssues.poolTimeout),
          ),
      );

      testWidgets("when #5983's row is clicked, "
          'then its head says Closed by #5602 (A473).', (tester) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.community);

        await clickIssueRow(tester, 5983);
        await settle(tester);

        expect(
          inIssue(find.text('Closed by #5602', findRichText: true)),
          findsOneWidget,
        );
      });

      testWidgets(
        "when #5983's row is clicked with Shift, then its glance's ⤢, "
        'then its head says Closed by #5602, at a glance and in place (A473).',
        (tester) async {
          final closedBy = find.text('Closed by #5602', findRichText: true);
          await startOnIssues(tester, backend);
          await showIssueTab(tester, IssueTab.community);
          await shiftClickIssueRow(tester, 5983);
          await settle(tester);
          final glanced = find
              .descendant(of: issueGlance, matching: closedBy)
              .evaluate()
              .length;

          await clickInPlace(tester);

          expect(
            (glance: glanced, place: inIssue(closedBy).evaluate().length),
            (glance: 1, place: 1),
          );
        },
      );

      testWidgets("when #5983's row is clicked, and Closed by #5602 in it, "
          "then PR #5602's review stands beside the issue (A473; A659).", (
        tester,
      ) async {
        await startOnIssues(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await clickIssueRow(tester, 5983);
        await settle(tester);

        await tester.tap(
          inIssue(find.text('Closed by #5602', findRichText: true)),
        );
        await settle(tester);

        expect(pullReview, findsOneWidget);
      });
    },
  );

  testWidgets('Given harbor on GitHub, '
      'when Projects opens on it, '
      'then its views read Issues over PRs, Issues with no count and no dot.', (
    tester,
  ) async {
    await startOnIssues(tester, HarborIssues.backend());

    final issues = tester.widget<ProjectViewRow>(projectViewNamed('Issues'));

    expect(
      (
        views: viewsRead(tester).join(', '),
        count: issues.count,
        dot: issues.dot ?? false,
      ),
      (
        views:
            'Overview, Decisions, Pages, Notes, Issues, PRs, Code, Terminals',
        count: 0,
        dot: false,
      ),
    );
  });

  testWidgets(
    "Given harbor's 500 open issues in Community, Community open, "
    'when it is taken down a screen at a time, '
    'then at each step it builds only the rows on screen and a little past it.',
    (tester) async {
      await startOnIssues(
        tester,
        HarborIssues.backend(issues: HarborIssues.many(500)),
      );
      await showIssueTab(tester, IssueTab.community);

      final steps = await eachScreenDown(tester, issuesList, () {
        final (:built, :nearScreen) = builtNear(
          tester,
          scroll: issuesList,
          rows: find.byType(IssueTile, skipOffstage: false),
        );
        return (fewerThanAll: built < 500, nearScreen: nearScreen);
      });

      expect(steps.toSet(), {(fewerThanAll: true, nearScreen: true)});
    },
  );

  testWidgets(
    "Given harbor's open issues, Yours open, the pointer resting on #6021's row, "
    'when its Open on GitHub is clicked, '
    'then #6021 opens on GitHub, in the browser.',
    (tester) async {
      final links = OpenedLinks();
      await startOnIssues(
        tester,
        HarborIssues.backend(),
        overrides: [links.override],
      );
      await showIssueTab(tester, IssueTab.yours);
      await restOnIssue(tester, 6021);

      await tester.tap(inIssueRow(6021, findTip('Open on GitHub')));
      await settle(tester);

      expect(links.opened, [
        (
          Uri.parse('https://github.com/harbor-dev/harbor/issues/6021'),
          LaunchMode.externalApplication,
        ),
      ]);
    },
  );
}
