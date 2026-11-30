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

/// What a Post review sent (S258).
abstract class ReviewPosted
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPosted._({
    this.url,
    required this.comments,
    required this.replies,
  });

  factory ReviewPosted({
    String? url,
    required int comments,
    required int replies,
  }) = _ReviewPostedImpl;

  factory ReviewPosted.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPosted(
      url: jsonSerialization['url'] as String?,
      comments: jsonSerialization['comments'] as int,
      replies: jsonSerialization['replies'] as int,
    );
  }

  /// The review's page on GitHub; null when none went, only replies.
  String? url;

  /// How many comments on lines its review carried, and how many replies
  /// went after it.
  int comments;

  int replies;

  /// Returns a shallow copy of this [ReviewPosted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPosted copyWith({
    String? url,
    int? comments,
    int? replies,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPosted',
      if (url != null) 'url': url,
      'comments': comments,
      'replies': replies,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPosted',
      if (url != null) 'url': url,
      'comments': comments,
      'replies': replies,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewPostedImpl extends ReviewPosted {
  _ReviewPostedImpl({
    String? url,
    required int comments,
    required int replies,
  }) : super._(
         url: url,
         comments: comments,
         replies: replies,
       );

  /// Returns a shallow copy of this [ReviewPosted]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPosted copyWith({
    Object? url = _Undefined,
    int? comments,
    int? replies,
  }) {
    return ReviewPosted(
      url: url is String? ? url : this.url,
      comments: comments ?? this.comments,
      replies: replies ?? this.replies,
    );
  }
}
