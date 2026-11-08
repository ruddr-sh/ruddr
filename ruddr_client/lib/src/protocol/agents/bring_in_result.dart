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
import 'package:command_client/src/protocol/protocol.dart' as _ii6av8z2;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/agent_view.dart' as _i32tk0i2;
import '../agents/bring_in_outcome.dart' as _ikfrlpq4;

/// What bringing a session in did, and the agent of the chat that has it
/// (SPEC §8.5).
abstract class BringInResult
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  BringInResult._({
    required this.outcome,
    required this.agent,
  });

  factory BringInResult({
    required _ikfrlpq4.BringInOutcome outcome,
    required _i32tk0i2.AgentView agent,
  }) = _BringInResultImpl;

  factory BringInResult.fromJson(Map<String, dynamic> jsonSerialization) {
    return BringInResult(
      outcome: _ikfrlpq4.BringInOutcome.fromJson(
        (jsonSerialization['outcome'] as String),
      ),
      agent: _ii6av8z2.Protocol().deserialize<_i32tk0i2.AgentView>(
        jsonSerialization['agent'],
      ),
    );
  }

  _ikfrlpq4.BringInOutcome outcome;

  _i32tk0i2.AgentView agent;

  /// Returns a shallow copy of this [BringInResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  BringInResult copyWith({
    _ikfrlpq4.BringInOutcome? outcome,
    _i32tk0i2.AgentView? agent,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'BringInResult',
      'outcome': outcome.toJson(),
      'agent': agent.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'BringInResult',
      'outcome': outcome.toJson(),
      'agent': agent.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _BringInResultImpl extends BringInResult {
  _BringInResultImpl({
    required _ikfrlpq4.BringInOutcome outcome,
    required _i32tk0i2.AgentView agent,
  }) : super._(
         outcome: outcome,
         agent: agent,
       );

  /// Returns a shallow copy of this [BringInResult]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  BringInResult copyWith({
    _ikfrlpq4.BringInOutcome? outcome,
    _i32tk0i2.AgentView? agent,
  }) {
    return BringInResult(
      outcome: outcome ?? this.outcome,
      agent: agent ?? this.agent.copyWith(),
    );
  }
}
