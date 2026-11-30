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

/// What an item of a PR's Conversation is (S258).
enum ReviewTalkKind implements _isc.SerializableModel {
  /// The PR's description, first.
  description,

  /// A comment on its Conversation.
  comment,

  /// A review submitted, with its verdict.
  review,

  /// Commits pushed, those one after another between two other items.
  push,

  /// A force push of its branch, by its actor.
  forcePush,
  unknown;

  static ReviewTalkKind fromJson(String name) {
    switch (name) {
      case 'description':
        return ReviewTalkKind.description;
      case 'comment':
        return ReviewTalkKind.comment;
      case 'review':
        return ReviewTalkKind.review;
      case 'push':
        return ReviewTalkKind.push;
      case 'forcePush':
        return ReviewTalkKind.forcePush;
      case 'unknown':
        return ReviewTalkKind.unknown;
      default:
        return ReviewTalkKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
