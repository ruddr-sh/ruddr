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
import 'package:ruddr_server/src/generated/protocol.dart' as _i9eg9cwp;
import 'package:serverpod/serverpod.dart' as _is;
import '../projects/folder_work_view.dart' as _i8nq2fw3;

/// A project's rename while it runs (S129; agents.md, Rename): the
/// project's folder takes its new name, its agents paused meanwhile.
abstract class ProjectRenaming
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ProjectRenaming._({
    required this.name,
    required this.waiting,
    this.waitsFor,
  });

  factory ProjectRenaming({
    required String name,
    required bool waiting,
    _i8nq2fw3.FolderWorkView? waitsFor,
  }) = _ProjectRenamingImpl;

  factory ProjectRenaming.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectRenaming(
      name: jsonSerialization['name'] as String,
      waiting: _is.BoolJsonExtension.fromJson(jsonSerialization['waiting']),
      waitsFor: jsonSerialization['waitsFor'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_i8nq2fw3.FolderWorkView>(
              jsonSerialization['waitsFor'],
            ),
    );
  }

  /// The name it takes, its folder's too.
  String name;

  /// Whether it waits for a land or a review running in the project to
  /// end, before anything else; kept for the builds before waitsFor.
  bool waiting;

  /// The work it waits for while it does (L199): the one running longest
  /// in its folders, the next once that one ends.
  _i8nq2fw3.FolderWorkView? waitsFor;

  /// Returns a shallow copy of this [ProjectRenaming]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ProjectRenaming copyWith({
    String? name,
    bool? waiting,
    _i8nq2fw3.FolderWorkView? waitsFor =
        const _UndefinedProjectRenaming$waitsFor(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectRenaming',
      'name': name,
      'waiting': waiting,
      if (waitsFor != null) 'waitsFor': waitsFor?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectRenaming',
      'name': name,
      'waiting': waiting,
      if (waitsFor != null) 'waitsFor': waitsFor?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _UndefinedProjectRenaming$waitsFor extends _is.UndefinedSentinel
    implements _i8nq2fw3.FolderWorkView {
  const _UndefinedProjectRenaming$waitsFor();
}

class _ProjectRenamingImpl extends ProjectRenaming {
  _ProjectRenamingImpl({
    required String name,
    required bool waiting,
    _i8nq2fw3.FolderWorkView? waitsFor,
  }) : super._(
         name: name,
         waiting: waiting,
         waitsFor: waitsFor,
       );

  /// Returns a shallow copy of this [ProjectRenaming]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ProjectRenaming copyWith({
    String? name,
    bool? waiting,
    _i8nq2fw3.FolderWorkView? waitsFor =
        const _UndefinedProjectRenaming$waitsFor(),
  }) {
    return ProjectRenaming(
      name: name ?? this.name,
      waiting: waiting ?? this.waiting,
      waitsFor: waitsFor is _is.UndefinedSentinel
          ? this.waitsFor?.copyWith()
          : waitsFor,
    );
  }
}
