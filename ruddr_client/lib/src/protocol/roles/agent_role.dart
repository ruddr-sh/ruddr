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
import '../roles/starts_fresh.dart' as _iez4c1ug;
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
    this.skillsOff,
    this.toolsOff,
    this.connectorsOff,
    this.featuresOff,
    this.startsFresh,
    this.lane,
    this.reviewer,
  }) : replaced = replaced ?? false;

  factory AgentRole({
    required String name,
    required _i36msw6e.AgentKind agent,
    String? model,
    String? effort,
    _ixveml4a.TemplatePlace? place,
    String? path,
    bool? replaced,
    List<String>? skillsOff,
    List<String>? toolsOff,
    bool? connectorsOff,
    List<String>? featuresOff,
    _iez4c1ug.StartsFresh? startsFresh,
    String? lane,
    String? reviewer,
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
      skillsOff: jsonSerialization['skillsOff'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['skillsOff'],
            ),
      toolsOff: jsonSerialization['toolsOff'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['toolsOff'],
            ),
      connectorsOff: jsonSerialization['connectorsOff'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['connectorsOff']),
      featuresOff: jsonSerialization['featuresOff'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['featuresOff'],
            ),
      startsFresh: jsonSerialization['startsFresh'] == null
          ? null
          : _iez4c1ug.StartsFresh.fromJson(
              (jsonSerialization['startsFresh'] as String),
            ),
      lane: jsonSerialization['lane'] as String?,
      reviewer: jsonSerialization['reviewer'] as String?,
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

  /// What its agents leave out, as its file's frontmatter says (S121,
  /// S124, S386, SPEC §19; LeftOut): the skills `skills-off:` names, each
  /// turned off, on Claude and Codex; the tools `tools-off:` names, in
  /// each agent's own names, on Claude, Grok and Antigravity; with
  /// `connectors: off`, Claude's claude.ai connectors, Codex's apps or
  /// Grok's grok.com connectors; and the features `features-off:` names,
  /// each turned off, on Codex alone. What an agent takes its descriptor
  /// says (AgentCan). Null for a key its file leaves out, which leaves out
  /// nothing. The app shows none of them yet, and carries them as it
  /// reads them into what it writes, a duplicate's included; a role
  /// written with one null keeps its file's there (Roles.write).
  List<String>? skillsOff;

  List<String>? toolsOff;

  bool? connectorsOff;

  List<String>? featuresOff;

  /// When its agents start fresh, as its file's `starts-fresh:` says
  /// (S125, SPEC §19; StartsFresh): null for a file that leaves it out,
  /// which is never. The app carries it as it reads it into what it
  /// writes, a duplicate's included; a role written with it null, or
  /// unknown, keeps its file's (Roles.write).
  _iez4c1ug.StartsFresh? startsFresh;

  /// The lane of the units its members build, and the member who reviews
  /// them, as its file's `lane:` and `reviewer:` say (agents-cli/p1 2;
  /// SPEC §19, Units): a member's line in `team.yaml` overrides either.
  /// Null for a key its file leaves out. The app shows neither yet, and
  /// carries them as it reads them into what it writes, a duplicate's
  /// included; a role written with one null keeps its file's
  /// (Roles.write).
  String? lane;

  String? reviewer;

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
    List<String>? skillsOff = const _isc.$UndefinedList<String>(),
    List<String>? toolsOff = const _isc.$UndefinedList<String>(),
    bool? connectorsOff,
    List<String>? featuresOff = const _isc.$UndefinedList<String>(),
    _iez4c1ug.StartsFresh? startsFresh,
    String? lane,
    String? reviewer,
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
      if (skillsOff != null) 'skillsOff': skillsOff?.toJson(),
      if (toolsOff != null) 'toolsOff': toolsOff?.toJson(),
      if (connectorsOff != null) 'connectorsOff': connectorsOff,
      if (featuresOff != null) 'featuresOff': featuresOff?.toJson(),
      if (startsFresh != null) 'startsFresh': startsFresh?.toJson(),
      if (lane != null) 'lane': lane,
      if (reviewer != null) 'reviewer': reviewer,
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
      if (skillsOff != null) 'skillsOff': skillsOff?.toJson(),
      if (toolsOff != null) 'toolsOff': toolsOff?.toJson(),
      if (connectorsOff != null) 'connectorsOff': connectorsOff,
      if (featuresOff != null) 'featuresOff': featuresOff?.toJson(),
      if (startsFresh != null) 'startsFresh': startsFresh?.toJson(),
      if (lane != null) 'lane': lane,
      if (reviewer != null) 'reviewer': reviewer,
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
    List<String>? skillsOff,
    List<String>? toolsOff,
    bool? connectorsOff,
    List<String>? featuresOff,
    _iez4c1ug.StartsFresh? startsFresh,
    String? lane,
    String? reviewer,
  }) : super._(
         name: name,
         agent: agent,
         model: model,
         effort: effort,
         place: place,
         path: path,
         replaced: replaced,
         skillsOff: skillsOff,
         toolsOff: toolsOff,
         connectorsOff: connectorsOff,
         featuresOff: featuresOff,
         startsFresh: startsFresh,
         lane: lane,
         reviewer: reviewer,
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
    List<String>? skillsOff = const _isc.$UndefinedList<String>(),
    List<String>? toolsOff = const _isc.$UndefinedList<String>(),
    Object? connectorsOff = _Undefined,
    List<String>? featuresOff = const _isc.$UndefinedList<String>(),
    Object? startsFresh = _Undefined,
    Object? lane = _Undefined,
    Object? reviewer = _Undefined,
  }) {
    return AgentRole(
      name: name ?? this.name,
      agent: agent ?? this.agent,
      model: model is String? ? model : this.model,
      effort: effort is String? ? effort : this.effort,
      place: place is _ixveml4a.TemplatePlace? ? place : this.place,
      path: path is String? ? path : this.path,
      replaced: replaced ?? this.replaced,
      skillsOff: skillsOff is _isc.UndefinedSentinel
          ? this.skillsOff?.map((e0) => e0).toList()
          : skillsOff,
      toolsOff: toolsOff is _isc.UndefinedSentinel
          ? this.toolsOff?.map((e0) => e0).toList()
          : toolsOff,
      connectorsOff: connectorsOff is bool?
          ? connectorsOff
          : this.connectorsOff,
      featuresOff: featuresOff is _isc.UndefinedSentinel
          ? this.featuresOff?.map((e0) => e0).toList()
          : featuresOff,
      startsFresh: startsFresh is _iez4c1ug.StartsFresh?
          ? startsFresh
          : this.startsFresh,
      lane: lane is String? ? lane : this.lane,
      reviewer: reviewer is String? ? reviewer : this.reviewer,
    );
  }
}
