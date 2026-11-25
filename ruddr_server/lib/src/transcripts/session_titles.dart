import '../generated/protocol.dart';
import 'codex_thread_names.dart';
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
/// by the agent's name. Claude keeps its own in its transcript, its
/// `ai-title` lines, the last one winning, which its adapter reads as a
/// [TitleEntry]; Codex in its session index beside its sessions
/// ([CodexThreadNames]). An agent that keeps none, as Cursor's and
/// Antigravity's until their probes, leaves its chats New chat until you
/// name them.
final class SessionTitles {
  SessionTitles({this.codex});

  /// The titles of the agents whose homes the server found: Codex's under
  /// [codexHome], `CODEX_HOME` or `~/.codex`, when it has one.
  factory SessionTitles.inHomes({
    String? codexHome,
    void Function(String message)? log,
  }) => SessionTitles(
    codex: codexHome == null ? null : CodexThreadNames(codexHome, log: log),
  );

  /// Codex's thread names.
  final TitleIndex? codex;

  /// The index [kind] keeps its sessions' titles in beside their
  /// transcripts; null for an agent that keeps them in its transcript, as
  /// Claude does, or keeps none.
  TitleIndex? indexOf(AgentKind kind) => switch (kind) {
    AgentKind.claude => null,
    AgentKind.codex => codex,
    AgentKind.unknown => null,
  };

  Future<void> close() async => codex?.close();
}
