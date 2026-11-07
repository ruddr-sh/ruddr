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
import '../agents/fleet_event_kind.dart' as _i5kl8bvo;

/// The fleet stream's one envelope (SPEC §12.1): a snapshot first, and again
/// after every resync, then changes.
abstract class FleetEvent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FleetEvent._({
    required this.kind,
    this.agents,
    this.agent,
    this.agentId,
  });

  factory FleetEvent({
    required _i5kl8bvo.FleetEventKind kind,
    List<_i32tk0i2.AgentView>? agents,
    _i32tk0i2.AgentView? agent,
    String? agentId,
  }) = _FleetEventImpl;

  factory FleetEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return FleetEvent(
      kind: _i5kl8bvo.FleetEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      agents: jsonSerialization['agents'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<List<_i32tk0i2.AgentView>>(
              jsonSerialization['agents'],
            ),
      agent: jsonSerialization['agent'] == null
          ? null
          : _ii6av8z2.Protocol().deserialize<_i32tk0i2.AgentView>(
              jsonSerialization['agent'],
            ),
      agentId: jsonSerialization['agentId'] as String?,
    );
  }

  _i5kl8bvo.FleetEventKind kind;

  /// snapshot: every agent.
  List<_i32tk0i2.AgentView>? agents;

  /// added and changed: the agent as it is now.
  _i32tk0i2.AgentView? agent;

  /// removed: the agent that left.
  String? agentId;

  /// Returns a shallow copy of this [FleetEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FleetEvent copyWith({
    _i5kl8bvo.FleetEventKind? kind,
    List<_i32tk0i2.AgentView>? agents =
        const _isc.$UndefinedList<_i32tk0i2.AgentView>(),
    _i32tk0i2.AgentView? agent = const _UndefinedFleetEvent$agent(),
    String? agentId,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FleetEvent',
      'kind': kind.toJson(),
      if (agents != null)
        'agents': agents?.toJson(valueToJson: (v) => v.toJson()),
      if (agent != null) 'agent': agent?.toJson(),
      if (agentId != null) 'agentId': agentId,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FleetEvent',
      'kind': kind.toJson(),
      if (agents != null)
        'agents': agents?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (agent != null) 'agent': agent?.toJsonForProtocol(),
      if (agentId != null) 'agentId': agentId,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedFleetEvent$agent extends _isc.UndefinedSentinel
    implements _i32tk0i2.AgentView {
  const _UndefinedFleetEvent$agent();
}

class _FleetEventImpl extends FleetEvent {
  _FleetEventImpl({
    required _i5kl8bvo.FleetEventKind kind,
    List<_i32tk0i2.AgentView>? agents,
    _i32tk0i2.AgentView? agent,
    String? agentId,
  }) : super._(
         kind: kind,
         agents: agents,
         agent: agent,
         agentId: agentId,
       );

  /// Returns a shallow copy of this [FleetEvent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FleetEvent copyWith({
    _i5kl8bvo.FleetEventKind? kind,
    List<_i32tk0i2.AgentView>? agents =
        const _isc.$UndefinedList<_i32tk0i2.AgentView>(),
    _i32tk0i2.AgentView? agent = const _UndefinedFleetEvent$agent(),
    Object? agentId = _Undefined,
  }) {
    return FleetEvent(
      kind: kind ?? this.kind,
      agents: agents is _isc.UndefinedSentinel
          ? this.agents?.map((e0) => e0.copyWith()).toList()
          : agents,
      agent: agent is _isc.UndefinedSentinel ? this.agent?.copyWith() : agent,
      agentId: agentId is String? ? agentId : this.agentId,
    );
  }
}
