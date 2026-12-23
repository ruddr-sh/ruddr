import 'package:ruddr_flutter/src/demo/demo_world.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

/// The shell page's projects (`design/shell/index.html#d-project`), in the
/// order they were made, as the list at the rail's foot draws them, each in
/// its palette.
abstract final class Projects {
  static const larch = Project(
    id: ProjectId(1),
    name: 'Larch',
    folder: '~/code/Larch',
    palette: ProjectPalette.warm,
  );

  static const fieldNotebook = Project(
    id: ProjectId(2),
    name: 'field_notebook',
    folder: '~/code/field_notebook',
    palette: ProjectPalette.green,
  );

  static const kestrel = Project(
    id: ProjectId(3),
    name: 'kestrel',
    folder: '~/code/kestrel',
    palette: ProjectPalette.teal,
  );

  static const basalt = Project(
    id: ProjectId(4),
    name: 'Basalt upkeep',
    folder: '~/code/basalt',
    palette: ProjectPalette.blue,
  );

  static const pebbleSync = Project(
    id: ProjectId(5),
    name: 'pebble_sync',
    folder: '~/code/pebble_sync',
    palette: ProjectPalette.purple,
  );

  /// Every project, in the order they were made.
  static const all = [larch, fieldNotebook, kestrel, basalt, pebbleSync];

  /// kestrel, its folder in no git repository (S212).
  static const kestrelInNoRepository = Project(
    id: ProjectId(3),
    name: 'kestrel',
    folder: '~/code/kestrel',
    palette: ProjectPalette.teal,
    repository: false,
  );

  /// [all], kestrel's folder in no git repository (S212).
  static const allKestrelInNoRepository = [
    larch,
    fieldNotebook,
    kestrelInNoRepository,
    basalt,
    pebbleSync,
  ];
}

/// Made-up projects and their chats, at rest, for the tests of the open
/// paths, which name none of the owner's projects nor their folders
/// (AGENTS.md, *The open paths name neither*): the demo's projects, so that
/// one set serves both (A382's map, *What I'd build*, 3).
abstract final class MadeUp {
  static const atlas = DemoWorld.atlas;

  static const harbor = DemoWorld.harbor;

  /// harbor, its repository on GitHub `harbor-dev/harbor` (A381): the
  /// demo's harbor, in its colours.
  static final harborOnGitHub = Project(
    id: harbor.id,
    name: harbor.name,
    folder: harbor.folder,
    palette: harbor.palette,
    gitHub: 'harbor-dev/harbor',
  );

  static const tide = DemoWorld.tide;

  /// atlas's chat, its agent asking you since 14:25 to allow a push.
  static final mapTiles = Chat(
    id: const ChatId(71),
    name: 'Map tiles',
    project: atlas.name,
    projectId: atlas.id,
    palette: atlas.palette,
    folder: atlas.folder,
    approvals: [
      Approval(
        id: 'push',
        summary: 'git push origin tiles',
        requestedAt: DateTime(2026, 11, 6, 14, 25),
        tool: 'Bash',
      ),
    ],
    latest: 'The push needs your OK.',
    latestAt: DateTime(2026, 11, 6, 14, 30),
    seed: 'ab12',
  );

  /// harbor's chat, with nothing new on it.
  static final docsPass = Chat(
    id: const ChatId(72),
    name: 'Docs pass',
    project: harbor.name,
    projectId: harbor.id,
    palette: harbor.palette,
    folder: harbor.folder,
    latest: 'The guide reads through.',
    latestAt: DateTime(2026, 11, 6, 14, 20),
    seed: 'ab34',
  );

  /// tide's chat, with nothing new on it.
  static final ship = Chat(
    id: const ChatId(73),
    name: 'Ship 2.1',
    project: tide.name,
    projectId: tide.id,
    palette: tide.palette,
    folder: tide.folder,
    latest: 'The notes for 2.1 are drafted.',
    latestAt: DateTime(2026, 11, 6, 14, 10),
    seed: 'ab56',
  );

  /// Every chat, by its latest activity.
  static final chats = [mapTiles, docsPass, ship];
}

/// The shell page's chat state (`design/shell/index.html#d-chat`) in its own
/// words, as far as this round backs it.
abstract final class ChatState {
  /// When the page's rows were drawn: 14:31 on 6 November 2026.
  static final drawnAt = DateTime(2026, 11, 6, 14, 31);

  /// When Claude starts deleting Search's history, 12 days after the
  /// drawing, which its thread ends with (SPEC §9.1): no state of the page
  /// draws it.
  static final searchExpiresAt = DateTime(2026, 11, 18, 9, 40);

  static final retryFix = Chat(
    id: const ChatId(1),
    name: 'Retry fix',
    project: Projects.pebbleSync.name,
    projectId: Projects.pebbleSync.id,
    palette: Projects.pebbleSync.palette,
    folder: '~/code/pebble_sync',
    approvals: [
      // Six minutes before the page's rows were drawn, as Needs you says.
      Approval(
        id: 'push',
        summary: 'git push origin fix/sync-retry',
        requestedAt: DateTime(2026, 11, 6, 14, 25),
        tool: 'Bash',
      ),
    ],
    latest: 'The push needs your OK, since it goes to a PR branch.',
    latestAt: DateTime(2026, 11, 6, 14, 30),
    seed: 'aa53',
  );

  static final search = Chat(
    id: const ChatId(2),
    name: 'Search',
    project: Projects.larch.name,
    projectId: Projects.larch.id,
    palette: Projects.larch.palette,
    folder: '~/code/Larch',
    latest: 'Two layouts are ready, captured at both widths in light and dark.',
    latestAt: DateTime(2026, 11, 6, 14, 29),
    seed: 'aae2',
  );

  /// Working on a command that runs on, so it moves rather than shows quiet,
  /// as the page draws it 11 minutes after its latest message.
  static final designPages = Chat(
    id: const ChatId(3),
    name: 'Design pages',
    project: Projects.kestrel.name,
    projectId: Projects.kestrel.id,
    palette: Projects.kestrel.palette,
    folder: '~/code/kestrel',
    state: AgentState.working,
    running: true,
    latest: 'Drawing the Projects view.',
    latestAt: DateTime(2026, 11, 6, 14, 20),
    seed: 'a24a',
  );

