import 'package:serverpod/serverpod.dart';

import '../services.dart';
import 'rule_rows.dart';

/// `ruddr rows` (S372; checks.md, 1 · A settled rule stays open until it's
/// built): the settled rules of the caller's team's project as rows. Each
/// call carries the calling agent's token, from its RUDDR_TOKEN, and
/// returns the CLI's line. Errors are [AgentException]s, as [RuleRows]
/// says.
class RowsEndpoint extends Endpoint {
  /// `ruddr rows add <doc>`, its table [table] piped in ([RuleRows.add]).
  Future<String> add(
    Session session,
    String token,
    String doc,
    String table,
  ) => RuddrServices.rows.add(token, doc, table);

  /// `ruddr rows mark <row> <status>`, its evidence [evidence] piped in
  /// ([RuleRows.mark]).
  Future<String> mark(
    Session session,
    String token,
    String row,
    String status,
    String evidence,
  ) => RuddrServices.rows.mark(token, row, status, evidence);

  /// `ruddr rows ls [<doc>]` ([RuleRows.list]).
  Future<String> list(Session session, String token, String? doc) =>
      RuddrServices.rows.list(token, doc);
}
