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
import '../../reviews/review_group.dart' as _ibo82kb1;
import '../../reviews/review_pull.dart' as _il1fogni;
import '../../reviews/review_size.dart' as _iffy7jpt;
import '../../reviews/review_source.dart' as _ixdgis6f;

/// What a review's card draws of it (S154): its view's head and counts,
/// read with no open of it, so neither its open time nor its language
/// servers move. A closed review's says what it held as it closed (S1022).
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
    this.size,
    this.group,
    this.pull,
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
    _iffy7jpt.ReviewSize? size,
    _ibo82kb1.ReviewGroup? group,
    _il1fogni.ReviewPull? pull,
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
      size: jsonSerialization['size'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_iffy7jpt.ReviewSize>(
              jsonSerialization['size'],
            ),
      group: jsonSerialization['group'] == null
          ? null
          : _ibo82kb1.ReviewGroup.fromJson(
              (jsonSerialization['group'] as String),
            ),
      pull: jsonSerialization['pull'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<_il1fogni.ReviewPull>(
              jsonSerialization['pull'],
            ),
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

  /// How much it changes, as its row in Work counts it (S1022): [files] counts
  /// generated ones too. Null until its code is read, and for one that closed
  /// before S1022.
  _iffy7jpt.ReviewSize? size;

  /// Where its row in Work stands (S1022): Waiting on you, To review or
  /// Reviewed; null while it isn't known.
  _ibo82kb1.ReviewGroup? group;

  /// How its pull request stands (S1022); null for a review of none.
  _il1fogni.ReviewPull? pull;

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
    _iffy7jpt.ReviewSize? size = const _UndefinedChatReview$size(),
    _ibo82kb1.ReviewGroup? group,
    _il1fogni.ReviewPull? pull = const _UndefinedChatReview$pull(),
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
      if (size != null) 'size': size?.toJson(),
      if (group != null) 'group': group?.toJson(),
      if (pull != null) 'pull': pull?.toJson(),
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
      if (size != null) 'size': size?.toJsonForProtocol(),
      if (group != null) 'group': group?.toJson(),
      if (pull != null) 'pull': pull?.toJsonForProtocol(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _UndefinedChatReview$size extends _isc.UndefinedSentinel
    implements _iffy7jpt.ReviewSize {
  const _UndefinedChatReview$size();
}

class _UndefinedChatReview$pull extends _isc.UndefinedSentinel
    implements _il1fogni.ReviewPull {
  const _UndefinedChatReview$pull();
}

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
    _iffy7jpt.ReviewSize? size,
    _ibo82kb1.ReviewGroup? group,
    _il1fogni.ReviewPull? pull,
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
         size: size,
         group: group,
         pull: pull,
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
    _iffy7jpt.ReviewSize? size = const _UndefinedChatReview$size(),
    Object? group = _Undefined,
    _il1fogni.ReviewPull? pull = const _UndefinedChatReview$pull(),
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
      size: size is _isc.UndefinedSentinel ? this.size?.copyWith() : size,
      group: group is _ibo82kb1.ReviewGroup? ? group : this.group,
      pull: pull is _isc.UndefinedSentinel ? this.pull?.copyWith() : pull,
    );
  }
}