  static final observacoes = Chat(
    id: const ChatId(4),
    name: 'Observações',
    project: Projects.fieldNotebook.name,
    projectId: Projects.fieldNotebook.id,
    palette: Projects.fieldNotebook.palette,
    folder: '~/code/field_notebook',
    latest: 'Waiting for your answer.',
    latestAt: DateTime(2026, 11, 6, 14, 7),
    seed: 'a2bu',
  );

  static final contagens = Chat(
    id: const ChatId(5),
    name: 'Contagens',
    project: Projects.fieldNotebook.name,
    projectId: Projects.fieldNotebook.id,
    palette: Projects.fieldNotebook.palette,
    folder: '~/code/field_notebook',
    latest: 'Ready for you to look at.',
    latestAt: DateTime(2026, 11, 6, 14, 5),
    seed: 'a2v6',
  );

  static final triage = Chat(
    id: const ChatId(6),
    name: 'Triage',
    project: Projects.basalt.name,
    projectId: Projects.basalt.id,
    palette: Projects.basalt.palette,
    folder: '~/code/basalt',
    latest: 'Batch 3 of 4: 12 issues carded.',
    latestAt: DateTime(2026, 11, 6, 13, 52),
    seed: 'acag',
  );

  static final cadernos = Chat(
    id: const ChatId(7),
    name: 'Cadernos',
    project: Projects.fieldNotebook.name,
    projectId: Projects.fieldNotebook.id,
    palette: Projects.fieldNotebook.palette,
    folder: '~/code/field_notebook',
    latest: 'Its change is in.',
    latestAt: DateTime(2026, 11, 6, 12, 10),
    seed: 'a2ta',
  );

  static final home = Chat(
    id: const ChatId(8),
    name: 'Home',
    project: Projects.larch.name,
    projectId: Projects.larch.id,
    palette: Projects.larch.palette,
    folder: '~/code/Larch',
    latest: 'Three header spacings captured.',
    latestAt: DateTime(2026, 11, 5, 18, 40),
    seed: 'aamw',
  );

  /// Every chat, by its latest activity.
  static final chats = [
    retryFix,
    search,
    designPages,
    observacoes,
    contagens,
    triage,
    cadernos,
    home,
  ];

  /// The roles the new state's role menu draws (`#d-new`): the coordinator's,
  /// then Reviewer, Implementer, Prototyper and Tester, which the server
  /// lists by name.
  static const roles = [
    Role(name: Role.coordinator, agent: AgentKind.claude),
    Role(name: 'implementer', agent: AgentKind.claude),
    Role(name: 'prototyper', agent: AgentKind.claude),
    Role(name: 'reviewer', agent: AgentKind.codex),
    Role(name: 'tester', agent: AgentKind.claude),
  ];

  /// Every chat with Design pages' agent done. A working agent's avatar moves
  /// for as long as it works, so a test that waits for the window to come to
  /// rest can have none.
  static final atRest = [
    for (final chat in chats)
      chat == designPages ? chat.copyWith(state: AgentState.idle) : chat,
  ];

  /// Search's thread as the page draws it, as far as this round backs it:
  /// the coordinator's members start and hear from it through the agents'
  /// CLI (SPEC §20), whose calls stand where step 2 draws their lines. Each
  /// says what Claude's adapter sends of a Bash call: its description.
  static final searchThread = <ThreadItem>[
    YourMessage(
      id: 'search-1',
      at: DateTime(2026, 11, 6, 14, 10),
      text: 'Next: the empty state for Search. This is how it looks today.',
    ),
    ToolCall(
      id: 'search-2',
      at: DateTime(2026, 11, 6, 14, 11),
      name: 'Bash',
      summary: "List the team's agents",
    ),
    ToolCall(
      id: 'search-3',
      at: DateTime(2026, 11, 6, 14, 12),
      name: 'Bash',
      summary: 'Start a prototyper in its own worktree',
    ),
    ToolCall(
      id: 'search-4',
      at: DateTime(2026, 11, 6, 14, 12),
      name: 'Bash',
      summary: 'Brief the prototyper on the empty state',
    ),
    ToolCall(
      id: 'search-5',
      at: DateTime(2026, 11, 6, 14, 13),
      name: 'Bash',
      summary: 'Start a reviewer',
    ),
    ToolCall(
      id: 'search-6',
      at: DateTime(2026, 11, 6, 14, 13),
      name: 'Bash',
      summary: 'Ask the reviewer to compare A and B',
    ),
    AgentMessage(
      id: 'search-7',
      at: DateTime(2026, 11, 6, 14, 29),
      messageId: 'search-reply',
      text: searchReply,
    ),
  ];

  /// Search's thread after the morning's exchange, long enough to scroll up
  /// from its end, on the phone as at a desktop drawing's size.
  static final searchLongThread = <ThreadItem>[
    for (final (n, (asked, answered)) in _searchMorning.indexed) ...[
      YourMessage(
        id: 'search-morning-${2 * n}',
        at: DateTime(2026, 11, 6, 9, 10 * n),
        text: asked,
      ),
      AgentMessage(
        id: 'search-morning-${2 * n + 1}',
        at: DateTime(2026, 11, 6, 9, 10 * n + 4),
        text: answered,
      ),
    ],
    ...searchThread,
  ];

  /// What you asked Search's agent in the morning, and what it answered.
  static const _searchMorning = [
    (
      'Where does Search stand?',
      'The results list is in. The filters and the empty state are next.',
    ),
    ('Filters first.', 'Filters are in: kind and date, under the field.'),
    (
      'Can the date filter take a range?',
      'It can now: from and to, with today as the end.',
    ),
    (
      'Keep the last search when I come back.',
      'Done: the field and its filters stay until you clear them.',
    ),
    (
      "And the results' spacing?",
      "Rows are 8 px apart now, as the chat list's are.",
    ),
    ('Good. Commit it.', 'Committed on search-filters.'),
  ];

  /// The agent's reply that ends Search's thread.
  static const searchReply =
      'Two layouts are ready, captured at both widths in light and dark. '
      "Codex's second opinion prefers B for one-handed use, and I agree. "
      'Your call.';

  /// The prototyper's report to Search's agent, which hc wraps in its
  /// transcript: an agent the app didn't start, by its hc name.
  static final prototyperReport = FromAgent(
    id: 'search-4-report',
    at: DateTime(2026, 11, 6, 14, 12),
    text: 'A and B, captured at both widths in light and dark.',
    terminal: 't11',
    name: 'prototyper',
  );

