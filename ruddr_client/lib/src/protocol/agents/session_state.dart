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

/// Whether a Claude session runs outside the app, from its record in
/// `~/.claude/sessions/` (SPEC §8.5).
enum SessionState implements _isc.SerializableModel {
  runningIdle,
  runningBusy,
  notRunning,

  /// A Codex thread a process holds (S100): open there, as Codex keeps no
  /// record of idle or busy.
  open,

  /// The records couldn't be read, so the server doesn't guess.
  unknown;

  static SessionState fromJson(String name) {
    switch (name) {
      case 'runningIdle':
        return SessionState.runningIdle;
      case 'runningBusy':
        return SessionState.runningBusy;
      case 'notRunning':
        return SessionState.notRunning;
      case 'open':
        return SessionState.open;
      case 'unknown':
        return SessionState.unknown;
      default:
        return SessionState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
