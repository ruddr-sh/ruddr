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

/// Where a thread its chat's agent answered you in is (S356).
enum AnsweredThreadKind implements _isc.SerializableModel {
  /// A note's thread on a review its chat holds (S115).
  review,

  /// A note's thread on a page its chat holds.
  page,

  /// A decision's thread, whose agent its chat's is.
  decision,
  unknown;

  static AnsweredThreadKind fromJson(String name) {
    switch (name) {
      case 'review':
        return AnsweredThreadKind.review;
      case 'page':
        return AnsweredThreadKind.page;
      case 'decision':
        return AnsweredThreadKind.decision;
      case 'unknown':
        return AnsweredThreadKind.unknown;
      default:
        return AnsweredThreadKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
