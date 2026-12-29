/// A blank line of a message as Claude's terminal takes it typed, a
/// zero-width space on it (claude_program.dart).
const typedBlank = '\n\u200B\n';

/// An ask of a review or an issue as Claude's terminal takes it typed
/// (S900): [yours], your own words, none where they're empty, then all that
/// goes with them, [rest], as the ask's own note, a blank line between each.
String askTyped(String yours, List<String> rest) => [
  if (yours.isNotEmpty) yours,
  '<ruddr-ask>\n${rest.join(typedBlank)}\n</ruddr-ask>',
].join(typedBlank);
