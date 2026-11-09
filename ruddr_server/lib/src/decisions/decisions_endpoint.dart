import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The decisions (SPEC §25; decisions.md): the agents' CLI opens, patches,
/// captures, settles and links them, and reads them back, each call
/// carrying the calling agent's token, from its RUDDR_TOKEN, and acting in
/// that chat's project; the app follows them and reads their versions and
/// captures. Errors are [AgentException]s; a token of no live chat is
/// `unauthorized`.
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

  /// `ruddr decision patch`: replaces the caller's decision [id]'s block
  /// [block] with [markdown], or appends it as the next option, in a new
  /// version. Returns the CLI's line, as `shell/p8 · v2 · block A`.
  Future<String> patch(
    Session session,
    String token,
    String id,
    String block,
    String markdown,
  ) => RuddrServices.decisions.patch(token, id, block, markdown);

  /// `ruddr decision capture`: copies the PNGs at [paths], absolute, into
  /// the caller's decision [id]'s captures, each replacing one of its name.
  /// Returns the CLI's line, as `8 captures replaced on a`.
  Future<String> addCaptures(
    Session session,
    String token,
    String id,
    List<String> paths,
  ) => RuddrServices.decisions.addCaptures(token, id, paths);

  /// `ruddr decision wait`: puts the caller's decision [id], not blocking,
  /// in Needs you. Returns the CLI's line.
  Future<String> wait(Session session, String token, String id) =>
      RuddrServices.decisions.wait(token, id);

  /// `ruddr decision settle`: settles the caller's decision [id] on
  /// [options], keeping their captures and deleting the rest. Returns the
  /// CLI's line, as `shell/p8 · settled on A · 8 captures kept, 8 deleted`.
  Future<String> settle(
    Session session,
    String token,
    String id,
    List<String> options,
  ) => RuddrServices.decisions.settle(token, id, options);

  /// `ruddr decision link`: links [commits] of the project's repository to
  /// the caller's decision [id]. Returns the CLI's line, as
  /// `search/p2 · built · 3 commits`.
  Future<String> link(
    Session session,
    String token,
    String id,
    List<String> commits,
  ) => RuddrServices.decisions.link(token, id, commits);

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

  /// The bytes of decision [decisionId]'s capture [name], one of the names
  /// [get] gives.
  Future<ByteData> capture(Session session, int decisionId, String name) =>
      RuddrServices.decisions.capture(decisionId, name);
}
