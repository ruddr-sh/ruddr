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

/// How a check stands on the branch a PR goes into (S970).
enum ReviewCheckOnBase implements _isc.SerializableModel {
  passed,

  /// So the PR's change isn't what broke it.
  failed,

  /// No check of its name passed or failed there.
  notThere,
  unknown;

  static ReviewCheckOnBase fromJson(String name) {
    switch (name) {
      case 'passed':
        return ReviewCheckOnBase.passed;
      case 'failed':
        return ReviewCheckOnBase.failed;
      case 'notThere':
        return ReviewCheckOnBase.notThere;
      case 'unknown':
        return ReviewCheckOnBase.unknown;
      default:
        return ReviewCheckOnBase.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
