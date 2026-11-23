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

/// Why a compaction ran (SPEC §22): the idle rule, you (Compact now, or
/// `/compact` typed in the terminal), Pause, the agent's ask (`ruddr agent
/// compact`, its own or its coordinator's; S165), or the agent's own at its
/// full window (Claude's `trigger: auto`).
enum CompactionCause implements _isc.SerializableModel {
  idle,
  you,
  pause,
  agent,
  fullWindow,
  unknown;

  static CompactionCause fromJson(String name) {
    switch (name) {
      case 'idle':
        return CompactionCause.idle;
      case 'you':
        return CompactionCause.you;
      case 'pause':
        return CompactionCause.pause;
      case 'agent':
        return CompactionCause.agent;
      case 'fullWindow':
        return CompactionCause.fullWindow;
      case 'unknown':
        return CompactionCause.unknown;
      default:
        return CompactionCause.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
