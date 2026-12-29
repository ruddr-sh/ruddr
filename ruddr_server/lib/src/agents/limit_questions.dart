/// An agent's usage-limit question, and the answer Ruddr gives it for you
/// (S182; agents.md, Auto resume; other-agents.md, part 5: "whether its
/// limit asks a question, with the answer that waits and goes on"). Each
/// agent's piece is in its folder, its question's words, the option it
/// answers and that option's key, behind the agents' contract (S180).
library;

import '../generated/protocol.dart';
import 'agent_programs.dart';

/// The option of a limit's question that waits and goes on at the reset,
/// as an agent's screen shows it: the [key] that chooses it, by hc's name
/// (pressOf), and the [option]'s words as the agent showed them.
typedef LimitAnswer = ({String key, String option});

/// How an agent's usage limit asks what to do, as its screen shows it.
abstract interface class LimitQuestion {
  /// The answer that waits and goes on, while [screen], the agent's as hc
  /// reads it, shows the question open at its foot; null when it shows
  /// none, or one whose options hold no such answer.
  LimitAnswer? waitOn(String screen);

  /// The answer that stops there, for one nobody asked for (S782): the agent
  /// is at its prompt again, and goes on with nothing at the reset. Null when
  /// [screen] shows no question open, or one with no such answer.
  LimitAnswer? stopOn(String screen);

  /// Whether [screen] shows the limit's question open at its foot, whatever
  /// its options: one that holds no answer that waits too, as a limit with
  /// no reset asks it (S219), the limit's, never a dialog of the agent's.
  bool asksOn(String screen);

  /// Which window ran out, as [screen] says it over the question, for a
  /// limit that wrote no line of its own, as a command's (S219): its five
  /// hours or its week; null when it says neither.
  UsageWindowKind? windowOn(String screen);
}

/// [kind]'s limit question, as its program asks it
/// (AgentProgram.limitQuestion); null for an agent whose usage limit asks
/// nothing, as Codex's doesn't: Ruddr tries it at the reset.
LimitQuestion? limitQuestionOf(AgentKind kind) =>
    programOf(kind)?.limitQuestion;

/// What the line of an answer Ruddr gave for you says in the agent's run:
/// "Answered for you: Wait here, then continue automatically when the
/// limit resets", [option] in the agent's own words.
String answeredLine(String option) => 'Answered for you: $option';
