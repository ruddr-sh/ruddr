import 'review.dart' show linesLabel;

/// [count] with its noun, [one] or [many], which is [one] and an "s" where
/// it's left out: "1 agent", "3 agents", "2 replies". The one way the app
/// writes how many there are of a thing.
String countLabel(int count, String one, [String? many]) =>
    '$count ${nounOf(count, one, many)}';

/// The noun of [count], [one] or [many], as [countLabel] has it, for a count
/// written in a way of its own.
String nounOf(int count, String one, [String? many]) =>
    count == 1 ? one : many ?? '${one}s';

/// [tokens] with their noun, a thousand and more in thousands to the tenth, as
/// a goal says them wherever it stands: "1 token", "1.2k tokens".
String tokenCount(int tokens) =>
    '${linesLabel(tokens)} ${nounOf(tokens, 'token')}';
