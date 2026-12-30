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

/// What can be read of what a subagent wrote, or of what a command printed
/// (S976).
enum RunRecord implements _isc.SerializableModel {
  /// All of it, as it's written.
  live,

  /// A command's, once it ended: its agent keeps none of it until then, as
  /// Codex.
  atItsEnd,

  /// None: its agent's program keeps it in a form Ruddr doesn't read, as
  /// Grok, or names nowhere where.
  unread,

  /// None any more: its agent's program let it go.
  gone,
  unknown;

  static RunRecord fromJson(String name) {
    switch (name) {
      case 'live':
        return RunRecord.live;
      case 'atItsEnd':
        return RunRecord.atItsEnd;
      case 'unread':
        return RunRecord.unread;
      case 'gone':
        return RunRecord.gone;
      case 'unknown':
        return RunRecord.unknown;
      default:
        return RunRecord.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
