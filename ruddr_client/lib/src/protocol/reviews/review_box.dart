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

/// What a GitHub thread's box writes in a review, by its switch (S492;
/// gh-reply/p1 A; page 88, `design/review/reply.html`): your last choice,
/// which the review keeps, so its next box starts there.
enum ReviewBox implements _isc.SerializableModel {
  /// A note for its agent, here only, as every thread's box writes one
  /// (review/p4 A): a new review's.
  note,

  /// Your reply on GitHub, into your review: the thread's draft, which
  /// Post review sends (`reviews.commentOnGitHub`).
  comment,
  unknown;

  static ReviewBox fromJson(String name) {
    switch (name) {
      case 'note':
        return ReviewBox.note;
      case 'comment':
        return ReviewBox.comment;
      case 'unknown':
        return ReviewBox.unknown;
      default:
        return ReviewBox.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
