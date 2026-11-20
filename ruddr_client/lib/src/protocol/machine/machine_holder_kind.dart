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

/// What a holder of the machine's memory and CPU is (S143): an agent, the
/// app, its pages' web views, the server with hc, the rest of the system
/// (Windows' apps, or the rest of WSL when it's in the VM), or WSL's cache.
enum MachineHolderKind implements _isc.SerializableModel {
  agent,
  app,
  pages,
  server,
  other,
  cache,
  unknown;

  static MachineHolderKind fromJson(String name) {
    switch (name) {
      case 'agent':
        return MachineHolderKind.agent;
      case 'app':
        return MachineHolderKind.app;
      case 'pages':
        return MachineHolderKind.pages;
      case 'server':
        return MachineHolderKind.server;
      case 'other':
        return MachineHolderKind.other;
      case 'cache':
        return MachineHolderKind.cache;
      case 'unknown':
        return MachineHolderKind.unknown;
      default:
        return MachineHolderKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
