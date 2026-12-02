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

/// What a review reads (S115; review.md, Built in Ruddr).
enum ReviewSource implements _isc.SerializableModel {
  /// A chat's work (S130): each folder it worked in holding changes of
  /// its own, its branch's commits beyond its base and what isn't
  /// committed yet, read in the folder itself.
  branch,

  /// A pull request on GitHub, by its URL: its head, base and commits
  /// through gh, its code fetched into the server's clone.
  pr,

  /// A coordinator's team's work (S131): each unit not landed with a
  /// patch, its latest round applied at its base, and what landed on the
  /// coordinator's branch beyond its default branch.
  team,

  /// A local branch a chat named (S283; review.md, Any branch opens as a
  /// review, from any chat): of any repository, by its name, or the one
  /// checked out where `--repo` points; its commits beyond its base, and
  /// what isn't committed where it's checked out.
  local,
  unknown;

  static ReviewSource fromJson(String name) {
    switch (name) {
      case 'branch':
        return ReviewSource.branch;
      case 'pr':
        return ReviewSource.pr;
      case 'team':
        return ReviewSource.team;
      case 'local':
        return ReviewSource.local;
      case 'unknown':
        return ReviewSource.unknown;
      default:
        return ReviewSource.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
