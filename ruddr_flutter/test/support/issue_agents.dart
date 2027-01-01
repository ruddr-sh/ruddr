import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/issues.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart' show ChatAvatar;
import 'package:ruddr_flutter/src/shell/list_groups.dart' show FoldingSection;
import 'package:ruddr_flutter/src/shell/project_issues.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import 'fixtures.dart';
import 'issues.dart';
import 'motion.dart' show settle;
import 'pull_requests.dart' show HarborPulls;

// harbor's open issues with your agents on some (A795; github.md, *Issues*; design
// page 157), as that page draws its Community's list, their people and their chats
// made up.

/// Harbor's chats on its issues, its issues as a server tells them that says who is
/// on each, at [HarborPulls.drawnAt], and your last look at each tab 3 h before.
abstract final class AgentIssues {
  static DateTime _ago(Duration span) => HarborPulls.drawnAt.subtract(span);

  static Chat _chat(int id, String name) => Chat(
    id: ChatId(id),
    name: name,
    project: MadeUp.harbor.name,
    projectId: MadeUp.harbor.id,
    palette: MadeUp.harbor.palette,
    folder: MadeUp.harbor.folder,
    latest: 'On it.',
    latestAt: DateTime(2026, 11, 6, 14, 12),
    seed: 'on$id',
  );

  static final fileTypes = _chat(81, 'File types');
  static final uploads = _chat(82, 'Upload strategies');
  static final mergedRows = _chat(83, 'Merged rows');
  static final wasm = _chat(84, 'WASM on Safari');
  static final chats = [fileTypes, uploads, mergedRows, wasm];

  /// Community's #[number], [title], by [author], opened [opened] ago, [answered] so
  /// long ago by a login, the PRs that close it, and the chats on it.
  static ProjectIssue issue(
    int number,
    String title, {
    required String author,
    required Duration opened,
    (String login, Duration ago)? answered,
    List<int> pulls = const [],
    List<Chat> agents = const [],
    PullRequestLane group = PullRequestLane.community,
    ChatId? chat,
  }) => ProjectIssue(
    number: number,
    title: title,
    author: author,
    group: group,
    openedAt: _ago(opened),
    lastWord: switch (answered) {
      (final login, final ago) => IssueWord(login: login, at: _ago(ago)),
      null => null,
    },
    othersAt: _ago(answered?.$2 ?? opened),
    chat: chat,
    pulls: pulls,
    agents: [for (final chat in agents) chat.id],
  );

  /// New since you looked, File types on its PR.
  static final fileType = issue(
    5712,
    "Cloud storage doesn't pass a file's type on",
    author: 'vtorres',
    opened: const Duration(hours: 2),
    pulls: const [5713],
    agents: [fileTypes],
  );

  /// With an agent each, from before you looked.
  static final uploadStrategy = issue(
    5705,
    'Let an upload pick its strategy',
    author: 'vtorres',
    opened: const Duration(hours: 9),
    pulls: const [5706],
    agents: [uploads],
  );
  static final removedRow = issue(
    5703,
    'Merging a removed row brings it back',
    author: 'vtorres',
    opened: const Duration(hours: 25),
    pulls: const [5704],
    agents: [mergedRows],
  );

  /// Started in WASM on Safari, with no PR yet; nielsen-k's comment on it speaks of
  /// streams.
  static final wasmStart = issue(
    5661,
    "WASM doesn't start on Safari",
    author: 'tvaldez',
    opened: const Duration(days: 9),
    answered: ('nielsen-k', const Duration(hours: 28)),
    agents: [wasm],
    chat: wasm.id,
  );

  /// With nobody of yours on it, from before you looked: the first with a PR that
  /// closes it, somebody else's.
  static final webSockets = issue(
    5696,
    'Limit the number of WebSockets a client opens',
    author: 'aj-kowal',
    opened: const Duration(days: 2),
    pulls: const [5699],
  );
  static final flowControl = issue(
    5516,
    'Flow control (backpressure) on large streams',
    author: 't-kiez',
    opened: const Duration(days: 30),
    answered: ('aj-kowal', const Duration(hours: 50)),
  );
  static final databases = issue(
    5545,
    'Support custom embedded databases',
    author: 'mathis-r',
    opened: const Duration(days: 20),
    answered: ('mathis-r', const Duration(hours: 5)),
  );
  static final region = issue(
    5707,
    '[Cloud] Add a region to a project',
    author: 'sotir',
    opened: const Duration(hours: 8),
  );

