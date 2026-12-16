import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';

import 'decision_fixtures.dart';
import 'fixtures.dart';

/// The decisions page's view, find and built states
/// (`design/decisions/index.html`), in its own words: kestrel's decisions as
/// the page draws them, every design page settled, so nothing waits, and
/// Larch's made up, titles only, as the page's are. The rows carry what the
/// view shows of each (decisions-app.md, A38's question on S46).
abstract final class DecisionsView {
  /// When the page draws the view state: just after Design pages settled
  /// the Review page, at 02:20.
  static final drawnAt = DateTime(2026, 11, 7, 2, 30);

  /// Design pages and Brief, as the view state's rail lists kestrel's chats.
  static final designPages = DecisionsPage.designPages.copyWith(
    latest: 'Decisions, GitHub and Review are settled.',
    latestAt: DateTime(2026, 11, 7, 2, 20),
  );
  static final brief = DecisionsPage.brief.copyWith(
    latest: "The interview's answers are in BRIEF.md.",
    latestAt: DateTime(2026, 11, 6, 14, 12),
  );

  /// Every chat of the card state, Design pages' and Brief's as the view
  /// state has them.
  static final chats = [
    for (final chat in DecisionsPage.chats)
      chat.id == designPages.id
          ? designPages
          : chat.id == brief.id
          ? brief
          : chat,
  ];

  /// kestrel's decision [id], [topic]'s [code], settled at [at] on [chosen]
  /// by Design pages' agent, which asked [question].
  static Decision settled(
    int id,
    String topic,
    String code,
    String question,
    TitledOption chosen,
    DateTime at, {
    ChatId? chat,
  }) => Decision(
    id: DecisionId(id),
    project: Projects.kestrel.id,
    topic: topic,
    code: code,
    chat: chat ?? designPages.id,
    state: DecisionState.settled,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: at.subtract(const Duration(hours: 1)),
    question: question,
    chosen: [chosen],
    settledAt: at,
  );

  /// Brief's P1, which its agent goes on without, with A, since 14:07.
  static final reviewScreen = Decision(
    id: const DecisionId(101),
    project: Projects.kestrel.id,
    topic: 'brief',
    code: 'p1',
    chat: brief.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'A',
    openedAt: DateTime(2026, 11, 6, 14, 7),
    question: 'Does the review screen edit code?',
    recommended: const [TitledOption('A', 'No, editing stays in VS Code')],
    goesOnTitle: 'No, editing stays in VS Code',
  );

  /// Brief's P2, which its agent goes on without, with A, since 14:07.
  static final knot = Decision(
    id: const DecisionId(102),
    project: Projects.kestrel.id,
    topic: 'brief',
    code: 'p2',
    chat: brief.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'A',
    openedAt: DateTime(2026, 11, 6, 14, 7),
    question: "Where does knot's analysis run?",
    recommended: const [
      TitledOption('A', 'On the server, under the native page'),
    ],
    goesOnTitle: 'On the server, under the native page',
  );

  /// Prototypes' P1 and P2, which their agent goes on without since 10:24.
  static final kinds = Decision(
    id: const DecisionId(103),
    project: Projects.kestrel.id,
    topic: 'prototypes',
    code: 'p1',
    chat: brief.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'B',
    openedAt: DateTime(2026, 11, 6, 10, 24),
    question: 'Which kinds does Larch prototype with?',
    goesOnTitle: 'The harness',
  );
  static final kestrelKind = Decision(
    id: const DecisionId(104),
    project: Projects.kestrel.id,
    topic: 'prototypes',
    code: 'p2',
    chat: brief.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'C',
    openedAt: DateTime(2026, 11, 6, 10, 24),
    question: 'Which kind does kestrel prototype with?',
    goesOnTitle: 'rfw on the harness',
  );

