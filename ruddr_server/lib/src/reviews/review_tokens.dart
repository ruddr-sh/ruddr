import '../generated/protocol.dart';
import '../languages/language_server.dart';

/// [tokens], as a language's server gives them, as the app highlights
/// them (S116): each of a kind of the app's, by its line's number from 1;
/// those of [shown] alone when given, as a review's changes show them,
/// else every line's, as Files' file (S132). Those of no kind of the
/// app's are left out.
List<ReviewToken> reviewTokensOf(List<CodeToken> tokens, {Set<int>? shown}) => [
  for (final token in tokens)
    if (shown == null || shown.contains(token.line + 1))
      if (reviewTokenKindOf(token.type) case final kind?)
        ReviewToken(
          line: token.line + 1,
          start: token.start,
          length: token.length,
          kind: kind,
        ),
];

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
