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

/// A folder of a chat's review as the app draws it (S130; review.md,
/// Round 3): a group of its list, under its name and branch.
abstract class ReviewFolderView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewFolderView._({
    required this.key,
    required this.path,
    required this.name,
    required this.branch,
    required this.baseBranch,
    required this.base,
    required this.head,
    this.uncommitted,
    bool? started,
  }) : started = started ?? false;

  factory ReviewFolderView({
    required String key,
    required String path,
    required String name,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    String? uncommitted,
    bool? started,
  }) = _ReviewFolderViewImpl;

  factory ReviewFolderView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewFolderView(
      key: jsonSerialization['key'] as String,
      path: jsonSerialization['path'] as String,
      name: jsonSerialization['name'] as String,
      branch: jsonSerialization['branch'] as String,
      baseBranch: jsonSerialization['baseBranch'] as String,
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      uncommitted: jsonSerialization['uncommitted'] as String?,
      started: jsonSerialization['started'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['started']),
    );
  }

  /// What its files' paths start with ([ReviewFile.path]): empty for the
  /// folder the chat started in, else this folder's path from there, as
  /// `../kestrel-optimizer` or `.claude/worktrees/x`.
  String key;

  /// Its full path, and its own name, as `kestrel-optimizer`.
  String path;

  String name;

  /// The branch it has checked out, and the one it's against.
  String branch;

  String baseBranch;

  /// Where its changes start, and the commit its branch is at.
  String base;

  String head;

  /// The commit standing for what isn't committed yet, over [head]: its
  /// changes run from [base] to it, and the lines it wrote name it. Null
  /// for nothing, its changes running to [head].
  String? uncommitted;

  /// Whether the chat started in it.
  bool started;

  /// Returns a shallow copy of this [ReviewFolderView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewFolderView copyWith({
    String? key,
    String? path,
    String? name,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    String? uncommitted,
    bool? started,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewFolderView',
      'key': key,
      'path': path,
      'name': name,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (uncommitted != null) 'uncommitted': uncommitted,
      'started': started,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewFolderView',
      'key': key,
      'path': path,
      'name': name,
      'branch': branch,
      'baseBranch': baseBranch,
      'base': base,
      'head': head,
      if (uncommitted != null) 'uncommitted': uncommitted,
      'started': started,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewFolderViewImpl extends ReviewFolderView {
  _ReviewFolderViewImpl({
    required String key,
    required String path,
    required String name,
    required String branch,
    required String baseBranch,
    required String base,
    required String head,
    String? uncommitted,
    bool? started,
  }) : super._(
         key: key,
         path: path,
         name: name,
         branch: branch,
         baseBranch: baseBranch,
         base: base,
         head: head,
         uncommitted: uncommitted,
         started: started,
       );

  /// Returns a shallow copy of this [ReviewFolderView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewFolderView copyWith({
    String? key,
    String? path,
    String? name,
    String? branch,
    String? baseBranch,
    String? base,
    String? head,
    Object? uncommitted = _Undefined,
    bool? started,
  }) {
    return ReviewFolderView(
      key: key ?? this.key,
      path: path ?? this.path,
      name: name ?? this.name,
      branch: branch ?? this.branch,
      baseBranch: baseBranch ?? this.baseBranch,
      base: base ?? this.base,
      head: head ?? this.head,
      uncommitted: uncommitted is String? ? uncommitted : this.uncommitted,
      started: started ?? this.started,
    );
  }
}
