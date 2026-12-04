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

/// How a review closed (S291; review.md, A PR's review closes with its
/// PR): its head followed no more, Work's row of it under Reviewed while
/// it holds your notes.
enum ReviewClose implements _isc.SerializableModel {
  /// Its PR merged, as gh's read found it.
  merged,

  /// Its PR closed unmerged, as gh's read found it; or its agent closed
  /// it, a branch's review that's done (`ruddr review close`).
  closed,
  unknown;

  static ReviewClose fromJson(String name) {
    switch (name) {
      case 'merged':
        return ReviewClose.merged;
      case 'closed':
        return ReviewClose.closed;
      case 'unknown':
        return ReviewClose.unknown;
      default:
        return ReviewClose.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
