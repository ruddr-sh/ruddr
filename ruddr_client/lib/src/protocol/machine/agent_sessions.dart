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

/// An agent's sessions for a project on disk (S180; disk.md): what its
/// transcripts take there, as each agent keeps them. Generic in place of
/// ProjectDisk's claudeSessions and codexSessions, which stay filled.
abstract class AgentSessions
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentSessions._({
    required this.agent,
    this.bytes,
  });

  factory AgentSessions({
    required _i36msw6e.AgentKind agent,
    int? bytes,
  }) = _AgentSessionsImpl;

  factory AgentSessions.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentSessions(
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      bytes: jsonSerialization['bytes'] as int?,
    );
  }

  _i36msw6e.AgentKind agent;

  /// Its transcripts' bytes for the project's folders; null when its
  /// store couldn't be read.
  int? bytes;

  /// Returns a shallow copy of this [AgentSessions]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentSessions copyWith({
    _i36msw6e.AgentKind? agent,
    int? bytes,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentSessions',
      'agent': agent.toJson(),
      if (bytes != null) 'bytes': bytes,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentSessions',
      'agent': agent.toJson(),
      if (bytes != null) 'bytes': bytes,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentSessionsImpl extends AgentSessions {
  _AgentSessionsImpl({
    required _i36msw6e.AgentKind agent,
    int? bytes,
  }) : super._(
         agent: agent,
         bytes: bytes,
       );

  /// Returns a shallow copy of this [AgentSessions]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentSessions copyWith({
    _i36msw6e.AgentKind? agent,
    Object? bytes = _Undefined,
  }) {
    return AgentSessions(
      agent: agent ?? this.agent,
      bytes: bytes is int? ? bytes : this.bytes,
    );
  }
}
