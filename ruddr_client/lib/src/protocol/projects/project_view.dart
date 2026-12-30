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
import '../projects/github_fork.dart' as _ie7za58f;
import '../projects/project_gone.dart' as _imydnojq;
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
    this.gitHub,
    this.gitHubFork,
    bool? repository,
    this.flagsSeenAt,
    this.notesMovedAt,
    this.archivedAt,
    this.gone,
  }) : repository = repository ?? true;

  factory ProjectView({
    required int id,
    required String name,
    required String folder,
    required _icg83g0k.ProjectPalette palette,
    String? color,
    required int notes,
    _i51mxicm.ProjectRenaming? renaming,
    String? gitHub,
    _ie7za58f.GitHubFork? gitHubFork,
    bool? repository,
    DateTime? flagsSeenAt,
    DateTime? notesMovedAt,
    DateTime? archivedAt,
    _imydnojq.ProjectGone? gone,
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
      gitHub: jsonSerialization['gitHub'] as String?,
      gitHubFork: jsonSerialization['gitHubFork'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_ie7za58f.GitHubFork>(
              jsonSerialization['gitHubFork'],
            ),
      repository: jsonSerialization['repository'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['repository']),
      flagsSeenAt: jsonSerialization['flagsSeenAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['flagsSeenAt'],
            ),
      notesMovedAt: jsonSerialization['notesMovedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['notesMovedAt'],
            ),
      archivedAt: jsonSerialization['archivedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['archivedAt'],
            ),
      gone: jsonSerialization['gone'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_imydnojq.ProjectGone>(
              jsonSerialization['gone'],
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

  /// Its repository on GitHub, as `owner/name` (S150): the one it reads,
  /// its PRs, its issues, a new issue and `#123` in its chats. That's the
  /// remote gh would take, on github.com, but the source of your fork when
  /// the folder holds both, or the one of the two you picked (S673). Null
  /// for none, and Post as an issue is refused.
  String? gitHub;

  /// Its fork and the fork's source (S673), once its folder holds both
  /// among its remotes: the head names [gitHub] as a door that opens the
  /// two. Null for a project with one repository on GitHub, or none, whose
  /// head names [gitHub] as plain words, and from a server before S673.
  _ie7za58f.GitHubFork? gitHubFork;

  /// Whether its folder is a git repository's (S212): false for a folder
  /// in none, whose Files lists the folder as it stands and whose Work
  /// has no changes to show, until it's a repository's top (S106), as
  /// the project is told again then; true from a server before S212.
  bool repository;

  /// When you last opened its flags' fold (S150; notes.openFlags), on any
  /// device; null until you do. The flags filed after it are new.
  DateTime? flagsSeenAt;

  /// When a note of its last changed (A608), or moved into it or out of it
  /// (S501), as this server keeps it since it started; null for none since.
  /// A device that shows its Notes reads them again as it changes, though its
  /// count stays.
  DateTime? notesMovedAt;

  /// When you archived it (S837); null for one that stands in your list, and
  /// from a server before S837. The chats it put away, which its Reopen
  /// brings back, were archived at this same time.
  DateTime? archivedAt;

  /// Its folder is gone from where it was (S837), and where its repository
  /// stands now, once found; null while its folder stands, and from a server
  /// before S837.
  _imydnojq.ProjectGone? gone;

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
    String? gitHub,
    _ie7za58f.GitHubFork? gitHubFork = const _UndefinedProjectView$gitHubFork(),
    bool? repository,
    DateTime? flagsSeenAt = const _isc.$UndefinedDateTime(),
    DateTime? notesMovedAt = const _isc.$UndefinedDateTime(),
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
    _imydnojq.ProjectGone? gone = const _UndefinedProjectView$gone(),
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
      if (gitHub != null) 'gitHub': gitHub,
      if (gitHubFork != null) 'gitHubFork': gitHubFork?.toJson(),
      'repository': repository,
      if (flagsSeenAt != null) 'flagsSeenAt': flagsSeenAt?.toJson(),
      if (notesMovedAt != null) 'notesMovedAt': notesMovedAt?.toJson(),
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (gone != null) 'gone': gone?.toJson(),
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
      if (gitHub != null) 'gitHub': gitHub,
      if (gitHubFork != null) 'gitHubFork': gitHubFork?.toJsonForProtocol(),
      'repository': repository,
      if (flagsSeenAt != null) 'flagsSeenAt': flagsSeenAt?.toJson(),
      if (notesMovedAt != null) 'notesMovedAt': notesMovedAt?.toJson(),
      if (archivedAt != null) 'archivedAt': archivedAt?.toJson(),
      if (gone != null) 'gone': gone?.toJsonForProtocol(),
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

class _UndefinedProjectView$gitHubFork extends _isc.UndefinedSentinel
    implements _ie7za58f.GitHubFork {
  const _UndefinedProjectView$gitHubFork();
}

class _UndefinedProjectView$gone extends _isc.UndefinedSentinel
    implements _imydnojq.ProjectGone {
  const _UndefinedProjectView$gone();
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
    String? gitHub,
    _ie7za58f.GitHubFork? gitHubFork,
    bool? repository,
    DateTime? flagsSeenAt,
    DateTime? notesMovedAt,
    DateTime? archivedAt,
    _imydnojq.ProjectGone? gone,
  }) : super._(
         id: id,
         name: name,
         folder: folder,
         palette: palette,
         color: color,
         notes: notes,
         renaming: renaming,
         gitHub: gitHub,
         gitHubFork: gitHubFork,
         repository: repository,
         flagsSeenAt: flagsSeenAt,
         notesMovedAt: notesMovedAt,
         archivedAt: archivedAt,
         gone: gone,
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
    Object? gitHub = _Undefined,
    _ie7za58f.GitHubFork? gitHubFork = const _UndefinedProjectView$gitHubFork(),
    bool? repository,
    DateTime? flagsSeenAt = const _isc.$UndefinedDateTime(),
    DateTime? notesMovedAt = const _isc.$UndefinedDateTime(),
    DateTime? archivedAt = const _isc.$UndefinedDateTime(),
    _imydnojq.ProjectGone? gone = const _UndefinedProjectView$gone(),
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
      gitHub: gitHub is String? ? gitHub : this.gitHub,
      gitHubFork: gitHubFork is _isc.UndefinedSentinel
          ? this.gitHubFork?.copyWith()
          : gitHubFork,
      repository: repository ?? this.repository,
      flagsSeenAt: flagsSeenAt is _isc.UndefinedSentinel
          ? this.flagsSeenAt
          : flagsSeenAt,
      notesMovedAt: notesMovedAt is _isc.UndefinedSentinel
          ? this.notesMovedAt
          : notesMovedAt,
      archivedAt: archivedAt is _isc.UndefinedSentinel
          ? this.archivedAt
          : archivedAt,
      gone: gone is _isc.UndefinedSentinel ? this.gone?.copyWith() : gone,
    );
  }
}
