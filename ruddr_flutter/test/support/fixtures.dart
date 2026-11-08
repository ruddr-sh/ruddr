import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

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
    project: 'pebble_sync',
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
    project: 'Larch',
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
    project: 'herdr',
    folder: '~/code/herdr',
    state: AgentState.working,
    running: true,
    latest: 'Drawing the Projects view.',
    latestAt: DateTime(2026, 11, 6, 14, 20),
    seed: 'a24a',
  );

  static final observacoes = Chat(
    id: const ChatId(4),
    name: 'Observações',
    project: 'field_notebook',
    folder: '~/code/field_notebook',
    latest: 'The list is ready to check in the live app.',
    latestAt: DateTime(2026, 11, 6, 14, 7),
    seed: 'a2bu',
  );

  static final contagens = Chat(
    id: const ChatId(5),
    name: 'Contagens',
    project: 'field_notebook',
    folder: '~/code/field_notebook',
    latest: 'Round 3 of the review is up.',
    latestAt: DateTime(2026, 11, 6, 14, 5),
    seed: 'a2v6',
  );

  static final triage = Chat(
    id: const ChatId(6),
    name: 'Triage',
    project: 'Basalt upkeep',
    folder: '~/code/serverpod',
    latest: 'Batch 3 of 4: 12 issues carded.',
    latestAt: DateTime(2026, 11, 6, 13, 52),
    seed: 'acag',
  );

  static final cadernos = Chat(
    id: const ChatId(7),
    name: 'Cadernos',
    project: 'field_notebook',
    folder: '~/code/field_notebook',
    latest: 'Reorder by drag is in.',
    latestAt: DateTime(2026, 11, 6, 12, 10),
    seed: 'a2ta',
  );

  static final home = Chat(
    id: const ChatId(8),
    name: 'Home',
    project: 'Larch',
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

  /// Every chat with Design pages' agent done. A working agent's avatar moves
  /// for as long as it works, so a test that waits for the window to come to
  /// rest can have none.
  static final atRest = [
    for (final chat in chats)
      chat == designPages ? chat.copyWith(state: AgentState.idle) : chat,
  ];

  /// Search's thread as the page draws it, as far as this round backs it:
  /// the coordinator's members start and hear from it through the agents'
  /// CLI (SPEC §20), whose calls stand where step 2 draws their lines.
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
      summary: 'cmdr agent ls',
    ),
    ToolCall(
      id: 'search-3',
      at: DateTime(2026, 11, 6, 14, 12),
      name: 'Bash',
      summary: 'cmdr agent start prototyper --worktree search-empty-state',
    ),
    ToolCall(
      id: 'search-4',
      at: DateTime(2026, 11, 6, 14, 12),
      name: 'Bash',
      summary: 'cmdr agent send prototyper',
    ),
    ToolCall(
      id: 'search-5',
      at: DateTime(2026, 11, 6, 14, 13),
      name: 'Bash',
      summary: 'cmdr agent start reviewer',
    ),
    ToolCall(
      id: 'search-6',
      at: DateTime(2026, 11, 6, 14, 13),
      name: 'Bash',
      summary: 'cmdr agent send reviewer',
    ),
    AgentMessage(
      id: 'search-7',
      at: DateTime(2026, 11, 6, 14, 29),
      messageId: 'search-reply',
      text: searchReply,
    ),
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
