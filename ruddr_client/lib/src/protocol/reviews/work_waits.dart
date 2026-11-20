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

/// Why a row of a project's work waits on you (A115; S131), its Waiting
/// on you group's reason.
enum WorkWaits implements _isc.SerializableModel {
  /// Its agent asked you to look at it (`ruddr review open`) since you
  /// last opened its review.
  ask,

  /// A note's answer in its review is one you haven't read.
  answer,
  unknown;

  static WorkWaits fromJson(String name) {
    switch (name) {
      case 'ask':
        return WorkWaits.ask;
      case 'answer':
        return WorkWaits.answer;
      case 'unknown':
        return WorkWaits.unknown;
      default:
        return WorkWaits.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
