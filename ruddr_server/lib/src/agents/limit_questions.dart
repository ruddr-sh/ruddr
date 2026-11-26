/// An agent's usage-limit question, and the answer Ruddr gives it for you
/// (S182; agents.md, Auto resume; other-agents.md, part 5: "whether its
/// limit asks a question, with the answer that waits and goes on"). Each
/// agent's piece is whole here, its question's words, the option it
/// answers and that option's key, for the agents' contract to take in
/// (S180).
library;

import '../generated/protocol.dart';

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
}

/// [kind]'s limit question; null for an agent whose usage limit asks
/// nothing, as Codex's doesn't: Ruddr tries it at the reset.
LimitQuestion? limitQuestionOf(AgentKind kind) => switch (kind) {
  AgentKind.claude => const ClaudeLimitQuestion(),
  AgentKind.codex || AgentKind.unknown => null,
};

/// What the line of an answer Ruddr gave for you says in the agent's run:
/// "Answered for you: Wait here, then continue automatically when the
/// limit resets", [option] in the agent's own words.
String answeredLine(String option) => 'Answered for you: $option';

/// Claude Code's limit question, as 2.1.331 asks it when its usage limit
/// stops a turn (its `/rate-limit-options` menu): "What do you want to
/// do?", over numbered options, "Stop and wait for limit to reset",
/// "Wait here, then continue automatically when the limit resets", and
/// "Upgrade your plan" or its extra usage when the account has them, in
/// an order its account decides. The wait option ends "at 22:10" when
/// Claude names its reset, or "shortly" once it's past; its digit chooses
/// it at once, as Claude's select takes a digit. Only that option is ever
/// answered: Upgrade your plan and extra usage are yours.
final class ClaudeLimitQuestion implements LimitQuestion {
  const ClaudeLimitQuestion();

  /// The question's words, on a line of its own.
  static const asks = 'What do you want to do?';

  /// How the option that waits and goes on begins.
  static const waits = 'Wait here, then continue automatically';

  /// How many of the screen's last lines its open question stands in.
  static const _foot = 24;

  /// An option's line: Claude's pointer on the focused one, its number,
  /// then its words.
  static final _option = RegExp(r'^\s*(?:❯\s*)?([1-9])\.\s+(\S.*?)\s*$');

  @override
  LimitAnswer? waitOn(String screen) {
    final lines = screen.trimRight().split('\n');
    final foot = lines.skip(lines.length > _foot ? lines.length - _foot : 0);
    final asked = foot.toList();
    final at = asked.lastIndexWhere((line) => line.trim() == asks);
    if (at < 0) return null;
    for (final line in asked.skip(at + 1)) {
      final option = _option.firstMatch(line);
      if (option != null && option[2]!.startsWith(waits)) {
        return (key: option[1]!, option: option[2]!);
      }
    }
    return null;
  }
}
