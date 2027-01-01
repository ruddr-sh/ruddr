import 'package:flutter/widgets.dart' show Rect;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show FaceOf;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show MoreBadges;
import 'package:ruddr_flutter/src/shell/unposted_state.dart' show UnpostedTab;

import '../shell/page_bar_test.dart' show menuItems;
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart' show MadeUp;
import '../support/issue_agents.dart';
import '../support/issues.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart' show settle;
import '../support/phone_issues.dart';
import '../support/semantics.dart';
import '../support/unposted.dart' show HarborUnposted, chooseTab;

// A project's Issues with your agents on some, on the phone (A795; github.md, *Issues
// on the phone*; design page 157): the desktop's sections, the pull request and the
// agent on the row's own line, and the filter beside Find's glass.

void main() {
  readsSemantics();

  Future<void> openCommunity(WidgetTester tester, FakeBackend backend) async {
    await startOnIssuesPhone(tester, backend);
    await showIssueTab(tester, IssueTab.community);
  }

  group(
    "Given harbor's Issues on the phone, one of your chats on #5712, new since you looked, and one on each of #5705, #5703 and #5661,",
    () {
      late FakeBackend backend;

      setUp(() => backend = AgentIssues.backend());

      testWidgets(
        'when it opens on Community, '
        'then those three stand under With your agents, between what is new and Earlier (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);

          expect(issuesListed(tester).take(7), [
            'NEW SINCE YOU LAST LOOKED',
            '#5712',
            'WITH YOUR AGENTS',
            '#5705',
            '#5703',
            '#5661',
            'EARLIER',
          ]);
        },
      );

      testWidgets(
        'when it opens on Community, '
        "then #5705's pull request and Upload strategies stand on a line of their own, one after the other (issue-agents/p1 A).",
        (tester) async {
          await openCommunity(tester, backend);

          Rect at(String words) =>
              tester.getRect(inIssueRow(5705, find.text(words)));
          final pull = at('#5706');
          final chat = at(AgentIssues.uploads.name);
          expect(
            (
              after: chat.left > pull.right,
              online: chat.top < pull.bottom && chat.bottom > pull.top,
              under: pull.top >= at('No reply yet').bottom,
            ),
            (after: true, online: true, under: true),
          );
        },
      );

      testWidgets("when Upload strategies is tapped on #5705's row, "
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
        "when the filter beside Find's glass is tapped, "
        'then the list keeps the issues an open pull request closes (issue-agents/p1 A).',
        (tester) async {
          await openCommunity(tester, backend);
          final beside =
              tester.getRect(findTip('Find')).right <=
              tester.getRect(pullFilter).left;

          await clickPullFilter(tester);

          expect(
            (beside: beside, rows: issuesListed(tester).join(' ')),
            (
              beside: true,
              rows:
                  'NEW SINCE YOU LAST LOOKED #5712 WITH YOUR AGENTS #5705 #5703 EARLIER #5696',
            ),
          );
        },
      );
    },
  );

  testWidgets(
    'Given #5703 on the phone, with an older chat, File types, on it too, '
    'when the +1 after its chat is tapped, '
    'then the sheet names File types (issue-agents/p1 A).',
    (tester) async {
      await openCommunity(
        tester,
        AgentIssues.backend(
          issues: [
            AgentIssues.removedRow.copyWith(
              agents: [AgentIssues.mergedRows.id, AgentIssues.fileTypes.id],
            ),
          ],
        ),
      );

      await tester.tap(inIssueRow(5703, find.byType(MoreBadges)));
      await settle(tester);

      expect(menuItems(tester), ['File types']);
    },
  );

  testWidgets(
    'Given the sheet of the +1 after the chat on #5703 open on the phone, '
    'when #5703 closes and File types is tapped in it, '
    'then File types opens (issue-agents/p1 A).',
    (tester) async {
      final both = AgentIssues.removedRow.copyWith(
        agents: [AgentIssues.mergedRows.id, AgentIssues.fileTypes.id],
      );
      final backend = AgentIssues.backend(issues: [both, AgentIssues.region]);
      await openCommunity(tester, backend);
      await tester.tap(inIssueRow(5703, find.byType(MoreBadges)));
      await settle(tester);

      backend.tellIssues(MadeUp.harbor.id, [AgentIssues.region]);
      await settle(tester);
      await tester.tap(find.text('File types').last);
      await settle(tester);

      expect(
        containerOf(tester).read(openChatIdProvider),
        AgentIssues.fileTypes.id,
      );
    },
  );

  testWidgets(
    "Given harbor's Issues on the phone with a reply of yours that waits for Post, "
    'when Unposted is chosen, '
    "then the filter isn't beside Find's glass (issue-agents/p1 A).",
    (tester) async {
      await openCommunity(
        tester,
        HarborUnposted.backend(waits: HarborUnposted.replies),
      );
      final before = pullFilter.evaluate().length;

      await chooseTab(tester, UnpostedTab.label);

      expect(
        (before: before, after: pullFilter.evaluate().length),
        (before: 1, after: 0),
      );
    },
  );

  testWidgets(
    'Given #5661 opened on the phone, which Start gave to WASM on Safari, '
    'when WASM on Safari is archived, '
    "then Start stands at its foot in the place of the chat's face (issue-agents/p1 A).",
    (tester) async {
      final backend = AgentIssues.backend()
        ..tellIssue(
          MadeUp.harbor.id,
          AgentIssues.glances.first.answeredBy(AgentIssues.wasm.id),
        );
      await openCommunity(tester, backend);
      await tapIssueRow(tester, AgentIssues.wasmStart.number);
      ({int faces, int starts}) foot() => (
        faces: find
            .descendant(of: issueFoot, matching: find.byType(FaceOf))
            .evaluate()
            .length,
        starts: find
            .descendant(
              of: issueFoot,
              matching: find.text(StartIssueSheet.head),
            )
            .evaluate()
            .length,
      );
      final before = foot();

      await AgentIssues.archiveWasm(backend);
      await settle(tester);

      expect(
        (before: before, after: foot()),
        (before: (faces: 1, starts: 0), after: (faces: 0, starts: 1)),
      );
    },
  );
}
