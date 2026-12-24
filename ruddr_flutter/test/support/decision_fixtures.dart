import 'dart:typed_data';
import 'dart:ui' show Color, Rect;

import 'package:clock/clock.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import 'fixtures.dart';
import 'pngs.dart';

/// The decisions page's states (`design/decisions/index.html`), in its own
/// words, as far as A36 draws them: the decisions in Needs you and Not
/// blocking, and one in the side panel. Larch's are made up, titles only,
/// as the page's are.
abstract final class DecisionsPage {
  /// When the page draws the card state: the chat state's 14:31.
  static final drawnAt = ChatState.drawnAt;

  /// Brief, kestrel's chat whose agent asks which next steps start.
  static final brief = Chat(
    id: const ChatId(9),
    name: 'Brief',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: '~/code/kestrel',
    latest: 'PROTOTYPES.md is in, with three next steps.',
    latestAt: DateTime(2026, 11, 6, 10, 24),
    seed: 'a7q3',
  );

  /// Design pages, at rest, its latest message P8's.
  static final designPages = ChatState.designPages.copyWith(
    state: AgentState.idle,
    latest: "Two places for the live app's window, captured on both screens.",
    latestAt: DateTime(2026, 11, 6, 14, 31),
  );

  /// Every chat of the card state, by its latest activity, at rest.
  static final chats = [
    for (final chat in ChatState.atRest)
      chat.id == designPages.id ? designPages : chat,
    brief,
  ];

