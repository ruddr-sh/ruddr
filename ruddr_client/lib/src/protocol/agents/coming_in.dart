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

/// How a session brought in is coming (S100; docs/features/agents.md, No
/// form; SPEC §8.5): where it runs, it waits until it can come in, then
/// it resumes here. A chat's row says it until hc runs its agent here,
/// which starts from then as any does (S693).
enum ComingIn implements _isc.SerializableModel {
  /// Resuming here: hc is about to run its agent.
  loading,

  /// An idle Claude session: stopped where it runs, then resumed here.
  stopping,

  /// A busy Claude session: stopped where it runs once its turn there
  /// ends, then resumed here.
  afterTurn,

  /// A Codex session open elsewhere, as in Codex Desktop: resumed here
  /// once you close it there.
  onceClosed,

  /// Dropped onto a chat still coming in: in as its member once that
  /// chat's agent is.
  afterCoordinator,
  unknown;

  static ComingIn fromJson(String name) {
    switch (name) {
      case 'loading':
        return ComingIn.loading;
      case 'stopping':
        return ComingIn.stopping;
      case 'afterTurn':
        return ComingIn.afterTurn;
      case 'onceClosed':
        return ComingIn.onceClosed;
      case 'afterCoordinator':
        return ComingIn.afterCoordinator;
      case 'unknown':
        return ComingIn.unknown;
      default:
        return ComingIn.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
