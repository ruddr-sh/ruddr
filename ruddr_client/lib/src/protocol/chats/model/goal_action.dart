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

/// What a chat's goal takes from the strip as it stands (S531;
/// ChatGoal.actions; goals.md), each its agent's `/goal`'s.
enum GoalAction implements _isc.SerializableModel {
  /// Pauses it: `/goal pause`.
  pause,

  /// Resumes it: `/goal resume`.
  resume,

  /// Clears it: `/goal clear`.
  clear,
  unknown;

  static GoalAction fromJson(String name) {
    switch (name) {
      case 'pause':
        return GoalAction.pause;
      case 'resume':
        return GoalAction.resume;
      case 'clear':
        return GoalAction.clear;
      case 'unknown':
        return GoalAction.unknown;
      default:
        return GoalAction.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
