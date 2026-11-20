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

/// What a worktree of Files' picker is (S132).
enum FilesWorktreeKind implements _isc.SerializableModel {
  /// One of the repository's.
  worktree,

  /// Ruddr's own, under `.ruddr/`, as a review's or a unit's.
  ruddr,

  /// A member's check: detached, or in a folder git ignores.
  check,
  unknown;

  static FilesWorktreeKind fromJson(String name) {
    switch (name) {
      case 'worktree':
        return FilesWorktreeKind.worktree;
      case 'ruddr':
        return FilesWorktreeKind.ruddr;
      case 'check':
        return FilesWorktreeKind.check;
      case 'unknown':
        return FilesWorktreeKind.unknown;
      default:
        return FilesWorktreeKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
