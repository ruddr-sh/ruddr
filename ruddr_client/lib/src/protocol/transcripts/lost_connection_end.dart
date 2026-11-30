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

/// Why a run of Ruddr's tries of a lost connection or capacity ended
/// (S244; LostConnectionLine.endedFor), for its line to say it: "Lost
/// connection from 03:31 to 04:10 · paused".
enum LostConnectionEnd implements _isc.SerializableModel {
  /// A turn under way in it got through: Ruddr's try, which its line
  /// names (backOn), or one of yours, which names none.
  back,

  /// You paused it, or Pause all holds it.
  paused,

  /// You archived its chat.
  archived,

  /// Its session started fresh.
  fresh,

  /// Its agent ended, as Stop ends it: there was nothing left to resume.
  ended,

  /// Its turn under way, a try's or yours, was interrupted: the stop
  /// button, an interrupt and send, or Escape in its terminal.
  interrupted,

  /// A usage limit stopped its turn instead: its own line follows (S204).
  usageLimit,

  /// The login stopped its turn instead.
  login,

  /// A failure Ruddr doesn't resume ended its turn.
  failed,

  /// 6 hours without getting through: its chat waits for you, with
  /// Resume, which starts a run of its own.
  gaveUp,
  unknown;

  static LostConnectionEnd fromJson(String name) {
    switch (name) {
      case 'back':
        return LostConnectionEnd.back;
      case 'paused':
        return LostConnectionEnd.paused;
      case 'archived':
        return LostConnectionEnd.archived;
      case 'fresh':
        return LostConnectionEnd.fresh;
      case 'ended':
        return LostConnectionEnd.ended;
      case 'interrupted':
        return LostConnectionEnd.interrupted;
      case 'usageLimit':
        return LostConnectionEnd.usageLimit;
      case 'login':
        return LostConnectionEnd.login;
      case 'failed':
        return LostConnectionEnd.failed;
      case 'gaveUp':
        return LostConnectionEnd.gaveUp;
      case 'unknown':
        return LostConnectionEnd.unknown;
      default:
        return LostConnectionEnd.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
