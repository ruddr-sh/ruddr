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

/// Where a pick of what its agent runs on, or a role you gave it, stands
/// as it applies (S237; polish.md, A model or effort on its way;
/// picker.md, When a pick applies): drawn from its record's open
/// compaction or move, never kept. A member's row says it in its word and
/// its step, and its arrow names what comes until it runs on it.
enum PickPhase implements _isc.SerializableModel {
  /// Its compaction runs first, asked by the pick, so the switch re-reads
  /// no long history (S85, step 1).
  compacting,

  /// The move that applies it is open: the pick's commands typed in its
  /// session, or the relaunch that takes it or the role, until its
  /// session names the pick, or its new agent is in.
  switching,
  unknown;

  static PickPhase fromJson(String name) {
    switch (name) {
      case 'compacting':
        return PickPhase.compacting;
      case 'switching':
        return PickPhase.switching;
      case 'unknown':
        return PickPhase.unknown;
      default:
        return PickPhase.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
