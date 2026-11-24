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

/// What a part of a worktree on the disk is (S163; machine.md, A
/// worktree's parts): the team's scratch, what its builds leave, its
/// tools' caches, as the folders' table names them (`ecosystems.dart`),
/// its source, what git neither tracks nor ignores, the rest git
/// ignores, and a project's own folder's git history.
enum DiskPartKind implements _isc.SerializableModel {
  /// The team's scratch, `.ruddr/scratch/`, and `.fidelity` while it's
  /// there.
  scratch,

  /// What builds leave, as `build`, `target` or `dist`.
  buildOutputs,

  /// Tools' caches, as `.dart_tool`, `node_modules` or `.venv`.
  toolCaches,

  /// What git tracks.
  source,

  /// What git neither tracks nor ignores, as a new file not added yet or
  /// an export.
  untracked,

  /// What git ignores that the table doesn't know.
  otherIgnored,

  /// A project's own folder's `.git`.
  gitHistory,
  unknown;

  static DiskPartKind fromJson(String name) {
    switch (name) {
      case 'scratch':
        return DiskPartKind.scratch;
      case 'buildOutputs':
        return DiskPartKind.buildOutputs;
      case 'toolCaches':
        return DiskPartKind.toolCaches;
      case 'source':
        return DiskPartKind.source;
      case 'untracked':
        return DiskPartKind.untracked;
      case 'otherIgnored':
        return DiskPartKind.otherIgnored;
      case 'gitHistory':
        return DiskPartKind.gitHistory;
      case 'unknown':
        return DiskPartKind.unknown;
      default:
        return DiskPartKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
