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
/// come with, left as they were, is Ruddr's, and leads the rest. The [line] on
/// your notes that go with it is yours too where you wrote it, the last of
/// your words (A675); empty for none. The agent gets each in the words you see.
AskSent askSent(
  String ask, {
  required Set<String> boxes,
  String line = '',
  required List<String> rest,
}) {
  final asItCame = boxes.contains(ask);
  final yours = [
    if (!asItCame && ask.isNotEmpty) ask,
    if (line.isNotEmpty) line,
  ].join('\n\n');
  final note = askNote([if (asItCame) ask, ...rest].join('\n\n'));
  return (yours: yours, after: yours.isEmpty ? note : '\n\n$note');
}
