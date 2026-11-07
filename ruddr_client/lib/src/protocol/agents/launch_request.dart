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

/// A new chat's agent (SPEC §12.2).
abstract class LaunchRequest
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  LaunchRequest._({
    required this.kind,
    required this.cwd,
    this.model,
    this.task,
    this.avatarSeed,
  });

  factory LaunchRequest({
    required _i36msw6e.AgentKind kind,
    required String cwd,
    String? model,
    String? task,
    String? avatarSeed,
  }) = _LaunchRequestImpl;

  factory LaunchRequest.fromJson(Map<String, dynamic> jsonSerialization) {
    return LaunchRequest(
      kind: _i36msw6e.AgentKind.fromJson((jsonSerialization['kind'] as String)),
      cwd: jsonSerialization['cwd'] as String,
      model: jsonSerialization['model'] as String?,
      task: jsonSerialization['task'] as String?,
      avatarSeed: jsonSerialization['avatarSeed'] as String?,
    );
  }

  _i36msw6e.AgentKind kind;

  /// A folder the agent already trusts (SPEC §8.3): absolute, or under the
  /// server's home with a leading ~.
  String cwd;

  String? model;

  /// The first message.
  String? task;

  /// The seed the app drew the new chat's avatar with; the server picks one
  /// when it's missing, and keeps it on the chat row (SPEC §12.2).
  String? avatarSeed;

  /// Returns a shallow copy of this [LaunchRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  LaunchRequest copyWith({
    _i36msw6e.AgentKind? kind,
    String? cwd,
    String? model,
    String? task,
    String? avatarSeed,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'LaunchRequest',
      'kind': kind.toJson(),
      'cwd': cwd,
      if (model != null) 'model': model,
      if (task != null) 'task': task,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'LaunchRequest',
      'kind': kind.toJson(),
      'cwd': cwd,
      if (model != null) 'model': model,
      if (task != null) 'task': task,
      if (avatarSeed != null) 'avatarSeed': avatarSeed,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _LaunchRequestImpl extends LaunchRequest {
  _LaunchRequestImpl({
    required _i36msw6e.AgentKind kind,
    required String cwd,
    String? model,
    String? task,
    String? avatarSeed,
  }) : super._(
         kind: kind,
         cwd: cwd,
         model: model,
         task: task,
         avatarSeed: avatarSeed,
       );

  /// Returns a shallow copy of this [LaunchRequest]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  LaunchRequest copyWith({
    _i36msw6e.AgentKind? kind,
    String? cwd,
    Object? model = _Undefined,
    Object? task = _Undefined,
    Object? avatarSeed = _Undefined,
  }) {
    return LaunchRequest(
      kind: kind ?? this.kind,
      cwd: cwd ?? this.cwd,
      model: model is String? ? model : this.model,
      task: task is String? ? task : this.task,
      avatarSeed: avatarSeed is String? ? avatarSeed : this.avatarSeed,
    );
  }
}
