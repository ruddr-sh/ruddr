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

/// Why an agents call failed.
enum AgentErrorKind implements _isc.SerializableModel {
  /// No such agent in the fleet, or no such session in the folder.
  notFound,

  /// The agent is blocked: hc refuses input until the card is answered. A
  /// message, yours or another agent's, waits for that instead (S755, S916).
  blocked,

  /// The agent's terminal has finished.
  stopped,

  /// The server cannot reach hc, or read what's asked, as git failing, now:
  /// trying again may help.
  unavailable,

  /// The request itself is wrong, such as a folder that doesn't exist.
  invalid,

  /// The session runs outside the app, or the server can't tell that it
  /// doesn't (SPEC §8.5).
  running,

  /// hc refused for another reason, given in the message.
  failed,

  /// A call of the agents' CLI whose token names no chat, or one whose
  /// agent has ended (SPEC §20).
  unauthorized,

  /// What the call names was deleted, never to come back, as a note's id
  /// (SPEC §19).
  gone,

  /// Too many of these came wrong from this source: none is taken from it
  /// for a while, a right one neither, as a pairing's codes (SPEC §15).
  heldOff,

  /// What the call writes over changed since it was read, as a role's file
  /// an agent wrote meanwhile (A569): nothing is written.
  changed,

  /// The call would run what a pull request from somebody you don't work with
  /// brings, which waits for your Prepare (S961): nothing of it runs.
  unprepared,
  unknown;

  static AgentErrorKind fromJson(String name) {
    switch (name) {
      case 'notFound':
        return AgentErrorKind.notFound;
      case 'blocked':
        return AgentErrorKind.blocked;
      case 'stopped':
        return AgentErrorKind.stopped;
      case 'unavailable':
        return AgentErrorKind.unavailable;
      case 'invalid':
        return AgentErrorKind.invalid;
      case 'running':
        return AgentErrorKind.running;
      case 'failed':
        return AgentErrorKind.failed;
      case 'unauthorized':
        return AgentErrorKind.unauthorized;
      case 'gone':
        return AgentErrorKind.gone;
      case 'heldOff':
        return AgentErrorKind.heldOff;
      case 'changed':
        return AgentErrorKind.changed;
      case 'unprepared':
        return AgentErrorKind.unprepared;
      case 'unknown':
        return AgentErrorKind.unknown;
      default:
        return AgentErrorKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