  /// Shell P8, its agent waiting: where the live app's window goes.
  static final p8 = Decision(
    id: const DecisionId(8),
    project: Projects.kestrel.id,
    topic: 'shell',
    code: 'p8',
    chat: designPages.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 31),
  );

  /// P8 on [topic], as its agent opened it.
  static Decision p8On(String topic) => Decision(
    id: p8.id,
    project: p8.project,
    topic: topic,
    code: p8.code,
    chat: p8.chat,
    state: p8.state,
    kind: p8.kind,
    latestVersion: p8.latestVersion,
    openedAt: p8.openedAt,
  );

  /// P8's question and context.
  static const p8Question = "Where does the live app's window go?";
  static const p8Context =
      "It's a frameless WebView2 with its own title bar and size presets. "
      'Your primary screen is 2560 × 1080, so a 1280 × 800 window fits '
      'beside the app.';

  /// P8's sixteen captures: both options, on the phone and the desktop
  /// preset, at both of your screens' widths, light and dark.
  static final p8Captures = [
    for (final option in ['a', 'b'])
      for (final state in ['desktop', 'phone'])
        for (final width in [1920, 2560])
          for (final theme in ['dark', 'light'])
            '$option.$state.$width.$theme.png',
  ];

  /// P8 as its agent opened it, v1.
  static final p8View = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: p8Question),
      DecisionBlock(id: 'ctx', text: p8Context),
      DecisionBlock(
        id: 'A',
        title: 'Docked, with Pop out',
        text:
            'In the side panel, scaled to fit. Pop out gives it its own '
            'window at 100%.',
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: 'Always its own window',
        text: 'Real size every time, snapped beside the app.',
      ),
    ],
    captures: p8Captures,
  );

  /// P8's v2, A rewritten after your note: Expand in place of Pop out.
  static final p8Patched = DecisionView(
    version: 2,
    blocks: [
      ...p8View.blocks.take(2),
      const DecisionBlock(
        id: 'A',
        title: 'Docked, with Expand',
        text:
            'In the side panel, scaled to fit. Expand gives it the whole '
            'window, at real size when it fits.',
        recommended: true,
      ),
      p8View.blocks.last,
    ],
    captures: p8Captures,
    thread: [
      DecisionEntry(
        id: 'n1',
        kind: DecisionEntryKind.note,
        at: DateTime(2026, 11, 6, 14, 36),
        pin: 'A',
        version: 1,
        text: 'Pop-out or the expand button that we have already added',
      ),
      DecisionEntry(
        kind: DecisionEntryKind.patch,
        at: DateTime(2026, 11, 6, 14, 38),
        version: 2,
        block: 'A',
      ),
    ],
  );

  /// Your note on P8's A, as you wrote it at 14:36 on v1.
  static DecisionEntry get p8Note => p8Patched.thread[0];

  /// P8 with [rewritten] in place of its own blocks, each by a patch of its
  /// own, from v2 at 14:38 on, a minute apart.
  static DecisionView p8Rewritten(List<DecisionBlock> rewritten) =>
      DecisionView(
        version: 1 + rewritten.length,
        blocks: [
          for (final block in p8View.blocks)
            rewritten.firstWhere(
              (each) => each.id == block.id,
              orElse: () => block,
            ),
        ],
        captures: p8Captures,
        thread: [
          for (final (index, block) in rewritten.indexed)
            DecisionEntry(
              kind: DecisionEntryKind.patch,
              at: DateTime(2026, 11, 6, 14, 38 + index),
              block: block.id,
              version: 2 + index,
            ),
        ],
      );

  /// P8 at v3, its question rewritten at 14:38 as v2, and its context at
  /// 14:39 as v3, its options as they were.
  static final p8Reasked = p8Rewritten(const [
    DecisionBlock(id: 'q', text: p8Reworded),
    DecisionBlock(id: 'ctx', text: p8NewContext),
  ]);
  static const p8Reworded = 'Where does the live app stand while you try it?';
  static const p8NewContext = 'The panel is as wide as you left it.';

  /// P8's patch of A at 14:38, which made v2.
  static DecisionEntry get p8Patch => p8Patched.thread[1];

  /// The coordinator's reply to your note, at 14:38, as the page's thread
  /// state draws it.
  static final p8Reply = DecisionEntry(
    id: 'n2',
    kind: DecisionEntryKind.reply,
    at: DateTime(2026, 11, 6, 14, 38),
    text:
        'Expand covers it, so A drops Pop out. Docked, the live app scales to '
        'fit the panel; Expand gives it the whole window, at real size when '
        'it fits, and your 2560 × 1080 screen fits the 1280 × 800 preset. '
        'Collapse docks it again.',
  );

  /// P8's v2 with its thread as the page's thread state draws it: your
  /// note on A, the patch it brought, and the coordinator's reply.
  static final p8Thread = p8Patched.copyWith(
    thread: [...p8Patched.thread, p8Reply],
  );

  /// Your answer of A at 14:44, with no words.
  static final p8Answer = DecisionEntry(
    id: 'n3',
    kind: DecisionEntryKind.answer,
    at: DateTime(2026, 11, 6, 14, 44),
    version: 2,
    options: const ['A'],
  );

  /// P8 settled on A at 14:44, on your answer: only A's captures stay.
  static final p8Settled = DecisionView(
    version: 2,
    blocks: p8Patched.blocks,
    captures: [
      for (final name in p8Captures)
        if (name.startsWith('a.')) name,
    ],
    thread: [
      ...p8Thread.thread,
      p8Answer,
      DecisionEntry(
        kind: DecisionEntryKind.settle,
        at: DateTime(2026, 11, 6, 14, 44),
        options: const ['A'],
      ),
    ],
  );

  /// P8's card in Design pages, at its open time.
  static final p8Card = DecisionCard(
    id: 'decision:8',
    at: DateTime(2026, 11, 6, 14, 31),
    decision: p8.id,
  );

  /// The lines Design pages' thread gets for your note, P8's patch and your
  /// answer.
  static final p8NoteLine = DecisionLine(
    id: 'decision:8:n1',
    at: p8Note.at,
    decision: p8.id,
    entry: p8Note,
  );
  static final p8PatchLine = DecisionLine(
    id: 'decision:8:v2',
    at: p8Patch.at,
    decision: p8.id,
    entry: p8Patch,
  );
  static final p8AnswerLine = DecisionLine(
    id: 'decision:8:n3',
    at: p8Answer.at,
    decision: p8.id,
    entry: p8Answer,
  );

  /// The coordinator's word to the prototyper in Design pages, before P8.
  static final toPrototyper = TeamCall(
    id: 'to-prototyper',
    at: DateTime(2026, 11, 6, 14, 22),
    kind: TeamCallKind.sent,
    text: 'Both options, both presets, both screens, light and dark.',
    toName: 'prototyper',
  );

  /// Design pages' thread as the page's card state draws it: the
  /// coordinator's word to the prototyper, its message, and P8's card.
  static final designPagesCardThread = <ThreadItem>[
    toPrototyper,
    AgentMessage(
      id: 'two-places',
      at: DateTime(2026, 11, 6, 14, 31),
      text:
          "Two places for the live app's window, captured with both presets "
          'on both of your screens, light and dark. I recommend A.',
    ),
    p8Card,
  ];

  /// Design pages' thread as the page's thread state draws it: the card
  /// state's, and the lines for your note and the patch.
  static final designPagesThread = <ThreadItem>[
    ...designPagesCardThread,
    p8NoteLine,
    p8PatchLine,
  ];

  /// Design pages' thread with P8's card between two runs: the
  /// coordinator's word to the prototyper above it, with no message after
  /// it, and the lines for your note and the patch below it.
  static final designPagesRunsThread = <ThreadItem>[
    toPrototyper,
    p8Card,
    p8NoteLine,
    p8PatchLine,
  ];

  /// The coordinator's words on its reply to your note in P8's thread, which
  /// end its turn (the owner, 2026-11-10: "I replied in calls/c1's thread").
  static const repliedWords =
      "I replied in P8's thread: Expand covers it, so A drops Pop out.";

  /// The prototyper's mail after P8's card, which starts a turn you didn't
  /// start, and the coordinator's words in it, which end that turn.
  static final presetsTurn = <ThreadItem>[
    FromAgent(
      id: 'presets-mail',
      at: DateTime(2026, 11, 6, 14, 33),
      text: 'done: both presets captured, light and dark.',
      terminal: 't9',
      name: 'prototyper',
    ),
    AgentMessage(
      id: 'presets-in',
      at: DateTime(2026, 11, 6, 14, 34),
      text: "Both presets are in P8's captures, light and dark.",
    ),
  ];

  /// The coordinator's reply to your note in P8's thread, then its words
  /// on it.
  static final repliedTurn = <ThreadItem>[
    ToolCall(
      id: 'reply-n1',
      at: DateTime(2026, 11, 6, 14, 37),
      name: 'Bash',
      summary: 'ruddr note reply shell/p8 n1',
    ),
    AgentMessage(
      id: 'replied',
      at: DateTime(2026, 11, 6, 14, 37),
      text: repliedWords,
    ),
  ];

  /// Design pages' thread after the card state's, as a turn you didn't
  /// start leaves it: the prototyper's mail and the coordinator's words on
  /// it; your note on A, which the server types in once those words end the
  /// turn; and the coordinator's reply in P8's thread, then its words on it.
  static final designPagesNoteTurnThread = <ThreadItem>[
    ...designPagesCardThread,
    ...presetsTurn,
    p8NoteLine,
    ...repliedTurn,
  ];

  /// Design pages' thread once P8 settled: your answer's line, then the
  /// coordinator's word on it.
  static final designPagesSettledThread = <ThreadItem>[
    ...designPagesThread,
    p8AnswerLine,
    AgentMessage(
      id: 'settled-p8',
      at: DateTime(2026, 11, 6, 14, 44),
      text:
          "Settled P8 on A. B's captures are gone, and the implementer "
          'builds A next.',
    ),
  ];

  /// Observações's screen check's card in its chat, at 14:06.
  static final screenCheckCard = DecisionCard(
    id: 'decision:31',
    at: DateTime(2026, 11, 6, 14, 6),
    decision: screenCheck.id,
  );

  /// Brief's thread as the page's several state draws it: the coordinator's
  /// message, and P3's card, at 10:24.
  static final briefThread = <ThreadItem>[
    AgentMessage(
      id: 'prototypes-in',
      at: DateTime(2026, 11, 6, 10, 24),
      text:
          'PROTOTYPES.md is in: what prototypes cost today, the three kinds '
          'side by side, and a pick for each project. Its next steps can '
          'start in any mix.',
    ),
    DecisionCard(
      id: 'decision:3',
      at: DateTime(2026, 11, 6, 10, 24),
      decision: p3.id,
    ),
  ];

  /// Prototypes P3, in Brief: several choices, waiting since 10:24, with a
  /// reference to PROTOTYPES.md's lines.
  static final p3 = Decision(
    id: const DecisionId(3),
    project: Projects.kestrel.id,
    topic: 'prototypes',
    code: 'p3',
    chat: brief.id,
    state: DecisionState.waiting,
    kind: DecisionKind.several,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 10, 24),
  );

  static const p3Question = 'Which next steps start now?';

  static final p3View = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: p3Question),
      DecisionBlock(
        id: 'ctx',
        text:
            'Each stands on its own, so any mix can start. The spike only '
            'matters while C is the pick:\n'
            '\n'
            '[[PROTOTYPES.md:113-116]]',
      ),
      DecisionBlock(
        id: '1',
        title: 'Captures and the live view in the app',
        recommended: true,
      ),
      DecisionBlock(
        id: '2',
        title: 'The B harness in Larch',
        recommended: true,
      ),
      DecisionBlock(
        id: '3',
        title: 'A spike before C',
        text:
            "Redraw three of kestrel's rows, 7 frames, in rfw, and "
            'measure them the same way.',
        recommended: true,
      ),
    ],
    code: [p3Lines],
  );

  /// PROTOTYPES.md's lines 113 to 116, as P3 references them.
  static const p3Lines = DecisionCode(
    block: 'ctx',
    reference: 'PROTOTYPES.md:113-116',
    firstLine: 113,
    lines: [
      '- **C on a B harness, with B for decisions about interactions.** It',
      '  keeps screens built from one component library, as data,',
      '  without a second copy, and the bindings pay for themselves',
      '  once there are enough screens.',
    ],
  );

  /// Search's decision in Larch, waiting since 14:29: made up, as the
  /// page's is.
  static final search = Decision(
    id: const DecisionId(20),
    project: Projects.larch.id,
    topic: 'search',
    code: 'p3',
    chat: ChatState.search.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 29),
  );

  static final searchView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: 'Search: empty state'),
      DecisionBlock(id: 'A', title: 'A blank page'),
      DecisionBlock(id: 'B', title: 'Recent searches first', recommended: true),
    ],
  );

  /// Observações's question, which its agent goes on without, with A,
  /// since 14:19.
  static final observacoesQuestion = Decision(
    id: const DecisionId(30),
    project: Projects.fieldNotebook.id,
    topic: 'observacoes',
    code: 'p1',
    chat: ChatState.observacoes.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'A',
    openedAt: DateTime(2026, 11, 6, 14, 19),
  );

  static final observacoesQuestionView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: 'Observações: which way?'),
      DecisionBlock(id: 'A', title: 'The first way', recommended: true),
      DecisionBlock(id: 'B', title: 'The second way'),
    ],
  );

  /// Observações's screen, a check for you, since 14:06.
  static final screenCheck = Decision(
    id: const DecisionId(31),
    project: Projects.fieldNotebook.id,
    topic: 'observacoes',
    code: 'c1',
    chat: ChatState.observacoes.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.check,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 6),
  );

  static final screenCheckView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: 'Observações screen'),
      DecisionBlock(id: 'ctx', text: 'Ready to check in the live app.'),
    ],
  );

  /// Observações's release, a check that asks you for a go, since 14:08: its
  /// one answer is Approve (S86).
  static final releaseCheck = Decision(
    id: const DecisionId(32),
    project: Projects.fieldNotebook.id,
    topic: 'observacoes',
    code: 'c2',
    chat: ChatState.observacoes.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.check,
    checkAnswer: CheckAnswer.approve,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 8),
    question: 'Release Observações screen',
  );

  static final releaseCheckView = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: 'Release Observações screen'),
      DecisionBlock(
        id: 'ctx',
        text: 'It goes to the live app once you approve.',
      ),
    ],
  );

  /// Your approval of the release check, at 14:41.
  static final releaseApproval = DecisionEntry(
    id: 'n1',
    kind: DecisionEntryKind.answer,
    at: DateTime(2026, 11, 6, 14, 41),
    version: 1,
  );

  /// The release check once you approved it, waiting on Observações.
  static final releaseApproved = releaseCheck.copyWith(
    waitsOn: () => WaitsOn.agent,
    answered: () => const [],
  );

  /// The release check's view once you approved it at 14:41.
  static final releaseApprovedView = releaseCheckView.copyWith(
    thread: [releaseApproval],
  );

  /// The release check's view once you approved it at 14:41, and its agent
  /// settled it at 14:44.
  static final releaseCheckSettledView = DecisionView(
    version: 1,
    blocks: releaseCheckView.blocks,
    thread: [
      releaseApproval,
      DecisionEntry(
        kind: DecisionEntryKind.settle,
        at: DateTime(2026, 11, 6, 14, 44),
        options: const [],
      ),
    ],
  );

  /// The release check's card in Observações, at 14:08.
  static final releaseCheckCard = DecisionCard(
    id: 'decision:32',
    at: DateTime(2026, 11, 6, 14, 8),
    decision: releaseCheck.id,
  );

  /// Shell P10, in Design pages, waiting: a table, a diagram and a code
  /// reference.
  static final p10 = Decision(
    id: const DecisionId(10),
    project: Projects.kestrel.id,
    topic: 'shell',
    code: 'p10',
    chat: designPages.id,
    state: DecisionState.waiting,
    kind: DecisionKind.one,
    latestVersion: 1,
    openedAt: DateTime(2026, 11, 6, 14, 31),
  );

  static const p10Question = 'Which machine figures does the bar show?';

  static final p10View = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: p10Question),
      DecisionBlock(
        id: 'ctx',
        text:
            'WSL reports 717 GB free and 17% of its RAM in use. Its disk is '
            'a file on C:, which has 113 GB free, and Windows is at 67%.\n'
            '\n'
            '| | Windows | WSL |\n'
            '|---|---|---|\n'
            '| RAM in use | 53 of 80 GB · 67% | 13 of 58.9 GB · 17% |\n'
            '| Disk free | C: 113 GB | 717 GB, inside C: |\n'
            '\n'
            '```mermaid\n'
            'flowchart LR\n'
            '  wsl["WSL\'s disk<br>717 GB free"] -- a file on --> c["C:<br>113 GB free"]\n'
            '```\n'
            '\n'
            r'[[%UserProfile%\.wslconfig:1-2]]',
      ),
      DecisionBlock(
        id: 'A',
        title: "Windows' CPU and RAM, C:'s free space",
        text:
            "The real limits. WSL's own figures sit in the panel, and the "
            'disk line watches C: only.',
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: "WSL's own figures",
        text: "What the agents' VM sees, which hides most of the pressure.",
      ),
      DecisionBlock(
        id: 'C',
        title: 'Every drive',
        text: 'G: already has under 20 GB free, so it would call you today.',
      ),
    ],
    code: const [
      DecisionCode(
        block: 'ctx',
        reference: r'%UserProfile%\.wslconfig:1-2',
        firstLine: 1,
        lines: ['[wsl2]', 'memory=60GB'],
      ),
    ],
  );

  /// Shell P17, in Design pages: its agent goes on with A.
  static final p17 = Decision(
    id: const DecisionId(17),
    project: Projects.kestrel.id,
    topic: 'shell',
    code: 'p17',
    chat: designPages.id,
    state: DecisionState.notBlocking,
    kind: DecisionKind.one,
    latestVersion: 1,
    goesOnWith: 'A',
    openedAt: DateTime(2026, 11, 6, 14, 31),
  );

  static const p17Question = "What does the inbox's badge count?";

  static final p17View = DecisionView(
    version: 1,
    blocks: const [
      DecisionBlock(id: 'q', text: p17Question),
      DecisionBlock(
        id: 'ctx',
        text:
            'Of your 25 unread notifications, one is new and needs your '
            'move: a mention on basalt#4514. The 5 review requests are on '
            'relic PRs that have merged, and 12 open basalt PRs wait on '
            'your review with nothing unread.\n'
            '\n'
            '| Unread now | Count | On open items |\n'
            '|---|---|---|\n'
            '| Subscriptions and CI runs | 16 | – |\n'
            '| Review requests | 5 | 0 |\n'
            '| Mention | 1 | 1 |\n'
            '| Manual, author, state change | 3 | – |',
      ),
      DecisionBlock(
        id: 'A',
        title: "What's new and needs your move",
        text:
            'Unread review requests, mentions and assignments on open items: '
            "1 now. The older queue waits in the GitHub page's lanes.",
        recommended: true,
      ),
      DecisionBlock(
        id: 'B',
        title: 'Every unread notification',
        text: '25 now, mostly CI and subscriptions.',
      ),
      DecisionBlock(
        id: 'C',
        title: 'Your whole review queue',
        text: '13 now: the 12 open review requests and the mention.',
      ),
    ],
  );

  /// Larch's Search P2, settled on B on Nov 5 and built by 3 commits: made
  /// up, as the page's is.
  static final rows = Decision(
    id: const DecisionId(21),
    project: Projects.larch.id,
    topic: 'search',
    code: 'p2',
    chat: ChatState.search.id,
    state: DecisionState.built,
    kind: DecisionKind.one,
    latestVersion: 3,
    openedAt: DateTime(2026, 11, 4, 11, 2),
  );

  /// B's four captures, kept at the settle.
  static final rowsCaptures = [
    for (final width in [360, 420])
      for (final theme in ['dark', 'light']) 'b.results.$width.$theme.png',
  ];

  static final rowsView = DecisionView(
    version: 3,
    blocks: const [
      DecisionBlock(id: 'q', text: 'Search: result rows. How dense are they?'),
      DecisionBlock(
        id: 'A',
        title: 'Comfortable rows',
        text: 'Two lines a result.',
      ),
      DecisionBlock(
        id: 'B',
        title: 'Compact rows',
        text: 'One line a result, its context muted.',
      ),
    ],
    captures: rowsCaptures,
    thread: [
      DecisionEntry(
        kind: DecisionEntryKind.settle,
        at: DateTime(2026, 11, 5, 16, 12),
        options: const ['B'],
      ),
      DecisionEntry(
        kind: DecisionEntryKind.link,
        at: DateTime(2026, 11, 5, 18, 40),
        commits: [rowsCommits[0].sha],
      ),
      DecisionEntry(
        kind: DecisionEntryKind.link,
        at: DateTime(2026, 11, 6, 9, 15),
        commits: [rowsCommits[1].sha, rowsCommits[2].sha],
      ),
    ],
    commits: rowsCommits,
  );

  /// The commits that built P2, the newest last, as the server gives them.
  static final rowsCommits = [
    DecisionCommit(
      '9c41e2a5d0b6f3e1a7c2d9b4e8f1a3c5d7e9b2f4',
      subject: 'Compact result rows',
      at: DateTime(2026, 11, 5, 18, 31),
    ),
    DecisionCommit(
      '51f0b7d2c9e4a6f8b1d3c5e7a9f2b4d6c8e1a3f5',
      subject: 'One line of context per result',
      at: DateTime(2026, 11, 6, 8, 52),
    ),
    DecisionCommit(
      'e2a7c13f8b4d6a9c1e3f5b7d9a2c4e6f8b1d3a5c',
      subject: 'Tests for compact result rows',
      at: DateTime(2026, 11, 6, 9, 10),
    ),
  ];

  /// The card state's decisions, in the order they were opened, and their
  /// views.
  static final decisions = [p3, observacoesQuestion, screenCheck, search, p8];

  static final views = {
    p3.id: p3View,
    search.id: searchView,
    observacoesQuestion.id: observacoesQuestionView,
    screenCheck.id: screenCheckView,
    releaseCheck.id: releaseCheckView,
    p8.id: p8View,
    p10.id: p10View,
    p17.id: p17View,
    rows.id: rowsView,
  };

  /// The captures of [view] of decision [id], painted as their names say.
  static Map<(DecisionId, String), Uint8List> capturesOf(
    DecisionId id,
    DecisionView view,
  ) => {for (final name in view.captures) (id, name): captureOf(name)};

  /// P8's v1, as the server keeps it once its agent patched A in v2.
  static final p8Versions = {(p8.id, 1): p8View};

  /// A backend with the card state's chats and [decisions], the card
  /// state's unless given, and each one's view, as [views] has it or else
  /// as the card state does, with the older [versions] given, every capture
  /// painted, and the chats' [threads], telling the time of what it takes by
  /// [clock] when given.
  static FakeBackend backend({
    List<Decision>? decisions,
    Map<DecisionId, DecisionView> views = const {},
    Map<(DecisionId, int), DecisionView> versions = const {},
    Map<ChatId, List<ThreadItem>> threads = const {},
    Clock? clock,
  }) => FakeBackend(
    chats: chats,
    projects: Projects.all,
    threads: threads,
    decisions: decisions ?? DecisionsPage.decisions,
    decisionViews: {...DecisionsPage.views, ...views},
    decisionVersions: versions,
    captures: {...capturesOf(p8.id, p8View), ...capturesOf(rows.id, rowsView)},
    clock: clock,
  );

  /// [count] decisions of Design pages', as many as a coordinator's panel
  /// lists after weeks of work (A280): each with a question of its own,
  /// one in two waiting on you and the others settled, a minute apart.
  static List<Decision> many(int count) => [
    for (var at = 0; at < count; at++)
      Decision(
        id: DecisionId(1000 + at),
        project: Projects.kestrel.id,
        topic: 'shell',
        code: 'q${at + 1}',
        chat: designPages.id,
        state: at.isEven ? DecisionState.waiting : DecisionState.settled,
        kind: DecisionKind.one,
        latestVersion: 1,
        question: 'Where does part ${at + 1} of the window go?',
        openedAt: DateTime(2026, 11, 6, 14).subtract(Duration(minutes: at)),
        settledAt: at.isEven
            ? null
            : DateTime(2026, 11, 6, 15).subtract(Duration(minutes: at)),
      ),
  ];

  /// The card state's decisions with [decision] in its own's place, or
  /// after them.
  static List<Decision> decisionsWith(Decision decision) => [
    for (final each in decisions) each.id == decision.id ? decision : each,
    if (!decisions.any((each) => each.id == decision.id)) decision,
  ];
}

