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
import '../reviews/review_landed.dart' as _i9eun06a;

/// A commit of a review (S115).
abstract class ReviewCommit
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCommit._({
    required this.sha,
    this.key,
    String? folder,
    bool? uncommitted,
    required this.subject,
    required this.author,
    required this.at,
    required this.files,
    this.changes,
    this.parents,
    this.message,
    this.landed,
  }) : folder = folder ?? '',
       uncommitted = uncommitted ?? false;

  factory ReviewCommit({
    required String sha,
    String? key,
    String? folder,
    bool? uncommitted,
    required String subject,
    required String author,
    required DateTime at,
    required List<String> files,
    List<String>? changes,
    List<String>? parents,
    String? message,
    List<_i9eun06a.ReviewLanded>? landed,
  }) = _ReviewCommitImpl;

  factory ReviewCommit.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCommit(
      sha: jsonSerialization['sha'] as String,
      key: jsonSerialization['key'] as String?,
      folder: jsonSerialization['folder'] as String?,
      uncommitted: jsonSerialization['uncommitted'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['uncommitted']),
      subject: jsonSerialization['subject'] as String,
      author: jsonSerialization['author'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      files: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['files'],
      ),
      changes: jsonSerialization['changes'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['changes'],
            ),
      parents: jsonSerialization['parents'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<String>>(
              jsonSerialization['parents'],
            ),
      message: jsonSerialization['message'] as String?,
      landed: jsonSerialization['landed'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_i9eun06a.ReviewLanded>>(
              jsonSerialization['landed'],
            ),
    );
  }

  String sha;

  /// What its row in the review's state is keyed by: its sha in the
  /// folder the chat started in, else `<folder's key>@<sha>`, as a
  /// commit two folders share is a row in each (S130).
  String? key;

  /// Its folder's key ([ReviewFolderView.key]).
  String folder;

  /// Whether it stands for what isn't committed yet in its folder
  /// (S130), last of its folder's: Not committed.
  bool uncommitted;

  /// Its message's first line.
  String subject;

  String author;

  /// When it was written, in UTC.
  DateTime at;

  /// The review's files it changed, in the review's order, as `git log`
  /// lists them over the review's range (S224): read with the list,
  /// never blamed.
  List<String> files;

  /// The ids of the review's changes it wrote lines in, its lens: null
  /// until it's read (S224; review.md, Code first), from the blame of its
  /// [files] alone, as `reviews.commitChanges` reads it as its row shows
  /// or its card opens.
  List<String>? changes;

  /// Its parents' shas, the first first (S199; review.md, Round 4,
  /// Commits): none for a root commit; its head's for what isn't
  /// committed yet. Null from a server before them.
  List<String>? parents;

  /// Its whole message, its subject first, with no blank lines at its
  /// ends (S199); null for what isn't committed yet, or from a server
  /// before it.
  String? message;

  /// The units of Ruddr's team that landed it, in its land's order
  /// (S199); null for a commit no land of the team made.
  List<_i9eun06a.ReviewLanded>? landed;

  /// Returns a shallow copy of this [ReviewCommit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCommit copyWith({
    String? sha,
    String? key,
    String? folder,
    bool? uncommitted,
    String? subject,
    String? author,
    DateTime? at,
    List<String>? files,
    List<String>? changes = const _isc.$UndefinedList<String>(),
    List<String>? parents = const _isc.$UndefinedList<String>(),
    String? message,
    List<_i9eun06a.ReviewLanded>? landed =
        const _isc.$UndefinedList<_i9eun06a.ReviewLanded>(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCommit',
      'sha': sha,
      if (key != null) 'key': key,
      'folder': folder,
      'uncommitted': uncommitted,
      'subject': subject,
      'author': author,
      'at': at.toJson(),
      'files': files.toJson(),
      if (changes != null) 'changes': changes?.toJson(),
      if (parents != null) 'parents': parents?.toJson(),
      if (message != null) 'message': message,
      if (landed != null)
        'landed': landed?.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCommit',
      'sha': sha,
      if (key != null) 'key': key,
      'folder': folder,
      'uncommitted': uncommitted,
      'subject': subject,
      'author': author,
      'at': at.toJson(),
      'files': files.toJson(),
      if (changes != null) 'changes': changes?.toJson(),
      if (parents != null) 'parents': parents?.toJson(),
      if (message != null) 'message': message,
      if (landed != null)
        'landed': landed?.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewCommitImpl extends ReviewCommit {
  _ReviewCommitImpl({
    required String sha,
    String? key,
    String? folder,
    bool? uncommitted,
    required String subject,
    required String author,
    required DateTime at,
    required List<String> files,
    List<String>? changes,
    List<String>? parents,
    String? message,
    List<_i9eun06a.ReviewLanded>? landed,
  }) : super._(
         sha: sha,
         key: key,
         folder: folder,
         uncommitted: uncommitted,
         subject: subject,
         author: author,
         at: at,
         files: files,
         changes: changes,
         parents: parents,
         message: message,
         landed: landed,
       );

  /// Returns a shallow copy of this [ReviewCommit]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCommit copyWith({
    String? sha,
    Object? key = _Undefined,
    String? folder,
    bool? uncommitted,
    String? subject,
    String? author,
    DateTime? at,
    List<String>? files,
    List<String>? changes = const _isc.$UndefinedList<String>(),
    List<String>? parents = const _isc.$UndefinedList<String>(),
    Object? message = _Undefined,
    List<_i9eun06a.ReviewLanded>? landed =
        const _isc.$UndefinedList<_i9eun06a.ReviewLanded>(),
  }) {
    return ReviewCommit(
      sha: sha ?? this.sha,
      key: key is String? ? key : this.key,
      folder: folder ?? this.folder,
      uncommitted: uncommitted ?? this.uncommitted,
      subject: subject ?? this.subject,
      author: author ?? this.author,
      at: at ?? this.at,
      files: files ?? this.files.map((e0) => e0).toList(),
      changes: changes is _isc.UndefinedSentinel
          ? this.changes?.map((e0) => e0).toList()
          : changes,
      parents: parents is _isc.UndefinedSentinel
          ? this.parents?.map((e0) => e0).toList()
          : parents,
      message: message is String? ? message : this.message,
      landed: landed is _isc.UndefinedSentinel
          ? this.landed?.map((e0) => e0.copyWith()).toList()
          : landed,
    );
  }
}
