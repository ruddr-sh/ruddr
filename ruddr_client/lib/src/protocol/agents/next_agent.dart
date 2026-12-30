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

/// Another agent picked to take a chat over with its next message (S650;
/// other-agents.md, *A chat moves to another agent*; handover/p1 A): it
/// waits with the chat, on every device and across a restart, and starts
/// nothing until a message goes.
@_isc.immutable
abstract class NextAgent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const NextAgent._({
    required this.agentKind,
    this.runsOn,
    this.model,
    this.modelId,
    this.effort,
    this.role,
    this.subscription,
  });

  const factory NextAgent({
    required _i36msw6e.AgentKind agentKind,
    _iqoq7scq.RunsOn? runsOn,
    String? model,
    String? modelId,
    String? effort,
    String? role,
    String? subscription,
  }) = _NextAgentImpl;

  factory NextAgent.fromJson(Map<String, dynamic> jsonSerialization) {
    return NextAgent(
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      runsOn: jsonSerialization['runsOn'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iqoq7scq.RunsOn>(
              jsonSerialization['runsOn'],
            ),
      model: jsonSerialization['model'] as String?,
      modelId: jsonSerialization['modelId'] as String?,
      effort: jsonSerialization['effort'] as String?,
      role: jsonSerialization['role'] as String?,
      subscription: jsonSerialization['subscription'] as String?,
    );
  }

  final _i36msw6e.AgentKind agentKind;

  /// Its model, by its name in its agent's list, and its effort, both
  /// named. What a pick leaves out, both or one, the server chooses (the
  /// coordinator's answer): what that agent kept, for one the chat had,
  /// else what a new chat of it starts on, its role's or its own default.
  /// The row names them, null while either isn't known.
  final _iqoq7scq.RunsOn? runsOn;

  /// One of the two named alone (A526), [runsOn] null, as a new chat's
  /// launch takes each: a pick's model, by its id or its name, or its
  /// effort; on the row, the one known, its model by its name and
  /// [modelId]. The other is what its agent starts on by itself, which
  /// nobody knows yet.
  final String? model;

  final String? modelId;

  final String? effort;

  /// The role it runs in, by its name, the chat's own unless you picked
  /// another; null for none.
  final String? role;

  /// The subscription it runs on, by its name as Machine lists it, Main's
  /// `Main`; null for an agent that takes none. A pick that leaves it out
  /// has the server choose: the one that agent kept, for one the chat
  /// had, else as for a new chat (limits/p2 A), and the row names the one
  /// it chose.
  final String? subscription;

  /// Returns a shallow copy of this [NextAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NextAgent copyWith({
    _i36msw6e.AgentKind? agentKind,
    _iqoq7scq.RunsOn? runsOn = const _UndefinedNextAgent$runsOn(),
    String? model,
    String? modelId,
    String? effort,
    String? role,
    String? subscription,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is NextAgent &&
            (identical(
                  other.agentKind,
                  agentKind,
                ) ||
                other.agentKind == agentKind) &&
            (identical(
                  other.runsOn,
                  runsOn,
                ) ||
                other.runsOn == runsOn) &&
            (identical(
                  other.model,
                  model,
                ) ||
                other.model == model) &&
            (identical(
                  other.modelId,
                  modelId,
                ) ||
                other.modelId == modelId) &&
            (identical(
                  other.effort,
                  effort,
                ) ||
                other.effort == effort) &&
            (identical(
                  other.role,
                  role,
                ) ||
                other.role == role) &&
            (identical(
                  other.subscription,
                  subscription,
                ) ||
                other.subscription == subscription);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      agentKind,
      runsOn,
      model,
      modelId,
      effort,
      role,
      subscription,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NextAgent',
      'agentKind': agentKind.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJson(),
      if (model != null) 'model': model,
      if (modelId != null) 'modelId': modelId,
      if (effort != null) 'effort': effort,
      if (role != null) 'role': role,
      if (subscription != null) 'subscription': subscription,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NextAgent',
      'agentKind': agentKind.toJson(),
      if (runsOn != null) 'runsOn': runsOn?.toJsonForProtocol(),
      if (model != null) 'model': model,
      if (modelId != null) 'modelId': modelId,
      if (effort != null) 'effort': effort,
      if (role != null) 'role': role,
      if (subscription != null) 'subscription': subscription,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedNextAgent$runsOn extends _isc.UndefinedSentinel
    implements _iqoq7scq.RunsOn {
  const _UndefinedNextAgent$runsOn();
}

class _NextAgentImpl extends NextAgent {
  const _NextAgentImpl({
    required _i36msw6e.AgentKind agentKind,
    _iqoq7scq.RunsOn? runsOn,
    String? model,
    String? modelId,
    String? effort,
    String? role,
    String? subscription,
  }) : super._(
         agentKind: agentKind,
         runsOn: runsOn,
         model: model,
         modelId: modelId,
         effort: effort,
         role: role,
         subscription: subscription,
       );

  /// Returns a shallow copy of this [NextAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NextAgent copyWith({
    _i36msw6e.AgentKind? agentKind,
    _iqoq7scq.RunsOn? runsOn = const _UndefinedNextAgent$runsOn(),
    Object? model = _Undefined,
    Object? modelId = _Undefined,
    Object? effort = _Undefined,
    Object? role = _Undefined,
    Object? subscription = _Undefined,
  }) {
    return NextAgent(
      agentKind: agentKind ?? this.agentKind,
      runsOn: runsOn is _isc.UndefinedSentinel
          ? this.runsOn?.copyWith()
          : runsOn,
      model: model is String? ? model : this.model,
      modelId: modelId is String? ? modelId : this.modelId,
      effort: effort is String? ? effort : this.effort,
      role: role is String? ? role : this.role,
      subscription: subscription is String? ? subscription : this.subscription,
    );
  }
}
