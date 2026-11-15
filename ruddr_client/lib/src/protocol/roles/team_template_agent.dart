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

/// One agent of a team template (S101; agents.md, Templates): its role,
/// and what it runs on, its role's unless given here; a member's name, its
/// handle in the team (SPEC §20), else its role's, numbered when taken.
abstract class TeamTemplateAgent
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TeamTemplateAgent._({
    this.name,
    this.role,
    this.agent,
    this.model,
    this.effort,
    this.avatarSeed,
  });

  factory TeamTemplateAgent({
    String? name,
    String? role,
    _i36msw6e.AgentKind? agent,
    String? model,
    String? effort,
    String? avatarSeed,
  }) = _TeamTemplateAgentImpl;

  factory TeamTemplateAgent.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamTemplateAgent(
      name: jsonSerialization['name'] as String?,
      role: jsonSerialization['role'] as String?,
      agent: jsonSerialization['agent'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson(
              (jsonSerialization['agent'] as String),
            ),
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
    );
  }

  String? name;

  /// Its role, by name; none for a coordinator with no role.
  String? role;

  _i36msw6e.AgentKind? agent;

  String? model;

  String? effort;

  /// The face New team's sheet showed it with (S108; agents.md,
  /// Templates), its chat's from the start; else one drawn as a new chat's.
  /// The sheet's, for one start: a template's file never keeps it.
  String? avatarSeed;

  /// Returns a shallow copy of this [TeamTemplateAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TeamTemplateAgent copyWith({
    String? name,
    String? role,
    _i36msw6e.AgentKind? agent,
    String? model,
    String? effort,
    String? avatarSeed,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamTemplateAgent',
      if (name != null) 'name': name,
      if (role != null) 'role': role,
      if (agent != null) 'agent': agent?.toJson(),
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamTemplateAgent',
      if (name != null) 'name': name,
      if (role != null) 'role': role,
      if (agent != null) 'agent': agent?.toJson(),
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TeamTemplateAgentImpl extends TeamTemplateAgent {
  _TeamTemplateAgentImpl({
    String? name,
    String? role,
    _i36msw6e.AgentKind? agent,
    String? model,
    String? effort,
    String? avatarSeed,
  }) : super._(
         name: name,
         role: role,
         agent: agent,
         model: model,
         effort: effort,
         avatarSeed: avatarSeed,
       );

  /// Returns a shallow copy of this [TeamTemplateAgent]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TeamTemplateAgent copyWith({
    Object? name = _Undefined,
    Object? role = _Undefined,
    Object? agent = _Undefined,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? avatarSeed = _Undefined,
  }) {
    return TeamTemplateAgent(
      name: name is String? ? name : this.name,
      role: role is String? ? role : this.role,
      agent: agent is _i36msw6e.AgentKind? ? agent : this.agent,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      avatarSeed: avatarSeed is String? ? avatarSeed : this.avatarSeed,
    );
  }
}
