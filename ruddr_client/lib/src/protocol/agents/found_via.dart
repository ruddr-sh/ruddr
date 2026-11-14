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

/// How a found session's folder stands to the repository it's listed
/// under (S100; agents.md, By repository, never by folder).
enum FoundVia implements _isc.SerializableModel {
  /// The repository's main worktree.
  main,

  /// Another worktree of it, found by git's common folder.
  worktree,

  /// A clone of it, found by its remote.
  clone,

  /// A folder in no repository, under the project that holds it.
  folder,
  unknown;

  static FoundVia fromJson(String name) {
    switch (name) {
      case 'main':
        return FoundVia.main;
      case 'worktree':
        return FoundVia.worktree;
      case 'clone':
        return FoundVia.clone;
      case 'folder':
        return FoundVia.folder;
      case 'unknown':
        return FoundVia.unknown;
      default:
        return FoundVia.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
