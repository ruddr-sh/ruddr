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

/// What an [UnpostedRow] holds of yours to post on GitHub (S709;
/// github.md, *What you haven't posted*).
enum UnpostedKind implements _isc.SerializableModel {
  /// Your review of a PR: comments, replies in GitHub's threads, its
  /// summary, or one begun on GitHub.
  review,

  /// Your reply to an issue.
  reply,
  unknown;

  static UnpostedKind fromJson(String name) {
    switch (name) {
      case 'review':
        return UnpostedKind.review;
      case 'reply':
        return UnpostedKind.reply;
      case 'unknown':
        return UnpostedKind.unknown;
      default:
        return UnpostedKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
