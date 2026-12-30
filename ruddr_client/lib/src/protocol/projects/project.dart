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
import '../projects/project_palette.dart' as _icg83g0k;

/// A project (SPEC §6, §19): a folder its chats run in, made by the first
/// chat in a folder outside every project, named after it, or by New
/// project with its name and its colour (S106).
abstract class Project
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  Project._({
    this.id,
    required this.name,
    required this.folder,
    this.gitDir,
    required this.palette,
    this.color,
    required this.createdAt,
    this.flagsSeenAt,
    this.sourceRepository,
    this.forkRepository,
    this.pickedRepository,
    this.archivedAt,
  });

  factory Project({
    int? id,
    required String name,
    required String folder,
    String? gitDir,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required DateTime createdAt,
    DateTime? flagsSeenAt,
    String? sourceRepository,
    String? forkRepository,
    String? pickedRepository,
    DateTime? archivedAt,
  }) = _ProjectImpl;

  factory Project.fromJson(Map<String, dynamic> jsonSerialization) {
    return Project(
      id: jsonSerialization['id'] as int?,
      name: jsonSerialization['name'] as String,
      folder: jsonSerialization['folder'] as String,
      gitDir: jsonSerialization['gitDir'] as String?,
      palette: _icg83g0k.ProjectPalette.fromJson(
        (jsonSerialization['palette'] as String),
      ),
      color: jsonSerialization['color'] as String?,
      createdAt: _isc.DateTimeJsonExtension.fromJson(
        jsonSerialization['createdAt'],
      ),
      flagsSeenAt: jsonSerialization['flagsSeenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['flagsSeenAt'],
            ),
      sourceRepository: jsonSerialization['sourceRepository'] as String?,
      forkRepository: jsonSerialization['forkRepository'] as String?,
      pickedRepository: jsonSerialization['pickedRepository'] as String?,
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['archivedAt'],
            ),
    );
  }

  /// The database id, set if the object has been inserted into the
  /// database or if it has been fetched from the database. Otherwise,
  /// the id will be null.
  int? id;

  String name;

  /// Its folder, absolute: a git repository's main worktree's top, or a
  /// folder in none.
  String folder;

  /// A git repository's common git directory, absolute, by which each of
  /// its worktrees finds it, wherever that directory is kept; null for a
  /// folder in none.
  String? gitDir;

  /// The palette it takes when it has no [color], and the one an app from
  /// before draws it in.
  _icg83g0k.ProjectPalette palette;

  /// The one colour its avatars' shades are made from, `#rrggbb` in lower
  /// case (S106; agents.md, A project of your own); null for none.
  String? color;

  /// When it was made: projects are listed in that order.
  DateTime createdAt;

  /// When you last opened its flags' fold in Notes (S150), which is gone
  /// with the flags (S367): neither read nor written since S898. S908 drops
  /// the column, a version later: the version before starts on this data too.
  DateTime? flagsSeenAt;

  /// Your fork's source and your fork, as `owner/name`, as GitHub last
  /// named them for its folder's remotes (S673; github.md, Which
  /// repository a project reads): the fork's parent, kept so that a
  /// restart or GitHub out of reach changes nothing. Null for none, and
  /// for a project GitHub was never asked about.
  String? sourceRepository;

  String? forkRepository;

  /// The one of the two you picked, as `owner/name` (S673): it's read over
  /// the rule until you pick again or its folder loses that remote. Null
  /// for none.
  String? pickedRepository;

  /// When you archived it (S837); null for one that stands in your list. The
  /// chats it put away keep this same time as theirs, which tells its Reopen
  /// them from those you had archived before.
  DateTime? archivedAt;

  /// Returns a shallow copy of this [Project]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  Project copyWith({
    int? id,
    String? name,
    String? folder,
    String? gitDir,
    _icg83g0k.ProjectPalette? palette,
    String? color,
    DateTime? createdAt,
    DateTime? flagsSeenAt = const _isc.$UndefinedDateTime(),
    String? sourceRepository,
    String? forkRepository,
    String? pickedRepository,
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'Project',
      if (id != null) 'id': id,
      'name': name,
      'folder': folder,
      if (gitDir != null) 'gitDir': gitDir,
      'palette': palette.toJson(),
      if (color != null) 'color': color,
      'createdAt': createdAt.toJson(),
      if (flagsSeenAt != null) 'flagsSeenAt': flagsSeenAt?.toJson(),
      if (sourceRepository != null) 'sourceRepository': sourceRepository,
      if (forkRepository != null) 'forkRepository': forkRepository,
      if (pickedRepository != null) 'pickedRepository': pickedRepository,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'Project',
      if (id != null) 'id': id,
      'name': name,
      'folder': folder,
      if (gitDir != null) 'gitDir': gitDir,
      'palette': palette.toJson(),
      if (color != null) 'color': color,
      'createdAt': createdAt.toJson(),
      if (flagsSeenAt != null) 'flagsSeenAt': flagsSeenAt?.toJson(),
      if (sourceRepository != null) 'sourceRepository': sourceRepository,
      if (forkRepository != null) 'forkRepository': forkRepository,
      if (pickedRepository != null) 'pickedRepository': pickedRepository,
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProjectImpl extends Project {
  _ProjectImpl({
    int? id,
    required String name,
    required String folder,
    String? gitDir,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required DateTime createdAt,
    DateTime? flagsSeenAt,
    String? sourceRepository,
    String? forkRepository,
    String? pickedRepository,
    DateTime? archivedAt,
  }) : super._(
         id: id,
         name: name,
         folder: folder,
         gitDir: gitDir,
         palette: palette,
         color: color,
         createdAt: createdAt,
         flagsSeenAt: flagsSeenAt,
         sourceRepository: sourceRepository,
         forkRepository: forkRepository,
         pickedRepository: pickedRepository,
         archivedAt: archivedAt,
       );

  /// Returns a shallow copy of this [Project]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  Project copyWith({
    Object? id = _Undefined,
    String? name,
    String? folder,
    Object? gitDir = _Undefined,
    _icg83g0k.ProjectPalette? palette,
    Object? color = _Undefined,
    DateTime? createdAt,
    DateTime? flagsSeenAt = const _isc.$UndefinedDateTime(),
    Object? sourceRepository = _Undefined,
    Object? forkRepository = _Undefined,
    Object? pickedRepository = _Undefined,
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
  }) {
    return Project(
      id: id is int? ? id : this.id,
      name: name ?? this.name,
      folder: folder ?? this.folder,
      gitDir: gitDir is String? ? gitDir : this.gitDir,
      palette: palette ?? this.palette,
      color: color is String? ? color : this.color,
      createdAt: createdAt ?? this.createdAt,
      flagsSeenAt: flagsSeenAt is _isc.UndefinedSentinel
          ? this.flagsSeenAt
          : flagsSeenAt,
      sourceRepository: sourceRepository is String?
          ? sourceRepository
          : this.sourceRepository,
      forkRepository: forkRepository is String?
          ? forkRepository
          : this.forkRepository,
      pickedRepository: pickedRepository is String?
          ? pickedRepository
          : this.pickedRepository,
      archivedAt: archivedAt is _isc.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
    );
  }
}
