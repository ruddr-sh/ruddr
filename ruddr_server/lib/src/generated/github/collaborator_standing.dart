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

/// Where your Collaborators list stands a login (S556; the GitHub page's
/// Collaborators list, rules 1 and 2), against what GitHub's author
/// association, and dependabot's start on the list, would stand it.
enum CollaboratorStanding implements _is.SerializableModel {
  /// You added it: its PRs stand in Collaborators.
  added,

  /// You moved it to Community, a member, or dependabot taken off: its
  /// PRs stand in Community.
  community,
  unknown;

  static CollaboratorStanding fromJson(String name) {
    switch (name) {
      case 'added':
        return CollaboratorStanding.added;
      case 'community':
        return CollaboratorStanding.community;
      case 'unknown':
        return CollaboratorStanding.unknown;
      default:
        return CollaboratorStanding.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
