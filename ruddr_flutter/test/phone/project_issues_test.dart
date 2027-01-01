import 'dart:async';

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show WidgetRef;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/issues.dart' show IssueTab;
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/phone/phone_shell.dart' show PhoneShell;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show StartIssueSheet;
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadWhole;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/find_field.dart' show FindField;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/shell/open_item.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/project_issues.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart'
    show ProjectPage, railProvider;
import 'package:ruddr_flutter/src/widgets/github_face.dart' show GitHubFace;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/app.dart' show showChat, showProject;
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/fixtures.dart';
import '../support/issues.dart';
import '../support/keys.dart' show pressKey;
import '../support/links.dart';
import '../support/motion.dart';
import '../support/pages.dart' show siteWeb;
import '../support/phone.dart';
import '../support/phone_issues.dart';
import '../support/project_terminals.dart'
    show projectViewNamed, viewsRead, waitOutMotion;
import '../support/pull_asks.dart' show HarborAsk, pickRoleInAsk, startedOn;
import '../support/pull_requests.dart'
    show
        HarborPulls,
        inIssue,
        issueBadge,
        issueView,
        rowMenu,
        startOnHarborPhone,
        tapInRowMenu;
import '../support/reviews.dart' show inReviewSheet;
import '../support/semantics.dart';
import 'projects_test.dart' show screenTitle;

// A project's issues on the phone (A473; github.md, *Issues on the phone*;
// design page 120): Issues in Projects, its tabs across the screen, each
// row the desktop's in lines, Find as its glass, a long press what the
// desktop's row shows on a hover, and an issue on its own screen from its
// row, a pull request's badge or an agent's link.

/// What issue [number]'s row reads, in order, a face's letters left out.
List<String> issueRowRead(WidgetTester tester, int number) {
  final faces = tester
      .widgetList<Text>(
        inIssueRow(
          number,
          find.descendant(
            of: find.byType(GitHubFace),
            matching: find.byType(Text),
          ),
        ),
      )
      .toSet();
  return [
    for (final text in tester.widgetList<Text>(
      inIssueRow(number, find.byType(Text)),
    ))
      if (!faces.contains(text)) text.data ?? text.textSpan!.toPlainText(),
  ];
}

/// What the row's menu's sheet reads, in order.
List<String> menuRead(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(of: rowMenu, matching: find.byType(Text)),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// Where the list stands, as its scroll says.
double listScrolled(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(ProjectIssuesList),
            matching: find.byType(Scrollable),
          )
          .first,
    )
    .position
    .pixels;

/// The app bar's Find.
Finder get issuesFind => find.byType(FindField);

/// #6150, its post linking its docs page.
final linking = IssueGlance(
  number: 6150,
  title: HarborIssues.localDatabaseGlance.title,
  url: HarborIssues.localDatabaseGlance.url,
  post: IssueComment(
    id: 6150,
    login: 'mbaker',
    at: HarborIssues.ago(const Duration(hours: 5)),
    body: 'See [the docs page](https://example.com/berths) first.',
  ),
  comments: const [],
  login: HarborIssues.localDatabaseGlance.login,
);

