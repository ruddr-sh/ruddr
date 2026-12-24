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

/// What an [IssuesEvent] tells.
enum IssuesEventKind implements _isc.SerializableModel {
  snapshot,
  changed,
  removed,

  /// A device moved a tab's look ([lookedAt]).
  looked,

  /// Each read of GitHub that ends, reached or not, the one a watch's
  /// opening starts first after its snapshot: that first says an empty
  /// list is known to be one.
  reach,
  unknown;

  static IssuesEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return IssuesEventKind.snapshot;
      case 'changed':
        return IssuesEventKind.changed;
      case 'removed':
        return IssuesEventKind.removed;
      case 'looked':
        return IssuesEventKind.looked;
      case 'reach':
        return IssuesEventKind.reach;
      case 'unknown':
        return IssuesEventKind.unknown;
      default:
        return IssuesEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
