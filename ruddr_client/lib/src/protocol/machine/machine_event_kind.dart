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

/// What a machine event tells.
enum MachineEventKind implements _isc.SerializableModel {
  reading,

  /// The server is restarting, as it stops (S301; startup.md, A planned
  /// stop says so): its streams end next, and the app keeps what it shows
  /// until the server is back.
  restarting,

  /// The computer goes to sleep now (S892; loading.md, Your computer
  /// asleep), since [MachineEvent.sleepsAt]. No reading follows on this
  /// stream until it's awake, so the next one, or a new stream's first, says
  /// it's back.
  sleeping,
  unknown;

  static MachineEventKind fromJson(String name) {
    switch (name) {
      case 'reading':
        return MachineEventKind.reading;
      case 'restarting':
        return MachineEventKind.restarting;
      case 'sleeping':
        return MachineEventKind.sleeping;
      case 'unknown':
        return MachineEventKind.unknown;
      default:
        return MachineEventKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
