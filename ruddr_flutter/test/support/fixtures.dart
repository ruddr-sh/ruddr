import 'package:command_flutter/src/model/chat.dart';

/// The shell page's chat state (`design/shell/index.html#d-chat`) in its own
/// words, as far as this round backs it.
abstract final class ChatState {
  static final retryFix = Chat(
    id: const ChatId(1),
    name: 'Retry fix',
    project: 'pebble_sync',
    approvals: [
      Approval(
        id: 'push',
        summary: 'git push origin fix/sync-retry',
        requestedAt: DateTime(2026, 11, 6, 14, 24),
      ),
    ],
  );

  static const search = Chat(id: ChatId(2), name: 'Search', project: 'Larch');

  static const designPages = Chat(
    id: ChatId(3),
    name: 'Design pages',
    project: 'herdr',
    state: AgentState.working,
  );

  static const observacoes = Chat(
    id: ChatId(4),
    name: 'Observações',
    project: 'field_notebook',
  );

  static const contagens = Chat(
    id: ChatId(5),
    name: 'Contagens',
    project: 'field_notebook',
  );

  static const triage = Chat(
    id: ChatId(6),
    name: 'Triage',
    project: 'Basalt upkeep',
  );

  static const cadernos = Chat(
    id: ChatId(7),
    name: 'Cadernos',
    project: 'field_notebook',
  );

  static const home = Chat(id: ChatId(8), name: 'Home', project: 'Larch');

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
}
