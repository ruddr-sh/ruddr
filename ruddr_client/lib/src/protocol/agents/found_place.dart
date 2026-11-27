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

/// Where a found session runs, read from its process (S100; agents.md, A
/// first start shows your running agents), or Orca's worktree it's kept
/// in, running or not (S123).
enum FoundPlace implements _isc.SerializableModel {
  /// A terminal of herdr's, one hc runs that the app didn't launch.
  herdr,

  /// A worktree Orca keeps, as its CLI lists them: a linked one, where it
  /// runs or not (S123).
  orca,

  /// Codex Desktop, whose daemon holds the thread.
  codexDesktop,

  /// A terminal of your own.
  terminal,

  /// The agent's own desktop app, whose daemon holds the session (S180):
  /// FoundAgent.where's, with the agent its kind; `place` says
  /// codexDesktop for Codex's.
  desktop,
  unknown;

  static FoundPlace fromJson(String name) {
    switch (name) {
      case 'herdr':
        return FoundPlace.herdr;
      case 'orca':
        return FoundPlace.orca;
      case 'codexDesktop':
        return FoundPlace.codexDesktop;
      case 'terminal':
        return FoundPlace.terminal;
      case 'desktop':
        return FoundPlace.desktop;
      case 'unknown':
        return FoundPlace.unknown;
      default:
        return FoundPlace.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
