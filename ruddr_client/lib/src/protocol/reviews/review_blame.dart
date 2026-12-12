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
import '../reviews/review_blame_commit.dart' as _ic8nu88s;

/// A file's blame (S199; review.md, Round 4, Blame on the cursor's line):
/// each of its lines' commits, as git's blame gives them, at a review's
/// head or as a worktree's file stands in Files. A file git can't blame,
/// as one outside git, has no lines and no commits.
abstract class ReviewBlame
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewBlame._({
    required this.path,
    this.head,
    required this.commits,
    required this.lines,
  });

  factory ReviewBlame({
    required String path,
    String? head,
    required List<_ic8nu88s.ReviewBlameCommit> commits,
    required List<int> lines,
  }) = _ReviewBlameImpl;

  factory ReviewBlame.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewBlame(
      path: jsonSerialization['path'] as String,
      head: jsonSerialization['head'] as String?,
      commits: _iiuo4gst.Protocol()
          .deserialize<List<_ic8nu88s.ReviewBlameCommit>>(
            jsonSerialization['commits'],
          ),
      lines: _iiuo4gst.Protocol().deserialize<List<int>>(
        jsonSerialization['lines'],
      ),
    );
  }

  /// The file's path, as it was asked: a review's carries its folder
  /// (ReviewFile.path).
  String path;

  /// The commit its lines were blamed at: for a review's file, its
  /// folder's head as it was read (ReviewCode.head), or the commit it
  /// was asked at, as History opens it (S440); null in Files, whose file
  /// is blamed as its text stands.
  String? head;

  /// The commits its lines came from, in the order its lines first name
  /// them: each once, and a land of several units once for each of them
  /// its lines name ([ReviewBlameCommit.landed]).
  List<_ic8nu88s.ReviewBlameCommit> commits;

  /// Each line's commit, by its number from 1: its place in [commits].
  List<int> lines;

  /// Returns a shallow copy of this [ReviewBlame]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewBlame copyWith({
    String? path,
    String? head,
    List<_ic8nu88s.ReviewBlameCommit>? commits,
    List<int>? lines,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewBlame',
      'path': path,
      if (head != null) 'head': head,
      'commits': commits.toJson(valueToJson: (v) => v.toJson()),
      'lines': lines.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewBlame',
      'path': path,
      if (head != null) 'head': head,
      'commits': commits.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'lines': lines.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewBlameImpl extends ReviewBlame {
  _ReviewBlameImpl({
    required String path,
    String? head,
    required List<_ic8nu88s.ReviewBlameCommit> commits,
    required List<int> lines,
  }) : super._(
         path: path,
         head: head,
         commits: commits,
         lines: lines,
       );

  /// Returns a shallow copy of this [ReviewBlame]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewBlame copyWith({
    String? path,
    Object? head = _Undefined,
    List<_ic8nu88s.ReviewBlameCommit>? commits,
    List<int>? lines,
  }) {
    return ReviewBlame(
      path: path ?? this.path,
      head: head is String? ? head : this.head,
      commits: commits ?? this.commits.map((e0) => e0.copyWith()).toList(),
      lines: lines ?? this.lines.map((e0) => e0).toList(),
    );
  }
}
