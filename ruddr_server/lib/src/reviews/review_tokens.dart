import '../generated/protocol.dart';
import '../languages/language_server.dart';

/// [tokens], as a language's server gives them, as the app highlights
/// them (S116): each of a kind of the app's, by its line's number from 1,
/// every line's, as Files' file (S132). Those of no kind of the app's are
/// left out.
List<ReviewToken> reviewTokensOf(Iterable<CodeToken> tokens) => [
  for (final token in tokens)
    if (reviewTokenKindOf(token.type) case final kind?)
      ReviewToken(
        line: token.line + 1,
        start: token.start,
        length: token.length,
        kind: kind,
      ),
];

/// Those of [tokens], a file's in their lines' order as its server gives
/// them ([LanguageServer.tokensOf]), on its lines [from] to [to], from 1:
/// found where they start, without a look at the others (S835).
Iterable<CodeToken> tokensOnLines(List<CodeToken> tokens, int from, int to) {
  // How many are on the lines before [line].
  int before(int line) {
    var low = 0;
    var high = tokens.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (tokens[middle].line + 1 < line) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }

  return tokens.getRange(before(from), before(to + 1));
}

/// The app's kind of a token of LSP's [type], as its servers name them;
/// null for one the app doesn't highlight.
ReviewTokenKind? reviewTokenKindOf(String type) => switch (type) {
  'keyword' || 'modifier' || 'boolean' => ReviewTokenKind.keyword,
  'class' ||
  'enum' ||
  'interface' ||
  'struct' ||
  'type' ||
  'typeParameter' => ReviewTokenKind.type,
  'function' || 'method' || 'macro' => ReviewTokenKind.method,
  'variable' => ReviewTokenKind.variable,
  'parameter' => ReviewTokenKind.parameter,
  'property' || 'enumMember' || 'event' => ReviewTokenKind.property,
  'namespace' => ReviewTokenKind.namespace,
  'string' || 'regexp' => ReviewTokenKind.string,
  'number' => ReviewTokenKind.number,
  'comment' => ReviewTokenKind.comment,
  'decorator' || 'annotation' => ReviewTokenKind.annotation,
  _ => null,
};
