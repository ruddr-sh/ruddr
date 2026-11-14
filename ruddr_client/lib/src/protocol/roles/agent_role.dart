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
import '../roles/template_place.dart' as _ixveml4a;

/// A role a new chat's agent can start in (SPEC §19): a Markdown file
/// shaped like an hc template, the project's own in its repository's
/// `.agents/roles/`, or yours in Ruddr's `roles/` (S101). Its body goes
/// ahead of the chat's first message.
abstract class AgentRole
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  AgentRole._({
    required this.name,
    required this.agent,
    this.model,
    this.effort,
    this.place,
    this.path,
    bool? replaced,
  }) : replaced = replaced ?? false;

  factory AgentRole({
    required String name,
    required _i36msw6e.AgentKind agent,
    String? model,
    String? effort,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
  }) = _AgentRoleImpl;

  factory AgentRole.fromJson(Map<String, dynamic> jsonSerialization) {
    return AgentRole(
      name: jsonSerialization['name'] as String,
      agent: _i36msw6e.AgentKind.fromJson(
        (jsonSerialization['agent'] as String),
      ),
      model: jsonSerialization['model'] as String?,
      effort: jsonSerialization['effort'] as String?,
      place: jsonSerialization['place'] == null
          ? null
          : _ixveml4a.TemplatePlace.fromJson(
              (jsonSerialization['place'] as String),
            ),
      path: jsonSerialization['path'] as String?,
      replaced: jsonSerialization['replaced'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['replaced']),
    );
  }

  /// Its file's name without `.md`, an hc name: 1 to 32 of a-z 0-9 - _.
  String name;

  /// The agent it runs on unless the launch picks another (Runs on).
  _i36msw6e.AgentKind agent;

  /// The model and effort it runs with on [agent], unless the launch gives
  /// its own.
  String? model;

  String? effort;

  /// Where its file lives (S101; agents.md, Templates); null from a server
  /// before it, whose roles are all yours.
  _ixveml4a.TemplatePlace? place;

  /// Its file's path, which the sheet heads by its place; null from a
  /// server before S101.
  String? path;

  /// Whether the project's own role of the same name takes its place in
  /// that project, as the list strikes it (S101): yours only, listed for
  /// a project.
  bool replaced;

  /// Returns a shallow copy of this [AgentRole]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  AgentRole copyWith({
    String? name,
    _i36msw6e.AgentKind? agent,
    String? model,
    String? effort,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'AgentRole',
      'name': name,
      'agent': agent.toJson(),
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (place != null) 'place': place?.toJson(),
      if (path != null) 'path': path,
      'replaced': replaced,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'AgentRole',
      'name': name,
      'agent': agent.toJson(),
      if (model != null) 'model': model,
      if (effort != null) 'effort': effort,
      if (place != null) 'place': place?.toJson(),
      if (path != null) 'path': path,
      'replaced': replaced,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _AgentRoleImpl extends AgentRole {
  _AgentRoleImpl({
    required String name,
    required _i36msw6e.AgentKind agent,
    String? model,
    String? effort,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
  }) : super._(
         name: name,
         agent: agent,
         model: model,
         effort: effort,
         place: place,
         path: path,
         replaced: replaced,
       );

  /// Returns a shallow copy of this [AgentRole]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  AgentRole copyWith({
    String? name,
    _i36msw6e.AgentKind? agent,
    Object? model = _Undefined,
    Object? effort = _Undefined,
    Object? place = _Undefined,
    Object? path = _Undefined,
    bool? replaced,
  }) {
    return AgentRole(
      name: name ?? this.name,
      agent: agent ?? this.agent,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      place: place is _ixveml4a.TemplatePlace? ? place : this.place,
      path: path is String? ? path : this.path,
      replaced: replaced ?? this.replaced,
    );
  }
}
