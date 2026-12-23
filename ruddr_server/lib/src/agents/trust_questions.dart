/// An agent's own question about the folder it starts in, and the answer
/// Ruddr gives it for you (S612; other-agents.md, *Its folder's trust*):
/// you asked for a chat there, so Ruddr trusts the folder first, but not
/// where that would trust every folder inside it too, as Claude's trust of
/// your home does. There the agent asks, and Yes is for its session alone.
/// Each agent's piece is in its folder, behind the agents' contract (S180).
library;

import '../generated/protocol.dart';
import 'agent_programs.dart';

/// How an agent asks whether it trusts the folder it starts in, as its
/// screen shows it.
abstract interface class TrustQuestion {
  /// The keys, by hc's names, that answer it Yes, while [screen], the
  /// agent's as hc reads it, shows the question open at its foot; null when
  /// it shows none.
  List<String>? yesOn(String screen);
}

/// [kind]'s trust question, as its program asks it
/// (AgentProgram.trustQuestion); null for an agent whose folder Ruddr
/// always trusts first.
TrustQuestion? trustQuestionOf(AgentKind kind) =>
    programOf(kind)?.trustQuestion;
