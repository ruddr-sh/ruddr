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
    required this.project,
    this.state = AgentState.idle,
    this.approvals = const [],
  });

  final ChatId id;

  /// Claude's title for the session, until you rename it.
  final String name;

  /// The project it works in: this round, its folder's repository name.
  final String project;

  final AgentState state;

  /// The Allow? requests its agent waits on, oldest first.
  final List<Approval> approvals;

  /// Whether its agent waits on you: it stopped, or it asks an Allow?
  /// (shell.md, *Needs you is what blocks*).
  bool get needsYou => state == AgentState.stopped || approvals.isNotEmpty;
}
