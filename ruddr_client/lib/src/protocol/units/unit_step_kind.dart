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

/// What a unit's step was (S79).
enum UnitStepKind implements _isc.SerializableModel {
  added,
  started,
  done,
  findings,
  passed,
  parked,
  asked,
  blocked,
  answered,
  held,
  released,
  moved,
  dropped,
  stalled,
  landed,
  unknown;

  static UnitStepKind fromJson(String name) {
    switch (name) {
      case 'added':
        return UnitStepKind.added;
      case 'started':
        return UnitStepKind.started;
      case 'done':
        return UnitStepKind.done;
      case 'findings':
        return UnitStepKind.findings;
      case 'passed':
        return UnitStepKind.passed;
      case 'parked':
        return UnitStepKind.parked;
      case 'asked':
        return UnitStepKind.asked;
      case 'blocked':
        return UnitStepKind.blocked;
      case 'answered':
        return UnitStepKind.answered;
      case 'held':
        return UnitStepKind.held;
      case 'released':
        return UnitStepKind.released;
      case 'moved':
        return UnitStepKind.moved;
      case 'dropped':
        return UnitStepKind.dropped;
      case 'stalled':
        return UnitStepKind.stalled;
      case 'landed':
        return UnitStepKind.landed;
      case 'unknown':
        return UnitStepKind.unknown;
      default:
        return UnitStepKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
