import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText, Offset, Size, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/project.dart' show Project;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/collaborators_list.dart'
    show CollaboratorsButton;
import 'package:ruddr_flutter/src/shell/issue_glance.dart' show IssueGlanceView;
import 'package:ruddr_flutter/src/shell/issue_view.dart' show IssueView;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/project_issues.dart'
    show IssueTabSwitch, IssuesFind;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/widgets/giving_head.dart';

import '../support/app.dart' show deliver, showProject;
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/motion.dart' show settle;
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart';
import '../support/repository_door.dart';

// The repository a project's Issues read (A493; github.md, *Which repository
// a project reads*; design page 98's head): named in their head by the PRs'
// own door to your fork and its source, a pick in either head being the
// project's, and its list, its look and its counts of that repository
// alone.

const _source = 'harbor-dev/harbor';
const _fork = 'harbor-owner/harbor';

/// harbor reading [reads], harbor-dev/harbor or your fork of it, both in its
/// folder, where gh reads your fork.
Project _harborOn(String reads) =>
    harborForked(source: _source, fork: _fork, ghDefault: _fork, reads: reads);

/// What the Issues' head says after its name and before its tabs.
String _headRead(WidgetTester tester) {
  final head = find.byType(GivingHead);
  final others = {
    for (final beside in [IssueTabSwitch, IssuesFind])
      ...tester.widgetList<Text>(
        find.descendant(
          of: find.descendant(of: head, matching: find.byType(beside)),
          matching: find.byType(Text),
        ),
      ),
  };
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: head, matching: find.byType(Text)),
    ))
      if (!others.contains(text))
        if (text.data case final words?
            when words != ProjectPage.issues.label &&
                words != CollaboratorsButton.label)
          words,
  ].join();
}

/// Lets harbor's list say it waits, once it has waited long enough to.
Future<void> _waitLongEnough(WidgetTester tester) async {
  await deliver(tester);
  await tester.pump(onItsWayAfter);
  await waitOutMotion(tester);
}