/// A capture as its name says it: its option's layout, at its state, width
/// and theme, painted as the page's sketches are, in shapes only, once in
/// the test file ([paintedOnce]).
Uint8List captureOf(String name) => paintedOnce(('captureOf', name), () {
  final capture = Capture.of(name)!;
  return capture.state == 'results' ? _results(capture) : _screen(capture);
});

/// The page's capture colours (`--cl-*`, `--cd-*`), by theme.
({Color wall, Color ground, Color surface, Color line, Color ink, Color accent})
_colours(String theme) => theme == 'dark'
    ? (
        wall: const Color(0xFF2B2D34),
        ground: const Color(0xFF0C0D0F),
        surface: const Color(0xFF18191D),
        line: const Color(0xFF25262C),
        ink: const Color(0xFF3B3D46),
        accent: const Color(0xFFF7A400),
      )
    : (
        wall: const Color(0xFFCDD0D8),
        ground: const Color(0xFFFFFFFF),
        surface: const Color(0xFFF1F1F4),
        line: const Color(0xFFE2E3E8),
        ink: const Color(0xFFC3C5CD),
        accent: const Color(0xFFF7A400),
      );

/// One of your screens, a fifth of its size: the app on its left, and the
/// live app docked in its panel (A) or in a window of its own beside it
/// (B), the phone's preset or the desktop's.
Uint8List _screen(Capture capture) {
  final width = capture.width ~/ 5;
  const height = 216;
  final colours = _colours(capture.theme);
  final pixels = Pixels(width, height)
    ..fill(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      colours.wall,
    );
  final app = Rect.fromLTWH(width * .04, 8, width * .5, height - 22.0);
  pixels
    ..fill(app, colours.ground, radius: 3)
    ..fill(
      Rect.fromLTWH(app.left, app.top, app.width * .2, app.height),
      colours.surface,
    );
  for (var line = 0; line < 9; line++) {
    pixels.fill(
      Rect.fromLTWH(
        app.left + 6,
        app.top + 10 + line * 8.0,
        app.width * .12,
        2,
      ),
      colours.ink,
    );
  }
  for (var bubble = 0; bubble < 5; bubble++) {
    final right = bubble.isOdd;
    pixels.fill(
      Rect.fromLTWH(
        app.left + app.width * (right ? .42 : .25),
        app.top + 12 + bubble * 26.0,
        app.width * .18,
        12,
      ),
      colours.surface,
      radius: 3,
    );
  }
  final preset = capture.state == 'phone'
      ? (width: app.width * .2, height: app.height * .7)
      : (width: app.width * .36, height: app.height * .5);
  final live = capture.option == 'a'
      ? Rect.fromLTWH(
          app.right - app.width * .3,
          app.top + 10,
          preset.width.clamp(0, app.width * .28),
          preset.height,
        )
      : Rect.fromLTWH(
          app.right + width * .03,
          app.top,
          preset.width * 1.4,
          preset.height * 1.3,
        );
  pixels
    ..fill(live, colours.surface, radius: 2)
    ..fill(Rect.fromLTWH(live.left + 4, live.top + 4, 3, 3), colours.accent);
  for (var line = 0; line < 6; line++) {
    pixels.fill(
      Rect.fromLTWH(
        live.left + 6,
        live.top + 14 + line * 10.0,
        live.width * .6,
        2,
      ),
      colours.ink,
    );
  }
  for (var dot = 0; dot < 5; dot++) {
    pixels.fill(
      Rect.fromLTWH(width / 2 - 14 + dot * 6.0, height - 9.0, 3, 3),
      dot == 2 ? colours.accent : colours.ink,
    );
  }
  return pixels.png;
}

/// Search's results at a width, a fifth of its size: a title, the field
/// and a column of compact rows.
Uint8List _results(Capture capture) {
  final width = capture.width ~/ 2;
  const height = 236;
  final colours = _colours(capture.theme);
  final pixels = Pixels(width, height)
    ..fill(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      colours.ground,
    )
    ..fill(Rect.fromLTWH(8, 7, 16, 4), colours.ink, radius: 2)
    ..fill(Rect.fromLTWH(width - 30.0, 7, 22, 4), colours.line, radius: 2)
    ..fill(Rect.fromLTWH(8, 22, 52, 8), colours.ink, radius: 3)
    ..fill(Rect.fromLTWH(8, 38, width - 16.0, 18), colours.surface, radius: 9);
  for (var row = 0; row < 8; row++) {
    final top = 66.0 + row * 20;
    pixels
      ..fill(
        Rect.fromLTWH(8, top, width * (.4 + (row % 3) * .08), 4),
        colours.ink,
        radius: 2,
      )
      ..fill(Rect.fromLTWH(width - 34.0, top, 26, 4), colours.line, radius: 2)
      ..fill(Rect.fromLTWH(8, top + 12, width - 16.0, 1), colours.line);
  }
  return pixels.png;
}