  /// The reviewer's report, which says more than its first line.
  static final reviewerReport = FromAgent(
    id: 'search-6-report',
    at: DateTime(2026, 11, 6, 14, 13),
    text:
        'B: recent searches sit under the thumb.\n'
        'On a phone, A takes two taps to search and B one.',
    terminal: 't12',
    name: 'reviewer',
  );

  /// Search's thread with its members' reports, as the page draws them:
  /// each after the call that sent the member its task.
  static final searchThreadWithReports = <ThreadItem>[
    ...searchThread.take(4),
    prototyperReport,
    ...searchThread.skip(4).take(2),
    reviewerReport,
    searchThread.last,
  ];

  /// The id the server keeps the screen of Search's first message by, as it
  /// names a message's image: when it came, in UTC, then its own name (S72).
  static const searchShotId = '20261106T131000.000Z-search-today.png';

  /// Search's thread as the page draws it, its first message carrying the
  /// screen it says looks so today (the shell page's chat drawing, its
  /// `.shot`), which the server keeps by [searchShotId].
  static final searchThreadWithShot = <ThreadItem>[
    YourMessage(
      id: 'search-1',
      at: DateTime(2026, 11, 6, 14, 10),
      text: 'Next: the empty state for Search. This is how it looks today.',
      images: const [searchShotId],
    ),
    ...searchThread.skip(1),
  ];
}

/// The quiet page's run (`design/quiet/index.html#d-run`) in Search's words:
/// after the agent's reply to you, the reviewer's mail starts a turn you
/// didn't start, and the words the agent writes in it are lines of its run,
/// led by its face, never bubbles (quiet.md, *Only your words and the
/// agent's replies to them are bubbles*).
abstract final class QuietState {
  /// The words' line: their first line, read as text.
  static const wordsLine =
      'B holds with no history: the field stays under the thumb.';

  /// The line of the agent's last words in that turn, which its run rests
  /// on.
  static const lastWordsLine = 'Both captures are in search-empty-state.';

  /// Search's thread with that turn after its reply to you.
  static final searchThread = <ThreadItem>[
    ...ChatState.searchThread,
    FromAgent(
      id: 'quiet-1',
      at: DateTime(2026, 11, 6, 14, 40),
      text: 'approved: B, with no history too.',
      terminal: 't12',
      name: 'reviewer',
    ),
    AgentMessage(
      id: 'quiet-2',
      at: DateTime(2026, 11, 6, 14, 41),
      text:
          '**B** holds with no history: the field stays under the thumb.\n'
          '\n'
          'The prototyper captures it next, at both widths.',
    ),
    TeamCall(
      id: 'quiet-3',
      at: DateTime(2026, 11, 6, 14, 41),
      kind: TeamCallKind.sent,
      text: 'Capture B with no search history, both widths.',
      toName: 'prototyper',
    ),
    FromAgent(
      id: 'quiet-4',
      at: DateTime(2026, 11, 6, 14, 52),
      text: 'done: B with no history, captured at both widths.',
      terminal: 't11',
      name: 'prototyper',
    ),
    AgentMessage(
      id: 'quiet-5',
      at: DateTime(2026, 11, 6, 14, 53),
      text: 'Both captures are in `search-empty-state`.',
    ),
  ];

  /// Search's thread with a job the agent left running in a turn of yours
  /// after its reply to you (A58): your message asking for the integration
  /// tests on B, the call that left them running and the agent's reply,
  /// then, as they end, their job's notice naming that call, a look at
  /// their output and the agent's words on them, which answer you.
  static final jobThread = <ThreadItem>[
    ...ChatState.searchThread,
    YourMessage(
      id: 'job-1',
      at: DateTime(2026, 11, 6, 14, 35),
      text:
          'B. Run the integration tests on it in the background, '
          'and tell me how they went.',
    ),
    ToolCall(
      id: 'job-2',
      at: DateTime(2026, 11, 6, 14, 36),
      name: 'Bash',
      summary: 'Run the integration tests on B',
      callId: 'toolu_01IntegrationTests',
    ),
    AgentMessage(
      id: 'job-3',
      at: DateTime(2026, 11, 6, 14, 36),
      text:
          'They run in the background, about ten minutes. '
          "I'll tell you how they went.",
    ),
    Notice(
      id: 'job-4',
      at: DateTime(2026, 11, 6, 14, 47),
      text:
          'Background command "Run the integration tests on B" completed '
          '(exit code 0)',
      callId: 'toolu_01IntegrationTests',
    ),
    ToolCall(
      id: 'job-5',
      at: DateTime(2026, 11, 6, 14, 47),
      name: 'Bash',
      summary: "Show the end of the integration tests' output",
    ),
    AgentMessage(
      id: 'job-6',
      at: DateTime(2026, 11, 6, 14, 48),
      text: 'All 42 integration tests pass on B, its empty state included.',
    ),
  ];
}

/// The owner's capture of a long code span in a list item (L79), in words
/// of the app's own, its call longer than the capture's so that it is wider
/// than the line on the desktop too; and your message naming a path with no
/// break in it.
abstract final class LongCodeState {
  /// The call the list item names in a code span, as the capture's reads,
  /// with its session and name.
  static const call =
      "['agent', 'start', '--session', session, '--name', name, "
      'final role, ...final flags]';

  /// The word just before the call.
  static const wordsBefore = 'running';

  /// The words that follow the call.
  static const wordsAfter = 'with the brief on its input';

  /// The list item, its call starting late in its first line.
  static const listItem =
      '- **Start:** the server spawns the member, $wordsBefore `$call` '
      '$wordsAfter, and waits for its first line before it answers.';

  /// A path wider than a bubble.
  static const path =
      '/home/owner/projects/command/ruddr_flutter/lib/src/shell/'
      'message_text_inline_code_spans_that_wrap.dart';

  /// Your message naming [path], then the coordinator's answer with
  /// [listItem], in Search's thread.
  static final thread = <ThreadItem>[
    YourMessage(
      id: 'long-code-1',
      at: DateTime(2026, 11, 6, 14, 40),
      text: 'Is it in `$path` now?',
    ),
    AgentMessage(
      id: 'long-code-2',
      at: DateTime(2026, 11, 6, 14, 41),
      messageId: 'long-code-reply',
      text:
          'It starts the member in two steps:\n\n$listItem\n'
          '- **Brief:** it writes the brief to the member\'s input.',
    ),
  ];
}

