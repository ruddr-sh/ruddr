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
import '../agents/agent_kind.dart' as _i36msw6e;
import '../agents/agent_stop.dart' as _idkavrtn;
import '../chats/interruption_cause.dart' as _ip0x67ji;

/// A chat's line of a stop of its agent, once it's over (S747; chat.md),
/// from the server's records (ChatStop), as its card said it: "Stopped on an
/// error", "Its program exited". Every field is nullable (SPEC §12.1).
@_isc.immutable
abstract class StopLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const StopLine._({
    this.kind,
    this.cause,
    this.model,
    this.agentKind,
    this.startLimitSeconds,
  });

  const factory StopLine({
    _idkavrtn.AgentStop? kind,
    _ip0x67ji.InterruptionCause? cause,
    String? model,
    _i36msw6e.AgentKind? agentKind,
    int? startLimitSeconds,
  }) = _StopLineImpl;

  factory StopLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return StopLine(
      kind: jsonSerialization['kind'] == null
          ? null
          : _idkavrtn.AgentStop.fromJson((jsonSerialization['kind'] as String)),
      cause: jsonSerialization['cause'] == null
          ? null
          : _ip0x67ji.InterruptionCause.fromJson(
              (jsonSerialization['cause'] as String),
            ),
      model: jsonSerialization['model'] as String?,
      agentKind: jsonSerialization['agentKind'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['agentKind'] as String),
            ),
      startLimitSeconds: jsonSerialization['startLimitSeconds'] as int?,
    );
  }

  /// Why it stopped; null for one its [cause] says.
  final _idkavrtn.AgentStop? kind;

  /// The interruption that waited for you, for a model its plan leaves out
  /// (S506); null for a stop of its [kind].
  final _ip0x67ji.InterruptionCause? cause;

  /// That model, as the agent names it.
  final String? model;

  /// The agent that stopped, whose name its line says, whatever its chat
  /// runs now (S650).
  final _i36msw6e.AgentKind? agentKind;

  /// How long its start was given, in seconds, for one that told nothing.
  final int? startLimitSeconds;

  /// Returns a shallow copy of this [StopLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StopLine copyWith({
    _idkavrtn.AgentStop? kind,
    _ip0x67ji.InterruptionCause? cause,
    String? model,
    _i36msw6e.AgentKind? agentKind,
    int? startLimitSeconds,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is StopLine &&
            (identical(
                  other.kind,
                  kind,
                ) ||
                other.kind == kind) &&
            (identical(
                  other.cause,
                  cause,
                ) ||
                other.cause == cause) &&
            (identical(
                  other.model,
                  model,
                ) ||
                other.model == model) &&
            (identical(
                  other.agentKind,
                  agentKind,
                ) ||
                other.agentKind == agentKind) &&
            (identical(
                  other.startLimitSeconds,
                  startLimitSeconds,
                ) ||
                other.startLimitSeconds == startLimitSeconds);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      kind,
      cause,
      model,
      agentKind,
      startLimitSeconds,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StopLine',
      if (kind != null) 'kind': kind?.toJson(),
      if (cause != null) 'cause': cause?.toJson(),
      if (model != null) 'model': model,
      if (agentKind != null) 'agentKind': agentKind?.toJson(),
      if (startLimitSeconds != null) 'startLimitSeconds': startLimitSeconds,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StopLine',
      if (kind != null) 'kind': kind?.toJson(),
      if (cause != null) 'cause': cause?.toJson(),
      if (model != null) 'model': model,
      if (agentKind != null) 'agentKind': agentKind?.toJson(),
      if (startLimitSeconds != null) 'startLimitSeconds': startLimitSeconds,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StopLineImpl extends StopLine {
  const _StopLineImpl({
    _idkavrtn.AgentStop? kind,
    _ip0x67ji.InterruptionCause? cause,
    String? model,
    _i36msw6e.AgentKind? agentKind,
    int? startLimitSeconds,
  }) : super._(
         kind: kind,
         cause: cause,
         model: model,
         agentKind: agentKind,
         startLimitSeconds: startLimitSeconds,
       );

  /// Returns a shallow copy of this [StopLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StopLine copyWith({
    Object? kind = _Undefined,
    Object? cause = _Undefined,
    Object? model = _Undefined,
    Object? agentKind = _Undefined,
    Object? startLimitSeconds = _Undefined,
  }) {
    return StopLine(
      kind: kind is _idkavrtn.AgentStop? ? kind : this.kind,
      cause: cause is _ip0x67ji.InterruptionCause? ? cause : this.cause,
      model: model is String? ? model : this.model,
      agentKind: agentKind is _i36msw6e.AgentKind? ? agentKind : this.agentKind,
      startLimitSeconds: startLimitSeconds is int?
          ? startLimitSeconds
          : this.startLimitSeconds,
    );
  }
}
