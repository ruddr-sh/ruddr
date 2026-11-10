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

/// Which window a vendor reports: the five hours, the week, or a model's
/// own weekly one.
enum UsageWindowKind implements _isc.SerializableModel {
  fiveHours,
  week,
  model,
  unknown;

  static UsageWindowKind fromJson(String name) {
    switch (name) {
      case 'fiveHours':
        return UsageWindowKind.fiveHours;
      case 'week':
        return UsageWindowKind.week;
      case 'model':
        return UsageWindowKind.model;
      case 'unknown':
        return UsageWindowKind.unknown;
      default:
        return UsageWindowKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
