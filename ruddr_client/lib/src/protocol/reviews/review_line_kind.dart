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

/// What a line of a review's change is (S115).
enum ReviewLineKind implements _isc.SerializableModel {
  /// One around the change, the same at both ends.
  context,
  added,
  removed,
  unknown;

  static ReviewLineKind fromJson(String name) {
    switch (name) {
      case 'context':
        return ReviewLineKind.context;
      case 'added':
        return ReviewLineKind.added;
      case 'removed':
        return ReviewLineKind.removed;
      case 'unknown':
        return ReviewLineKind.unknown;
      default:
        return ReviewLineKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
