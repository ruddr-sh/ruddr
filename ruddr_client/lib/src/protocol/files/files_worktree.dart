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
import '../files/files_worktree_kind.dart' as _ipxmtmdy;

/// A worktree of a project's repository, as Files' picker lists it (S132;
/// review.md, Round 3, Files): where it is, its branch, and who works
/// there.
abstract class FilesWorktree
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesWorktree._({
    required this.path,
    required this.name,
    this.branch,
    this.head,
    required this.main,
    required this.kind,
    this.within,
    required this.chats,
    this.answers,
  });

  factory FilesWorktree({
    required String path,
    required String name,
    String? branch,
    String? head,
    required bool main,
    required _ipxmtmdy.FilesWorktreeKind kind,
    String? within,
    required List<int> chats,
    int? answers,
  }) = _FilesWorktreeImpl;

  factory FilesWorktree.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesWorktree(
      path: jsonSerialization['path'] as String,
      name: jsonSerialization['name'] as String,
      branch: jsonSerialization['branch'] as String?,
      head: jsonSerialization['head'] as String?,
      main: _isc.BoolJsonExtension.fromJson(jsonSerialization['main']),
      kind: _ipxmtmdy.FilesWorktreeKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      within: jsonSerialization['within'] as String?,
      chats: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['chats'],
      ),
      answers: jsonSerialization['answers'] as int?,
    );
  }

  /// Its full path, which Files' calls name it by, and its own name, as
  /// `kestrel-optimizer`.
  String path;

  String name;

  /// The branch it has checked out; null for a detached HEAD. Of the folder
  /// of a team's units' reports (S794), its coordinator's name.
  String? branch;

  /// The commit it's at; null for none yet.
  String? head;

  /// Whether it's the repository's main worktree, listed first.
  bool main;

  /// What it is: one of the repository's, Ruddr's own under `.ruddr/`, or
  /// a member's check, detached or in a folder git ignores; the picker
  /// folds the last two.
  _ipxmtmdy.FilesWorktreeKind kind;

  /// Where a folded one folds: under the worktree whose folder holds it,
  /// else under the main one, by its path; null for one not folded.
  String? within;

  /// The chats working there, by their ids, the latest first: each that
  /// started there, or whose agent wrote or worked there, as its
  /// transcripts tell (S130).
  List<int> chats;

  /// The one whose agent last wrote there (S130); null for none. Since
  /// S792 a note on a file goes to the chat that last wrote that file
  /// (`files.writer`): an app from before it names this one.
  int? answers;

  /// Returns a shallow copy of this [FilesWorktree]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesWorktree copyWith({
    String? path,
    String? name,
    String? branch,
    String? head,
    bool? main,
    _ipxmtmdy.FilesWorktreeKind? kind,
    String? within,
    List<int>? chats,
    int? answers,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesWorktree',
      'path': path,
      'name': name,
      if (branch != null) 'branch': branch,
      if (head != null) 'head': head,
      'main': main,
      'kind': kind.toJson(),
      if (within != null) 'within': within,
      'chats': chats.toJson(),
      if (answers != null) 'answers': answers,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesWorktree',
      'path': path,
      'name': name,
      if (branch != null) 'branch': branch,
      if (head != null) 'head': head,
      'main': main,
      'kind': kind.toJson(),
      if (within != null) 'within': within,
      'chats': chats.toJson(),
      if (answers != null) 'answers': answers,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _FilesWorktreeImpl extends FilesWorktree {
  _FilesWorktreeImpl({
    required String path,
    required String name,
    String? branch,
    String? head,
    required bool main,
    required _ipxmtmdy.FilesWorktreeKind kind,
    String? within,
    required List<int> chats,
    int? answers,
  }) : super._(
         path: path,
         name: name,
         branch: branch,
         head: head,
         main: main,
         kind: kind,
         within: within,
         chats: chats,
         answers: answers,
       );

  /// Returns a shallow copy of this [FilesWorktree]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesWorktree copyWith({
    String? path,
    String? name,
    Object? branch = _Undefined,
    Object? head = _Undefined,
    bool? main,
    _ipxmtmdy.FilesWorktreeKind? kind,
    Object? within = _Undefined,
    List<int>? chats,
    Object? answers = _Undefined,
  }) {
    return FilesWorktree(
      path: path ?? this.path,
      name: name ?? this.name,
      branch: branch is String? ? branch : this.branch,
      head: head is String? ? head : this.head,
      main: main ?? this.main,
      kind: kind ?? this.kind,
      within: within is String? ? within : this.within,
      chats: chats ?? this.chats.map((e0) => e0).toList(),
      answers: answers is int? ? answers : this.answers,
    );
  }
}
