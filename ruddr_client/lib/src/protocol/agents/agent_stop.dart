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

/// Why an agent stopped (shell page, failed): an error, an exit, a start
/// that told nothing for as long as one is given (S677), or its own dialog:
/// a block no Allow? answers, as its own question, one it starts with too, a
/// sign-in or Codex's permission (S213), or Claude's own dialog after an
/// Allow? went unanswered.
enum AgentStop implements _isc.SerializableModel {
  error,
  exited,
  noStatus,
  ownDialog,
  unknown;

  static AgentStop fromJson(String name) {
    switch (name) {
      case 'error':
        return AgentStop.error;
      case 'exited':
        return AgentStop.exited;
      case 'noStatus':
        return AgentStop.noStatus;
      case 'ownDialog':
        return AgentStop.ownDialog;
      case 'unknown':
        return AgentStop.unknown;
      default:
        return AgentStop.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
