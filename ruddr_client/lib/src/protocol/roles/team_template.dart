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
import '../roles/team_template_agent.dart' as _iezs4jmk;
import '../roles/template_place.dart' as _ixveml4a;

/// A team template (S101; agents.md, Templates): an architecture, its
/// coordinator and each member in its role, never a kind of team built in.
/// A Markdown file, `<name>.md`, the project's own in its repository's
/// `.agents/teams/`, or yours in Ruddr's `teams/`: frontmatter with its
/// `coordinator` and its `members`, then a line on what the team is for.
abstract class TeamTemplate
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  TeamTemplate._({
    required this.name,
    required this.coordinator,
    required this.members,
    required this.about,
    this.place,
    this.path,
    bool? replaced,
    this.version,
    this.changedAt,
  }) : replaced = replaced ?? false;

  factory TeamTemplate({
    required String name,
    required _iezs4jmk.TeamTemplateAgent coordinator,
    required List<_iezs4jmk.TeamTemplateAgent> members,
    required String about,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
    String? version,
    DateTime? changedAt,
  }) = _TeamTemplateImpl;

  factory TeamTemplate.fromJson(Map<String, dynamic> jsonSerialization) {
    return TeamTemplate(
      name: jsonSerialization['name'] as String,
      coordinator: _iiuo4gst.Protocol()
          .deserialize<_iezs4jmk.TeamTemplateAgent>(
            jsonSerialization['coordinator'],
          ),
      members: _iiuo4gst.Protocol()
          .deserialize<List<_iezs4jmk.TeamTemplateAgent>>(
            jsonSerialization['members'],
          ),
      about: jsonSerialization['about'] as String,
      place: jsonSerialization['place'] == null
          ? null
          : _ixveml4a.TemplatePlace.fromJson(
              (jsonSerialization['place'] as String),
            ),
      path: jsonSerialization['path'] as String?,
      replaced: jsonSerialization['replaced'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['replaced']),
      version: jsonSerialization['version'] as String?,
      changedAt: jsonSerialization['changedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['changedAt']),
    );
  }

  /// Its file's name without `.md`: 1 to 32 of a-z 0-9 - _.
  String name;

  _iezs4jmk.TeamTemplateAgent coordinator;

  List<_iezs4jmk.TeamTemplateAgent> members;

  /// What the team is for: its file's body.
  String about;

  /// Where its file lives; null for a template not written yet.
  _ixveml4a.TemplatePlace? place;

  String? path;

  /// Whether the project's own template of the same name takes its place
  /// in that project, as the list strikes it: yours only, listed for a
  /// project.
  bool replaced;

  /// What its file held as it was read, and when it was last written, as
  /// a role's say (A569; RoleTemplate).
  String? version;

  DateTime? changedAt;

  /// Returns a shallow copy of this [TeamTemplate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  TeamTemplate copyWith({
    String? name,
    _iezs4jmk.TeamTemplateAgent? coordinator,
    List<_iezs4jmk.TeamTemplateAgent>? members,
    String? about,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
    String? version,
    DateTime? changedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TeamTemplate',
      'name': name,
      'coordinator': coordinator.toJson(),
      'members': members.toJson(valueToJson: (v) => v.toJson()),
      'about': about,
      if (place != null) 'place': place?.toJson(),
      if (path != null) 'path': path,
      'replaced': replaced,
      if (version != null) 'version': version,
      if (changedAt != null) 'changedAt': changedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'TeamTemplate',
      'name': name,
      'coordinator': coordinator.toJsonForProtocol(),
      'members': members.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'about': about,
      if (place != null) 'place': place?.toJson(),
      if (path != null) 'path': path,
      'replaced': replaced,
      if (version != null) 'version': version,
      if (changedAt != null) 'changedAt': changedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _TeamTemplateImpl extends TeamTemplate {
  _TeamTemplateImpl({
    required String name,
    required _iezs4jmk.TeamTemplateAgent coordinator,
    required List<_iezs4jmk.TeamTemplateAgent> members,
    required String about,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
    String? version,
    DateTime? changedAt,
  }) : super._(
         name: name,
         coordinator: coordinator,
         members: members,
         about: about,
         place: place,
         path: path,
         replaced: replaced,
         version: version,
         changedAt: changedAt,
       );

  /// Returns a shallow copy of this [TeamTemplate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  TeamTemplate copyWith({
    String? name,
    _iezs4jmk.TeamTemplateAgent? coordinator,
    List<_iezs4jmk.TeamTemplateAgent>? members,
    String? about,
    Object? place = _Undefined,
    Object? path = _Undefined,
    bool? replaced,
    Object? version = _Undefined,
    DateTime? changedAt = const _isc.$UndefinedDateTime(),
  }) {
    return TeamTemplate(
      name: name ?? this.name,
      coordinator: coordinator ?? this.coordinator.copyWith(),
      members: members ?? this.members.map((e0) => e0.copyWith()).toList(),
      about: about ?? this.about,
      place: place is _ixveml4a.TemplatePlace? ? place : this.place,
      path: path is String? ? path : this.path,
      replaced: replaced ?? this.replaced,
      version: version is String? ? version : this.version,
      changedAt: changedAt is _isc.UndefinedSentinel
          ? this.changedAt
          : changedAt,
    );
  }
}
