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

/// What an agent's ask to be woken waits for (S157): a unit's land to end,
/// another agent to rest, a set time to come (S297), or a try of its
/// folder's tests on GitHub to end (S679). `review` waits for nothing: its
/// line, that a review of its can't be read, is owed as it's written
/// (S712).
enum WakeKind implements _isc.SerializableModel {
  land,
  rest,
  time,
  tests,
  review,
  unknown;

  static WakeKind fromJson(String name) {
    switch (name) {
      case 'land':
        return WakeKind.land;
      case 'rest':
        return WakeKind.rest;
      case 'time':
        return WakeKind.time;
      case 'tests':
        return WakeKind.tests;
      case 'review':
        return WakeKind.review;
      case 'unknown':
        return WakeKind.unknown;
      default:
        return WakeKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
