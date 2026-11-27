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
import '../machine/agent_sessions.dart' as _iknl26z0;
import '../machine/disk_part.dart' as _iorbifm5;
import '../machine/worktree_disk.dart' as _i8rvs0w9;

/// What a project holds on the disk (S144), in bytes, each part counted
/// once: a part inside another, such as a worktree inside the main
/// checkout, counts as its own and not as the other's. Null for a part
/// the walk couldn't measure.
abstract class ProjectDisk
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ProjectDisk._({
    required this.projectId,
    this.folder,
    this.folderParts,
    this.folderUsedAt,
    required this.worktrees,
    this.checkouts,
    required this.checkoutCount,
    this.scratchpads,
    required this.scratchpadFolders,
    this.claudeSessions,
    this.codexSessions,
    this.agentSessions,
  });

  factory ProjectDisk({
    required int projectId,
    int? folder,
    List<_iorbifm5.DiskPart>? folderParts,
    DateTime? folderUsedAt,
    required List<_i8rvs0w9.WorktreeDisk> worktrees,
    int? checkouts,
    required int checkoutCount,
    int? scratchpads,
    required int scratchpadFolders,
    int? claudeSessions,
    int? codexSessions,
    List<_iknl26z0.AgentSessions>? agentSessions,
  }) = _ProjectDiskImpl;

  factory ProjectDisk.fromJson(Map<String, dynamic> jsonSerialization) {
    return ProjectDisk(
      projectId: jsonSerialization['projectId'] as int,
      folder: jsonSerialization['folder'] as int?,
      folderParts: jsonSerialization['folderParts'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iorbifm5.DiskPart>>(
              jsonSerialization['folderParts'],
            ),
      folderUsedAt: jsonSerialization['folderUsedAt'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(
              jsonSerialization['folderUsedAt'],
            ),
      worktrees: _iiuo4gst.Protocol().deserialize<List<_i8rvs0w9.WorktreeDisk>>(
        jsonSerialization['worktrees'],
      ),
      checkouts: jsonSerialization['checkouts'] as int?,
      checkoutCount: jsonSerialization['checkoutCount'] as int,
      scratchpads: jsonSerialization['scratchpads'] as int?,
      scratchpadFolders: jsonSerialization['scratchpadFolders'] as int,
      claudeSessions: jsonSerialization['claudeSessions'] as int?,
      codexSessions: jsonSerialization['codexSessions'] as int?,
      agentSessions: jsonSerialization['agentSessions'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_iknl26z0.AgentSessions>>(
              jsonSerialization['agentSessions'],
            ),
    );
  }

  int projectId;

  /// Its folder, the main checkout, less its worktrees and checkouts
  /// inside it.
  int? folder;

  /// Its folder's parts, by kind, as a worktree's, with its git history
  /// (S163); null when it couldn't be split.
  List<_iorbifm5.DiskPart>? folderParts;

  /// When its folder was last used, as a worktree's (S163).
  DateTime? folderUsedAt;

  /// Its worktrees, as `git worktree list` names them, wherever they
  /// sit: none for a folder in no repository. One whose folder is gone
  /// is left out.
  List<_i8rvs0w9.WorktreeDisk> worktrees;

  /// Ruddr's lands and reviews: the checkouts it makes for them in the
  /// project's `.ruddr/`, together, and how many.
  int? checkouts;

  int checkoutCount;

  /// Its agents' scratchpads: Claude's scratch folder under its temporary
  /// folder for each of the project's folders, together, and how many
  /// there are.
  int? scratchpads;

  int scratchpadFolders;

  /// Claude's transcripts for each of the project's folders, under its
  /// `projects/`.
  int? claudeSessions;

  /// Codex's rollouts whose folder, as their first line names it, is one
  /// of the project's or inside one.
  int? codexSessions;

  /// Each agent's sessions for the project's folders, as its folder
  /// keeps them (S180): the same bytes as claudeSessions and
  /// codexSessions, by agent, for any agent; null before it was read.
  List<_iknl26z0.AgentSessions>? agentSessions;

  /// Returns a shallow copy of this [ProjectDisk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ProjectDisk copyWith({
    int? projectId,
    int? folder,
    List<_iorbifm5.DiskPart>? folderParts =
        const _isc.$UndefinedList<_iorbifm5.DiskPart>(),
    DateTime? folderUsedAt = const _isc.$UndefinedDateTime(),
    List<_i8rvs0w9.WorktreeDisk>? worktrees,
    int? checkouts,
    int? checkoutCount,
    int? scratchpads,
    int? scratchpadFolders,
    int? claudeSessions,
    int? codexSessions,
    List<_iknl26z0.AgentSessions>? agentSessions =
        const _isc.$UndefinedList<_iknl26z0.AgentSessions>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ProjectDisk',
      'projectId': projectId,
      if (folder != null) 'folder': folder,
      if (folderParts != null)
        'folderParts': folderParts?.toJson(valueToJson: (v) => v.toJson()),
      if (folderUsedAt != null) 'folderUsedAt': folderUsedAt?.toJson(),
      'worktrees': worktrees.toJson(valueToJson: (v) => v.toJson()),
      if (checkouts != null) 'checkouts': checkouts,
      'checkoutCount': checkoutCount,
      if (scratchpads != null) 'scratchpads': scratchpads,
      'scratchpadFolders': scratchpadFolders,
      if (claudeSessions != null) 'claudeSessions': claudeSessions,
      if (codexSessions != null) 'codexSessions': codexSessions,
      if (agentSessions != null)
        'agentSessions': agentSessions?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ProjectDisk',
      'projectId': projectId,
      if (folder != null) 'folder': folder,
      if (folderParts != null)
        'folderParts': folderParts?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (folderUsedAt != null) 'folderUsedAt': folderUsedAt?.toJson(),
      'worktrees': worktrees.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      if (checkouts != null) 'checkouts': checkouts,
      'checkoutCount': checkoutCount,
      if (scratchpads != null) 'scratchpads': scratchpads,
      'scratchpadFolders': scratchpadFolders,
      if (claudeSessions != null) 'claudeSessions': claudeSessions,
      if (codexSessions != null) 'codexSessions': codexSessions,
      if (agentSessions != null)
        'agentSessions': agentSessions?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ProjectDiskImpl extends ProjectDisk {
  _ProjectDiskImpl({
    required int projectId,
    int? folder,
    List<_iorbifm5.DiskPart>? folderParts,
    DateTime? folderUsedAt,
    required List<_i8rvs0w9.WorktreeDisk> worktrees,
    int? checkouts,
    required int checkoutCount,
    int? scratchpads,
    required int scratchpadFolders,
    int? claudeSessions,
    int? codexSessions,
    List<_iknl26z0.AgentSessions>? agentSessions,
  }) : super._(
         projectId: projectId,
         folder: folder,
         folderParts: folderParts,
         folderUsedAt: folderUsedAt,
         worktrees: worktrees,
         checkouts: checkouts,
         checkoutCount: checkoutCount,
         scratchpads: scratchpads,
         scratchpadFolders: scratchpadFolders,
         claudeSessions: claudeSessions,
         codexSessions: codexSessions,
         agentSessions: agentSessions,
       );

  /// Returns a shallow copy of this [ProjectDisk]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ProjectDisk copyWith({
    int? projectId,
    Object? folder = _Undefined,
    List<_iorbifm5.DiskPart>? folderParts =
        const _isc.$UndefinedList<_iorbifm5.DiskPart>(),
    DateTime? folderUsedAt = const _isc.$UndefinedDateTime(),
    List<_i8rvs0w9.WorktreeDisk>? worktrees,
    Object? checkouts = _Undefined,
    int? checkoutCount,
    Object? scratchpads = _Undefined,
    int? scratchpadFolders,
    Object? claudeSessions = _Undefined,
    Object? codexSessions = _Undefined,
    List<_iknl26z0.AgentSessions>? agentSessions =
        const _isc.$UndefinedList<_iknl26z0.AgentSessions>(),
  }) {
    return ProjectDisk(
      projectId: projectId ?? this.projectId,
      folder: folder is int? ? folder : this.folder,
      folderParts: folderParts is _isc.UndefinedSentinel
          ? this.folderParts?.map((e0) => e0.copyWith()).toList()
          : folderParts,
      folderUsedAt: folderUsedAt is _isc.UndefinedSentinel
          ? this.folderUsedAt
          : folderUsedAt,
      worktrees:
          worktrees ?? this.worktrees.map((e0) => e0.copyWith()).toList(),
      checkouts: checkouts is int? ? checkouts : this.checkouts,
      checkoutCount: checkoutCount ?? this.checkoutCount,
      scratchpads: scratchpads is int? ? scratchpads : this.scratchpads,
      scratchpadFolders: scratchpadFolders ?? this.scratchpadFolders,
      claudeSessions: claudeSessions is int?
          ? claudeSessions
          : this.claudeSessions,
      codexSessions: codexSessions is int? ? codexSessions : this.codexSessions,
      agentSessions: agentSessions is _isc.UndefinedSentinel
          ? this.agentSessions?.map((e0) => e0.copyWith()).toList()
          : agentSessions,
    );
  }
}