  /// Collaborators', two about streams that nielsen-k has a word in, the second with
  /// a PR that closes it.
  static final resumed = issue(
    5588,
    'Resume a stream where it left off',
    author: 'nielsen-k',
    opened: const Duration(days: 12),
    group: PullRequestLane.collaborators,
  );
  static final restarted = issue(
    5630,
    'Streams stop after a restart',
    author: 'quayside',
    opened: const Duration(days: 6),
    answered: ('nielsen-k', const Duration(days: 5)),
    pulls: const [5631],
    group: PullRequestLane.collaborators,
  );

  static final all = [
    fileType,
    uploadStrategy,
    removedRow,
    wasmStart,
    databases,
    region,
    webSockets,
    flowControl,
    resumed,
    restarted,
  ];

  static IssueGlance _read(ProjectIssue row, List<(String, String)> comments) =>
      IssueGlance(
        number: row.number,
        title: row.title,
        url: 'https://github.com/harbor-dev/harbor/issues/${row.number}',
        post: IssueComment(
          id: row.number,
          login: row.author,
          at: row.openedAt,
          body: 'It happens on each tide.',
        ),
        comments: [
          for (final (at, (login, body)) in comments.indexed)
            IssueComment(
              id: row.number * 10 + at,
              login: login,
              at: row.openedAt.add(Duration(hours: at + 1)),
              body: body,
            ),
        ],
        login: 'harbor-owner',
      );

  static final glances = [
    _read(wasmStart, [
      ('nielsen-k', 'Safari ends the stream before the module compiles.'),
    ]),
    _read(flowControl, [
      ('nielsen-k', 'A window of 64 KB would do.'),
      ('aj-kowal', 'Or one the client asks for.'),
    ]),
  ];

  /// harbor with [issues], every one of these unless given.
  static FakeBackend backend({List<ProjectIssue>? issues}) {
    final look = _ago(const Duration(hours: 3));
    return HarborIssues.backend(
      issues: issues ?? all,
      looks: IssueLooks(yours: look, collaborators: look, community: look),
      chats: chats,
      glances: glances,
    );
  }

  /// You archive WASM on Safari, as [backend]'s server tells it: #5661, which it was
  /// started in, is with nobody, though its page stays the chat's (S1020).
  static Future<void> archiveWasm(FakeBackend backend) async {
    await backend.archive(wasm.id);
    backend.tellIssue(MadeUp.harbor.id, glances.first.answeredBy(null));
  }

  /// [count] of Community's, with an agent each, one an hour after another, from
  /// before you looked, then [region], with none.
  static List<ProjectIssue> many(int count) => [
    for (var at = 0; at < count; at++)
      issue(
        5800 + at,
        'Berth $at drifts after a tide',
        author: 'vtorres',
        opened: Duration(hours: 10 + at),
        agents: [chats[at % chats.length]],
      ),
    region,
  ];
}

/// The heading of With your agents, and the faces in it.
Finder get agentsSection => find.byWidgetPredicate(
  (widget) =>
      widget is FoldingSection && widget.name == ProjectIssuesList.agentsLabel,
);
Finder get agentsFaces =>
    find.descendant(of: agentsSection, matching: chatFaces);

/// The chats' faces.
Finder get chatFaces => find.byType(ChatAvatar);

/// Folds With your agents, or opens it, by a click on its name.
Future<void> clickAgents(WidgetTester tester) async {
  await tester.tap(find.text(ProjectIssuesList.agentsLabel.toUpperCase()));
  await settle(tester);
}

/// The filter that keeps the issues with a pull request, and whether it's lit.
Finder get pullFilter => find.byWidgetPredicate(
  (widget) =>
      widget is IconButtonGhost && widget.label == IssuesWithPullButton.label,
);
bool filterLit(WidgetTester tester) =>
    tester.widget<IconButtonGhost>(pullFilter).pressed!;

/// Clicks that filter.
Future<void> clickPullFilter(WidgetTester tester) async {
  await tester.tap(pullFilter);
  await settle(tester);
}

/// Types [words] in Issues' Find.
Future<void> findInIssues(WidgetTester tester, String words) async {
  await tester.enterText(
    find.descendant(
      of: find.byType(IssuesFind),
      matching: find.byType(EditableText),
    ),
    words,
  );
  await settle(tester);
}

/// What Find holds.
String issuesFindHolds(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.byType(IssuesFind),
        matching: find.byType(EditableText),
      ),
    )
    .controller
    .text;
