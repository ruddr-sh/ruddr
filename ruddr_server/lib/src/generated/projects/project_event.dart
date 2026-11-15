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
import '../projects/project_event_kind.dart' as _i4wx4pah;
import '../projects/project_view.dart' as _ims0sdlp;

/// The projects' stream's one envelope (SPEC §12.1; projects.watch, S106):
/// a snapshot of every project first, then each change.
abstract class ProjectEvent
    implements _is.SerializableModel, _is.ProtocolSerialization {
  ProjectEvent._({
    required this.kind,
    this.projects,
    this.project,
  });

  factory ProjectEvent({
    required _i4wx4pah.ProjectEventKind kind,
    List<_ims0sdlp.ProjectView>? projects,
    _ims0sdlp.ProjectView? project,
  }) = _ProjectEventImpl;

  factory ProjectEvent.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectEvent(
      kind: _i4wx4pah.ProjectEventKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      projects: jsonSerialization['projects'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<List<_ims0sdlp.ProjectView>>(
              jsonSerialization['projects'],
            ),
      project: jsonSerialization['project'] == null
          ? null
          : _i9eg9cwp.Protocol().deserialize<_ims0sdlp.ProjectView>(
              jsonSerialization['project'],
            ),
    );
  }

  _i4wx4pah.ProjectEventKind kind;

  /// snapshot: every project, in the order they were made.
  List<_ims0sdlp.ProjectView>? projects;

  /// changed: the project as it is now, a new one included.
  _ims0sdlp.ProjectView? project;

  /// Returns a shallow copy of this [ProjectEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  ProjectEvent copyWith({
    _i4wx4pah.ProjectEventKind? kind,
    List<_ims0sdlp.ProjectView>? projects =
        const _is.$UndefinedList<_ims0sdlp.ProjectView>(),
    _ims0sdlp.ProjectView? project = const _UndefinedProjectEvent$project(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectEvent',
      'kind': kind.toJson(),
      if (projects != null)
        'projects': projects?.toJson(valueToJson: (v) => v.toJson()),
      if (project != null) 'project': project?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectEvent',
      'kind': kind.toJson(),
      if (projects != null)
        'projects': projects?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (project != null) 'project': project?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _UndefinedProjectEvent$project extends _is.UndefinedSentinel
    implements _ims0sdlp.ProjectView {
  const _UndefinedProjectEvent$project();
}

class _ProjectEventImpl extends ProjectEvent {
  _ProjectEventImpl({
    required _i4wx4pah.ProjectEventKind kind,
    List<_ims0sdlp.ProjectView>? projects,
    _ims0sdlp.ProjectView? project,
  }) : super._(
         kind: kind,
         projects: projects,
         project: project,
       );

  /// Returns a shallow copy of this [ProjectEvent]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  ProjectEvent copyWith({
    _i4wx4pah.ProjectEventKind? kind,
    List<_ims0sdlp.ProjectView>? projects =
        const _is.$UndefinedList<_ims0sdlp.ProjectView>(),
    _ims0sdlp.ProjectView? project = const _UndefinedProjectEvent$project(),
  }) {
    return ProjectEvent(
      kind: kind ?? this.kind,
      projects: projects is _is.UndefinedSentinel
          ? this.projects?.map((e0) => e0.copyWith()).toList()
          : projects,
      project: project is _is.UndefinedSentinel
          ? this.project?.copyWith()
          : project,
    );
  }
}
