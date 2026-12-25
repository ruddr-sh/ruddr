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
import 'package:serverpod/serverpod.dart' as _is;

/// What kept the code of an agent's review from coming in (S712): which
/// step of bringing it in failed. Its agent is told once for each,
/// whatever git or GitHub said of it, as the same failure can come in new
/// words each time.
enum UnreadCause implements _is.SerializableModel {
  /// gh couldn't read the PR.
  pull,

  /// git couldn't fetch its head and its base branch.
  fetch,

  /// Its head shares no commit with its base branch.
  apart,

  /// git couldn't make its worktree.
  worktree,
  unknown;

  static UnreadCause fromJson(String name) {
    switch (name) {
      case 'pull':
        return UnreadCause.pull;
      case 'fetch':
        return UnreadCause.fetch;
      case 'apart':
        return UnreadCause.apart;
      case 'worktree':
        return UnreadCause.worktree;
      case 'unknown':
        return UnreadCause.unknown;
      default:
        return UnreadCause.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