  /// The Review page's seven, settled together at 02:20: a check first,
  /// then P1 to P6, the three newest as the page draws them.
  static final reviewPage = [
    Decision(
      id: const DecisionId(110),
      project: Projects.kestrel.id,
      topic: 'review-page',
      code: 'c1',
      chat: designPages.id,
      state: DecisionState.settled,
      kind: DecisionKind.check,
      latestVersion: 1,
      openedAt: DateTime(2026, 11, 7, 0, 50),
      question: 'The review page, drawn to check',
      settledAt: DateTime(2026, 11, 7, 2, 20),
    ),
    for (final (code, question, title) in [
      ('p1', 'Where does a review start?', 'From the PR lanes'),
      ('p2', 'How does a reviewed hunk go?', 'It folds into its divider'),
      ('p3', 'Who reads the tests first?', 'You, beside the code'),
      ('p4', 'How your notes reach the agent', 'Notes typed into the chat'),
      ('p5', 'knot as the engine', 'knot stays the engine'),
      ('p6', 'Notes on the phone', 'The phone replies'),
    ])
      settled(
        111 + int.parse(code.substring(1)),
        'review-page',
        code,
        question,
        TitledOption('A', title),
        DateTime(2026, 11, 7, 2, 20),
      ),
  ];

  /// The GitHub page's fifteen, settled together at 02:09.
  static final githubPage = [
    for (var n = 1; n <= 15; n++)
      settled(
        120 + n,
        'github-page',
        'p$n',
        "The GitHub page's question $n",
        const TitledOption('A', 'As drawn'),
        DateTime(2026, 11, 7, 2, 9),
      ),
  ];

  /// The Decisions page's twelve, the newest settled at 01:31, P2 among
  /// them, which Find finds in its option A.
  static final decisionsPage = [
    for (var n = 1; n <= 12; n++)
      n == 2
          ? settled(
              140 + n,
              'decisions-page',
              'p$n',
              'Where do your notes go?',
              const TitledOption('A', 'One thread, each note pinned'),
              DateTime(2026, 11, 7, 1, 31),
            )
          : settled(
              140 + n,
              'decisions-page',
              'p$n',
              "The Decisions page's question $n",
              const TitledOption('A', 'As drawn'),
              n == 12
                  ? DateTime(2026, 11, 7, 1, 31)
                  : DateTime(2026, 11, 7, 1, 0),
            ),
  ];

  /// The shell's eighteen, the newest settled at 22:43, P9 among them,
  /// whose question Find finds.
  static final shell = [
    for (var n = 1; n <= 18; n++)
      n == 9
          ? settled(
              160 + n,
              'shell',
              'p$n',
              'Do notes get threads?',
              const TitledOption('B', 'Notes stay plain'),
              DateTime(2026, 11, 6, 22, 28),
            )
          : settled(
              160 + n,
              'shell',
              'p$n',
              "The shell's question $n",
              const TitledOption('A', 'As drawn'),
              n == 18
                  ? DateTime(2026, 11, 6, 22, 43)
                  : DateTime(2026, 11, 6, 21, 0),
            ),
  ];

  /// The interview's twenty, the newest settled at 14:12, P5 and P17 among
  /// them, which Find finds in your note and your answer.
  static final interview = [
    for (var n = 1; n <= 20; n++)
      switch (n) {
        5 => settled(
          180 + n,
          'interview',
          'p$n',
          'What should a decision be?',
          const TitledOption('A', 'One question each, patched'),
          DateTime(2026, 11, 6, 13, 49),
          chat: brief.id,
        ),
        17 => settled(
          180 + n,
          'interview',
          'p$n',
          'How should the fork work?',
          const TitledOption('D', 'The main agent answers, no fork'),
          DateTime(2026, 11, 6, 14, 12),
          chat: brief.id,
        ),
        _ => settled(
          180 + n,
          'interview',
          'p$n',
          "The interview's question $n",
          const TitledOption('A', 'As answered'),
          DateTime(2026, 11, 6, 12, 0),
          chat: brief.id,
        ),
      },
  ];

  /// Prototypes' P3, settled at 10:24.
  static final nextSteps = settled(
    203,
    'prototypes',
    'p3',
    'Which next steps start now?',
    const TitledOption('1', 'Captures and the live view in the app'),
    DateTime(2026, 11, 6, 10, 24),
    chat: brief.id,
  );

  /// kestrel's decisions as the view state draws them, in the order they
  /// were opened: four not blocking and 73 settled.
  static final kestrel = [
    ...interview,
    nextSteps,
    kinds,
    kestrelKind,
    reviewScreen,
    knot,
    ...shell,
    ...decisionsPage,
    ...githubPage,
    ...reviewPage,
  ];

