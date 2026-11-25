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
import '../reviews/review_commit.dart' as _iahb1qze;

/// A force push of a review's folder as the app draws it (S200;
/// review.md, Round 4, Commits; [ReviewView.pushes]): History's dashed
/// ring, over the commit [onto] names, the commits it replaced under it.
abstract class ReviewPushView
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPushView._({
    String? folder,
    required this.at,
    required this.was,
    required this.head,
    this.onto,
    required this.replaced,
  }) : folder = folder ?? '';

  factory ReviewPushView({
    String? folder,
    required DateTime at,
    required String was,
    required String head,
    String? onto,
    required List<_iahb1qze.ReviewCommit> replaced,
  }) = _ReviewPushViewImpl;

  factory ReviewPushView.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPushView(
      folder: jsonSerialization['folder'] as String?,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      was: jsonSerialization['was'] as String,
      head: jsonSerialization['head'] as String,
      onto: jsonSerialization['onto'] as String?,
      replaced: _iiuo4gst.Protocol().deserialize<List<_iahb1qze.ReviewCommit>>(
        jsonSerialization['replaced'],
      ),
    );
  }

  /// Its folder's key ([ReviewFolderView.key]).
  String folder;

  /// When the review found its head moved, in UTC.
  DateTime at;

  /// The head it replaced, and the one it moved to.
  String was;

  String head;

  /// Where those two last met (their merge base): the commit of its
  /// folder's it stands over, newest first; under every one of them when
  /// its folder's commits don't hold it, as a base the push moved past,
  /// or null, for nowhere.
  String? onto;

  /// The commits it replaced, oldest first, as the review read them then:
  /// none of them has changes of the review's now ([ReviewCommit.files]
  /// and [ReviewCommit.changes] empty).
  List<_iahb1qze.ReviewCommit> replaced;

  /// Returns a shallow copy of this [ReviewPushView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPushView copyWith({
    String? folder,
    DateTime? at,
    String? was,
    String? head,
    String? onto,
    List<_iahb1qze.ReviewCommit>? replaced,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPushView',
      'folder': folder,
      'at': at.toJson(),
      'was': was,
      'head': head,
      if (onto != null) 'onto': onto,
      'replaced': replaced.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPushView',
      'folder': folder,
      'at': at.toJson(),
      'was': was,
      'head': head,
      if (onto != null) 'onto': onto,
      'replaced': replaced.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPushViewImpl extends ReviewPushView {
  _ReviewPushViewImpl({
    String? folder,
    required DateTime at,
    required String was,
    required String head,
    String? onto,
    required List<_iahb1qze.ReviewCommit> replaced,
  }) : super._(
         folder: folder,
         at: at,
         was: was,
         head: head,
         onto: onto,
         replaced: replaced,
       );

  /// Returns a shallow copy of this [ReviewPushView]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPushView copyWith({
    String? folder,
    DateTime? at,
    String? was,
    String? head,
    Object? onto = _Undefined,
    List<_iahb1qze.ReviewCommit>? replaced,
  }) {
    return ReviewPushView(
      folder: folder ?? this.folder,
      at: at ?? this.at,
      was: was ?? this.was,
      head: head ?? this.head,
      onto: onto is String? ? onto : this.onto,
      replaced: replaced ?? this.replaced.map((e0) => e0.copyWith()).toList(),
    );
  }
}
