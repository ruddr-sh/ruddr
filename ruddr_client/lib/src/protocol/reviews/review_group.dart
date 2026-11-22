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

/// Where a file or a commit of a review stands, as its list groups them
/// (S115; review.md, Round 2).
enum ReviewGroup implements _isc.SerializableModel {
  /// A thread on its lines whose last word is the agent's, unread.
  waitingOnYou,

  /// Changes of it you haven't marked.
  toReview,

  /// None left.
  reviewed,

  /// Generated code (S160), apart, folded: a generated file, whatever its
  /// marks or notes; a commit of generated code alone until each of its
  /// changes is marked.
  generated,
  unknown;

  static ReviewGroup fromJson(String name) {
    switch (name) {
      case 'waitingOnYou':
        return ReviewGroup.waitingOnYou;
      case 'toReview':
        return ReviewGroup.toReview;
      case 'reviewed':
        return ReviewGroup.reviewed;
      case 'generated':
        return ReviewGroup.generated;
      case 'unknown':
        return ReviewGroup.unknown;
      default:
        return ReviewGroup.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
