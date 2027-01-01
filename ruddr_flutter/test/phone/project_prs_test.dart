import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/review.dart' show notesGoLine;
import 'package:ruddr_flutter/src/model/role.dart' show Role;
import 'package:ruddr_flutter/src/phone/code_screen.dart' show ReviewScreen;
import 'package:ruddr_flutter/src/phone/page_screen.dart'
    show ReviewOnItsWayScreen;
import 'package:ruddr_flutter/src/shell/agent_card.dart' show NewChatCard;
import 'package:ruddr_flutter/src/shell/github_reach.dart';
import 'package:ruddr_flutter/src/shell/project_prs.dart';
import 'package:ruddr_flutter/src/shell/review_post.dart' show PhoneReviewFoot;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;
import 'package:ruddr_flutter/src/widgets/popover.dart'
    show SheetGrab, SheetHead;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show showProject;
import '../support/ask_fields.dart';
import '../support/fixtures.dart';
import '../support/links.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/project_terminals.dart'
    show projectViewNamed, viewsRead, waitOutMotion;
import '../support/keys.dart' show tipSays;
import '../support/pull_asks.dart';
import '../support/pull_requests.dart';
import '../support/pull_reviews.dart' show conversation;
import '../support/reviews.dart' show reviewKeyChosen, reviewListed;
import '../support/semantics.dart';
import 'projects_test.dart' show screenTitle;
import 'review_phone_test.dart' show phoneThreads;

// A project's PRs on the phone (A472; github.md, *Pull requests on the
// phone*; design page 116): among its views in Projects, its lanes under
// their switch, each row the desktop's in three lines, a tap opening its
// review and a long press what the desktop's row shows on a hover.

/// harbor's id.
final _harbor = MadeUp.harbor.id;

/// Taps lane [label] in the switch, and lets it come in.
Future<void> _showLane(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(
      of: find.byType(PullRequestLaneSwitch),
      matching: find.textContaining(label),
    ),
  );
  await waitOutMotion(tester);
}

/// Goes back, as Android's Back does.
Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await waitOutMotion(tester);
}

/// The button [label] at the review's foot.
Finder inFoot(String label) => find.descendant(
  of: find.byType(PhoneReviewFoot),
  matching: find.byWidgetPredicate(
    (widget) => widget is Button && widget.label == label,
  ),
);

/// What a new chat's row and its button read in Ask an agent's sheet, of what
/// they can by the role picked.
List<String> _named() => [
  for (final name in [
    'New chat',
    'New reviewer',
    'New coordinator',
    'Start chat',
    'Start reviewer',
    'Start coordinator',
  ])
    if (inAskSheet(find.text(name)).evaluate().isNotEmpty) name,
];

