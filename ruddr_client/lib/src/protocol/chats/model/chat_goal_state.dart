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

/// Where a chat's goal stands (S531; ChatGoal; goals.md, It stands on
/// the box's head).
enum ChatGoalState implements _isc.SerializableModel {
  /// Claude's, set, before its first check: "Set".
  unchecked,

  /// Claude's, checked as it would stop, and not met.
  checking,

  /// Claude's, set, but its last turn ended without its check: Claude
  /// goes on only within a turn something else starts, "Waits for your
  /// message".
  waiting,

  /// Grok's: active, its agent taking turns toward it.
  working,

  /// Grok's: paused, by you or by itself (ChatGoal.pausedBy).
  paused,
  unknown;

  static ChatGoalState fromJson(String name) {
    switch (name) {
      case 'unchecked':
        return ChatGoalState.unchecked;
      case 'checking':
        return ChatGoalState.checking;
      case 'waiting':
        return ChatGoalState.waiting;
      case 'working':
        return ChatGoalState.working;
      case 'paused':
        return ChatGoalState.paused;
      case 'unknown':
        return ChatGoalState.unknown;
      default:
        return ChatGoalState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
