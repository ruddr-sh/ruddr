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

/// A project's rename while it runs (S129; agents.md, Rename): the
/// project's folder takes its new name, its agents paused meanwhile.
abstract class ProjectRenaming
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectRenaming._({
    required this.name,
    required this.waiting,
  });

  factory ProjectRenaming({
    required String name,
    required bool waiting,
  }) = _ProjectRenamingImpl;

  factory ProjectRenaming.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectRenaming(
      name: jsonSerialization['name'] as String,
      waiting: _isc.BoolJsonExtension.fromJson(jsonSerialization['waiting']),
    );
  }

  /// The name it takes, its folder's too.
  String name;

  /// Whether it waits for a land or a review running in the project to
  /// end, before anything else.
  bool waiting;

  /// Returns a shallow copy of this [ProjectRenaming]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectRenaming copyWith({
    String? name,
    bool? waiting,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectRenaming',
      'name': name,
      'waiting': waiting,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectRenaming',
      'name': name,
      'waiting': waiting,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ProjectRenamingImpl extends ProjectRenaming {
  _ProjectRenamingImpl({
    required String name,
    required bool waiting,
  }) : super._(
         name: name,
         waiting: waiting,
       );

  /// Returns a shallow copy of this [ProjectRenaming]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectRenaming copyWith({
    String? name,
    bool? waiting,
  }) {
    return ProjectRenaming(
      name: name ?? this.name,
      waiting: waiting ?? this.waiting,
    );
  }
}