void main() {
  readsSemantics();

  group('Given harbor on GitHub as harbor-dev/harbor and atlas on none,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborPulls.backend(HarborPulls.all));

    testWidgets("when harbor's views show in Projects on the phone, "
        'then PRs stands between Issues and Code (A473).', (tester) async {
      await startOnHarborPhone(tester, backend, page: null);

      expect(viewsRead(tester), [
        'Overview',
        'Decisions',
        'Pages',
        'Notes',
        'Issues',
        'PRs',
        'Code',
        'Terminals',
      ]);
    });

    testWidgets("when atlas's views show in Projects on the phone, "
        'then they hold no PRs.', (tester) async {
      await startOnHarborPhone(tester, backend, page: null);

      await showProject(tester, MadeUp.atlas.id, page: null);
      await waitOutMotion(tester);

      expect(viewsRead(tester), isNot(contains('PRs')));
    });

    testWidgets(
      "when you tap PRs among harbor's views on the phone, "
      'then its screen reads PRs over harbor and its repository, Collaborators first.',
      (tester) async {
        await startOnHarborPhone(tester, backend, page: null);

        await tester.tap(projectViewNamed('PRs'));
        await waitOutMotion(tester);

        expect(
          {'title': screenTitle(tester), 'first': laneRead(tester).first},
          {'title': ('PRs', 'harbor · harbor-dev/harbor'), 'first': '#5007'},
        );
      },
    );
  });

  group("Given harbor's PRs on the phone,", () {
    late FakeBackend backend;
    late OpenedLinks links;

    setUp(() {
      backend = HarborAsk.backend();
      links = OpenedLinks();
    });

    testWidgets('when its Collaborators shows, '
        'then no column is named, as its rows stand in lines.', (tester) async {
      await startOnHarborPhone(tester, backend);

      expect(
        [
          for (final name in ['Pull request', 'Whose move', 'Age'])
            find
                .descendant(of: prsLane, matching: find.text(name))
                .evaluate()
                .length,
        ],
        [0, 0, 0],
      );
    });

    testWidgets('when its Collaborators shows, '
        "then the switch runs from its rows' faces to their age.", (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);

      final tabs = tester.getRect(find.byType(PullRequestLaneSwitch));
      final title = tester.getRect(find.text(HarborPulls.tideTables.title));
      final face = tester.getRect(
        find.descendant(of: prRow(5602), matching: find.text('MK')),
      );
      final age = tester.getRect(
        find.descendant(of: prRow(5602), matching: find.text('127 d')),
      );
      expect(
        {
          'from its side': tabs.left <= face.left && tabs.left < title.left,
          'to its end': (tabs.right - age.right).abs() < 1,
        },
        {'from its side': true, 'to its end': true},
      );
    });

    testWidgets(
      'when its Collaborators shows, '
      "then #5007 reads its title, its number, author and pin, its age, how many checks failed, whose move, and its lines and files.",
      (tester) async {
        await startOnHarborPhone(tester, backend);

        expect(rowRead(tester, 5007), [
          'test: Avoid building berth fixtures at declare time',
          '#5007 · tolsen [pin]',
          '237 d',
          '✕ 3 of 500 failed',
          'Review requested again',
          '10,096 lines, 593 files',
        ]);
      },
    );

    testWidgets(
      'when its Collaborators shows, '
      'then #5690, with your review of it pending, says so on a line under its three.',
      (tester) async {
        await startOnHarborPhone(tester, backend);

        final row = prRow(5690);
        double topOf(String words) => tester
            .getRect(find.descendant(of: row, matching: find.text(words)))
            .top;
        expect(
          {
            'reads': rowRead(tester, 5690),
            'under its tag':
                topOf('your review, pending') >
                topOf('Review requested · @core'),
          },
          {
            'reads': [
              'feat: Generate schema-qualified tables and migrations',
              '#5690 · jbollard · [#3410]',
              '103 d',
              '✕ 1 of 481 failed',
              'Review requested · @core',
              '3,002 lines, 32 files · 492 generated',
              'your review, pending',
            ],
            'under its tag': true,
          },
        );
      },
    );

    testWidgets('when you tap Community, '
        "then its rows show, #5330 first, in the same lines.", (tester) async {
      await startOnHarborPhone(tester, backend);

      await _showLane(tester, 'Community');

      expect(rowRead(tester, 5330), [
        'feat: Add an --org flag to harbor create',
        '#5330 · quillon · [#2949]',
        '147 d',
        '✕ 21 of 481 failed',
        'Review requested again',
        '96 lines, 6 files · 1 generated',
      ]);
    });

    testWidgets('when its Collaborators shows, '
        "then a line parts #5007, pinned, from the rows under it.", (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);

      final line = tester.getRect(pinnedLineDrawn);
      expect(
        (
          tester.getRect(prRow(5007)).bottom <= line.top,
          line.bottom <= tester.getRect(prRow(5602)).top,
        ),
        (true, true),
      );
    });

    testWidgets("when you scroll to its upgrades' fold and tap it, "
        'then its two upgrades open under it.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await tester.scrollUntilVisible(
        prFold('2 upgrades'),
        200,
        scrollable: find
            .descendant(of: prsLane, matching: find.byType(Scrollable))
            .first,
      );
      await tester.drag(prsLane, const Offset(0, -300));
      await settle(tester);
      final before = laneRead(tester);

      await tester.tap(prFold('2 upgrades'));
      await waitOutMotion(tester);
      await tester.drag(prsLane, const Offset(0, -300));
      await settle(tester);

      final after = laneRead(tester);
      final fold = after.indexWhere((each) => each.startsWith('2 upgrades'));
      expect(
        {
          'folded':
              before[before.indexWhere(
                    (each) => each.startsWith('2 upgrades'),
                  ) +
                  1],
          'open': [
            for (final each in after.skip(fold + 1).take(2))
              each.startsWith('#'),
          ],
        },
        {
          'folded': '11 drafts, never your move until marked ready',
          'open': [true, true],
        },
      );
    });

    testWidgets('when you tap the Collaborators list in the app bar, '
        'then its sheet opens over the lane.', (tester) async {
      await startOnHarborPhone(tester, backend);

      await openCollaborators(tester);

      expect(collaboratorsSheet, findsOneWidget);
    });

    testWidgets(
      "when you tap #5602's row, "
      "then its review opens on the review's own screen, over the lane's, no chat started.",
      (tester) async {
        await startOnHarborPhone(tester, backend);

        await openPullFromRow(tester, 5602);

        expect(
          {
            'stack': phoneStack(tester),
            'review': tester
                .widget<ReviewScreen>(find.byType(ReviewScreen))
                .review,
            'started': backend.launched,
          },
          {
            'stack': ['Home', 'ProjectScreen', 'ReviewScreen'],
            'review': HarborAsk.page,
            'started': isEmpty,
          },
        );
      },
    );

    testWidgets(
      "when you tap #5602's row, "
      "then its review's list shows, on its Threads, Conversation first in it (review-list/p1 A).",
      (tester) async {
        await startOnHarborPhone(tester, backend);

        await openPullFromRow(tester, 5602);

        expect(
          (
            key: reviewKeyChosen(tester),
            first: reviewListed(tester)[5],
            shown: conversation.evaluate().length,
          ),
          (key: 'Threads', first: 'Conversation', shown: 0),
        );
      },
    );

    testWidgets(
      "when you scroll Community to #5110's row and tap it, and then go back, "
      'then the lane stands at Community, where you left it.',
      (tester) async {
        await startOnHarborPhone(tester, HarborAsk.backend(alsoFrom: 5110));
        await _showLane(tester, 'Community');
        await tester.scrollUntilVisible(
          prRow(5110),
          200,
          scrollable: find
              .descendant(of: prsLane, matching: find.byType(Scrollable))
              .first,
        );
        await settle(tester);
        final left = laneScrolled(tester);
        await openPullFromRow(tester, 5110);
        final over = phoneStack(tester).last;

        await _back(tester);

        expect(
          {
            'over it': over,
            'stack': phoneStack(tester).last,
            'scrolled': laneScrolled(tester),
            'lane': tester
                .widgetList<PullRequestTile>(find.byType(PullRequestTile))
                .every((tile) => tile.row.lane == PullRequestLane.community),
          },
          {
            'over it': 'ReviewScreen',
            'stack': 'ProjectScreen',
            'scrolled': left,
            'lane': true,
          },
        );
        expect(left, greaterThan(0));
      },
    );

    testWidgets(
      "when you press #5602's row long, "
      'then a sheet named after it holds Ask an agent, Pin, Ignore and Open on GitHub (prs-open/p2 A).',
      (tester) async {
        await startOnHarborPhone(tester, backend);

        await pressRowLong(tester, 5602);

        expect(
          [
            for (final words in tester.widgetList<Text>(
              find.descendant(of: rowMenu, matching: find.byType(Text)),
            ))
              words.data ?? words.textSpan!.toPlainText(),
          ],
          [
            '#5602 · mira-k',
            'fix: Parse tide tables the same way in every reader',
            'Ask an agent',
            'Pin',
            'Ignore',
            'Open on GitHub',
          ],
        );
      },
    );

    testWidgets("when you press #5602's row long and tap Pin, "
        'then the sheet goes, and it stands pinned after #5007.', (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);

      await tapInRowMenu(tester, 'Pin');

      expect(
        {
          'sheet': rowMenu.evaluate().length,
          'rows': laneRead(tester).take(2).toList(),
          'reads': rowRead(tester, 5602)[1],
        },
        {
          'sheet': 0,
          'rows': ['#5007', '#5602'],
          'reads': '#5602 · mira-k [pin] · [#4007]',
        },
      );
    });

    testWidgets("when you press #5007's row, pinned, long, "
        'then its sheet offers Unpin.', (tester) async {
      await startOnHarborPhone(tester, backend);

      await pressRowLong(tester, 5007);

      expect(
        find.descendant(of: rowMenu, matching: find.text('Unpin')),
        findsOneWidget,
      );
    });

    testWidgets("when you press #5602's row long and tap Open on GitHub, "
        'then its page opens in the browser.', (tester) async {
      await startOnHarborPhone(tester, backend, overrides: [links.override]);
      await pressRowLong(tester, 5602);

      await tapInRowMenu(tester, 'Open on GitHub');

      expect(links.opened, [
        (
          Uri.parse('https://github.com/harbor-dev/harbor/pull/5602'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    testWidgets("when you press #5602's row long and tap Ask an agent, "
        "then the sheet holds the ask, New chat and harbor's chats.", (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);

      await tapInRowMenu(tester, 'Ask an agent');

      expect(
        {
          'ask': tester
              .widget<EditableText>(inAskSheet(find.byType(EditableText)))
              .controller
              .text,
          'rows': [
            for (final name in ['New chat', 'Docs pass', 'Release notes'])
              inAskSheet(find.text(name)).evaluate().length,
          ],
        },
        {
          'ask':
              'Review #5602: read its change, then leave your notes on its lines.',
          'rows': [1, 1, 1],
        },
      );
    });

    testWidgets("when you press #5602's row long and tap Ask an agent, "
        "then the keyboard stays down, harbor's chats in sight.", (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);

      await tapInRowMenu(tester, 'Ask an agent');

      expect(
        (
          keyboard: tester.testTextInput.isVisible,
          chats: inAskSheet(find.text('Docs pass')).evaluate().length,
        ),
        (keyboard: false, chats: 1),
      );
    });

    testWidgets(
      "when you ask Docs pass from #5602's row, "
      'then it holds the review, and you stay on the lane, the toast saying where it went.',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');

        await clickInSheet(tester, 'Docs pass');

        expect(
          {
            'held by': _heldBy(backend),
            'stack': phoneStack(tester),
            'sent to': find.text('Sent to Docs pass').evaluate().length,
          },
          {
            'held by': MadeUp.docsPass.id,
            'stack': ['Home', 'ProjectScreen'],
            'sent to': 1,
          },
        );
      },
    );

    testWidgets("when you ask Docs pass from #5602's row and tap Undo, "
        'then the review is yours alone again.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');
      await clickInSheet(tester, 'Docs pass');
      final given = _heldBy(backend);

      await tester.tap(find.text('Undo'));
      await settle(tester);

      expect(
        {'given': given, 'undone': _heldBy(backend)},
        {'given': MadeUp.docsPass.id, 'undone': null},
      );
    });

    testWidgets("when you ask from #5602's row and tap New chat, "
        "then its picker opens in the sheet, harbor's chats stepping aside.", (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');

      await clickInSheet(tester, 'New chat');

      expect(
        {
          for (final words in ['Add a role', 'Start chat', 'Docs pass'])
            words: inAskSheet(find.text(words)).evaluate().length,
        },
        {'Add a role': 1, 'Start chat': 1, 'Docs pass': 0},
      );
    });

    testWidgets("when you ask from #5602's row, "
        "then one line parts New chat from harbor's chats.", (tester) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);

      await tapInRowMenu(tester, 'Ask an agent');

      expect(sheetLinesUnder(tester, 'New chat'), 1);
    });

    testWidgets("when you ask from #5602's row and tap New chat, "
        'then no line stands under Start chat (github-prs/p5 n35).', (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');

      await clickInSheet(tester, 'New chat');

      expect(sheetLinesUnder(tester, 'Start chat'), 0);
    });

    testWidgets("when you ask from #5602's row and tap New chat, "
        "then Start chat stands whole in sight, over the sheet's foot.", (
      tester,
    ) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');

      await clickInSheet(tester, 'New chat');

      final start = inAskSheet(find.text('Start chat'));
      expect(
        (
          under: tester.getRect(start).bottom < tester.getRect(askSheet).bottom,
          takesATap: start.hitTestable().evaluate().length,
        ),
        (under: true, takesATap: 1),
      );
    });

    testWidgets("when you ask from #5602's row and tap New chat, "
        'then the sheet keeps its one grab, over its head.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await pressRowLong(tester, 5602);
      await tapInRowMenu(tester, 'Ask an agent');

      await clickInSheet(tester, 'New chat');

      final grab = inAskSheet(find.byType(SheetGrab));
      expect(
        tester.getRect(grab).bottom,
        lessThanOrEqualTo(
          tester.getRect(inAskSheet(find.byType(SheetHead))).top,
        ),
      );
    });

    testWidgets(
      "when you ask from #5602's row, tap New chat and write in the ask over the keyboard, and then scroll the sheet, "
      'then Start chat comes into sight over the keyboard.',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');
        final start = inAskSheet(find.text('Start chat'));
        await tester.tap(inAskSheet(find.byType(EditableText)));
        await raiseKeyboard(tester, 340);
        addTearDown(tester.view.reset);
        await settle(tester);
        final before = start.hitTestable().evaluate().length;

        await tester.drag(
          inAskSheet(find.byType(NewChatCard)),
          const Offset(0, -300),
        );
        await settle(tester);

        expect(
          (before: before, after: start.hitTestable().evaluate().length),
          (before: 0, after: 1),
        );
      },
    );

    testWidgets(
      "when you ask from #5602's row, tap New chat and pick Reviewer in its card, "
      'then its row reads New reviewer and its button Start reviewer (A806).',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');

        await pickRoleInAsk(tester, 'Reviewer');

        expect(_named(), ['New reviewer', 'Start reviewer']);
      },
    );

    testWidgets(
      "when you ask from #5602's row, tap New chat, and pick Reviewer in its card and No role after it, "
      'then its row reads New chat and its button Start chat (A806).',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await pickRoleInAsk(tester, 'No role');

        expect(_named(), ['New chat', 'Start chat']);
      },
    );

    testWidgets(
      "when you ask from #5602's row, tap New chat, and pick Reviewer in its card and Coordinator after it, "
      'then its row reads New coordinator and its button Start coordinator (A806).',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await pickRoleInAsk(tester, 'Coordinator');

        expect(_named(), ['New coordinator', 'Start coordinator']);
      },
    );

    testWidgets(
      "when you ask from #5602's row, tap New chat, pick Reviewer in its card, whose file names Codex on sol · xhigh, and tap Start reviewer, "
      'then a chat starts in that role, on Codex, sol · xhigh (A806).',
      (tester) async {
        backend.roleFiles = const [
          Role(
            name: 'reviewer',
            agent: AgentKind.codex,
            model: 'sol',
            effort: 'xhigh',
          ),
        ];
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await clickInSheet(tester, 'Start reviewer');

        expect(startedOn(backend, backend.reviewersStarted.single.$2), (
          role: 'reviewer',
          agent: AgentKind.codex,
          runsOn: 'sol · xhigh',
        ));
      },
    );

    testWidgets(
      "when you ask from #5602's row, tap New chat, pick Reviewer in its card, whose file names Codex on sol · xhigh, and No role after it, and tap Start chat, "
      "then a chat starts with no role, still on Codex, on its own terra · high, as New chat's does (A806).",
      (tester) async {
        backend.roleFiles = const [
          Role(
            name: 'reviewer',
            agent: AgentKind.codex,
            model: 'sol',
            effort: 'xhigh',
          ),
        ];
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');
        await pickRoleInAsk(tester, 'No role');

        await clickInSheet(tester, 'Start chat');

        expect(startedOn(backend, backend.reviewersStarted.single.$2), (
          role: null,
          agent: AgentKind.codex,
          runsOn: 'terra · high',
        ));
      },
    );

    testWidgets(
      "when you ask from #5602's row, tap New chat, pick a role with a name longer than its button has room for, and press the button long, "
      'then its tip says the name whole, and no chat starts (A806).',
      (tester) async {
        const name = 'keeper-of-the-tide-tables-and-the-moorings-of-harbor';
        backend.roleFiles = const [Role(name: name, agent: AgentKind.claude)];
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, Role.labelOf(name));
        final start = inAskSheet(find.text('Start $name'));

        await tester.longPress(start);
        await tester.pump();

        expect(
          (
            tip: tipSays(start, 'Start $name').evaluate().length,
            started: backend.launched.length,
          ),
          (tip: 1, started: 0),
        );
      },
    );

    testWidgets(
      "when you ask from #5602's row and start a new chat, "
      'then its chat starts in harbor with no role and holds the review, and you stay on the lane (A806).',
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await pressRowLong(tester, 5602);
        await tapInRowMenu(tester, 'Ask an agent');
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'Start chat');

        final started = backend.reviewersStarted.single.$2;
        expect(
          {
            'held by': _heldBy(backend) == started,
            'in': backend.chats
                .firstWhere((chat) => chat.id == started)
                .projectId,
            'role': backend.launched.single.$5,
            'stack': phoneStack(tester),
          },
          {
            'held by': true,
            'in': _harbor,
            'role': null,
            'stack': ['Home', 'ProjectScreen'],
          },
        );
      },
    );

    testWidgets(
      "when you tap #5602's row, "
      "then its review's foot holds Ask an agent beside Post review, each as wide.",
      (tester) async {
        await startOnHarborPhone(tester, backend);

        await openPullFromRow(tester, 5602);

        final ask = tester.getRect(inFoot('Ask an agent'));
        final post = tester.getRect(inFoot('Post review'));
        expect(
          {
            'beside': ask.right <= post.left && ask.center.dy == post.center.dy,
            'as wide': (ask.width - post.width).abs() < 1,
          },
          {'beside': true, 'as wide': true},
        );
      },
    );

    testWidgets("when you tap #5602's row and ask Docs pass from its review, "
        'then Post review takes the whole foot.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await openPullFromRow(tester, 5602);
      final foot = tester.getRect(find.byType(PhoneReviewFoot));
      await askFromReview(tester);

      await clickInSheet(tester, 'Docs pass');

      final post = tester.getRect(inFoot('Post review'));
      expect(
        {
          'asks': inFoot('Ask an agent').evaluate().length,
          'from': post.left == foot.left,
          'to': post.right == foot.right,
        },
        {'asks': 0, 'from': true, 'to': true},
      );
    });

    testWidgets(
      "when you tap #5602's row and ask Docs pass from its review, "
      "then halfway Ask an agent has given Post review part of its room, and within motion.md's limit all of it.",
      (tester) async {
        await startOnHarborPhone(tester, backend);
        await openPullFromRow(tester, 5602);
        double postWidth() => tester.getRect(inFoot('Post review')).width;
        final before = postWidth();

        backend.agentPages = [
          for (final page in backend.agentPages)
            page.id == HarborAsk.page ? page.heldBy(MadeUp.docsPass.id) : page,
        ];
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);
        final halfway = postWidth();
        await tester.pump(motionLimit);
        final after = postWidth();

        expect(
          {
            'grows': before < halfway && halfway < after,
            'whole':
                after == tester.getRect(find.byType(PhoneReviewFoot)).width,
          },
          {'grows': true, 'whole': true},
        );
      },
    );

    testWidgets("when you tap #5602's row and ask Docs pass from its review, "
        'then it holds the review, and you stay on it.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);

      await clickInSheet(tester, 'Docs pass');

      expect(
        {'held by': _heldBy(backend), 'stack': phoneStack(tester).last},
        {'held by': MadeUp.docsPass.id, 'stack': 'ReviewScreen'},
      );
    });
  });

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, no chat holding it, "
    "when you open its Threads, tap Ask an agent under them and tap Docs pass, "
    'then Docs pass holds the review, your note sent with the ask.',
    (tester) async {
      final backend = HarborAsk.backend(thread: [HarborAsk.note]);
      await startOnHarborPhone(tester, backend);
      await openPullFromRow(tester, 5602);
      await tester.tap(phoneThreads);
      await waitOutMotion(tester);

      await tester.tap(find.text('Ask an agent').last);
      await waitOutMotion(tester);
      await clickInSheet(tester, 'Docs pass');

      expect(
        {
          'held by': _heldBy(backend),
          'with your note': backend.sent.last.$2.contains(
            HarborAsk.note.words!,
          ),
        },
        {'held by': MadeUp.docsPass.id, 'with your note': true},
      );
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, no chat holding it, "
    "when you tap Ask an agent at its review's foot, "
    'then the line on what to do with your notes reads whole in the ask.',
    (tester) async {
      await startOnHarborPhone(
        tester,
        HarborAsk.backend(thread: [HarborAsk.note]),
      );
      await openPullFromRow(tester, 5602);

      await askFromReview(tester);

      expect(readsWhole(tester, notesGoLine), isTrue);
    },
  );

  testWidgets(
    "Given #5602's review on the phone with your note on the picker waiting, no chat holding it, "
    "when you tap Ask an agent at its review's foot, write Fix what each note says. over the line in its sheet and tap Docs pass, "
    'then Docs pass is sent your line after your note, and the review keeps it.',
    (tester) async {
      final backend = HarborAsk.backend(thread: [HarborAsk.note]);
      await startOnHarborPhone(tester, backend);
      await openPullFromRow(tester, 5602);
      await askFromReview(tester);
      await writeIn(tester, lineFieldIn(askSheet), 'Fix what each note says.');

      await clickInSheet(tester, 'Docs pass');

      expect(
        {
          'sent': backend.sent.last.$2.endsWith(
            '\n\n${HarborAsk.note.words}\n\nFix what each note says.',
          ),
          'kept': backend.notesLinesSet,
        },
        {
          'sent': true,
          'kept': [(HarborAsk.page, 'Fix what each note says.')],
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs on the phone, the server slow to open #5602's review, "
    "when you tap #5602's row, "
    "then the review's screen stands with its way back, until it opens there.",
    (tester) async {
      final opens = Completer<void>();
      final backend = HarborAsk.backend()..pullOpensAfter = opens.future;
      await startOnHarborPhone(tester, backend);
      await openPullFromRow(tester, 5602);
      final waiting = (
        stack: phoneStack(tester).last,
        waits: find.byType(ReviewOnItsWayScreen).evaluate().length,
      );

      opens.complete();
      await waitOutMotion(tester);

      expect(
        {
          'waiting': waiting,
          'open': (
            stack: phoneStack(tester).last,
            waits: find.byType(ReviewOnItsWayScreen).evaluate().length,
          ),
        },
        {
          'waiting': (stack: 'ReviewScreen', waits: 1),
          'open': (stack: 'ReviewScreen', waits: 0),
        },
      );
    },
  );

  testWidgets(
    "Given harbor's PRs, one failing, one passed, one whose checks run, one with none and one with your review pending, "
    'when the desktop and then the phone list them, '
    "then of the desktop's words the phone leaves out the failing checks' names, how many passed, none have run and Running, over how many are done.",
    (tester) async {
      final backend = HarborPulls.backend([
        HarborPulls.berthFixtures,
        HarborPulls.tideTables,
        HarborPulls.qualifiedTables,
        HarborPulls.parsedRelations,
        PullRequest(
          number: 6200,
          title: 'feat: Read the tide by radio',
          author: 'renata-v',
          lane: PullRequestLane.collaborators,
          move: 'No reviewer',
          lines: 40,
          files: 2,
          checks: 20,
          runningChecks: 8,
          openedAt: HarborPulls.daysAgo(1),
        ),
      ]);
      const numbers = [5007, 5602, 5690, 4863, 6200];
      List<String> read() => [
        for (final number in numbers) ...rowRead(tester, number),
      ];
      await startOnHarbor(tester, backend);
      final desktop = read();
      await tester.pumpWidget(const SizedBox.shrink());
      await startOnHarborPhone(tester, backend);
      final phone = read().join(' · ');

      final leftOut = [
        for (final line in desktop)
          for (final part in line.split(RegExp(r' · |^[✕✓] ')))
            if (!phone.contains(part)) part,
      ];

      expect(leftOut, [
        'Berth E2E tests',
        '480 checks',
        'Integration tests (server)',
        'none have run',
        'Running',
      ]);
    },
  );

  testWidgets(
    "Given harbor's PRs on a phone on its side, "
    'when its Collaborators shows, '
    "then #5602's row stands in its three lines, its age and its load at its end.",
    (tester) async {
      await startOnHarborPhone(
        tester,
        HarborPulls.backend(HarborPulls.all),
        size: phoneSideways,
      );

      final row = prRow(5602);
      Rect of(String words) =>
          tester.getRect(find.descendant(of: row, matching: find.text(words)));
      final title = of('fix: Parse tide tables the same way in every reader');
      final load = of('1,515 lines, 74 files');
      final age = of('127 d');
      expect(
        {
          'load under title': load.top > title.bottom,
          'at one end': (load.right - age.right).abs() < 1,
        },
        {'load under title': true, 'at one end': true},
      );
    },
  );

  testWidgets("Given harbor's PRs on the phone, its text at 130 %, "
      'when its Collaborators shows, '
      "then nothing runs over, #5007's load on a line under its tag.", (
    tester,
  ) async {
    setTextScale(tester, largestBefore14);
    await startOnHarborPhone(tester, HarborPulls.backend(HarborPulls.all));

    final row = prRow(5007);
    Rect of(String words) =>
        tester.getRect(find.descendant(of: row, matching: find.text(words)));
    expect(
      of('10,096 lines, 593 files').top,
      greaterThanOrEqualTo(of('Review requested again').bottom),
    );
  });

  testWidgets(
    "Given harbor's PRs read from GitHub 5 minutes before, and GitHub out of reach since, "
    'when its Collaborators shows on the phone, '
    'then a line says as read 5 min ago, under the switch and over its first row, from where its face stands.',
    (tester) async {
      final backend = HarborPulls.backend(HarborPulls.all)
        ..pullRequestsOutOfReach(
          _harbor,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );

      await startOnHarborPhone(tester, backend);

      final line = tester.getRect(find.text(GitHubOutOfReach.labelOf('5 min')));
      final face = tester.getRect(
        find
            .descendant(of: prRow(5007), matching: find.byType(GitHubFace))
            .first,
      );
      expect(
        {
          'under the switch':
              tester.getRect(find.byType(PullRequestLaneSwitch)).bottom <=
              line.top,
          'over its first row': line.bottom <= tester.getRect(prRow(5007)).top,
          "from its face's edge": (line.left - face.left).abs() < 1,
        },
        {
          'under the switch': true,
          'over its first row': true,
          "from its face's edge": true,
        },
      );
    },
  );

  testWidgets(
    'Given harbor with no open PR as GitHub was read 5 minutes before, and GitHub out of reach since, '
    'when its Collaborators shows on the phone, '
    'then it says No open PRs, harbor-dev/harbor, and that GitHub is out of reach, as read 5 min ago.',
    (tester) async {
      final backend = HarborPulls.backend(const [])
        ..pullRequestsOutOfReach(
          _harbor,
          readAt: HarborPulls.drawnAt.subtract(const Duration(minutes: 5)),
        );

      await startOnHarborPhone(tester, backend);

      expect(columnsRead(tester), [
        'No open PRs',
        'harbor-dev/harbor',
        GitHubOutOfReach.labelOf('5 min'),
      ]);
    },
  );
}

/// The chat that holds PR #5602's review on [backend]; null for none.
ChatId? _heldBy(FakeBackend backend) =>
    backend.agentPages.firstWhere((page) => page.id == HarborAsk.page).chat;
