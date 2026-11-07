import 'package:flutter/foundation.dart';

/// A chat's id: the server's chat row (SPEC §6).
extension type const ChatId(int value) {}

/// What a chat's agent is doing, as the window tells it apart.
enum AgentState {
  /// Waiting for a message: its turn ended, or it never started one.
  idle,

  /// Its turn is running.
  working,

  /// It stopped: an error, an exit, no status 20 s after launch, or Claude's
  /// own dialog after an Allow? went unanswered.
  stopped,
}

/// The program a chat's agent runs (SPEC §8).
enum AgentKind {
  claude('Claude'),
  codex('Codex');

  const AgentKind(this.label);

  /// Its name as the window writes it.
  final String label;
}

/// An Allow?: the agent asks to run something and waits for your answer
/// (SPEC §10).
@immutable
class Approval {
  const Approval({
    required this.id,
    required this.summary,
    required this.requestedAt,
  });

  final String id;

  /// What it asks to run, such as a command.
  final String summary;

  final DateTime requestedAt;
}

/// A chat with its agent.
@immutable
class Chat {
  const Chat({
    required this.id,
    required this.name,
    this.titled = true,
    required this.project,
    this.state = AgentState.idle,
    this.approvals = const [],
    this.latest,
    this.latestAt,
    this.running = false,
    this.seed,
    this.folder,
  });

  /// How long a working agent goes without anything new, and with nothing
  /// running, before it shows quiet (shell.md, *Quiet marks, never calls*).
  static const quietAfter = Duration(minutes: 10);

  final ChatId id;

  /// Claude's title for the session, until you rename it.
  final String name;

  /// Whether its agent titled it yet. Until then its [name] says New chat,
  /// muted (the shell page, new).
  final bool titled;

  /// The project it works in: this round, its folder's repository name.
  final String project;

  final AgentState state;

  /// The Allow? requests its agent waits on, oldest first.
  final List<Approval> approvals;

  /// The latest message, yours or the agent's; null before the first.
  final String? latest;

  /// When the chat last had something new, which orders the list (shell.md,
  /// *One list by activity*); null when unknown, which sorts last.
  final DateTime? latestAt;

  /// Whether its agent runs a command: a call with no result yet, or a
  /// background command that hasn't reported back.
  final bool running;

  /// What its avatar is drawn from. Step 2 draws one at random when the agent
  /// starts (SPEC §6); until then the chat's id stands in.
  final String? seed;

  /// The seed its avatar is drawn from.
  String get avatarSeed => seed ?? 'chat ${id.value}';

  /// The folder its agent works in, which a new chat can start in too.
  final String? folder;

  /// Whether its agent waits on you: it stopped, or it asks an Allow?
  /// (shell.md, *Needs you is what blocks*).
  bool get needsYou => state == AgentState.stopped || approvals.isNotEmpty;

  /// When its agent shows quiet unless something new comes first: null while
  /// it isn't working, runs a command or has no activity yet.
  DateTime? get quietFrom => switch (latestAt) {
    final at? when state == AgentState.working && !running => at.add(
      quietAfter,
    ),
    _ => null,
  };

  /// Whether its agent is quiet at [now]: working, with nothing running and
  /// nothing new for [quietAfter].
  bool quietAt(DateTime now) => switch (quietFrom) {
    final from? => !now.isBefore(from),
    null => false,
  };

  /// This chat with what [state], [approvals], [latest], [latestAt] or
  /// [running] says changed.
  Chat copyWith({
    AgentState? state,
    List<Approval>? approvals,
    String? latest,
    DateTime? latestAt,
    bool? running,
  }) => Chat(
    id: id,
    name: name,
    titled: titled,
    project: project,
    state: state ?? this.state,
    approvals: approvals ?? this.approvals,
    latest: latest ?? this.latest,
    latestAt: latestAt ?? this.latestAt,
    running: running ?? this.running,
    seed: seed,
    folder: folder,
  );
}

/// [chats] by their latest activity, the latest first (shell.md, *One list by
/// activity*). Chats with none known follow, and ties keep their order.
List<Chat> byActivity(List<Chat> chats) {
  final ordered = chats.indexed.toList()
    ..sort((a, b) {
      final (aIndex, aChat) = a;
      final (bIndex, bChat) = b;
      final byTime = switch ((aChat.latestAt, bChat.latestAt)) {
        (final aAt?, final bAt?) => bAt.compareTo(aAt),
        (null, _?) => 1,
        (_?, null) => -1,
        (null, null) => 0,
      };
      return byTime != 0 ? byTime : aIndex.compareTo(bIndex);
    });
  return [for (final (_, chat) in ordered) chat];
}
