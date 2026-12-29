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
import '../roles/agent_role.dart' as _i5wooafv;

/// A role as Roles and teams edits it (S101; agents.md, A role): what it
/// runs on and where it lives, and its body, the instructions its agent
/// gets at every launch, edited in place.
abstract class RoleTemplate
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  RoleTemplate._({
    required this.role,
    required this.body,
    this.version,
    this.changedAt,
  });

  factory RoleTemplate({
    required _i5wooafv.AgentRole role,
    required String body,
    String? version,
    DateTime? changedAt,
  }) = _RoleTemplateImpl;

  factory RoleTemplate.fromJson(Map<String, dynamic> jsonSerialization) {
    return RoleTemplate(
      role: _iiuo4gst.Protocol().deserialize<_i5wooafv.AgentRole>(
        jsonSerialization['role'],
      ),
      body: jsonSerialization['body'] as String,
      version: jsonSerialization['version'] as String?,
      changedAt: jsonSerialization['changedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['changedAt']),
    );
  }

  _i5wooafv.AgentRole role;

  String body;

  /// What its file held as it was read (A569): a save that gives it back
  /// is refused, `changed`, once the file holds something else. '' says
  /// no file was there, as for a new role; null, an older app's or an
  /// older server's, is over whatever is there.
  String? version;

  /// When its file was last written; null from an older server.
  DateTime? changedAt;

  /// Returns a shallow copy of this [RoleTemplate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  RoleTemplate copyWith({
    _i5wooafv.AgentRole? role,
    String? body,
    String? version,
    DateTime? changedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'RoleTemplate',
      'role': role.toJson(),
      'body': body,
      if (version != null) 'version': version,
      if (changedAt != null) 'changedAt': changedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'RoleTemplate',
      'role': role.toJsonForProtocol(),
      'body': body,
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

class _RoleTemplateImpl extends RoleTemplate {
  _RoleTemplateImpl({
    required _i5wooafv.AgentRole role,
    required String body,
    String? version,
    DateTime? changedAt,
  }) : super._(
         role: role,
         body: body,
         version: version,
         changedAt: changedAt,
       );

  /// Returns a shallow copy of this [RoleTemplate]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  RoleTemplate copyWith({
    _i5wooafv.AgentRole? role,
    String? body,
    Object? version = _Undefined,
    DateTime? changedAt = const _isc.$UndefinedDateTime(),
  }) {
    return RoleTemplate(
      role: role ?? this.role.copyWith(),
      body: body ?? this.body,
      version: version is String? ? version : this.version,
      changedAt: changedAt is _isc.UndefinedSentinel
          ? this.changedAt
          : changedAt,
    );
  }
}
