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

/// A holder's colour on the machine's bar (S143; machine.md, One bar, four
/// colours): your work, Ruddr, other, or held but unused.
enum MachineGroup implements _isc.SerializableModel {
  work,
  ruddr,
  other,
  held,
  unknown;

  static MachineGroup fromJson(String name) {
    switch (name) {
      case 'work':
        return MachineGroup.work;
      case 'ruddr':
        return MachineGroup.ruddr;
      case 'other':
        return MachineGroup.other;
      case 'held':
        return MachineGroup.held;
      case 'unknown':
        return MachineGroup.unknown;
      default:
        return MachineGroup.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
