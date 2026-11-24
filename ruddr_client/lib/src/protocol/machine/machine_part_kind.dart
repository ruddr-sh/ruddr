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

/// What a part of a holder of the machine's memory and CPU is (S163;
/// machine.md, An agent's parts, Server and hc's parts): an agent's own
/// process, the server's or hc's, or what they run, by kind, as the
/// runners' table names it (`ecosystems.dart`): tests, builds, language
/// servers, the agents' tools, Ruddr's land checks, and the rest.
enum MachinePartKind implements _isc.SerializableModel {
  /// The agent's own process, Claude's or Codex's.
  agent,

  /// Tests, as `flutter test`, `pytest` or `cargo test` run them.
  tests,

  /// Builds, as `flutter build`, `cargo build` or Gradle's run them.
  builds,

  /// Language servers, as the Dart analysis server, `tsserver` or `gopls`.
  languageServers,

  /// The agents' tools: `git`, `dart`, `node`, `python`, the shell.
  tools,

  /// Ruddr's land checks, what a land runs before it commits.
  landChecks,

  /// The server's own process.
  server,

  /// hc's core and holders.
  hc,

  /// What none of the others is.
  other,
  unknown;

  static MachinePartKind fromJson(String name) {
    switch (name) {
      case 'agent':
        return MachinePartKind.agent;
      case 'tests':
        return MachinePartKind.tests;
      case 'builds':
        return MachinePartKind.builds;
      case 'languageServers':
        return MachinePartKind.languageServers;
      case 'tools':
        return MachinePartKind.tools;
      case 'landChecks':
        return MachinePartKind.landChecks;
      case 'server':
        return MachinePartKind.server;
      case 'hc':
        return MachinePartKind.hc;
      case 'other':
        return MachinePartKind.other;
      case 'unknown':
        return MachinePartKind.unknown;
      default:
        return MachinePartKind.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
