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

/// What a review did to a test call (S518; review.md, *Tests as
/// sentences*): a test is new, reworded (a title on its path changed),
/// regrouped (the same words in new groups), unchanged or removed; a
/// group or a label new, renamed, unchanged or removed.
enum ReviewTestStatus implements _isc.SerializableModel {
  added,
  reworded,
  regrouped,
  renamed,
  unchanged,
  removed,
  unknown;

  static ReviewTestStatus fromJson(String name) {
    switch (name) {
      case 'added':
        return ReviewTestStatus.added;
      case 'reworded':
        return ReviewTestStatus.reworded;
      case 'regrouped':
        return ReviewTestStatus.regrouped;
      case 'renamed':
        return ReviewTestStatus.renamed;
      case 'unchanged':
        return ReviewTestStatus.unchanged;
      case 'removed':
        return ReviewTestStatus.removed;
      case 'unknown':
        return ReviewTestStatus.unknown;
      default:
        return ReviewTestStatus.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