/// The shell page's formatted state (`design/shell/index.html#d-formatted`)
/// in its own words: your question and the coordinator's answer in Search's
/// thread, in Markdown, and what you are writing, its marks as you type them.
abstract final class FormattedState {
  /// Your question, with a code span.
  static final question = YourMessage(
    id: 'formatted-1',
    at: DateTime(2026, 11, 6, 14, 40),
    text:
        'Can B keep the field under the thumb with no history? '
        'Use the `no-history` fixture.',
  );

  /// The coordinator's answer: a paragraph, a list, a code block and a table.
  static final answer = AgentMessage(
    id: 'formatted-2',
    at: DateTime(2026, 11, 6, 14, 41),
    messageId: 'formatted-reply',
    text:
        'It does, at both widths. What changed in B:\n'
        '\n'
        '- **Empty state:** three suggestions stand in for recent searches.\n'
        '- **Field:** it stays above the keyboard, where `SearchBar.bottom` '
        'puts it.\n'
        '\n'
        '```\n'
        "flutter test test/search/empty_state_test.dart --plain-name 'no history'\n"
        '```\n'
        '\n'
        '| Taps to search | A | B |\n'
        '| --- | --- | --- |\n'
        '| Phone | 2 | 1 |\n'
        '| Desktop | 1 | 1 |',
  );

  /// Search's thread as the page draws it.
  static final thread = <ThreadItem>[question, answer];

  /// What you are writing in Search's composer.
  static const writing =
      'Go with **B**, and keep `SearchBar.bottom` where it is.';
}

/// The chat page's file lines (`design/chat/index.html#files`, B) in their
/// own words: Design pages' agent read, edited and wrote five files, in its
/// chat's folder, under your home and in its scratchpad, whose session is
/// made up.
abstract final class FileState {
  /// Design pages' folder, as the server sends a chat's.
  static const folder = '/home/you/code/kestrel';

  /// Its agent's scratchpad.
  static const scratchpad =
      '/tmp/claude-1000/-home-you-code-kestrel/'
      '5e2b9c7a-3d41-4f86-b0a9-c8e1d7f42a63/scratchpad';

  /// Design pages, done, in [folder].
  static final designPages = Chat(
    id: ChatState.designPages.id,
    name: ChatState.designPages.name,
    project: ChatState.designPages.project,
    projectId: ChatState.designPages.projectId,
    palette: ChatState.designPages.palette,
    folder: folder,
    running: ChatState.designPages.running,
    latest: ChatState.designPages.latest,
    latestAt: ChatState.designPages.latestAt,
    seed: ChatState.designPages.seed,
  );

  /// Every chat at rest, Design pages in [folder].
  static final chats = [
    for (final chat in ChatState.atRest)
      chat.id == designPages.id ? designPages : chat,
  ];

  /// The five calls the page's B draws, each file marked as the server marks
  /// it (L272), the third Artifact's.
  static final calls = <ToolCall>[
    ToolCall(
      id: 'files-2',
      at: DateTime(2026, 11, 6, 14, 12),
      name: 'Read',
      summary: '$folder/ruddr_flutter/lib/src/shell/thread_view.dart',
      files: ['$folder/ruddr_flutter/lib/src/shell/thread_view.dart'],
    ),
    ToolCall(
      id: 'files-3',
      at: DateTime(2026, 11, 6, 14, 13),
      name: 'Edit',
      summary: '$folder/docs/features/chat.md',
      files: ['$folder/docs/features/chat.md'],
    ),
    ToolCall(
      id: 'files-4',
      at: DateTime(2026, 11, 6, 14, 14),
      name: 'Artifact',
      summary: '$folder/design/chat/index.html',
      files: ['$folder/design/chat/index.html'],
    ),
    ToolCall(
      id: 'files-5',
      at: DateTime(2026, 11, 6, 14, 15),
      name: 'Read',
      summary: '/home/you/Downloads/brief.pdf',
      files: ['/home/you/Downloads/brief.pdf'],
    ),
    ToolCall(
      id: 'files-6',
      at: DateTime(2026, 11, 6, 14, 16),
      name: 'Write',
      summary: '$scratchpad/chat_p4.py',
      files: ['$scratchpad/chat_p4.py'],
    ),
  ];

  /// Design pages' thread: what you asked, the calls, and the reply.
  static final thread = <ThreadItem>[
    YourMessage(
      id: 'files-1',
      at: DateTime(2026, 11, 6, 14, 11),
      text: "Draw a file's line three ways, at the phone's width.",
    ),
    ...calls,
    AgentMessage(
      id: 'files-7',
      at: DateTime(2026, 11, 6, 14, 18),
      messageId: 'files-reply',
      text: 'A, B and C are drawn, the same five calls in each.',
    ),
  ];
}

/// The shell page's failed and emergency states
/// (`design/shell/index.html#d-failed`, `#d-emergency`) in their own words,
/// as far as this round backs them: Retry fix's agent asked to push at 14:30,
/// had no answer for 58 minutes, and stopped at Claude's own dialog.
abstract final class FailedState {
  /// When the hook's Allow? came.
  static final askedAt = DateTime(2026, 11, 6, 14, 30);

  /// When Claude showed its own dialog, at which the page is drawn.
  static final drawnAt = DateTime(2026, 11, 6, 15, 28);

  static const push = 'git push origin fix/sync-retry';

  /// Claude's own dialog, as its card shows it.
  static const dialog =
      ' Do you want to proceed?\n'
      ' ❯ 1. Yes\n'
      "   2. Yes, and don't ask again for git push commands in …\n"
      '   3. No, and tell Claude what to do differently (esc)';

  /// The agent's screen, as the screen view shows it.
  static const screen =
      '⏺ The retry fix is in, and its tests pass. Pushing so the PR can '
      'open.\n'
      '\n'
      '⏺ Bash(git push origin fix/sync-retry)\n'
      '  ⎿  Waiting for permission…\n'
      '\n'
      '────────────────────────────────────────────────────────────────'
      '──────────────\n'
      ' Bash command\n'
      '\n'
      '   git push origin fix/sync-retry\n'
      '   Push the retry fix to its PR branch\n'
      '\n'
      ' Do you want to proceed?\n'
      ' ❯ 1. Yes\n'
      "   2. Yes, and don't ask again for git push commands in\n"
      '      /home/you/code/pebble_sync_server\n'
      '   3. No, and tell Claude what to do differently (esc)\n'
      '\n'
      '────────────────────────────────────────────────────────────────'
      '──────────────\n'
      '  ⏵⏵ auto mode on (shift+tab to cycle)';

