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
import '../agents/found_agent.dart' as _i80nv8q2;

/// A repository and the sessions found in it, in its worktrees and in
/// its clones (S100; agents.md, By repository, never by folder).
abstract class FoundRepository
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FoundRepository._({
    required this.name,
    required this.folder,
    this.projectId,
    required this.agents,
  });

  factory FoundRepository({
    required String name,
    required String folder,
    int? projectId,
    required List<_i80nv8q2.FoundAgent> agents,
  }) = _FoundRepositoryImpl;

  factory FoundRepository.fromJson(Map<String, dynamic> jsonSerialization) {
    return FoundRepository(
      name: jsonSerialization['name'] as String,
      folder: jsonSerialization['folder'] as String,
      projectId: jsonSerialization['projectId'] as int?,
      agents: _iiuo4gst.Protocol().deserialize<List<_i80nv8q2.FoundAgent>>(
        jsonSerialization['agents'],
      ),
    );
  }

  /// Its project's name, else its folder's.
  String name;

  /// Its project's folder, else the one its project would get: its main
  /// worktree's top.
  String folder;

  /// Its project; null while it has none.
  int? projectId;

  /// Its sessions, the running first, then the latest written.
  List<_i80nv8q2.FoundAgent> agents;

  /// Returns a shallow copy of this [FoundRepository]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FoundRepository copyWith({
    String? name,
    String? folder,
    int? projectId,
    List<_i80nv8q2.FoundAgent>? agents,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FoundRepository',
      'name': name,
      'folder': folder,
      if (projectId != null) 'projectId': projectId,
      'agents': agents.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FoundRepository',
      'name': name,
      'folder': folder,
      if (projectId != null) 'projectId': projectId,
      'agents': agents.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FoundRepositoryImpl extends FoundRepository {
  _FoundRepositoryImpl({
    required String name,
    required String folder,
    int? projectId,
    required List<_i80nv8q2.FoundAgent> agents,
  }) : super._(
         name: name,
         folder: folder,
         projectId: projectId,
         agents: agents,
       );

  /// Returns a shallow copy of this [FoundRepository]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FoundRepository copyWith({
    String? name,
    String? folder,
    Object? projectId = _Undefined,
    List<_i80nv8q2.FoundAgent>? agents,
  }) {
    return FoundRepository(
      name: name ?? this.name,
      folder: folder ?? this.folder,
      projectId: projectId is int? ? projectId : this.projectId,
      agents: agents ?? this.agents.map((e0) => e0.copyWith()).toList(),
    );
  }
}
