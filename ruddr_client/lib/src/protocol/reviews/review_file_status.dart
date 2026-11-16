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

/// What happened to a review's file (S115).
enum ReviewFileStatus implements _isc.SerializableModel {
  added,
  changed,
  removed,

  /// Moved from [ReviewFile.from], its content changed or not.
  renamed,
  unknown;

  static ReviewFileStatus fromJson(String name) {
    switch (name) {
      case 'added':
        return ReviewFileStatus.added;
      case 'changed':
        return ReviewFileStatus.changed;
      case 'removed':
        return ReviewFileStatus.removed;
      case 'renamed':
        return ReviewFileStatus.renamed;
      case 'unknown':
        return ReviewFileStatus.unknown;
      default:
        return ReviewFileStatus.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
