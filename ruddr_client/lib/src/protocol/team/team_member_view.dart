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

/// One of the caller's team as `ruddr agent ls` lists it (SPEC §20): a
/// coordinator's members, or a member's coordinator, named `coordinator`,
/// and its siblings.
abstract class TeamMemberView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TeamMemberView._({
    required this.name,
    required this.chatId,
    this.role,
    required this.agentKind,
    required this.state,
    this.message,
  });

  factory TeamMemberView({
    required String name,
    required int chatId,
    String? role,
    required _i36msw6e.AgentKind agentKind,
    required String state,
    String? message,
  }) = _TeamMemberViewImpl;

  factory TeamMemberView.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamMemberView(
      name: jsonSerialization['name'] as String,
      chatId: jsonSerialization['chatId'] as int,
      role: jsonSerialization['role'] as String?,
      agentKind: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agentKind'] as String),
      ),
      state: jsonSerialization['state'] as String,
      message: jsonSerialization['message'] as String?,
    );
  }

  /// Its name in the team.
  String name;

  int chatId;

  /// The role it started in, if any.
  String? role;

  _i36msw6e.AgentKind agentKind;

  /// hc's status word (`idle`, `working`, `done`, `blocked`, `error`),
  /// `starting` before its first, or `ended` once its chat has.
  String state;

  /// Its status message, as hc reports it.
  String? message;

  /// Returns a shallow copy of this [TeamMemberView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TeamMemberView copyWith({
    String? name,
    int? chatId,
    String? role,
    _i36msw6e.AgentKind? agentKind,
    String? state,
    String? message,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamMemberView',
      'name': name,
      'chatId': chatId,
      if (role != null) 'role': role,
      'agentKind': agentKind.toJson(),
      'state': state,
      if (message != null) 'message': message,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamMemberView',
      'name': name,
      'chatId': chatId,
      if (role != null) 'role': role,
      'agentKind': agentKind.toJson(),
      'state': state,
      if (message != null) 'message': message,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TeamMemberViewImpl extends TeamMemberView {
  _TeamMemberViewImpl({
    required String name,
    required int chatId,
    String? role,
    required _i36msw6e.AgentKind agentKind,
    required String state,
    String? message,
  }) : super._(
         name: name,
         chatId: chatId,
         role: role,
         agentKind: agentKind,
         state: state,
         message: message,
       );

  /// Returns a shallow copy of this [TeamMemberView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TeamMemberView copyWith({
    String? name,
    int? chatId,
    Object? role = _Undefined,
    _i36msw6e.AgentKind? agentKind,
    String? state,
    Object? message = _Undefined,
  }) {
    return TeamMemberView(
      name: name ?? this.name,
      chatId: chatId ?? this.chatId,
      role: role is String? ? role : this.role,
      agentKind: agentKind ?? this.agentKind,
      state: state ?? this.state,
      message: message is String? ? message : this.message,
    );
  }
}
