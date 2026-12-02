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

/// What a row of a project's work is (S130).
enum WorkRowKind implements _isc.SerializableModel {
  /// A chat's own work.
  chat,

  /// A coordinator's team's, its units (S131).
  team,

  /// A PR's review a chat holds.
  pr,

  /// A local branch's review a chat holds (S283).
  branch,
  unknown;

  static WorkRowKind fromJson(String name) {
    switch (name) {
      case 'chat':
        return WorkRowKind.chat;
      case 'team':
        return WorkRowKind.team;
      case 'pr':
        return WorkRowKind.pr;
      case 'branch':
        return WorkRowKind.branch;
      case 'unknown':
        return WorkRowKind.unknown;
      default:
        return WorkRowKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
