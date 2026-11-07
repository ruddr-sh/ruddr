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

enum FleetEventKind implements _isc.SerializableModel {
  snapshot,
  added,
  changed,
  removed,
  unknown;

  static FleetEventKind fromJson(String name) {
    switch (name) {
      case 'snapshot':
        return FleetEventKind.snapshot;
      case 'added':
        return FleetEventKind.added;
      case 'changed':
        return FleetEventKind.changed;
      case 'removed':
        return FleetEventKind.removed;
      case 'unknown':
        return FleetEventKind.unknown;
      default:
        return FleetEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
