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
import '../../reviews/review_source.dart' as _ixdgis6f;

/// What a review's card draws of it (S154): its view's head and counts,
/// read with no open of it, so neither its open time nor its language
/// servers move.
abstract class ChatReview
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatReview._({
    required this.source,
    this.title,
    required this.branch,
    required this.baseBranch,
    required this.head,
    required this.folders,
    required this.files,
    required this.units,
    required this.commits,
  });

  factory ChatReview({
    required _ixdgis6f.ReviewSource source,
    String? title,
    required String branch,
    required String baseBranch,
    required String head,
    required int folders,
    required int files,
    required int units,
    required int commits,
  }) = _ChatReviewImpl;

  factory ChatReview.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatReview(
      source: _ixdgis6f.ReviewSource.fromJson(
        (jsonSerialization['source'] as String),
      ),
      title: jsonSerialization['title'] as String?,
      branch: jsonSerialization['branch'] as String,
      baseBranch: jsonSerialization['baseBranch'] as String,
      head: jsonSerialization['head'] as String,
      folders: jsonSerialization['folders'] as int,
      files: jsonSerialization['files'] as int,
      units: jsonSerialization['units'] as int,
      commits: jsonSerialization['commits'] as int,
    );
  }

  _ixdgis6f.ReviewSource source;

  /// A PR's title; null for a branch's.
  String? title;

  String branch;

  String baseBranch;

  /// The commit it reads to.
  String head;

  /// How many folders, files, units and commits its view holds.
  int folders;

  int files;

  int units;

  int commits;

  /// Returns a shallow copy of this [ChatReview]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatReview copyWith({
    _ixdgis6f.ReviewSource? source,
    String? title,
    String? branch,
    String? baseBranch,
    String? head,
    int? folders,
    int? files,
    int? units,
    int? commits,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatReview',
      'source': source.toJson(),
      if (title != null) 'title': title,
      'branch': branch,
      'baseBranch': baseBranch,
      'head': head,
      'folders': folders,
      'files': files,
      'units': units,
      'commits': commits,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatReview',
      'source': source.toJson(),
      if (title != null) 'title': title,
      'branch': branch,
      'baseBranch': baseBranch,
      'head': head,
      'folders': folders,
      'files': files,
      'units': units,
      'commits': commits,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ChatReviewImpl extends ChatReview {
  _ChatReviewImpl({
    required _ixdgis6f.ReviewSource source,
    String? title,
    required String branch,
    required String baseBranch,
    required String head,
    required int folders,
    required int files,
    required int units,
    required int commits,
  }) : super._(
         source: source,
         title: title,
         branch: branch,
         baseBranch: baseBranch,
         head: head,
         folders: folders,
         files: files,
         units: units,
         commits: commits,
       );

  /// Returns a shallow copy of this [ChatReview]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatReview copyWith({
    _ixdgis6f.ReviewSource? source,
    Object? title = _Undefined,
    String? branch,
    String? baseBranch,
    String? head,
    int? folders,
    int? files,
    int? units,
    int? commits,
  }) {
    return ChatReview(
      source: source ?? this.source,
      title: title is String? ? title : this.title,
      branch: branch ?? this.branch,
      baseBranch: baseBranch ?? this.baseBranch,
      head: head ?? this.head,
      folders: folders ?? this.folders,
      files: files ?? this.files,
      units: units ?? this.units,
      commits: commits ?? this.commits,
    );
  }
}
