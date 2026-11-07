import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';

/// The shell page's chat state (`design/shell/index.html#d-chat`) in its own
/// words, as far as this round backs it.
abstract final class ChatState {
  /// When the page's rows were drawn: 14:31 on 6 November 2026.
  static final drawnAt = DateTime(2026, 11, 6, 14, 31);

  static final retryFix = Chat(
    id: const ChatId(1),
    name: 'Retry fix',
    project: 'pebble_sync',
    folder: '~/code/pebble_sync',
    approvals: [
      Approval(
        id: 'push',
        summary: 'git push origin fix/sync-retry',
        requestedAt: DateTime(2026, 11, 6, 14, 24),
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
}
