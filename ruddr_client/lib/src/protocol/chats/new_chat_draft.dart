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

/// What a new chat you haven't started was set to (S748), as its draft
/// keeps it beside its words, so that its row stands on your other devices
/// and opens there as you left it: each as you picked it, which the server
/// keeps and reads nothing of, null for one you didn't pick.
abstract class NewChatDraft
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  NewChatDraft._({
    this.projectId,
    this.cwd,
    this.kind,
    this.kindChosen,
    this.role,
    this.roleChosen,
    this.model,
    this.effort,
    this.avatarSeed,
    this.name,
  });

  factory NewChatDraft({
    int? projectId,
    String? cwd,
    _i36msw6e.AgentKind? kind,
    bool? kindChosen,
    String? role,
    bool? roleChosen,
    String? model,
    String? effort,
    String? avatarSeed,
    String? name,
  }) = _NewChatDraftImpl;

  factory NewChatDraft.fromJson(Map<String, dynamic> jsonSerialization) {
    return NewChatDraft(
      projectId: jsonSerialization['projectId'] as int?,
      cwd: jsonSerialization['cwd'] as String?,
      kind: jsonSerialization['kind'] == null
          ? null
          : _i36msw6e.AgentKind.fromJson((jsonSerialization['kind'] as String)),
      kindChosen: jsonSerialization['kindChosen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['kindChosen']),
      role: jsonSerialization['role'] as String?,
      roleChosen: jsonSerialization['roleChosen'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['roleChosen']),
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
      name: jsonSerialization['name'] as String?,
    );
  }

  /// The project it starts in; null for none.
  int? projectId;

  /// The folder it starts in.
  String? cwd;

  _i36msw6e.AgentKind? kind;

  /// Whether you picked [kind] yourself, rather than its role or your last
  /// pick.
  bool? kindChosen;

  String? role;

  /// Whether you picked [role] yourself.
  bool? roleChosen;

  String? model;

  String? effort;

  /// The seed its avatar is drawn with.
  String? avatarSeed;

  /// The name you gave it.
  String? name;

  /// Returns a shallow copy of this [NewChatDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  NewChatDraft copyWith({
    int? projectId,
    String? cwd,
    _i36msw6e.AgentKind? kind,
    bool? kindChosen,
    String? role,
    bool? roleChosen,
    String? model,
    String? effort,
    String? avatarSeed,
    String? name,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'NewChatDraft',
      if (projectId != null) 'projectId': projectId,
      if (cwd != null) 'cwd': cwd,
      if (kind != null) 'kind': kind?.toJson(),
      if (kindChosen != null) 'kindChosen': kindChosen,
      if (role != null) 'role': role,
      if (roleChosen != null) 'roleChosen': roleChosen,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'NewChatDraft',
      if (projectId != null) 'projectId': projectId,
      if (cwd != null) 'cwd': cwd,
      if (kind != null) 'kind': kind?.toJson(),
      if (kindChosen != null) 'kindChosen': kindChosen,
      if (role != null) 'role': role,
      if (roleChosen != null) 'roleChosen': roleChosen,
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
      if (name != null) 'name': name,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _NewChatDraftImpl extends NewChatDraft {
  _NewChatDraftImpl({
    int? projectId,
    String? cwd,
    _i36msw6e.AgentKind? kind,
    bool? kindChosen,
    String? role,
    bool? roleChosen,
    String? model,
    String? effort,
    String? avatarSeed,
    String? name,
  }) : super._(
         projectId: projectId,
         cwd: cwd,
         kind: kind,
         kindChosen: kindChosen,
         role: role,
         roleChosen: roleChosen,
         model: model,
         effort: effort,
         avatarSeed: avatarSeed,
         name: name,
       );

  /// Returns a shallow copy of this [NewChatDraft]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  NewChatDraft copyWith({
    Object? projectId = _Undefined,
    Object? cwd = _Undefined,
    Object? kind = _Undefined,
    Object? kindChosen = _Undefined,
    Object? role = _Undefined,
    Object? roleChosen = _Undefined,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? avatarSeed = _Undefined,
    Object? name = _Undefined,
  }) {
    return NewChatDraft(
      projectId: projectId is int? ? projectId : this.projectId,
      cwd: cwd is String? ? cwd : this.cwd,
      kind: kind is _i36msw6e.AgentKind? ? kind : this.kind,
      kindChosen: kindChosen is bool? ? kindChosen : this.kindChosen,
      role: role is String? ? role : this.role,
      roleChosen: roleChosen is bool? ? roleChosen : this.roleChosen,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      avatarSeed: avatarSeed is String? ? avatarSeed : this.avatarSeed,
      name: name is String? ? name : this.name,
    );
  }
}
