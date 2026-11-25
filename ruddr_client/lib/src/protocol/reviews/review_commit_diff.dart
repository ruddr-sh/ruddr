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
import '../reviews/review_file.dart' as _im9tu9vl;

/// What a commit of a review alone changed (S200; review.md, Round 4,
/// Commits), as `reviews.commitDiff` gives it: Only its changes, and its
/// files' diffs as History opens them, from its first parent to it.
abstract class ReviewCommitDiff
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCommitDiff._({
    required this.key,
    required this.sha,
    String? folder,
    this.parent,
    required this.files,
  }) : folder = folder ?? '';

  factory ReviewCommitDiff({
    required String key,
    required String sha,
    String? folder,
    String? parent,
    required List<_im9tu9vl.ReviewFile> files,
  }) = _ReviewCommitDiffImpl;

  factory ReviewCommitDiff.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCommitDiff(
      key: jsonSerialization['key'] as String,
      sha: jsonSerialization['sha'] as String,
      folder: jsonSerialization['folder'] as String?,
      parent: jsonSerialization['parent'] as String?,
      files: _iiuo4gst.Protocol().deserialize<List<_im9tu9vl.ReviewFile>>(
        jsonSerialization['files'],
      ),
    );
  }

  /// The commit as the review names it ([ReviewCommit.key]), its sha, and
  /// its folder's key.
  String key;

  String sha;

  String folder;

  /// The commit its diff runs from: its first parent; null for one with
  /// none, whose diff runs from nothing.
  String? parent;

  /// Its files, in git's order, as a review's ([ReviewFile]): each path
  /// carrying its folder's key, each change's lines with their numbers at
  /// both ends, each added or removed line the commit's own. A folded
  /// file's one change ([ReviewFile.folded]), generated code's or one too
  /// long to show whole, has no lines, and counts the lines it removes and
  /// adds, unless the file was asked for by its path, which reads them.
  List<_im9tu9vl.ReviewFile> files;

  /// Returns a shallow copy of this [ReviewCommitDiff]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCommitDiff copyWith({
    String? key,
    String? sha,
    String? folder,
    String? parent,
    List<_im9tu9vl.ReviewFile>? files,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCommitDiff',
      'key': key,
      'sha': sha,
      'folder': folder,
      if (parent != null) 'parent': parent,
      'files': files.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCommitDiff',
      'key': key,
      'sha': sha,
      'folder': folder,
      if (parent != null) 'parent': parent,
      'files': files.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewCommitDiffImpl extends ReviewCommitDiff {
  _ReviewCommitDiffImpl({
    required String key,
    required String sha,
    String? folder,
    String? parent,
    required List<_im9tu9vl.ReviewFile> files,
  }) : super._(
         key: key,
         sha: sha,
         folder: folder,
         parent: parent,
         files: files,
       );

  /// Returns a shallow copy of this [ReviewCommitDiff]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCommitDiff copyWith({
    String? key,
    String? sha,
    String? folder,
    Object? parent = _Undefined,
    List<_im9tu9vl.ReviewFile>? files,
  }) {
    return ReviewCommitDiff(
      key: key ?? this.key,
      sha: sha ?? this.sha,
      folder: folder ?? this.folder,
      parent: parent is String? ? parent : this.parent,
      files: files ?? this.files.map((e0) => e0.copyWith()).toList(),
    );
  }
}
