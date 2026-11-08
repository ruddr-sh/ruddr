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

/// The agent's status word, as hc reports it (SPEC §7.3). The raw word stays
/// beside it in AgentStatusView.word.
enum AgentState implements _isc.SerializableModel {
  idle,
  working,
  done,
  blocked,
  error,
  unknown;

  static AgentState fromJson(String name) {
    switch (name) {
      case 'idle':
        return AgentState.idle;
      case 'working':
        return AgentState.working;
      case 'done':
        return AgentState.done;
      case 'blocked':
        return AgentState.blocked;
      case 'error':
        return AgentState.error;
      case 'unknown':
        return AgentState.unknown;
      default:
        return AgentState.unknown;
    }
  }

  @override
  String toJson() => name;

  @override
  String toString() => name;
}