  /// Retry fix while its hook's Allow? waits on you.
  static final asking = _retryFix(
    approvals: [
      Approval(id: 'push', summary: push, requestedAt: askedAt, tool: 'Bash'),
    ],
  );

  /// Retry fix stopped at Claude's own dialog, once the hook gave up.
  static final blocked = _retryFix(
    state: AgentState.stopped,
    stop: AgentStop.ownDialog,
    word: 'blocked',
    since: drawnAt,
    approvals: [
      Approval(
        id: 'dialog',
        summary: push,
        requestedAt: drawnAt,
        kind: ApprovalKind.dialog,
        tool: 'Bash',
        screen: dialog,
      ),
    ],
  );

  static Chat _retryFix({
    AgentState state = AgentState.idle,
    AgentStop? stop,
    String? word,
    DateTime? since,
    required List<Approval> approvals,
  }) => Chat(
    id: ChatState.retryFix.id,
    name: ChatState.retryFix.name,
    project: ChatState.retryFix.project,
    projectId: ChatState.retryFix.projectId,
    palette: ChatState.retryFix.palette,
    folder: ChatState.retryFix.folder,
    seed: ChatState.retryFix.seed,
    latest: ChatState.retryFix.latest,
    latestAt: ChatState.retryFix.latestAt,
    agentId: 't7',
    state: state,
    stop: stop,
    word: word,
    since: since,
    approvals: approvals,
  );

  /// Every chat, with Retry fix as [retryFix].
  static List<Chat> chats(Chat retryFix) => [
    for (final chat in ChatState.chats)
      chat.id == retryFix.id ? retryFix : chat,
  ];

  /// Every chat, with Retry fix as [retryFix] and Design pages' agent done,
  /// so that the window can come to rest.
  static List<Chat> atRest(Chat retryFix) => [
    for (final chat in ChatState.atRest)
      chat.id == retryFix.id ? retryFix : chat,
  ];

  /// Retry fix's thread as the page draws it before its Allow?.
  static final thread = <ThreadItem>[
    AgentMessage(
      id: 'retry-1',
      at: DateTime(2026, 11, 6, 14, 29),
      messageId: 'retry-reply',
      text:
          'The retry fix is in and its tests pass locally. The push needs '
          'your OK, since it goes to a PR branch.',
    ),
  ];
}

/// The server's lines that only the live tail brings (SPEC §12.3), in its
/// own words.
abstract final class LiveLines {
  /// A second agent started on a chat's session, which the server stopped.
  static const secondStopped =
      'A second agent started on this session and was stopped: this chat '
      'keeps its own';
}

/// The shell page's team state (`design/shell/index.html#d-team`) in its own
/// words, as far as this round backs it: Search's coordinator at work, with
/// its prototyper working, its implementer idle and its reviewer done, and
/// the members at work that the list's other rows draw.
abstract final class TeamState {
  /// Search's prototyper, at work on the capture its coordinator asked for.
  static final prototyper = member(
    id: 21,
    name: 'prototyper',
    of: ChatState.search,
    kind: AgentKind.claude,
    seed: 'ac8y',
    agentId: 't11',
    state: AgentState.working,
    word: 'working',
    status: 'Capturing B with no search history',
  );

  /// Search's implementer, waiting for the decision.
  static final implementer = member(
    id: 22,
    name: 'implementer',
    of: ChatState.search,
    kind: AgentKind.codex,
    seed: 'aamy',
    agentId: 't13',
    word: 'idle',
    status: 'Waiting for the decision',
  );

  /// Search's reviewer, done with its second opinion.
  static final reviewer = member(
    id: 23,
    name: 'reviewer',
    of: ChatState.search,
    kind: AgentKind.codex,
    seed: 'aakn',
    agentId: 't12',
    word: 'done',
    status: 'Second opinion sent: B',
  );

  /// Search's coordinator, at work since 14:29:48, with its team.
  static final search = Chat(
    id: ChatState.search.id,
    name: ChatState.search.name,
    project: ChatState.search.project,
    projectId: ChatState.search.projectId,
    palette: ChatState.search.palette,
    folder: ChatState.search.folder,
    latest: ChatState.search.latest,
    latestAt: ChatState.search.latestAt,
    seed: ChatState.search.seed,
    agentId: 't8',
    state: AgentState.working,
    word: 'working',
    status: 'Asking the prototyper for a no-history capture',
    since: DateTime(2026, 11, 6, 14, 29, 48),
    members: const [
      Member(chat: ChatId(21), name: 'prototyper'),
      Member(chat: ChatId(22), name: 'implementer'),
      Member(chat: ChatId(23), name: 'reviewer'),
    ],
  );

  /// Retry fix's tester, running the integration tests.
  static final tester = member(
    id: 31,
    name: 'tester',
    of: ChatState.retryFix,
    kind: AgentKind.codex,
    seed: 'ajuy',
    agentId: 't21',
    state: AgentState.working,
    word: 'working',
    status: 'dart test test/integration',
  );

  /// Retry fix's implementer, idle since its push.
  static final retryImplementer = member(
    id: 32,
    name: 'implementer',
    of: ChatState.retryFix,
    kind: AgentKind.claude,
    seed: '252m',
    agentId: 't22',
    word: 'idle',
  );

  /// Contagens's two members and Triage's one, at work.
  static final contagensImplementer = member(
    id: 41,
    name: 'implementer',
    of: ChatState.contagens,
    kind: AgentKind.claude,
    seed: 'ac5v',
    agentId: 't31',
    state: AgentState.working,
    word: 'working',
  );
  static final contagensReviewer = member(
    id: 42,
    name: 'reviewer',
    of: ChatState.contagens,
    kind: AgentKind.codex,
    seed: 'asgb',
    agentId: 't32',
    state: AgentState.working,
    word: 'working',
  );
  static final triager = member(
    id: 51,
    name: 'triager',
    of: ChatState.triage,
    kind: AgentKind.claude,
    seed: 'aamt',
    agentId: 't41',
    state: AgentState.working,
    word: 'working',
  );

  /// Every chat as the team state draws it, its members' too.
  static final chats = [
    for (final chat in ChatState.chats)
      switch (chat.id) {
        ChatId(value: 1) => teamOf(chat, [tester, retryImplementer]),
        ChatId(value: 2) => search,
        ChatId(value: 5) => teamOf(chat, [
          contagensImplementer,
          contagensReviewer,
        ]),
        ChatId(value: 6) => teamOf(chat, [triager]),
        _ => chat,
      },
    prototyper,
    implementer,
    reviewer,
    tester,
    retryImplementer,
    contagensImplementer,
    contagensReviewer,
    triager,
  ];

