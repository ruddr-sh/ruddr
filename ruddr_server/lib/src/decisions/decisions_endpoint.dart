import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The decisions (SPEC §25; decisions.md): the agents' CLI opens and reads
/// them back, each call carrying the calling agent's token, from its
/// RUDDR_TOKEN, and acting in that chat's project; the app follows them and
/// reads their versions. Errors are [AgentException]s; a token of no live
/// chat is `unauthorized`.
class DecisionsEndpoint extends Endpoint {
  /// `ruddr decision open`: opens a decision of [kind] in [topic], from its
  /// [markdown], waited for with [waits], else going on with [goesOnWith].
  /// Returns the CLI's line, as `shell/p8 · waiting · v1`.
  Future<String> open(
    Session session,
    String token,
    String topic,
    DecisionKind kind,
    bool waits,
    String? goesOnWith,
    String markdown,
  ) => RuddrServices.decisions.open(
    token,
    topic: topic,
    kind: kind,
    waits: waits,
    goesOnWith: goesOnWith,
    markdown: markdown,
  );

  /// `ruddr decision show`: the caller's decision [id], as `shell/p8`, at
  /// [version], else its latest: a line, then the version's Markdown.
  Future<String> show(
    Session session,
    String token,
    String id,
    int? version,
  ) => RuddrServices.decisions.show(token, id, version: version);

  /// `ruddr decision list --open`: the caller's project's open decisions,
  /// one line each.
  Future<String> listOpen(Session session, String token) =>
      RuddrServices.decisions.listOpen(token);

  /// `ruddr decision find`: the ids of the caller's project's decisions
  /// whose latest version holds [text].
  Future<String> find(Session session, String token, String text) =>
      RuddrServices.decisions.find(token, text);

  /// Every decision's pointer row, then each change.
  Stream<DecisionEvent> watch(Session session) =>
      RuddrServices.decisions.watch();

  /// Version [version] of decision [decisionId], its row's id, else its
  /// latest: its blocks and the decision's captures' names.
  Future<DecisionVersion> get(
    Session session,
    int decisionId,
    int? version,
  ) => RuddrServices.decisions.get(decisionId, version: version);
}
