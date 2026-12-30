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

/// How a pull request stands on GitHub (S1006; review.md, *A pull request's
/// own actions stand where each shows*), as the chip after its title says it.
enum PullRequestState implements _isc.SerializableModel {
  open,
  draft,
  merged,

  /// Closed, not merged.
  closed,
  unknown;

  static PullRequestState fromJson(String name) {
    switch (name) {
      case 'open':
        return PullRequestState.open;
      case 'draft':
        return PullRequestState.draft;
      case 'merged':
        return PullRequestState.merged;
      case 'closed':
        return PullRequestState.closed;
      case 'unknown':
        return PullRequestState.unknown;
      default:
        return PullRequestState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