  /// Every chat as [chats] has it, with no agent at work, so that the window
  /// can come to rest.
  static final atRest = [
    for (final chat in chats)
      chat.state == AgentState.working
          ? chat.copyWith(state: AgentState.idle)
          : chat,
  ];

  /// A member of [of]'s team, in [of]'s folder, last heard from a minute
  /// before the page's rows were drawn, named [name] as the app names a
  /// member, by its name in its team (L232).
  static Chat member({
    required int id,
    required String name,
    required Chat of,
    required AgentKind kind,
    required String seed,
    String? agentId,
    AgentState state = AgentState.idle,
    String? word,
    String? status,
  }) => Chat(
    id: ChatId(id),
    name: name,
    project: of.project,
    projectId: of.projectId,
    palette: of.palette,
    folder: of.folder,
    kind: kind,
    seed: seed,
    agentId: agentId,
    state: state,
    word: word,
    status: status,
    latest: status,
    latestAt: DateTime(2026, 11, 6, 14, 30),
    coordinator: of.id,
    memberName: name,
  );

  /// [chat] as the coordinator of [members].
  static Chat teamOf(Chat chat, List<Chat> members) => Chat(
    id: chat.id,
    name: chat.name,
    project: chat.project,
    projectId: chat.projectId,
    palette: chat.palette,
    folder: chat.folder,
    approvals: chat.approvals,
    latest: chat.latest,
    latestAt: chat.latestAt,
    seed: chat.seed,
    members: [
      for (final member in members)
        Member(chat: member.id, name: member.memberName!),
    ],
  );

  /// The task Search's coordinator started its reviewer with.
  static const reviewerTask =
      'second opinion on both layouts\n'
      'Compare the captures of A and B at both widths.';

  /// Search's thread as the team state draws it, as far as this round backs
  /// it: its team's lines, its members' reports, its reply, your question,
  /// which it passes on to the prototyper, and your message queued as it
  /// works.
  static final searchThread = <ThreadItem>[
    YourMessage(
      id: 'team-1',
      at: DateTime(2026, 11, 6, 14, 10),
      text: 'Next: the empty state for Search. This is how it looks today.',
    ),
    TeamCall(
      id: 'team-2',
      at: DateTime(2026, 11, 6, 14, 11),
      kind: TeamCallKind.worktree,
      text: 'search-empty-state',
      path: '/home/you/code/Larch-search-empty-state',
    ),
    TeamCall(
      id: 'team-3',
      at: DateTime(2026, 11, 6, 14, 12),
      kind: TeamCallKind.started,
      text: 'Capture both layouts at both widths, light and dark.',
      toName: 'prototyper',
      toChat: prototyper.id,
    ),
    FromAgent(
      id: 'team-4',
      at: DateTime(2026, 11, 6, 14, 12),
      text: 'A and B, captured at both widths in light and dark.',
      terminal: 't11',
      chat: prototyper.id,
    ),
    TeamCall(
      id: 'team-5',
      at: DateTime(2026, 11, 6, 14, 13),
      kind: TeamCallKind.started,
      text: reviewerTask,
      toName: 'reviewer',
      toChat: reviewer.id,
    ),
    TeamCall(
      id: 'team-6',
      at: DateTime(2026, 11, 6, 14, 13),
      kind: TeamCallKind.sent,
      text: 'Compare A and B for one-handed use.',
      toName: 'reviewer',
      toChat: reviewer.id,
    ),
    FromAgent(
      id: 'team-7',
      at: DateTime(2026, 11, 6, 14, 13),
      text: 'B: recent searches sit under the thumb.',
      terminal: 't12',
      chat: reviewer.id,
    ),
    AgentMessage(
      id: 'team-8',
      at: DateTime(2026, 11, 6, 14, 29),
      messageId: 'team-reply',
      text: ChatState.searchReply,
    ),
    YourMessage(
      id: 'team-9',
      at: DateTime(2026, 11, 6, 14, 30),
      text: 'Before I choose: how does B look with no history at all?',
    ),
    TeamCall(
      id: 'team-10',
      at: DateTime(2026, 11, 6, 14, 30),
      kind: TeamCallKind.sent,
      text: 'Capture B with no search history, both widths.',
      toName: 'prototyper',
      toChat: prototyper.id,
    ),
    YourMessage(
      id: 'team-11',
      at: DateTime(2026, 11, 6, 14, 31),
      text: 'And the same in dark theme.',
      queued: true,
    ),
  ];
}

/// A member's asks going through its coordinator (shell.md, *Needs you is
/// what blocks*): Search's prototyper waiting on an Allow? to capture B, and
/// its reviewer stopped on an error, each before Search forwards it to you
/// and after, with Search's note or the server's reason.
abstract final class ForwardState {
  /// When the prototyper asked, and when the reviewer stopped.
  static final askedAt = DateTime(2026, 11, 6, 14, 28);
  static final stoppedAt = DateTime(2026, 11, 6, 14, 29);

  /// The prototyper's Allow?, to run its capture of B.
  static final capture = Approval(
    id: 'capture-b',
    summary: 'flutter test integration_test/capture_b_test.dart',
    requestedAt: askedAt,
    tool: 'Bash',
  );

  /// Search's note as it forwards the capture to you.
  static const note =
      'It captures B with no search history, as you asked, and writes '
      'under captures/ only.';

  /// The server's reason a member's item reaches you while its coordinator
  /// has no terminal (S55).
  static const notRunning = "Its coordinator isn't running";

  /// Search's prototyper, waiting on [capture], which Search hasn't
  /// forwarded.
  static final asking = TeamState.prototyper.copyWith(
    state: AgentState.idle,
    word: 'blocked',
    approvals: [capture],
  );

  /// Search's prototyper, waiting on [capture] forwarded with [note].
  static final forwarded = asking.copyWith(
    approvals: [capture.forwarded(note)],
  );

  /// Search's reviewer, stopped on an error, which Search hasn't forwarded.
  static final stopped = TeamState.reviewer.copyWith(
    state: AgentState.stopped,
    stop: AgentStop.error,
    word: 'error',
    since: stoppedAt,
  );

