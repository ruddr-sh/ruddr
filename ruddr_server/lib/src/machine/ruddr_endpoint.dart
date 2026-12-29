import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../loopback.dart' show fromThisMachine;
import '../refusals.dart';
import '../services.dart';

/// What the server is, by name, for an app that looks for it on this
/// machine's ports (A121): the server that names itself `ruddr` is Ruddr's,
/// and another one on a port of them is never taken for it. It requires no
/// login (S446): [identify] takes no token and reads nothing, and
/// [savings] takes none from this machine.
class RuddrEndpoint extends Endpoint {
  /// The server's name, `ruddr`, as the app's `answersAsRuddr` reads it.
  Future<String> identify(Session session) async => 'ruddr';

  /// `ruddr savings`: how often you opened where things stand over the
  /// last [days] days, today's included, per day and per chat, the items
  /// each open read, and the context a question to the agent would have
  /// had it read again (S87). Read-only, for you and an agent alike: from
  /// this machine ([fromThisMachine]) it takes no token, as from your own
  /// terminal; from elsewhere, a paired app's or an agent's (S446).
  ///
  /// Errors are [AgentException]s: `unauthorized` for a call from
  /// elsewhere with neither token, `invalid` for [days] outside 1 to 366,
  /// the year the log keeps.
  Future<String> savings(Session session, int days) async {
    if (!fromThisMachine(session) && session.authenticated == null) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message: 'savings can be read only on $yourPc, or with a token',
      );
    }
    return RuddrServices.state.savings(days: days);
  }
}
