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
import '../reviews/review_side.dart' as _ixl038y9;

/// Where something a review's code uses is defined (S116), as
/// `reviews.definition` gives it.
abstract class ReviewPlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewPlace._({
    required this.path,
    required this.side,
    required this.line,
    required this.start,
    required this.length,
    required this.text,
  });

  factory ReviewPlace({
    required String path,
    required _ixl038y9.ReviewSide side,
    required int line,
    required int start,
    required int length,
    required String text,
  }) = _ReviewPlaceImpl;

  factory ReviewPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewPlace(
      path: jsonSerialization['path'] as String,
      side: _ixl038y9.ReviewSide.fromJson(
        (jsonSerialization['side'] as String),
      ),
      line: jsonSerialization['line'] as int,
      start: jsonSerialization['start'] as int,
      length: jsonSerialization['length'] as int,
      text: jsonSerialization['text'] as String,
    );
  }

  /// Its file: from the review's folder's top, as a review's files are,
  /// when it's in it, else its full path, as one of the SDK's.
  String path;

  /// The end its text is at: the base's for a file's text there, else the
  /// head's.
  _ixl038y9.ReviewSide side;

  /// Its line, from 1, and where its name starts in it and how long it
  /// is, as a token's.
  int line;

  int start;

  int length;

  /// Its line's text.
  String text;

  /// Returns a shallow copy of this [ReviewPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewPlace copyWith({
    String? path,
    _ixl038y9.ReviewSide? side,
    int? line,
    int? start,
    int? length,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewPlace',
      'path': path,
      'side': side.toJson(),
      'line': line,
      'start': start,
      'length': length,
      'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewPlace',
      'path': path,
      'side': side.toJson(),
      'line': line,
      'start': start,
      'length': length,
      'text': text,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewPlaceImpl extends ReviewPlace {
  _ReviewPlaceImpl({
    required String path,
    required _ixl038y9.ReviewSide side,
    required int line,
    required int start,
    required int length,
    required String text,
  }) : super._(
         path: path,
         side: side,
         line: line,
         start: start,
         length: length,
         text: text,
       );

  /// Returns a shallow copy of this [ReviewPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewPlace copyWith({
    String? path,
    _ixl038y9.ReviewSide? side,
    int? line,
    int? start,
    int? length,
    String? text,
  }) {
    return ReviewPlace(
      path: path ?? this.path,
      side: side ?? this.side,
      line: line ?? this.line,
      start: start ?? this.start,
      length: length ?? this.length,
      text: text ?? this.text,
    );
  }
}
