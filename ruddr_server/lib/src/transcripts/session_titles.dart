import '../generated/protocol.dart';
import '../agents/agent_programs.dart';
import 'entry.dart';

/// The titles an agent gives its sessions, kept beside their transcripts:
/// read once for every session, then followed as the agent writes them.
abstract interface class TitleIndex {
  /// Resolves once the index was first read, which [of] answers from.
  Future<void> get read;

  /// [session]'s newest title; null for none yet.
  String? of(String session);

  /// Each session whose title changed, by its id, as the agent writes the
  /// new one, which [of] gives from then on.
  Stream<String> get titled;

  Future<void> close();
}

/// A session's title, the agent contract's tenth part (S197;
/// other-agents.md, Ten parts): where each agent keeps the titles it gives
/// its sessions, which the chat list and Bring in read through it, never
/// by the agent's name. An agent keeps its own in its transcript, as
/// Claude does in its `ai-title` lines, the last one winning, which its
/// adapter reads as a [TitleEntry], or in an index beside its sessions, as
/// Codex does and Antigravity does in a file for each conversation, which
/// its program opens ([AgentProgram.titleIndexIn]). An agent that keeps
/// none leaves its chats New chat until you name them.
final class SessionTitles {
  SessionTitles([this._indexes = const {}]);

  /// The titles of the agents whose homes the server found, [homes]: each
  /// agent's index beside its sessions, for an agent that keeps one.
  factory SessionTitles.inHomes(
    Map<AgentKind, String> homes, {
    void Function(String message)? log,
  }) => SessionTitles({
    for (final MapEntry(key: kind, value: home) in homes.entries)
      kind: ?programOf(kind)?.titleIndexIn(home, log: log),
  });

  final Map<AgentKind, TitleIndex> _indexes;

  /// The index [kind] keeps its sessions' titles in beside their
  /// transcripts; null for an agent that keeps them in its transcript, as
  /// Claude does, or keeps none.
  TitleIndex? indexOf(AgentKind kind) => _indexes[kind];

  Future<void> close() async {
    for (final index in _indexes.values) {
      await index.close();
    }
  }
}
