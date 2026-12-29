/* AUTOMATICALLY GENERATED CODE DO NOT MODIFY */
/*   To generate run: "serverpod generate"    */

// ignore_for_file: implementation_imports
// ignore_for_file: library_private_types_in_public_api
// ignore_for_file: non_constant_identifier_names
// ignore_for_file: public_member_api_docs
// ignore_for_file: type_literal_in_constant_pattern
// ignore_for_file: use_super_parameters
// ignore_for_file: invalid_use_of_internal_member

// ignore_for_file: no_leading_underscores_for_library_prefixes
import 'package:serverpod_client/serverpod_client.dart' as _isc;

/// Why an agent's turn ended short, as its transcript tells it (S146;
/// agents.md, Auto resume): each of these Ruddr resumes on its own.
enum InterruptionCause implements _isc.SerializableModel {
  /// The agent couldn't reach its API, or lost it: Claude's own retries
  /// gave up (`apiError: connection_failed` and its kin), or Codex's turn
  /// ended on a connection with no HTTP status.
  connection,

  /// The provider at capacity: overloaded, a server error, or a throttle
  /// that names no limit of yours.
  capacity,

  /// The account's own usage limit, until its reset.
  usageLimit,

  /// The login the API refused: expired, signed out, or a key it doesn't
  /// take.
  login,

  /// A restart stopped it in its turn (S233; startup.md, The agents after
  /// a restart): hc lost its terminal, `stopped_by_restart`,
  /// `host_shutdown`, `holder_lost` or `server_stop`, or no longer listed
  /// it as the server came back, while its turn was open. The restart paused
  /// it, and it goes on from that pause by itself.
  restart,

  /// The model it runs on isn't in its account's plan (S506; agents.md,
  /// Auto resume): Grok's "<model> is not included in your weekly usage",
  /// its own screen offering a switch, credits and a try again, none of
  /// which Ruddr answers. It waits for you at once, and goes on once you
  /// pick another model in its chat.
  notInPlan,
  unknown;

  static InterruptionCause fromJson(String name) {
    switch (name) {
      case 'connection':
        return InterruptionCause.connection;
      case 'capacity':
        return InterruptionCause.capacity;
      case 'usageLimit':
        return InterruptionCause.usageLimit;
      case 'login':
        return InterruptionCause.login;
      case 'restart':
        return InterruptionCause.restart;
      case 'notInPlan':
        return InterruptionCause.notInPlan;
      case 'unknown':
        return InterruptionCause.unknown;
      default:
        return InterruptionCause.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
