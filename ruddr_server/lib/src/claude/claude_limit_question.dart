import '../agents/limit_questions.dart';
import '../generated/protocol.dart';
import 'claude_select.dart';

/// Claude Code's limit question, as 2.1.331 asks it when its usage limit
/// stops a turn (its `/rate-limit-options` menu): "What do you want to
/// do?", over numbered options, "Stop and wait for limit to reset",
/// "Wait here, then continue automatically when the limit resets", and
/// "Upgrade your plan" or its extra usage when the account has them, in
/// an order its account decides. The wait option ends "at 22:10" when
/// Claude names its reset, or "shortly" once it's past; its digit chooses
/// it at once, as Claude's select takes a digit. That option is answered,
/// and the one that stops for a compaction nobody asked for (S782), never
/// another: Upgrade your plan and extra usage are yours.
final class ClaudeLimitQuestion implements LimitQuestion {
  const ClaudeLimitQuestion();

  /// The question's words, on a line of its own.
  static const asks = 'What do you want to do?';

  /// How the option that waits and goes on begins.
  static const waits = 'Wait here, then continue automatically';

  /// How many of the screen's last lines its open question stands in.
  static const _foot = 24;

  /// How the option that stops and waits begins, which each of its limit
  /// questions holds, one with no answer that waits included.
  static const stops = 'Stop and wait for limit';

  /// How Claude 2.1.332 says a limit ran out, on the line over its
  /// question, a command's error too, naming its window or not: "You've
  /// hit your 5-hour limit", "You've hit your session limit", "You've hit
  /// your weekly limit" or "You've hit your limit", then its reset.
  static final _limit = RegExp(r"hit your (?:(5-hour|session|weekly) )?limit");

  @override
  UsageWindowKind? windowOn(String screen) {
    final foot = _footOf(screen);
    final at = foot.lastIndexWhere((line) => line.trim() == asks);
    // Its own limit's line is the nearest over its question: one above it
    // is an earlier limit's, whatever window it names.
    for (final line in foot.take(at < 0 ? foot.length : at).toList().reversed) {
      final said = _limit.firstMatch(line);
      if (said == null) continue;
      return switch (said[1]) {
        '5-hour' || 'session' => UsageWindowKind.fiveHours,
        'weekly' => UsageWindowKind.week,
        _ => null,
      };
    }
    return null;
  }

  @override
  bool asksOn(String screen) => _optionsOn(screen).any(
    (option) =>
        option.option.startsWith(stops) || option.option.startsWith(waits),
  );

  @override
  LimitAnswer? waitOn(String screen) => _startingOn(screen, waits);

  @override
  LimitAnswer? stopOn(String screen) => _startingOn(screen, stops);

  /// The option of the question open at [screen]'s foot that starts with
  /// [words]; null for none.
  static LimitAnswer? _startingOn(String screen, String words) => _optionsOn(
    screen,
  ).where((option) => option.option.startsWith(words)).firstOrNull;

  /// The options of the question open at [screen]'s foot, in order; none
  /// when it shows none.
  static List<LimitAnswer> _optionsOn(String screen) {
    final foot = _footOf(screen);
    final at = foot.lastIndexWhere((line) => line.trim() == asks);
    if (at < 0) return const [];
    return [
      // Its options are numbered, their digits Claude's own keys for them
      // (ClaudeSelect.optionOf).
      for (final line in foot.skip(at + 1))
        if (ClaudeSelect.optionOf(line) case (
          number: final number?,
          :final words,
          focused: _,
        ))
          (key: '$number', option: words),
    ];
  }

  /// [screen]'s last lines, which its open question stands in.
  static List<String> _footOf(String screen) {
    final lines = screen.trimRight().split('\n');
    return lines.skip(lines.length > _foot ? lines.length - _foot : 0).toList();
  }
}