/// What a new chat's row and its button read in Start's sheet, of what they
/// can by the role picked.
List<String> _named() => [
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
  readsSemantics();

  group('Given harbor on GitHub as harbor-dev/harbor and atlas on none,', () {
    late FakeBackend backend;

    setUp(() => backend = HarborIssues.backend());

    testWidgets("when harbor's views show in Projects on the phone, "
        'then Issues stands over PRs.', (tester) async {
      await startOnIssuesPhone(tester, backend, page: null);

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
        'then they hold no Issues.', (tester) async {
      await startOnIssuesPhone(tester, backend, page: null);

      await showProject(tester, MadeUp.atlas.id, page: null);
      await waitOutMotion(tester);

      expect(viewsRead(tester), isNot(contains('Issues')));
    });

    testWidgets("when you tap Issues among harbor's views on the phone, "
        'then its screen reads Issues over harbor and its repository.', (
      tester,
    ) async {
      await startOnIssuesPhone(tester, backend, page: null);

      await tester.tap(projectViewNamed('Issues'));
      await waitOutMotion(tester);

      expect(screenTitle(tester), ('Issues', 'harbor · harbor-dev/harbor'));
    });
  });

  group("Given harbor's issues on the phone,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborIssues.backend());

    testWidgets(
      'when its Community shows, '
      "then #5983, which PR #5602 closes, reads its title, its time, its number and author, its last word and its work, on a line of its own under them.",
      (tester) async {
        await startOnIssuesPhone(tester, backend);

        await showIssueTab(tester, IssueTab.community);

        final pull = tester.getRect(inIssueRow(5983, find.text('#5602')));
        final word = tester.getRect(
          inIssueRow(5983, find.text('coppercleric')),
        );
        expect(
          {
            'reads': issueRowRead(tester, 5983),
            'under': pull.top >= word.bottom,
          },
          {
            'reads': [
              "Make the berth pool's wait timeout configurable",
              '13 h',
              '#5983 · tkettle',
              'coppercleric',
              '#5602',
            ],
            'under': true,
          },
        );
      },
    );

    testWidgets(
      'when its Community shows, '
      'then #6158, which nothing works on, ends at the line of its number and its last word.',
      (tester) async {
        await startOnIssuesPhone(tester, backend);

        await showIssueTab(tester, IssueTab.community);

        expect(issueRowRead(tester, 6158), [
          'Adding gRPC for harbor-to-harbor calls',
          '5 h',
          '#6158 · mbaker',
          'No reply yet',
        ]);
      },
    );

    testWidgets(
      'when its Collaborators shows, '
      'then #5921, started in Docs pass, names Docs pass on its line of work.',
      (tester) async {
        await startOnIssuesPhone(tester, backend);

        await showIssueTab(tester, IssueTab.collaborators);

        expect(issueRowRead(tester, 5921).last, 'Docs pass');
      },
    );

    testWidgets(
      'when it opens, '
      'then its three tabs run from side to side of its rows, none of their words cut.',
      (tester) async {
        await startOnIssuesPhone(tester, backend);

        final tabs = tester.getRect(find.byType(IssueTabSwitch));
        final row = tester.getRect(find.byType(IssueTile).first);
        final cut = [
          for (final words
              in find
                  .descendant(
                    of: find.byType(IssueTabSwitch),
                    matching: find.byType(RichText),
                  )
                  .evaluate())
            (words.renderObject! as RenderParagraph).didExceedMaxLines,
        ];
        expect(
          {
            'margins':
                (tabs.left - (phoneDrawing.width - tabs.right)).abs() < 1,
            'within its rows': tabs.left >= row.left && tabs.right <= row.right,
            'cut': cut.contains(true),
          },
          {'margins': true, 'within its rows': true, 'cut': false},
        );
      },
    );

    testWidgets("when it opens, "
        "then Find stands as its glass, the project's repository whole.", (
      tester,
    ) async {
      await startOnIssuesPhone(tester, backend);

      final detail = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('harbor · harbor-dev/harbor'),
          matching: find.byType(RichText),
        ),
      );
      expect(
        {
          'field': find.text('Find an issue').hitTestable().evaluate().length,
          'cut': detail.didExceedMaxLines,
        },
        {'field': 0, 'cut': false},
      );
    });

    testWidgets("when you tap Find's glass and write socket, "
        'then the tab holds #6150 alone, which says it in a comment.', (
      tester,
    ) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      await tester.tap(find.bySemanticsLabel('Find'));
      await waitOutMotion(tester);
      await tester.enterText(
        find.descendant(of: issuesFind, matching: find.byType(EditableText)),
        'socket',
      );
      await settle(tester);

      expect(listedIssues(tester), [6150]);
    });

    testWidgets("when you write socket in Find, clear it and let it go, "
        'then the tab holds its four issues again, Find its glass.', (
      tester,
    ) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.community);
      await tester.tap(find.bySemanticsLabel('Find'));
      await waitOutMotion(tester);
      await tester.enterText(
        find.descendant(of: issuesFind, matching: find.byType(EditableText)),
        'socket',
      );
      await settle(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      FocusManager.instance.primaryFocus?.unfocus();
      await waitOutMotion(tester);

      expect(
        {
          'rows': listedIssues(tester).length,
          'field': find.text('Find an issue').hitTestable().evaluate().length,
        },
        {'rows': 4, 'field': 0},
      );
    });

    testWidgets("when you press #6158's row long, "
        'then a sheet named after it holds Start and Open on GitHub.', (
      tester,
    ) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      await pressIssueLong(tester, 6158);

      expect(menuRead(tester), [
        '#6158 · mbaker',
        'Adding gRPC for harbor-to-harbor calls',
        'Start',
        'Open on GitHub',
      ]);
    });

    testWidgets("when you press #5921's row long, which Docs pass works on, "
        'then its sheet holds Docs pass and Open on GitHub, and no Start.', (
      tester,
    ) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.collaborators);

      await pressIssueLong(tester, 5921);

      expect(menuRead(tester).skip(2), ['Docs pass', 'Open on GitHub']);
    });

    testWidgets("when you press #5921's row long and tap Docs pass, "
        'then Docs pass opens, over the issues.', (tester) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.collaborators);
      await pressIssueLong(tester, 5921);

      await tapInRowMenu(tester, 'Docs pass');

      expect(
        {
          'open': containerOf(tester).read(openChatIdProvider),
          'stack': phoneStack(tester),
        },
        {
          'open': MadeUp.docsPass.id,
          'stack': ['Home', 'ProjectScreen', 'ChatScreen'],
        },
      );
    });

    testWidgets("when you press #6158's row long and tap Open on GitHub, "
        'then its page opens in the browser.', (tester) async {
      final links = OpenedLinks();
      await startOnIssuesPhone(tester, backend, overrides: [links.override]);
      await showIssueTab(tester, IssueTab.community);
      await pressIssueLong(tester, 6158);

      await tapInRowMenu(tester, 'Open on GitHub');

      expect(links.opened, [
        (
          Uri.parse('https://github.com/harbor-dev/harbor/issues/6158'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    testWidgets(
      "when you press #6158's row long and tap Start, "
      "then its sheet holds the ask, New chat and harbor's chats, the keyboard down.",
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);

        await tapInRowMenu(tester, StartIssueSheet.head);

        expect(
          {
            'ask': tester
                .widget<EditableText>(inStartSheet(find.byType(EditableText)))
                .controller
                .text
                .contains('#6158'),
            'rows': [
              for (final name in ['New chat', 'Docs pass', 'Release notes'])
                inStartSheet(find.text(name)).evaluate().length,
            ],
            'keyboard': tester.testTextInput.isVisible,
          },
          {
            'ask': true,
            'rows': [1, 1, 1],
            'keyboard': false,
          },
        );
      },
    );

    testWidgets(
      "when you press #6158's row long, tap Start and New chat, and pick Coordinator in its card, "
      'then its row reads New coordinator and its button Start coordinator (A806).',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await clickInStart(tester, 'New chat');

        await pickRoleInAsk(tester, 'Coordinator');

        expect(_named(), ['New coordinator', 'Start coordinator']);
      },
    );

    testWidgets(
      "when you press #6158's row long, tap Start and New chat, and pick Coordinator in its card and Reviewer after it, "
      'then its row reads New reviewer and its button Start reviewer (A806).',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await clickInStart(tester, 'New chat');
        await pickRoleInAsk(tester, 'Coordinator');

        await pickRoleInAsk(tester, 'Reviewer');

        expect(_named(), ['New reviewer', 'Start reviewer']);
      },
    );

    testWidgets(
      "when you press #6158's row long, tap Start and New chat, and pick Coordinator in its card and No role after it, "
      'then its row reads New chat and its button Start chat (A806).',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await clickInStart(tester, 'New chat');
        await pickRoleInAsk(tester, 'Coordinator');

        await pickRoleInAsk(tester, 'No role');

        expect(_named(), ['New chat', 'Start chat']);
      },
    );

    testWidgets(
      "when you press #6158's row long, tap Start and New chat, pick Coordinator in its card, whose file names Claude on Opus · max, and tap Start coordinator, "
      'then a coordinator starts on it, on Claude, Opus · max (A806).',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await clickInStart(tester, 'New chat');
        await pickRoleInAsk(tester, 'Coordinator');

        await clickInStart(tester, 'Start coordinator');

        final (_, issue, chat) = backend.issueCoordinatorsStarted.single;
        expect(
          (issue, startedOn(backend, chat)),
          (
            6158,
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
      "when you press #6158's row long, tap Start and New chat, pick Coordinator in its card, whose file names Claude on Opus · max, and No role after it, and tap Start chat, "
      'then a chat with no role starts on it, still on Claude, on its own Opus · high (A806).',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await clickInStart(tester, 'New chat');
        await pickRoleInAsk(tester, 'Coordinator');
        await pickRoleInAsk(tester, 'No role');

        await clickInStart(tester, 'Start chat');

        final (_, issue, chat) = backend.issueCoordinatorsStarted.single;
        expect(
          (issue, startedOn(backend, chat)),
          (6158, (role: null, agent: AgentKind.claude, runsOn: 'Opus · high')),
        );
      },
    );

    testWidgets(
      "when you press #6158's row long, tap Start and New chat, and tap Start chat, "
      'then a chat with no role starts on it (A806).',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await clickInStart(tester, 'New chat');

        await clickInStart(tester, 'Start chat');

        expect(
          (
            issue: backend.issueCoordinatorsStarted.single.$2,
            role: backend.launched.single.$5,
          ),
          (issue: 6158, role: null),
        );
      },
    );

    testWidgets(
      "when you start #6158 in Release notes from its row, "
      'then Release notes has it, and you stay on the list, its row naming the chat.',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);

        await tester.tap(inStartSheet(find.text('Release notes')));
        await waitOutMotion(tester);

        expect(
          {
            'given': [
              for (final (_, number, chat, _) in backend.issuesGiven)
                (number, chat),
            ],
            'stack': phoneStack(tester),
            'work': issueRowRead(tester, 6158).last,
            'sent to': find.text('Sent to Release notes').evaluate().length,
          },
          {
            'given': [(6158, HarborAsk.releaseNotes.id)],
            'stack': ['Home', 'ProjectScreen'],
            'work': 'Release notes',
            'sent to': 1,
          },
        );
      },
    );

    testWidgets(
      "when you start #6158 in Release notes from its row and tap Undo, "
      'then the issue is taken back, and nothing works on it.',
      (tester) async {
        await startOnIssuesPhone(tester, backend);
        await showIssueTab(tester, IssueTab.community);
        await pressIssueLong(tester, 6158);
        await tapInRowMenu(tester, StartIssueSheet.head);
        await tester.tap(inStartSheet(find.text('Release notes')));
        await waitOutMotion(tester);

        await tester.tap(find.text('Undo'));
        await waitOutMotion(tester);

        expect(
          {
            'taken': backend.issuesTakenBack.length,
            'work': issueRowRead(tester, 6158).last,
          },
          {'taken': 1, 'work': 'No reply yet'},
        );
      },
    );

    testWidgets("when you tap #5602 in #5983's work, "
        "then PR #5602's review opens over the list.", (tester) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      await tester.tap(inIssueRow(5983, find.text('#5602')));
      await waitOutMotion(tester);

      expect(phoneStack(tester), ['Home', 'ProjectScreen', 'ReviewScreen']);
    });

    testWidgets("when you tap #6150's row, "
        'then it opens on a screen of its own over the list.', (tester) async {
      await startOnIssuesPhone(tester, backend);
      await showIssueTab(tester, IssueTab.community);

      await tapIssueRow(tester, 6150);

      expect(
        {
          'stack': phoneStack(tester),
          'title': inIssue(
            find.text('harbor could not create the local berth database'),
          ).evaluate().length,
        },
        {
          'stack': ['Home', 'ProjectScreen', 'IssueScreen'],
          'title': 1,
        },
      );
    });
  });

  testWidgets(
    "Given harbor's 40 issues in Community on the phone, scrolled past the first ten, "
    'when you tap a row in sight, and then go back, '
    'then the list stands at Community, where you left it.',
    (tester) async {
      final issues = HarborIssues.many(40);
      await startOnIssuesPhone(
        tester,
        HarborIssues.backend(issues: issues)
          ..tellIssue(MadeUp.harbor.id, HarborIssues.glanceOf(issues[12])),
      );
      await showIssueTab(tester, IssueTab.community);
      await tester.scrollUntilVisible(
        issueRow(issues[12].number),
        200,
        scrollable: find
            .descendant(
              of: find.byType(ProjectIssuesList),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await settle(tester);
      final left = listScrolled(tester);
      await tapIssueRow(tester, issues[12].number);
      final over = phoneStack(tester).last;

      await goBack(tester);

      expect(
        {
          'over it': over,
          'stack': phoneStack(tester).last,
          'scrolled': listScrolled(tester),
          'moved': left > 0,
        },
        {
          'over it': 'IssueScreen',
          'stack': 'ProjectScreen',
          'scrolled': left,
          'moved': true,
        },
      );
    },
  );

  group(
    "Given #4007 open on the phone, the review of #5602, which closes it, open over it on a thread of yours, and a keyboard attached,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = HarborAsk.backend(thread: [HarborAsk.note])
              ..tellIssue(MadeUp.harbor.id, HarborPulls.glances[4007]!),
      );

      Future<void> openThread(WidgetTester tester) async {
        await startOnHarborPhone(tester, backend);
        await tester.tap(issueBadge(4007));
        await waitOutMotion(tester);
        await tester.tap(
          inIssue(find.text('Closed by #5602', findRichText: true)),
        );
        await waitOutMotion(tester);
        containerOf(tester)
            .read(sidePanelProvider.notifier)
            .showOnPage(PageNoteShows(HarborAsk.note.id!));
        await waitOutMotion(tester);
      }

      /// The screen that shows, and whether the review's sheet holds a
      /// thread.
      (String, bool) shows(WidgetTester tester) => (
        phoneStack(tester).last,
        inReviewSheet(find.byType(Text)).evaluate().isNotEmpty,
      );

      testWidgets('when you press Escape, '
          'then the thread goes down, and the review stays (A660).', (
        tester,
      ) async {
        await openThread(tester);
        final before = shows(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await waitOutMotion(tester);

        expect(
          [before, shows(tester)],
          [('ReviewScreen', true), ('ReviewScreen', false)],
        );
      });

      testWidgets('when you press Alt+←, '
          'then the thread goes down, and the review stays (A660).', (
        tester,
      ) async {
        await openThread(tester);
        final before = shows(tester);

        await pressKey(tester, LogicalKeyboardKey.arrowLeft, alt: true);
        await waitOutMotion(tester);

        expect(
          [before, shows(tester)],
          [('ReviewScreen', true), ('ReviewScreen', false)],
        );
      });
    },
  );

  group("Given harbor's PRs on the phone, #5602 closing #4007,", () {
    late FakeBackend backend;

    setUp(
      () =>
          backend = HarborAsk.backend()
            ..tellIssue(MadeUp.harbor.id, HarborPulls.glances[4007]!),
    );

    testWidgets("when you tap #4007's badge on #5602's row, "
        'then #4007 opens on its own screen, closed by #5602.', (tester) async {
      await startOnHarborPhone(tester, backend);

      await tester.tap(issueBadge(4007));
      await waitOutMotion(tester);

      expect(
        {
          'stack': phoneStack(tester),
          'closed by': inIssue(
            find.text('Closed by #5602', findRichText: true),
          ).evaluate().length,
        },
        {
          'stack': ['Home', 'ProjectScreen', 'IssueScreen'],
          'closed by': 1,
        },
      );
    });

    testWidgets("when you open #4007 from its badge and tap Closed by #5602, "
        "then #5602's review opens over it.", (tester) async {
      await startOnHarborPhone(tester, backend);
      await tester.tap(issueBadge(4007));
      await waitOutMotion(tester);

      await tester.tap(
        inIssue(find.text('Closed by #5602', findRichText: true)),
      );
      await waitOutMotion(tester);

      expect(phoneStack(tester), [
        'Home',
        'ProjectScreen',
        'IssueScreen',
        'ReviewScreen',
      ]);
    });

    testWidgets("when you open #4007 from its badge and go back, "
        'then the PRs stand again.', (tester) async {
      await startOnHarborPhone(tester, backend);
      await tester.tap(issueBadge(4007));
      await waitOutMotion(tester);

      await goBack(tester);

      expect(phoneStack(tester), ['Home', 'ProjectScreen']);
    });
  });

  group(
    "Given Release notes in the phone's frame, linking harbor's #6150, atlas's #12 and PR #5602,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborIssues.backend(
          threads: {
            HarborAsk.releaseNotes.id: [
              AgentMessage(
                id: 'm1',
                at: HarborIssues.ago(const Duration(hours: 1)),
                text:
                    'It is [the berth path](https://github.com/harbor-dev/harbor/issues/6150), '
                    'as in [the other repository](https://github.com/atlas-dev/atlas/issues/12), '
                    'and [the reader](https://github.com/harbor-dev/harbor/pull/5602) waits.',
              ),
            ],
          },
        ),
      );

      /// Taps the link [words] in Release notes' message.
      Future<void> tapLink(WidgetTester tester, String words) async {
        await tester.tapOnText(find.textRange.ofSubstring(words));
        await waitOutMotion(tester);
      }

      Future<void> start(WidgetTester tester, {bool onPhone = true}) async {
        await startOnIssuesPhone(
          tester,
          backend,
          page: null,
          onPhone: onPhone,
          overrides: [pageWebProvider.overrideWithValue(siteWeb())],
        );
        await showChat(tester, HarborAsk.releaseNotes.id);
      }

      testWidgets("when you tap #6150's link, "
          'then the issue opens on its own screen over the chat.', (
        tester,
      ) async {
        await start(tester);

        await tapLink(tester, 'the berth path');

        expect(phoneStack(tester), ['Home', 'ChatScreen', 'IssueScreen']);
      });

      testWidgets("when you tap #6150's link and go back, "
          'then the chat stands again.', (tester) async {
        await start(tester);
        await tapLink(tester, 'the berth path');

        await goBack(tester);

        expect(
          {'stack': phoneStack(tester), 'issue': issueView.evaluate().length},
          {
            'stack': ['Home', 'ChatScreen'],
            'issue': 0,
          },
        );
      });

      testWidgets(
        "when you tap #6150's link, and harbor-owner/harbor is picked for harbor on another device, "
        "then the chat stands again, that repository's #6150 being another.",
        (tester) async {
          await start(tester);
          await tapLink(tester, 'the berth path');
          final opened = phoneStack(tester).last;

          backend.pickedGitHub(MadeUp.harbor.id, 'harbor-owner/harbor');
          await waitOutMotion(tester);

          expect(
            [opened, phoneStack(tester).last],
            ['IssueScreen', 'ChatScreen'],
          );
        },
      );

      testWidgets("when you tap #6150's link, a link in its post, and go back, "
          'then the issue stands again, over the chat alone.', (tester) async {
        backend.tellIssue(MadeUp.harbor.id, linking);
        await start(tester);
        await tapLink(tester, 'the berth path');
        await tapLink(tester, 'the docs page');
        final opened = phoneStack(tester);

        await goBack(tester);

        expect(
          [opened, phoneStack(tester)],
          [
            ['Home', 'ChatScreen', 'IssueScreen', 'LivePageScreen'],
            ['Home', 'ChatScreen', 'IssueScreen'],
          ],
        );
      });

      testWidgets(
        "when you tap #6150's link, a link in its post, and go back twice, "
        'then the chat stands again.',
        (tester) async {
          backend.tellIssue(MadeUp.harbor.id, linking);
          await start(tester);
          await tapLink(tester, 'the berth path');
          await tapLink(tester, 'the docs page');

          await goBack(tester);
          await goBack(tester);

          expect(phoneStack(tester), ['Home', 'ChatScreen']);
        },
      );

      testWidgets(
        "when you tap #6150's link and a link in its post, widen the window, a desktop's, to the desktop's frame, and leave that page, "
        "then the project's Issues show at #6150, with no panel beside them (A521).",
        (tester) async {
          backend.tellIssue(MadeUp.harbor.id, linking);
          await start(tester, onPhone: false);
          await tapLink(tester, 'the berth path');
          await tapLink(tester, 'the docs page');
          setWindowSize(tester, desktopDrawing);
          await waitOutMotion(tester);

          containerOf(tester).read(sidePanelProvider.notifier).leave();
          await waitOutMotion(tester);

          expect(
            (
              view: containerOf(tester).read(railProvider).page,
              issue: issueView.evaluate().length,
              panel: containerOf(tester).read(sidePanelProvider).open,
            ),
            (view: ProjectPage.issues, issue: 1, panel: false),
          );
        },
      );

      testWidgets("when you tap #6150's link, and a call names Release notes, "
          'then the chat stands again, the issue gone.', (tester) async {
        await start(tester);
        await tapLink(tester, 'the berth path');
        final opened = phoneStack(tester).last;

        openItem(
          tester.element(find.byType(PhoneShell)) as WidgetRef,
          HarborAsk.releaseNotes.id,
          shows: DecisionShows.ownScreen,
        );
        await waitOutMotion(tester);

        expect(
          [
            [opened],
            phoneStack(tester),
          ],
          [
            ['IssueScreen'],
            ['Home', 'ChatScreen'],
          ],
        );
      });

      testWidgets("when you tap the link to atlas's #12, "
          'then it opens as a live page.', (tester) async {
        await start(tester);

        await tapLink(tester, 'the other repository');

        expect(phoneStack(tester).last, 'LivePageScreen');
      });

      testWidgets("when you tap PR #5602's link, "
          'then it opens as a live page.', (tester) async {
        await start(tester);

        await tapLink(tester, 'the reader');

        expect(phoneStack(tester).last, 'LivePageScreen');
      });
    },
  );

  testWidgets(
    "Given Release notes' thread The berth path on the phone, its agent's reply linking harbor's #6150, "
    'when you tap the link, a link in its post, and go back twice, '
    'then the thread stands again, as you left it.',
    (tester) async {
      final thread = ChatThread(
        id: const ChatThreadId(1),
        chat: HarborAsk.releaseNotes.id,
        number: 1,
        topic: 'The berth path',
        openedAt: HarborIssues.ago(const Duration(hours: 2)),
        replies: 1,
        lastAt: HarborIssues.ago(const Duration(hours: 1)),
        lastByAgent: true,
      );
      final backend = HarborIssues.backend(
        chatThreads: {
          HarborAsk.releaseNotes.id: [thread],
        },
        threadItems: {
          thread.id: [
            AgentMessage(
              id: 'r1',
              at: HarborIssues.ago(const Duration(hours: 1)),
              text:
                  'It is [the berth issue](https://github.com/harbor-dev/harbor/issues/6150).',
            ),
          ],
        },
      )..tellIssue(MadeUp.harbor.id, linking);
      await startOnIssuesPhone(
        tester,
        backend,
        page: null,
        overrides: [pageWebProvider.overrideWithValue(siteWeb())],
      );
      await showChat(tester, HarborAsk.releaseNotes.id);
      containerOf(tester)
          .read(sidePanelProvider.notifier)
          .openThread(HarborAsk.releaseNotes.id, thread.id, panel: true);
      await waitOutMotion(tester);
      // Its reply comes as the screen reads it, and rises in.
      await waitOutMotion(tester);

      await tester.tapOnText(find.textRange.ofSubstring('the berth issue'));
      await waitOutMotion(tester);
      await tester.tapOnText(find.textRange.ofSubstring('the docs page'));
      await waitOutMotion(tester);
      final opened = phoneStack(tester);
      await goBack(tester);
      await goBack(tester);

      expect(
        [opened, phoneStack(tester)],
        [
          [
            'Home',
            'ChatScreen',
            'ThreadsScreen',
            'IssueScreen',
            'LivePageScreen',
          ],
          ['Home', 'ChatScreen', 'ThreadsScreen'],
        ],
      );
      expect(
        find.descendant(
          of: find.byType(ThreadWhole),
          matching: find.textContaining('the berth issue', findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );

  group(
    "Given Release notes on the phone, and its thread The slow pool, each linking harbor's #5983, which PR #5602 closes,",
    () {
      final said = AgentMessage(
        id: 'm1',
        at: HarborIssues.ago(const Duration(hours: 1)),
        text:
            'It is [the pool issue](https://github.com/harbor-dev/harbor/issues/5983).',
      );
      final thread = ChatThread(
        id: const ChatThreadId(1),
        chat: HarborAsk.releaseNotes.id,
        number: 1,
        topic: 'The slow pool',
        openedAt: HarborIssues.ago(const Duration(hours: 2)),
        replies: 1,
        lastAt: HarborIssues.ago(const Duration(hours: 1)),
        lastByAgent: true,
      );
      final closedBy = inIssue(
        find.text('Closed by #5602', findRichText: true),
      );
      late FakeBackend backend;

      setUp(
        () => backend =
            HarborIssues.backend(
              threads: {
                HarborAsk.releaseNotes.id: [said],
              },
              chatThreads: {
                HarborAsk.releaseNotes.id: [thread],
              },
              threadItems: {
                thread.id: [said],
              },
            )..tellIssue(
              MadeUp.harbor.id,
              HarborIssues.glanceOf(HarborIssues.poolTimeout),
            ),
      );

      /// Opens #5983 from its link in the chat.
      Future<void> openFromChat(WidgetTester tester) async {
        await startOnIssuesPhone(tester, backend, page: null);
        await showChat(tester, HarborAsk.releaseNotes.id);
        await tester.tapOnText(find.textRange.ofSubstring('the pool issue'));
        await waitOutMotion(tester);
      }

      testWidgets("when you tap the chat's link, "
          'then the issue says Closed by #5602 under its head.', (
        tester,
      ) async {
        await openFromChat(tester);

        expect(closedBy, findsOneWidget);
      });

      testWidgets(
        "when you tap the chat's link and Closed by #5602, and go back, "
        'then the issue stands again over the chat.',
        (tester) async {
          await openFromChat(tester);
          await tester.tap(closedBy);
          await waitOutMotion(tester);
          final opened = phoneStack(tester);

          await goBack(tester);

          expect(
            [opened, phoneStack(tester)],
            [
              ['Home', 'ChatScreen', 'IssueScreen', 'ReviewScreen'],
              ['Home', 'ChatScreen', 'IssueScreen'],
            ],
          );
        },
      );

      testWidgets(
        "when you tap the chat's link and Closed by #5602, and go back before the server opens the review, "
        'then the issue stands again over the chat.',
        (tester) async {
          backend.pullOpensAfter = Completer<void>().future;
          await openFromChat(tester);
          await tester.tap(closedBy);
          await waitOutMotion(tester);
          final opening = phoneStack(tester);

          await goBack(tester);

          expect(
            [opening, phoneStack(tester)],
            [
              ['Home', 'ChatScreen', 'IssueScreen', 'ReviewScreen'],
              ['Home', 'ChatScreen', 'IssueScreen'],
            ],
          );
        },
      );

      testWidgets(
        "when you tap the chat's link and Closed by #5602, whose review the server refuses, "
        'then the issue stands again over the chat.',
        (tester) async {
          final answer = Completer<void>();
          backend.pullOpensAfter = answer.future;
          await openFromChat(tester);
          await tester.tap(closedBy);
          await waitOutMotion(tester);
          final opening = phoneStack(tester);

          answer.completeError(const Refused('GitHub is out of reach.'));
          await waitOutMotion(tester);

          expect(
            [opening, phoneStack(tester)],
            [
              ['Home', 'ChatScreen', 'IssueScreen', 'ReviewScreen'],
              ['Home', 'ChatScreen', 'IssueScreen'],
            ],
          );
        },
      );

      testWidgets(
        "when you tap the thread's link and Closed by #5602, and go back twice, "
        'then the thread stands again.',
        (tester) async {
          await startOnIssuesPhone(tester, backend, page: null);
          await showChat(tester, HarborAsk.releaseNotes.id);
          containerOf(tester)
              .read(sidePanelProvider.notifier)
              .openThread(HarborAsk.releaseNotes.id, thread.id, panel: true);
          await waitOutMotion(tester);
          // Its reply comes as the screen reads it, and rises in.
          await waitOutMotion(tester);
          await tester.tapOnText(find.textRange.ofSubstring('the pool issue'));
          await waitOutMotion(tester);
          await tester.tap(closedBy);
          await waitOutMotion(tester);
          final opened = phoneStack(tester);

          await goBack(tester);
          await goBack(tester);

          expect(
            [opened, phoneStack(tester)],
            [
              [
                'Home',
                'ChatScreen',
                'ThreadsScreen',
                'IssueScreen',
                'ReviewScreen',
              ],
              ['Home', 'ChatScreen', 'ThreadsScreen'],
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's Community on the desktop, #5983 closed by PR #5602, "
    'when it shows on the phone, '
    "then #5983's row says the desktop's words.",
    (tester) async {
      await startOnIssues(tester, HarborIssues.backend());
      await showIssueTab(tester, IssueTab.community);
      final desktop = issueRowRead(tester, 5983)..sort();
      await tester.pumpWidget(const SizedBox.shrink());

      await startOnIssuesPhone(tester, HarborIssues.backend());
      await showIssueTab(tester, IssueTab.community);

      expect(issueRowRead(tester, 5983)..sort(), desktop);
    },
  );

  testWidgets(
    "Given harbor's issues on a phone 360 wide with its text at 130 %, "
    'when its Community shows, '
    "then its rows and tabs stand inside the screen, nothing overflowing.",
    (tester) async {
      setTextScale(tester, largestBefore14);
      await startOnIssuesPhone(
        tester,
        HarborIssues.backend(),
        size: narrowPhone,
      );

      await showIssueTab(tester, IssueTab.community);

      expect(
        {
          'tabs':
              tester.getRect(find.byType(IssueTabSwitch)).right <=
              narrowPhone.width,
          'rows': tester.getRect(issueRow(5983)).right <= narrowPhone.width,
          'overflowed': tester.takeException(),
        },
        {'tabs': true, 'rows': true, 'overflowed': null},
      );
    },
  );

  testWidgets("Given harbor's issues on a phone on its side, "
      'when its Community shows, '
      'then its rows stand in the same lines.', (tester) async {
    await startOnIssuesPhone(
      tester,
      HarborIssues.backend(),
      size: phoneSideways,
    );

    await showIssueTab(tester, IssueTab.community);

    expect(issueRowRead(tester, 5983), [
      "Make the berth pool's wait timeout configurable",
      '13 h',
      '#5983 · tkettle',
      'coppercleric',
      '#5602',
    ]);
  });
}
