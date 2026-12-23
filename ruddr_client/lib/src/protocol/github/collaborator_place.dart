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

/// Where a login stands on a project's Collaborators list (the GitHub
/// page's Collaborators, rules 1 and 2; design page 98's sheet).
enum CollaboratorPlace implements _isc.SerializableModel {
  /// GitHub's author association lists it, MEMBER, OWNER or COLLABORATOR,
  /// with open pull requests, under From GitHub, until you remove it from
  /// collaborators, which takes it off the list and its pull requests to
  /// Community.
  fromGitHub,

  /// A login you added, under Added by you, dependabot from the start and
  /// a member you removed once you add it back, whose pull requests go to
  /// Collaborators until you remove it, which sends them back.
  added,
  unknown;

  static CollaboratorPlace fromJson(String name) {
    switch (name) {
      case 'fromGitHub':
        return CollaboratorPlace.fromGitHub;
      case 'added':
        return CollaboratorPlace.added;
      case 'unknown':
        return CollaboratorPlace.unknown;
      default:
        return CollaboratorPlace.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
