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

/// How a chat is on an issue (S1020; [IssueAgent]).
enum IssueAgentHow implements _isc.SerializableModel {
  /// Start gave it the issue.
  started,

  /// It wrote an open pull request of yours that closes it: one of its folders,
  /// as Code's Work keeps them, is on that pull request's branch.
  wrote,

  /// It holds the open review of an open pull request that closes it.
  reviews,
  unknown;

  static IssueAgentHow fromJson(String name) {
    switch (name) {
      case 'started':
        return IssueAgentHow.started;
      case 'wrote':
        return IssueAgentHow.wrote;
      case 'reviews':
        return IssueAgentHow.reviews;
      case 'unknown':
        return IssueAgentHow.unknown;
      default:
        return IssueAgentHow.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
