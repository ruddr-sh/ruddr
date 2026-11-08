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
import '../agents/session_state.dart' as _iz4hbxke;

/// A session of a folder that no chat holds, which can come in (SPEC §8.5).
abstract class AgentSession
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentSession._({
    required this.id,
    this.firstMessage,
    required this.lastActivityAt,
    this.state,
  });

  factory AgentSession({
    required String id,
    String? firstMessage,
    required DateTime lastActivityAt,
    _iz4hbxke.SessionState? state,
  }) = _AgentSessionImpl;

  factory AgentSession.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentSession(
      id: jsonSerialization['id'] as String,
      firstMessage: jsonSerialization['firstMessage'] as String?,
      lastActivityAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['lastActivityAt'],
      ),
      state: jsonSerialization['state'] == null
          ? null
          : _iz4hbxke.SessionState.fromJson(
              (jsonSerialization['state'] as String),
            ),
    );
  }

  /// Claude's session id, or Codex's thread id.
  String id;

  /// Its first message, on one line, at most 200 characters.
  String? firstMessage;

  /// When its transcript was last written.
  DateTime lastActivityAt;

  /// Whether it runs outside the app, for Claude; null for Codex, which
  /// keeps no record of it.
  _iz4hbxke.SessionState? state;

  /// Returns a shallow copy of this [AgentSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentSession copyWith({
    String? id,
    String? firstMessage,
    DateTime? lastActivityAt,
    _iz4hbxke.SessionState? state,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentSession',
      'id': id,
      if (firstMessage != null) 'firstMessage': firstMessage,
      'lastActivityAt': lastActivityAt.toJson(),
      if (state != null) 'state': state?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentSession',
      'id': id,
      if (firstMessage != null) 'firstMessage': firstMessage,
      'lastActivityAt': lastActivityAt.toJson(),
      if (state != null) 'state': state?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentSessionImpl extends AgentSession {
  _AgentSessionImpl({
    required String id,
    String? firstMessage,
    required DateTime lastActivityAt,
    _iz4hbxke.SessionState? state,
  }) : super._(
         id: id,
         firstMessage: firstMessage,
         lastActivityAt: lastActivityAt,
         state: state,
       );

  /// Returns a shallow copy of this [AgentSession]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentSession copyWith({
    String? id,
    Object? firstMessage = _Undefined,
    DateTime? lastActivityAt,
    Object? state = _Undefined,
  }) {
    return AgentSession(
      id: id ?? this.id,
      firstMessage: firstMessage is String? ? firstMessage : this.firstMessage,
      lastActivityAt: lastActivityAt ?? this.lastActivityAt,
      state: state is _iz4hbxke.SessionState? ? state : this.state,
    );
  }
}
