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
import 'package:ruddr_client/src/protocol/protocol.dart' as _iiuo4gst;
import 'package:serverpod_client/serverpod_client.dart' as _isc;
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/runs_on.dart' as _iqoq7scq;

/// Where a chat moved to another agent (S650; other-agents.md, *A chat
/// moves to another agent*): "Switched from Claude to `Codex` · sol,
/// high". [from] wrote what's above it, and [to] what's below.
@_isc.immutable
abstract class AgentSwitch
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const AgentSwitch._({
    required this.from,
    required this.to,
    this.runsOn,
  });

  const factory AgentSwitch({
    required _i36msw6e.AgentKind from,
    required _i36msw6e.AgentKind to,
    _iqoq7scq.RunsOn? runsOn,
  }) = _AgentSwitchImpl;

  factory AgentSwitch.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentSwitch(
      from: _i36msw6e.AgentKind.fromJson((jsonSerialization['from'] as String)),
      to: _i36msw6e.AgentKind.fromJson((jsonSerialization['to'] as String)),
      runsOn: jsonSerialization['runsOn'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['runsOn'],
            ),
    );
  }

  final _i36msw6e.AgentKind from;

  final _i36msw6e.AgentKind to;

  /// What [to] runs on as it takes the chat, the model by its name; null
  /// where it isn't known.
  final _iqoq7scq.RunsOn? runsOn;

  /// Returns a shallow copy of this [AgentSwitch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentSwitch copyWith({
    _i36msw6e.AgentKind? from,
    _i36msw6e.AgentKind? to,
    _iqoq7scq.RunsOn? runsOn = const _UndefinedAgentSwitch$runsOn(),
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is AgentSwitch &&
            (identical(
                  other.from,
                  from,
                ) ||
                other.from == from) &&
            (identical(
                  other.to,
                  to,
                ) ||
                other.to == to) &&
            (identical(
                  other.runsOn,
                  runsOn,
                ) ||
                other.runsOn == runsOn);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      from,
      to,
      runsOn,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentSwitch',
      'from': from.toJson(),
      'to': to.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentSwitch',
      'from': from.toJson(),
      'to': to.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _UndefinedAgentSwitch$runsOn extends _isc.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedAgentSwitch$runsOn();
}

class _AgentSwitchImpl extends AgentSwitch {
  const _AgentSwitchImpl({
    required _i36msw6e.AgentKind from,
    required _i36msw6e.AgentKind to,
    _iqoq7scq.RunsOn? runsOn,
  }) : super._(
         from: from,
         to: to,
         runsOn: runsOn,
       );

  /// Returns a shallow copy of this [AgentSwitch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentSwitch copyWith({
    _i36msw6e.AgentKind? from,
    _i36msw6e.AgentKind? to,
    _iqoq7scq.RunsOn? runsOn = const _UndefinedAgentSwitch$runsOn(),
  }) {
    return AgentSwitch(
      from: from ?? this.from,
      to: to ?? this.to,
      runsOn: runsOn is _isc.UndefinedSentinel
          ? this.runsOn?.copyWith()
          : runsOn,
    );
  }
}