  /// What Find finds for `thread` in kestrel (the find state): four settled
  /// decisions, each where it matched first and that line.
  static final threadFound = [
    DecisionMatch(
      decision: decisionsPage[1].id,
      where: MatchedIn.option,
      option: 'A',
      line: 'One thread, each note pinned',
    ),
    DecisionMatch(
      decision: shell[8].id,
      where: MatchedIn.question,
      line: 'Do notes get threads?',
    ),
    DecisionMatch(
      decision: interview[16].id,
      where: MatchedIn.answer,
      line:
          'D, and the main agent reads and answers the threads, with its '
          'full power to change anything.',
    ),
    DecisionMatch(
      decision: interview[4].id,
      where: MatchedIn.note,
      line:
          'I pictured a simple thread that runs as a fork and folds as an '
          'answer into the decision.',
    ),
  ];

  /// Larch's Search P3, waiting since 14:29, B recommended: made up, as the
  /// page's is.
  static final search = DecisionsPage.search.copyWith(
    question: 'Search: empty state',
    recommended: const [TitledOption('B', 'Recent searches first')],
  );

  /// Larch's Home P1, which its agent goes on without, with B, since Nov 5.
  static final spacing = Decision(
    id: const DecisionId(22),
    project: Projects.larch.id,
    topic: 'home',
    code: 'p1',
    chat: ChatState.home.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'B',
    openedAt: DateTime(2026, 11, 5, 11, 40),
    question: 'Home: header spacing',
  );

  /// Larch's Search P2, settled on B and built by 3 commits.
  static final rows = DecisionsPage.rows.copyWith(
    question: 'Search: result rows. How dense are they?',
    chosen: const [TitledOption('B', 'Compact rows')],
    commits: 3,
    settledAt: DateTime(2026, 11, 5, 16, 12),
    linkedAt: DateTime(2026, 11, 6, 9, 15),
  );

  /// Larch's Search P1, settled on A and built by 2 commits on Nov 4.
  static final field = Decision(
    id: const DecisionId(23),
    project: Projects.larch.id,
    topic: 'search',
    code: 'p1',
    chat: ChatState.search.id,
    state: DecisionState.built,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 3, 15, 0),
    question: 'Search: where the field sits',
    chosen: const [TitledOption('A', 'At the top')],
    commits: 2,
    settledAt: DateTime(2026, 11, 3, 17, 30),
    linkedAt: DateTime(2026, 11, 4, 10, 5),
  );

  /// Larch's decisions as the built state draws them, in the order they
  /// were opened.
  static final larch = [field, rows, spacing, search];

  /// A backend with the view state's chats and [decisions], kestrel's and
  /// Larch's unless given, with P2's view for the side panel, finding
  /// [finds], telling the time of what it takes by [clock] when given.
  static FakeBackend backend({
    List<Decision>? decisions,
    Map<(String, ProjectId?), List<DecisionMatch>> finds = const {},
    Clock? clock,
  }) => FakeBackend(
    chats: chats,
    projects: Projects.all,
    decisions: decisions ?? [...kestrel, ...larch],
    decisionViews: {
      DecisionsPage.rows.id: DecisionsPage.rowsView,
      DecisionsPage.search.id: DecisionsPage.searchView,
    },
    decisionFinds: finds,
    captures: DecisionsPage.capturesOf(
      DecisionsPage.rows.id,
      DecisionsPage.rowsView,
    ),
    clock: clock,
  );
}

/// A project's many decisions, as a long list's tests hold them (L236),
/// every word made up.
abstract final class ManyDecisions {
  /// The project that holds them: kestrel.
  static final project = Projects.kestrel.id;

  /// The question of decision [n].
  static String questionOf(int n) => 'Decision $n of the long list?';

  /// [count] decisions of kestrel's Brief waiting on you, Brief's p1 to its
  /// p[count], each asked a minute after the one before it, from 09:00 on
  /// 6 November.
  static List<Decision> waiting(int count) => [
    for (var n = 1; n <= count; n++)
      Decision(
        id: DecisionId(5000 + n),
        project: project,
        topic: 'brief',
        code: 'p$n',
        chat: DecisionsView.brief.id,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 9).add(Duration(minutes: n)),
        question: questionOf(n),
      ),
  ];
}
