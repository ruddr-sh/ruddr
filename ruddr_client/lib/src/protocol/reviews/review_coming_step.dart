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

/// What of a review's code Ruddr brings in now (S875).
enum ReviewComingStep implements _isc.SerializableModel {
  /// Git fetches a PR's head and its base branch.
  fetch,

  /// Git reads its files, its commits and its changes.
  files,

  /// The folder its languages read its head in is made.
  folder,

  /// The packages of its files are prepared there.
  packages,

  /// All of it is there.
  ready,
  unknown;

  static ReviewComingStep fromJson(String name) {
    switch (name) {
      case 'fetch':
        return ReviewComingStep.fetch;
      case 'files':
        return ReviewComingStep.files;
      case 'folder':
        return ReviewComingStep.folder;
      case 'packages':
        return ReviewComingStep.packages;
      case 'ready':
        return ReviewComingStep.ready;
      case 'unknown':
        return ReviewComingStep.unknown;
      default:
        return ReviewComingStep.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
