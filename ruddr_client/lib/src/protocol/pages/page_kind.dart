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

/// What a page is (S115): its agent's own file, or a review of its chat,
/// which has no file (review.md, Built in Ruddr).
enum PageKind implements _isc.SerializableModel {
  /// Its agent's file in its repository, put on its chat by
  /// `ruddr page open`, a version of it each publish.
  file,

  /// A review of a chat's branch or a PR (S115): its files and commits,
  /// read from git and gh, its row's `review` beside it; it has no file
  /// and no versions, and its notes are on lines.
  review,

  /// An issue's (S591; github.md, *An issue, opened*), of its project's
  /// repository on GitHub: your notes on the words of its post and its
  /// comments, and on the whole issue; it has no file and no versions.
  issue,
  unknown;

  static PageKind fromJson(String name) {
    switch (name) {
      case 'file':
        return PageKind.file;
      case 'review':
        return PageKind.review;
      case 'issue':
        return PageKind.issue;
      case 'unknown':
        return PageKind.unknown;
      default:
        return PageKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