  /// Search's reviewer, stopped on an error, its stop forwarded with
  /// [notRunning].
  static final stopForwarded = stopped.copyWith(stopForward: notRunning);

  /// The prototyper's thread before its Allow?: Search's word to it, then
  /// its read of B's layout.
  static final prototyperThread = <ThreadItem>[
    FromAgent(
      id: 'capture-task',
      at: DateTime(2026, 11, 6, 14, 24),
      text: 'Capture B with no search history, light and dark.',
      terminal: 't8',
      name: 'coordinator',
    ),
    ToolCall(
      id: 'read-b',
      at: DateTime(2026, 11, 6, 14, 26),
      name: 'Read',
      summary: 'lib/search/empty_state_b.dart',
      files: ['lib/search/empty_state_b.dart'],
    ),
  ];

  /// The team state's chats at rest, with [member] in place of its own, and
  /// nothing else waiting on you: Retry fix's push answered.
  static List<Chat> chatsWith(Chat member) => [
    for (final chat in TeamState.atRest)
      if (chat.id == member.id)
        member
      else if (chat.id == ChatState.retryFix.id)
        chat.copyWith(approvals: const [])
      else
        chat,
  ];
}

/// The shell page's compaction state (`design/shell/index.html#d-compaction`)
/// in its own words, as far as this round backs it: Search's coordinator at
/// rest with its team, compacted after 50 minutes idle from 212k to 31k a
/// minute before the drawing, its cache warm again with 59 minutes left.
abstract final class CompactionState {
  /// When the compaction's turn ended: Claude's `/compact` is a turn of its
  /// own, whose end warms the cache again.
  static final compactedAt = DateTime(2026, 11, 6, 15, 20);

  /// When the drawing was drawn, a minute after it.
  static final drawnAt = DateTime(2026, 11, 6, 15, 21);

  /// Claude's auto-compact window, as the owner's settings give it.
  static const window = 600000;

  /// Search's coordinator after its compaction: at rest, as hc's word says,
  /// at 31k of Claude's window, its idle rule on.
  static final search = TeamState.search.copyWith(
    state: AgentState.idle,
    word: 'idle',
    context: const AgentContext(tokens: 31200, window: window),
    turnEndedAt: compactedAt,
    cacheWarmUntil: compactedAt.add(const Duration(hours: 1)),
    autoCompact: true,
  );

  /// Every chat as the compaction state draws it: the team state's at rest,
  /// with Search's compacted.
  static final chats = [
    for (final chat in TeamState.atRest) chat.id == search.id ? search : chat,
  ];

  /// The compaction's line.
  static final compaction = Compaction(
    id: 'compaction-1',
    at: compactedAt,
    cause: CompactionCause.idle,
    before: 212000,
    after: 31200,
  );

  /// Search's thread as the compaction state draws it: the team state's up
  /// to the coordinator's reply, then the compaction's line.
  static final searchThread = <ThreadItem>[
    ...TeamState.searchThread.takeWhile((item) => item.id != 'team-9'),
    compaction,
  ];

  /// Every chat as the compaction state draws it, with [chat] in its place.
  static List<Chat> withChat(Chat chat) => [
    for (final each in chats) each.id == chat.id ? chat : each,
  ];

  /// Search's coordinator at rest, as hc's word says, since its turn ended
  /// at [ended], with [tokens] of its [window], Claude's cache warm until
  /// [warmUntil], its idle rule on as [autoCompact] says, and the server
  /// timing its compaction for [compactsAt], or for none.
  static Chat searchAtRest({
    required int tokens,
    required int? window,
    required DateTime ended,
    required DateTime warmUntil,
    required bool autoCompact,
    DateTime? compactsAt,
  }) => search.copyWith(
    state: AgentState.idle,
    word: 'idle',
    context: AgentContext(tokens: tokens, window: window),
    turnEndedAt: ended,
    cacheWarmUntil: warmUntil,
    autoCompact: autoCompact,
    compactsAt: compactsAt,
  );

  /// Search's thread as the team state draws it up to the coordinator's
  /// reply, then [line].
  static List<ThreadItem> threadEndingIn(ThreadItem line) => [
    ...TeamState.searchThread.takeWhile((item) => item.id != 'team-9'),
    line,
  ];
}

/// The shell page's pauseone state (`design/shell/index.html#d-pauseone`)
/// in its own words, as far as this round backs it: Search's coordinator at
/// rest at 212k with its team, its reviewer paused at 15:10, and your
/// message, whose @ names the reviewer, waiting for it to resume.
abstract final class PauseOneState {
  /// When Search's reviewer paused.
  static final pausedAt = DateTime(2026, 11, 6, 15, 10);

  /// When you asked for the reviewer, a minute later.
  static final askedAt = DateTime(2026, 11, 6, 15, 11);

  /// When the drawing was drawn.
  static final drawnAt = DateTime(2026, 11, 6, 15, 12);

  /// Search's reviewer, paused: its terminal gone, so hc has no word for it,
  /// and its session kept.
  static final reviewer = TeamState.member(
    id: 23,
    name: 'reviewer',
    of: ChatState.search,
    kind: AgentKind.codex,
    seed: 'aakn',
  ).copyWith(pausedAt: pausedAt);

  /// Search's coordinator, at rest at 212k of Claude's window, with its
  /// team.
  static final search = TeamState.search.copyWith(
    state: AgentState.idle,
    word: 'idle',
    context: const AgentContext(tokens: 212000, window: 600000),
  );

  /// Every chat as the pauseone state draws it: the team state's, with
  /// Search at rest and its reviewer paused.
  static final chats = [
    for (final chat in TeamState.chats)
      chat.id == search.id
          ? search
          : chat.id == reviewer.id
          ? reviewer
          : chat,
  ];

  /// Every chat as [chats] has it, with no agent at work, so that the window
  /// can come to rest.
  static final atRest = [
    for (final chat in chats)
      chat.state == AgentState.working
          ? chat.copyWith(state: AgentState.idle, word: 'idle', running: false)
          : chat,
  ];

  /// The reviewer's pause, as its coordinator's thread has it.
  static final pause = Pause(id: 'paused-1', at: pausedAt, member: 'reviewer');

  /// Your message for the reviewer, which waits for it to resume.
  static final forReviewer = YourMessage(
    id: 'held:1',
    at: askedAt,
    text: 'Ask @reviewer for a second pass on B with no history.',
    queued: true,
    held: true,
    heldFor: reviewer.id,
  );

