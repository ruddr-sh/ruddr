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

/// What the server's work in a project's folder is (L199), which a rename
/// of the project waits for.
enum FolderWorkKind implements _isc.SerializableModel {
  /// A land of units, from its call to its end, its check included.
  land,

  /// git's work on a unit's review: its done's check, or its review
  /// worktree made or removed; or a PR's or a branch's review worktree.
  review,
  unknown;

  static FolderWorkKind fromJson(String name) {
    switch (name) {
      case 'land':
        return FolderWorkKind.land;
      case 'review':
        return FolderWorkKind.review;
      case 'unknown':
        return FolderWorkKind.unknown;
      default:
        return FolderWorkKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
