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

/// What a project's PRs' event tells (S556).
enum PullRequestEventKind implements _isc.SerializableModel {
  snapshot,
  changed,
  removed,

  /// The PRs the snapshot sent are each read from GitHub now: the
  /// stream's first reading ended, so an empty lane is known to be one.
  /// Once, after each snapshot.
  read,

  /// Each read of GitHub that ends, reached or not, as the issues' reach
  /// (S672).
  reach,
  unknown;

  static PullRequestEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return PullRequestEventKind.snapshot;
      case 'changed':
        return PullRequestEventKind.changed;
      case 'removed':
        return PullRequestEventKind.removed;
      case 'read':
        return PullRequestEventKind.read;
      case 'reach':
        return PullRequestEventKind.reach;
      case 'unknown':
        return PullRequestEventKind.unknown;
      default:
        return PullRequestEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
