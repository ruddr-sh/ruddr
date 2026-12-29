import '../transcripts/adapter.dart' show askNote;

/// An ask you send an agent from a review's or an issue's sheet (S900;
/// github.md, *Ask an agent*), in the two parts it goes in as one message:
/// [yours], your message, which its chat draws, empty for none; and [after],
/// all the rest, which goes right after it (AgentService.sendToChat) as the
/// ask's own note ([askNote]), and draws nothing. Either way its turn is
/// yours.
typedef AskSent = ({String yours, String after});

/// [ask], as its box held it, with no space at either end, sent with [rest],
/// what goes with it, as the PR's address and your notes, a blank line between
/// each. What you wrote in the box is yours; one of [boxes], the words it can
/// come with, left as they were, is Ruddr's, and leads the rest. Either way
/// the agent gets the ask first, in the same words.
AskSent askSent(
  String ask, {
  required Set<String> boxes,
  required List<String> rest,
}) {
  final asItCame = boxes.contains(ask);
  final yours = asItCame ? '' : ask;
  final note = askNote([if (asItCame) ask, ...rest].join('\n\n'));
  return (yours: yours, after: yours.isEmpty ? note : '\n\n$note');
}
