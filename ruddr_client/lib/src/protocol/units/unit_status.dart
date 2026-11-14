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

/// Where a unit stands (S79): in its member's queue, worked on, in review
/// (a light unit's at the coordinator's gate), back with its findings,
/// passed, parked as the owner's question, held, landed or dropped.
enum UnitStatus implements _isc.SerializableModel {
  queued,
  working,
  review,
  fixing,
  passed,
  parked,
  held,
  landed,
  dropped;

  static UnitStatus fromJson(String name) {
    switch (name) {
      case 'queued':
        return UnitStatus.queued;
      case 'working':
        return UnitStatus.working;
      case 'review':
        return UnitStatus.review;
      case 'fixing':
        return UnitStatus.fixing;
      case 'passed':
        return UnitStatus.passed;
      case 'parked':
        return UnitStatus.parked;
      case 'held':
        return UnitStatus.held;
      case 'landed':
        return UnitStatus.landed;
      case 'dropped':
        return UnitStatus.dropped;
      default:
        return UnitStatus.queued;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
