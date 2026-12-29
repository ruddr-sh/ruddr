import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../refusals.dart';
import '../services.dart';

/// `ruddr feedback` (S652; feedback.md, How it travels): the agents' answers
/// people reported, for a machine signed in to an account on ruddr.sh's
/// admin list, which ruddr.sh holds each call to. From this machine alone
/// ([fromThisMachine]), your agents' calls and yours, which take no token,
/// as from your own terminal or a nightly step.
///
/// Errors are [AgentException]s: `unauthorized` for a call from elsewhere
/// and for an account that isn't an admin's, `invalid` while the machine is
/// signed out, `unavailable` when ruddr.sh couldn't be reached.
class ReportedAnswersEndpoint extends Endpoint {
  /// `ruddr feedback ls`: a line a report, the newest day first; with
  /// [onlyNew], as `--new`, those this machine hasn't printed yet, and
  /// nothing for none.
  Future<String> list(Session session, {required bool onlyNew}) {
    _here(session);
    return RuddrServices.reportedAnswers.list(onlyNew: onlyNew);
  }

  /// `ruddr feedback show`: the report [id], whole. `notFound` when there's
  /// none.
  Future<String> show(Session session, String id) {
    _here(session);
    return RuddrServices.reportedAnswers.show(id);
  }

  /// `ruddr feedback remove`: deletes the report [id] at ruddr.sh, for good.
  Future<String> remove(Session session, String id) {
    _here(session);
    return RuddrServices.reportedAnswers.remove(id);
  }

  static void _here(Session session) {
    if (fromThisMachine(session)) return;
    throw AgentException(
      kind: AgentErrorKind.unauthorized,
      message: 'the reports can be read only on $yourPc',
    );
  }
}