void main() {
  testWidgets('Given harbor on GitHub as harbor-dev/harbor alone, '
      'when its Issues opens, '
      'then its head says harbor-dev/harbor in plain words, with no door.', (
    tester,
  ) async {
    await startOnIssues(tester, HarborIssues.backend());

    expect(
      {'head': _headRead(tester), 'doors': repositoryDoor.evaluate().length},
      {'head': _source, 'doors': 0},
    );
  });

  group("Given harbor reading harbor-dev/harbor, the source of your fork, with page 106's issues, #5921 started in Docs pass, "
      "and your fork harbor-owner/harbor with two of its own, #12, yours, and a #5921 of quayside's no chat has,", () {
    late FakeBackend backend;

    setUp(
      () => backend = HarborIssues.backend(
        harbor: _harborOn(_source),
        others: {_fork: HarborForkIssues.all},
      ),
    );

    testWidgets('when its Issues opens and the door in its head is clicked, '
        "then its menu lists the two as the PRs' does, the source checked.", (
      tester,
    ) async {
      await startOnIssues(tester, backend);

      await openRepositories(tester);
      await waitOutMotion(tester);

      expect(repositoriesRead(tester), [
        (
          repository: _source,
          what: 'The source of your fork',
          checked: true,
          open: '${HarborPulls.all.length} open',
        ),
        (
          repository: _fork,
          what: "Your fork · The GitHub CLI's default in this folder",
          checked: false,
          open: '0 open',
        ),
      ]);
    });

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, "
      'then its head names it, and Collaborators lists its #5921 and #12 alone.',
      (tester) async {
        await startOnIssues(tester, backend);
        await openRepositories(tester);

        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        expect(
          {'head': _headRead(tester), 'rows': issuesListed(tester).join(' / ')},
          {'head': _fork, 'rows': '#5921 / #12'},
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, "
      "then each tab counts that repository's: 1 of yours, 2 collaborators', none of the community's.",
      (tester) async {
        await startOnIssues(tester, backend);
        final before = issueTabsRead(tester);
        await openRepositories(tester);

        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        expect(
          [before, issueTabsRead(tester)],
          [
            'Yours 2 / Collaborators 4 / Community 4',
            'Yours 1 / Collaborators 2 / Community',
          ],
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, "
      "then its #5921 names no chat, as Docs pass was started on harbor-dev/harbor's.",
      (tester) async {
        await startOnIssues(tester, backend);
        final before = inIssueRow(
          5921,
          find.text(MadeUp.docsPass.name),
        ).evaluate().length;
        await openRepositories(tester);

        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        expect(
          {
            'before': before,
            'now': inIssueRow(
              5921,
              find.text(MadeUp.docsPass.name),
            ).evaluate().length,
            'title': inIssueRow(
              5921,
              find.textContaining(HarborForkIssues.deck.title),
            ).evaluate().length,
          },
          {'before': 1, 'now': 0, 'title': 1},
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, and its PRs are opened, "
      "then the PRs' head names it too.",
      (tester) async {
        await startOnIssues(tester, backend);
        await openRepositories(tester);
        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        await showProject(
          tester,
          MadeUp.harbor.id,
          page: ProjectPage.pullRequests,
        );
        await waitOutMotion(tester);

        expect(
          find.descendant(of: repositoryDoor, matching: find.text(_fork)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its PRs' door, and its Issues opens, "
      'then its head names it, and Collaborators lists its #5921 and #12 alone.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await openRepositories(tester);
        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
        await waitOutMotion(tester);

        expect(
          {'head': _headRead(tester), 'rows': issuesListed(tester).join(' / ')},
          {'head': _fork, 'rows': '#5921 / #12'},
        );
      },
    );

    testWidgets(
      'when harbor is told to read harbor-owner/harbor, its issues not come yet, '
      "then its list shows the view's wait, Reading harbor's issues, with none of harbor-dev/harbor's rows or counts.",
      (tester) async {
        await startOnIssues(tester, backend);

        tellHarbor(backend, _harborOn(_fork));
        await _waitLongEnough(tester);

        expect(
          {
            'says': issuesWaitRead(tester).join(' / '),
            'rows': listedIssues(tester).join(' / '),
            'tabs': issueTabsRead(tester),
          },
          {
            'says': "Reading harbor's issues…",
            'rows': '',
            'tabs': 'Yours / Collaborators / Community',
          },
        );
      },
    );

    testWidgets(
      "when harbor is told to read harbor-owner/harbor, and a frame later that repository's issues come, "
      'then Collaborators lists its #5921 and #12 alone.',
      (tester) async {
        await startOnIssues(tester, backend);

        tellHarbor(backend, _harborOn(_fork));
        await deliver(tester);
        backend.tellIssues(MadeUp.harbor.id, HarborForkIssues.all);
        await waitOutMotion(tester);

        expect(issuesListed(tester), ['#5921', '#12']);
      },
    );

    testWidgets(
      "when harbor-owner/harbor's issues come before harbor is told to read it, "
      "then Collaborators still lists harbor-dev/harbor's four under its name.",
      (tester) async {
        await startOnIssues(tester, backend);

        backend.tellIssues(MadeUp.harbor.id, HarborForkIssues.all, from: _fork);
        await waitOutMotion(tester);

        expect(
          {'head': _headRead(tester), 'rows': issuesListed(tester).join(' / ')},
          {'head': _source, 'rows': '#6021 / #5921 / #5940 / #5877'},
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor's issues come, and a frame later harbor is told to read it, "
      'then Collaborators lists its #5921 and #12 alone.',
      (tester) async {
        await startOnIssues(tester, backend);

        backend.tellIssues(MadeUp.harbor.id, HarborForkIssues.all, from: _fork);
        await deliver(tester);
        tellHarbor(backend, _harborOn(_fork));
        await waitOutMotion(tester);

        expect(issuesListed(tester), ['#5921', '#12']);
      },
    );

    testWidgets(
      "when harbor is told to read harbor-owner/harbor, and the server doesn't answer in 20 s before any of its issues come, "
      "then its list says Couldn't read harbor's issues, never Reading for good.",
      (tester) async {
        await startOnIssues(tester, backend);

        tellHarbor(backend, _harborOn(_fork));
        await deliver(tester);
        backend.failIssues(
          MadeUp.harbor.id,
          TimeoutException('', const Duration(seconds: 20)),
        );
        await _waitLongEnough(tester);

        expect(issuesWaitRead(tester), [
          "Couldn't read harbor's issues",
          "The server didn't answer in 20 s",
        ]);
      },
    );

    testWidgets(
      "when harbor is told to read harbor-owner/harbor, and GitHub can't be reached for its first read, "
      "then its list says Couldn't read harbor's issues, as GitHub is out of reach, never No open issues.",
      (tester) async {
        await startOnIssues(tester, backend);

        tellHarbor(backend, _harborOn(_fork));
        backend
          ..tellIssues(MadeUp.harbor.id, const [], read: false)
          ..issuesOutOfReach(MadeUp.harbor.id, readAt: null);
        await _waitLongEnough(tester);

        expect(issuesWaitRead(tester), [
          "Couldn't read harbor's issues",
          'GitHub is out of reach',
        ]);
      },
    );

    testWidgets(
      "when harbor is told to read harbor-owner/harbor, the server then doesn't answer in 20 s, and Couldn't read harbor's issues is clicked once it reads that repository, "
      'then Collaborators lists its #5921 and #12.',
      (tester) async {
        await startOnIssues(tester, backend);
        tellHarbor(backend, _harborOn(_fork));
        await deliver(tester);
        backend.failIssues(
          MadeUp.harbor.id,
          TimeoutException('', const Duration(seconds: 20)),
        );
        await waitOutMotion(tester);
        backend.tellIssues(MadeUp.harbor.id, HarborForkIssues.all);

        await tester.tap(find.text("Couldn't read harbor's issues"));
        await waitOutMotion(tester);

        expect(issuesListed(tester), ['#5921', '#12']);
      },
    );

    testWidgets(
      "when harbor is told to read harbor-owner/harbor, GitHub can't be reached for its first read, and Couldn't read harbor's issues is clicked as GitHub answers again, "
      'then Collaborators lists its #5921 and #12, none of them said to have come in since.',
      (tester) async {
        await startOnIssues(tester, backend);
        tellHarbor(backend, _harborOn(_fork));
        backend
          ..tellIssues(MadeUp.harbor.id, const [], read: false)
          ..issuesOutOfReach(MadeUp.harbor.id, readAt: null);
        await _waitLongEnough(tester);

        await tester.tap(find.text("Couldn't read harbor's issues"));
        await tester.pump();
        backend.tellIssues(MadeUp.harbor.id, HarborForkIssues.all);
        await waitOutMotion(tester);

        expect(
          {
            'rows': issuesListed(tester).join(' / '),
            'came in': find
                .textContaining('since you opened it')
                .evaluate()
                .length,
          },
          {'rows': '#5921 / #12', 'came in': 0},
        );
      },
    );

    testWidgets(
      "when harbor is told to read harbor-owner/harbor, GitHub can't be reached for its first read, and the next one gets through by itself, telling #5921, then #12, then its end, "
      'then Collaborators lists its #5921 and #12, none of them said to have come in since.',
      (tester) async {
        await startOnIssues(tester, backend);
        tellHarbor(backend, _harborOn(_fork));
        backend
          ..tellIssues(MadeUp.harbor.id, const [], read: false)
          ..issuesOutOfReach(MadeUp.harbor.id, readAt: null);
        await _waitLongEnough(tester);

        backend.tellIssues(MadeUp.harbor.id, [
          HarborForkIssues.deck,
        ], reached: false);
        await waitOutMotion(tester);
        backend.tellIssues(
          MadeUp.harbor.id,
          HarborForkIssues.all,
          reached: false,
        );
        await waitOutMotion(tester);
        backend.tellIssues(MadeUp.harbor.id, HarborForkIssues.all);
        await waitOutMotion(tester);

        expect(
          {
            'rows': issuesListed(tester).join(' / '),
            'came in': find
                .textContaining('since you opened it')
                .evaluate()
                .length,
          },
          {'rows': '#5921 / #12', 'came in': 0},
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, then harbor-dev/harbor again, "
      'then Collaborators lists the four of harbor-dev/harbor again.',
      (tester) async {
        await startOnIssues(tester, backend);
        await openRepositories(tester);
        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);
        final between = issuesListed(tester).join(' / ');
        await openRepositories(tester);

        await tester.tap(repositoryRow(_source));
        await waitOutMotion(tester);

        expect(
          [between, issuesListed(tester).join(' / ')],
          ['#5921 / #12', '#6021 / #5921 / #5940 / #5877'],
        );
      },
    );

    testWidgets(
      "when #5921 is opened, and harbor-owner/harbor is picked on another device, "
      "then the issue closes to the list, which holds that repository's.",
      (tester) async {
        await startOnIssues(tester, backend);
        await tester.tap(issueRow(5921));
        await waitOutMotion(tester);
        final opened = find.byType(IssueView).evaluate().length;

        backend.pickedGitHub(MadeUp.harbor.id, _fork);
        await settle(tester);

        expect(
          {
            'opened': opened,
            'now': find.byType(IssueView).evaluate().length,
            'rows': issuesListed(tester).join(' / '),
          },
          {'opened': 1, 'now': 0, 'rows': '#5921 / #12'},
        );
      },
    );

    testWidgets(
      'when #5921 is opened, tide is shown, and harbor is shown again, '
      'then #5921 stands open as it was, its repository the same.',
      (tester) async {
        await startOnIssues(tester, backend);
        await tester.tap(issueRow(5921));
        await waitOutMotion(tester);
        await showProject(tester, MadeUp.tide.id);

        await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
        await settle(tester);

        expect(find.byType(IssueView), findsOneWidget);
      },
    );

    testWidgets(
      'when #5921 is opened, tide is shown, harbor-owner/harbor is picked on another device, and harbor is shown again, '
      "then its Issues stands on that repository's list, the issue closed.",
      (tester) async {
        await startOnIssues(tester, backend);
        await tester.tap(issueRow(5921));
        await waitOutMotion(tester);
        final opened = find.byType(IssueView).evaluate().length;
        await showProject(tester, MadeUp.tide.id);
        backend.pickedGitHub(MadeUp.harbor.id, _fork);
        await waitOutMotion(tester);

        await showProject(tester, MadeUp.harbor.id, page: ProjectPage.issues);
        await settle(tester);

        expect(
          {
            'opened': opened,
            'now': find.byType(IssueView).evaluate().length,
            'rows': issuesListed(tester).join(' / '),
          },
          {'opened': 1, 'now': 0, 'rows': '#5921 / #12'},
        );
      },
    );

    testWidgets(
      "when #6021's glance stands over the list, and harbor-owner/harbor is picked on another device, "
      'then the glance goes, its row no longer there.',
      (tester) async {
        await startOnIssues(tester, backend);
        await shiftClickIssueRow(tester, 6021);
        await waitOutMotion(tester);
        final opened = find.byType(IssueGlanceView).evaluate().length;

        backend.pickedGitHub(MadeUp.harbor.id, _fork);
        await settle(tester);

        expect(
          [opened, find.byType(IssueGlanceView).evaluate().length],
          [1, 0],
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, and its PRs are opened, "
      "then your look moves at harbor-owner/harbor's Collaborators alone, up to #5921's opening, never at the tab you left by the pick.",
      (tester) async {
        await startOnIssues(tester, backend);
        await openRepositories(tester);
        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        await showProject(
          tester,
          MadeUp.harbor.id,
          page: ProjectPage.pullRequests,
        );
        await waitOutMotion(tester);

        expect(backend.issueLooksAsked, [
          (
            MadeUp.harbor.id,
            IssueTab.collaborators,
            HarborForkIssues.deck.othersAt!,
          ),
        ]);
      },
    );

    testWidgets(
      'when deck is typed in its Find, and harbor-owner/harbor is picked on another device, '
      "then Find looks in that repository's, and finds its #5921.",
      (tester) async {
        await startOnIssues(tester, backend);
        await tester.enterText(
          find.descendant(
            of: find.byType(IssuesFind),
            matching: find.byType(EditableText),
          ),
          'deck',
        );
        await settle(tester);
        final before = issuesListed(tester).join(' / ');

        backend.pickedGitHub(MadeUp.harbor.id, _fork);
        await settle(tester);

        expect(
          [before, issuesListed(tester).join(' / ')],
          ['No results', '#5921'],
        );
      },
    );

    testWidgets(
      "when deck is typed in its Find, harbor-owner/harbor is picked on another device, and Find's answer for that repository is still on its way, "
      "then harbor-dev/harbor's, which found nothing, hides none of its issues.",
      (tester) async {
        await startOnIssues(tester, backend);
        await tester.enterText(
          find.descendant(
            of: find.byType(IssuesFind),
            matching: find.byType(EditableText),
          ),
          'deck',
        );
        await settle(tester);
        final before = issuesListed(tester).join(' / ');
        final answer = backend.issueFindHeld = Completer<void>();
        addTearDown(answer.complete);

        backend.pickedGitHub(MadeUp.harbor.id, _fork);
        await settle(tester);

        expect(
          [before, issuesListed(tester).join(' / ')],
          ['No results', '#5921 / #12'],
        );
      },
    );

    testWidgets(
      "when harbor-owner/harbor is picked in its Issues' door, then #5921 in its list is hovered, "
      'then its row holds Start, as no chat has it.',
      (tester) async {
        await startOnIssues(tester, backend);
        await openRepositories(tester);
        await tester.tap(repositoryRow(_fork));
        await waitOutMotion(tester);

        await restOnIssue(tester, 5921);

        expect(
          inIssueRow(5921, find.text(StartIssueSheet.head)),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when its Issues opens in a window 1000 px wide, '
      "then the door's ⌄ stands whole inside its head, where a click reaches it.",
      (tester) async {
        await startOnIssues(tester, backend, window: const Size(1000, 800));

        expect(doorEndIn(tester, find.byType(GivingHead)), (
          inside: true,
          reached: 1,
        ));
      },
    );
  });

  testWidgets(
    'Given harbor reading harbor-dev/harbor, the source of your fork, its Community scrolled past 60 issues, '
    'and your fork harbor-owner/harbor with 40 of its own, '
    "when harbor-owner/harbor is picked in its Issues' door, "
    'then its Community stands at its top.',
    (tester) async {
      final backend = HarborIssues.backend(
        issues: HarborIssues.many(60),
        harbor: _harborOn(_source),
        others: {_fork: HarborIssues.many(40)},
      );
      await startOnIssues(tester, backend);
      await showIssueTab(tester, IssueTab.community);
      await tester.drag(issuesList, const Offset(0, -1200));
      await waitOutMotion(tester);
      final before = firstIssueInView(tester);
      await openRepositories(tester);

      await tester.tap(repositoryRow(_fork));
      await waitOutMotion(tester);

      expect(before, isNot(7000));
      expect(firstIssueInView(tester), 7000);
    },
  );
}