  /// Search's thread as the pauseone state draws it: the team state's up to
  /// the coordinator's reply, then the reviewer's pause and your message
  /// for it.
  static final searchThread = <ThreadItem>[
    ...TeamState.searchThread.takeWhile((item) => item.id != 'team-9'),
    pause,
    forReviewer,
  ];
}

/// The shell page's project state (`design/shell/index.html#d-project`) in
/// its own words: field_notebook's three chats with their teams, and an
/// agent of Larch's, field_notebook's and pebble_sync's each waiting on
/// your Allow?.
abstract final class ProjectState {
  /// When the page draws it: the chat state's 14:31.
  static final drawnAt = ChatState.drawnAt;

  /// Contagens's implementer, at work.
  static final implementer = TeamState.member(
    id: 61,
    name: 'implementer',
    of: ChatState.contagens,
    kind: AgentKind.codex,
    seed: 'ac5v',
    agentId: 't51',
    state: AgentState.working,
    word: 'working',
    status: 'Working on its task',
  ).copyWith(context: const AgentContext(tokens: 96000, window: 272000));

  /// Contagens's reviewer, at work, its cache warm for the hour.
  static final reviewer =
      TeamState.member(
        id: 62,
        name: 'reviewer',
        of: ChatState.contagens,
        kind: AgentKind.claude,
        seed: 'asgb',
        agentId: 't52',
        state: AgentState.working,
        word: 'working',
        status: 'Looking over its changes',
      ).copyWith(
        context: const AgentContext(tokens: 33000, window: 600000),
        cacheWarmUntil: DateTime(2026, 11, 6, 15, 31),
      );

  /// Contagens, done, over the idle rule's mark: the server
  /// times its compaction for 14:33.
  static final contagens =
      TeamState.teamOf(ChatState.contagens, [implementer, reviewer]).copyWith(
        agentId: 't45',
        word: 'done',
        status: 'Ready for you to look at',
        context: const AgentContext(tokens: 168000, window: 600000),
        cacheWarmUntil: DateTime(2026, 11, 6, 14, 43),
        autoCompact: true,
        compactsAt: DateTime(2026, 11, 6, 14, 33),
      );

  /// Observações's prototyper, done.
  static final prototyper =
      TeamState.member(
        id: 63,
        name: 'prototyper',
        of: ChatState.observacoes,
        kind: AgentKind.claude,
        seed: 'a2rr',
        agentId: 't53',
        word: 'done',
        status: 'Done with its turn',
      ).copyWith(
        context: const AgentContext(tokens: 52000, window: 600000),
        cacheWarmUntil: DateTime(2026, 11, 6, 15, 2),
      );

  /// Observações, done, asking to run the app for you.
  static final observacoes =
      TeamState.teamOf(ChatState.observacoes, [prototyper]).copyWith(
        approvals: [
          Approval(
            id: 'live',
            summary: 'flutter run -d chrome',
            requestedAt: DateTime(2026, 11, 6, 14, 7),
            tool: 'Bash',
          ),
        ],
        agentId: 't44',
        word: 'done',
        status: 'Waiting for your answer',
        context: const AgentContext(tokens: 74000, window: 600000),
        cacheWarmUntil: DateTime(2026, 11, 6, 15, 6),
      );

  /// Cadernos's implementer, done.
  static final cadernosImplementer = TeamState.member(
    id: 64,
    name: 'implementer',
    of: ChatState.cadernos,
    kind: AgentKind.codex,
    seed: 'aauk',
    agentId: 't54',
    word: 'done',
    status: 'Done with its change',
  ).copyWith(context: const AgentContext(tokens: 38000, window: 272000));

  /// Cadernos, done, its cache cold since 13:10.
  static final cadernos =
      TeamState.teamOf(ChatState.cadernos, [cadernosImplementer]).copyWith(
        agentId: 't46',
        word: 'done',
        status: 'Its change is in',
        context: const AgentContext(tokens: 61000, window: 600000),
        cacheWarmUntil: DateTime(2026, 11, 6, 13, 10),
      );

  /// Search, asking to push its branch.
  static final search = ChatState.search.copyWith(
    approvals: [
      Approval(
        id: 'search-push',
        summary: 'git push origin search/empty-state',
        requestedAt: DateTime(2026, 11, 6, 14, 28),
        tool: 'Bash',
      ),
    ],
  );

  /// Every chat, by its latest activity, then the members.
  static final chats = [
    ChatState.retryFix,
    search,
    ChatState.designPages,
    observacoes,
    contagens,
    ChatState.triage,
    cadernos,
    ChatState.home,
    implementer,
    reviewer,
    prototyper,
    cadernosImplementer,
  ];

  /// The projects, field_notebook counting two notes and kestrel three, as
  /// the project and notes states draw them.
  static final projects = [
    for (final project in Projects.all)
      switch (project.id) {
        ProjectId(value: 2) => project.withNotes(2),
        ProjectId(value: 3) => project.withNotes(3),
        _ => project,
      },
  ];
}

/// The shell page's notes state (`design/shell/index.html#d-notes`): kestrel's
/// three notes, in this repository's own words, the last updated first.
abstract final class NotesState {
  static final emulator = Note(
    id: '3f2b6c1d-9a4e-4b7f-8c2d-5e6f7a8b9c01',
    project: Projects.kestrel.id,
    title: 'Native fidelity through the emulator',
    text:
        'If Flutter web falls short on a real Larch screen, show the Android '
        "emulator's own screen stream instead. It needs gigabytes of RAM.",
    updatedAt: DateTime(2026, 11, 6, 9, 12),
  );

  static final reviews = Note(
    id: '7a1c9e3b-2d4f-4e6a-b8c0-1f2e3d4c5b02',
    project: Projects.kestrel.id,
    title: 'Where the reviews page goes',
    text:
        'Once chats and Needs you exist, see whether running reviews still '
        'need a page.',
    updatedAt: DateTime(2026, 11, 5, 17, 40),
  );

  static final forks = Note(
    id: 'c5d8e2f1-6b3a-4c9d-a7e0-2b4c6d8e0f03',
    project: Projects.kestrel.id,
    title: 'Threads that fork and fold back',
    text:
        'A thread that becomes its own agent and comes back as an answer. '
        'Deferred.',
    updatedAt: DateTime(2026, 11, 3, 11, 5),
  );

  /// kestrel's notes, the last updated first.
  static final notes = [emulator, reviews, forks];
}
