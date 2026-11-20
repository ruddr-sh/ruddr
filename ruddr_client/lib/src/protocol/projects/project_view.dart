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
import '../projects/project_palette.dart' as _icg83g0k;
import '../projects/project_renaming.dart' as _i51mxicm;

/// A project as the rail's Projects view lists it (SPEC §19; shell.md, A
/// Projects view).
abstract class ProjectView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectView._({
    required this.id,
    required this.name,
    required this.folder,
    required this.palette,
    this.color,
    required this.notes,
    this.renaming,
  });

  factory ProjectView({
    required int id,
    required String name,
    required String folder,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required int notes,
    _i51mxicm.ProjectRenaming? renaming,
  }) = _ProjectViewImpl;

  factory ProjectView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectView(
      id: jsonSerialization['id'] as int,
      name: jsonSerialization['name'] as String,
      folder: jsonSerialization['folder'] as String,
      palette: _icg83g0k.ProjectPalette.fromJson(
        (jsonSerialization['palette'] as String),
      ),
      color: jsonSerialization['color'] as String?,
      notes: jsonSerialization['notes'] as int,
      renaming: jsonSerialization['renaming'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_i51mxicm.ProjectRenaming>(
              jsonSerialization['renaming'],
            ),
    );
  }

  int id;

  String name;

  String folder;

  _icg83g0k.ProjectPalette palette;

  /// Its colour, `#rrggbb` in lower case, else null, its [palette]
  /// drawing it (S106).
  String? color;

  /// How many notes it has.
  int notes;

  /// Its rename while it runs (S129); null otherwise.
  _i51mxicm.ProjectRenaming? renaming;

  /// Returns a shallow copy of this [ProjectView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectView copyWith({
    int? id,
    String? name,
    String? folder,
    _icg83g0k.ProjectPalette? palette,
    String? color,
    int? notes,
    _i51mxicm.ProjectRenaming? renaming =
        const _UndefinedProjectView$renaming(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectView',
      'id': id,
      'name': name,
      'folder': folder,
      'palette': palette.toJson(),
      if (color != null) 'color': color,
      'notes': notes,
      if (renaming != null) 'renaming': renaming?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectView',
      'id': id,
      'name': name,
      'folder': folder,
      'palette': palette.toJson(),
      if (color != null) 'color': color,
      'notes': notes,
      if (renaming != null) 'renaming': renaming?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedProjectView$renaming extends _isc.UndefinedSentinel
    implements _i51mxicm.ProjectRenaming {
  const _UndefinedProjectView$renaming();
}

class _ProjectViewImpl extends ProjectView {
  _ProjectViewImpl({
    required int id,
    required String name,
    required String folder,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required int notes,
    _i51mxicm.ProjectRenaming? renaming,
  }) : super._(
         id: id,
         name: name,
         folder: folder,
         palette: palette,
         color: color,
         notes: notes,
         renaming: renaming,
       );

  /// Returns a shallow copy of this [ProjectView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectView copyWith({
    int? id,
    String? name,
    String? folder,
    _icg83g0k.ProjectPalette? palette,
    Object? color = _Undefined,
    int? notes,
    _i51mxicm.ProjectRenaming? renaming =
        const _UndefinedProjectView$renaming(),
  }) {
    return ProjectView(
      id: id ?? this.id,
      name: name ?? this.name,
      folder: folder ?? this.folder,
      palette: palette ?? this.palette,
      color: color is String? ? color : this.color,
      notes: notes ?? this.notes,
      renaming: renaming is _isc.UndefinedSentinel
          ? this.renaming?.copyWith()
          : renaming,
    );
  }
}
