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

/// Where your last review stood on a folder's line (S200; review.md,
/// Round 4, Commits; [ReviewState.seen]): History's flag.
abstract class ReviewSeen
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewSeen._({
    String? folder,
    required this.head,
    this.after,
    this.at,
  }) : folder = folder ?? '';

  factory ReviewSeen({
    String? folder,
    required String head,
    String? after,
    DateTime? at,
  }) = _ReviewSeenImpl;

  factory ReviewSeen.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewSeen(
      folder: jsonSerialization['folder'] as String?,
      head: jsonSerialization['head'] as String,
      after: jsonSerialization['after'] as String?,
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Its folder's key ([ReviewFolderView.key]).
  String folder;

  /// The head you last looked at there (Seen).
  String head;

  /// The commit it stands after, oldest first: [head] itself where its
  /// folder's commits, or those a force push replaced
  /// ([ReviewPushView.replaced]), hold it; else the newest of its
  /// folder's commits [head] holds. Null for none of them: it stands
  /// before them all, at its folder's base.
  String? after;

  /// When you last looked there (S459; review.md, *A unit scopes the
  /// review*), as History's flag says it: the time of the Seen that
  /// moved [head], a whole one or one a unit's scope asked. Null where
  /// the review's own time stands for it ([ReviewState.seenAt]): from a
  /// server before S459, or for a folder last seen before it.
  DateTime? at;

  /// Returns a shallow copy of this [ReviewSeen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewSeen copyWith({
    String? folder,
    String? head,
    String? after,
    DateTime? at = const _isc.$UndefinedDateTime(),
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewSeen',
      'folder': folder,
      'head': head,
      if (after != null) 'after': after,
      if (at != null) 'at': at?.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewSeen',
      'folder': folder,
      'head': head,
      if (after != null) 'after': after,
      if (at != null) 'at': at?.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewSeenImpl extends ReviewSeen {
  _ReviewSeenImpl({
    String? folder,
    required String head,
    String? after,
    DateTime? at,
  }) : super._(
         folder: folder,
         head: head,
         after: after,
         at: at,
       );

  /// Returns a shallow copy of this [ReviewSeen]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewSeen copyWith({
    String? folder,
    String? head,
    Object? after = _Undefined,
    DateTime? at = const _isc.$UndefinedDateTime(),
  }) {
    return ReviewSeen(
      folder: folder ?? this.folder,
      head: head ?? this.head,
      after: after is String? ? after : this.after,
      at: at is _isc.UndefinedSentinel ? this.at : at,
    );
  }
}
