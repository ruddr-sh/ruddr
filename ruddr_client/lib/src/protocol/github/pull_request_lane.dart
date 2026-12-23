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

/// The lane of a project's PRs view a pull request stands in (github.md,
/// *Bots follow their association, except dependabot*; the GitHub page's
/// Collaborators, rules 1 and 2).
enum PullRequestLane implements _isc.SerializableModel {
  /// Its author is a MEMBER, OWNER or COLLABORATOR of the repository, or
  /// a login on your Collaborators list, dependabot among them.
  collaborators,

  /// Everyone else's, Copilot's among them.
  community,
  unknown;

  static PullRequestLane fromJson(String name) {
    switch (name) {
      case 'collaborators':
        return PullRequestLane.collaborators;
      case 'community':
        return PullRequestLane.community;
      case 'unknown':
        return PullRequestLane.unknown;
      default:
        return PullRequestLane.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
