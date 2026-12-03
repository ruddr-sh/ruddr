import 'package:serverpod/serverpod.dart';

import '../services.dart';
import 'wakes.dart';

/// `ruddr wake` (S157; protocol/p1 A): an agent's asks to be woken once a
/// land of its team's unit ends, another agent rests, or a set time comes
/// (S297). Each call carries the calling agent's token, from its
/// RUDDR_TOKEN, answers at once, and returns the CLI's line; a fired ask's
/// line comes typed in, as a line of a `<ruddr-watch>` message. Errors are
/// [AgentException]s, as [Wakes] says.
class WakesEndpoint extends Endpoint {
  /// `ruddr wake land <unit>` ([Wakes.land]).
  Future<String> land(Session session, String token, String unit) =>
      RuddrServices.wakes.land(token, unit);

  /// `ruddr wake rest <name>` ([Wakes.rest]).
  Future<String> rest(Session session, String token, String name) =>
      RuddrServices.wakes.rest(token, name);

  /// `ruddr wake at <time>` ([Wakes.at]; S297).
  Future<String> at(Session session, String token, String time) =>
      RuddrServices.wakes.at(token, time);

  /// `ruddr wake list` ([Wakes.list]).
  Future<String> list(Session session, String token) =>
      RuddrServices.wakes.list(token);

  /// `ruddr wake drop <wake>` ([Wakes.drop]).
  Future<String> drop(Session session, String token, String wake) =>
      RuddrServices.wakes.drop(token, wake);
}
