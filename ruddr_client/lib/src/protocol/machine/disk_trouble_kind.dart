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

/// What's wrong with your PC's disk (S749; loading.md, A disk that takes no
/// writes).
enum DiskTroubleKind implements _isc.SerializableModel {
  /// It takes writes, but the drive your agents' work stands on has 10 GB
  /// left at most.
  low,

  /// It takes no writes, as it's full: Ruddr goes on by itself once it has
  /// room.
  full,

  /// It takes no writes, for any other reason.
  refuses,
  unknown;

  static DiskTroubleKind fromJson(String name) {
    switch (name) {
      case 'low':
        return DiskTroubleKind.low;
      case 'full':
        return DiskTroubleKind.full;
      case 'refuses':
        return DiskTroubleKind.refuses;
      case 'unknown':
        return DiskTroubleKind.unknown;
      default:
        return DiskTroubleKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
