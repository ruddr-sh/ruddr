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
import '../reviews/review_token_kind.dart' as _im1sro4z;

/// A token of a line of a review's change (S116), for its highlighting.
abstract class ReviewToken
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewToken._({
    required this.line,
    required this.start,
    required this.length,
    required this.kind,
  });

  factory ReviewToken({
    required int line,
    required int start,
    required int length,
    required _im1sro4z.ReviewTokenKind kind,
  }) = _ReviewTokenImpl;

  factory ReviewToken.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewToken(
      line: jsonSerialization['line'] as int,
      start: jsonSerialization['start'] as int,
      length: jsonSerialization['length'] as int,
      kind: _im1sro4z.ReviewTokenKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
    );
  }

  /// Its line's number at its end, from 1, as [ReviewLine.oldLine] or
  /// [ReviewLine.newLine] counts it.
  int line;

  /// Where it starts in its line's text and how long it is, in UTF-16
  /// code units, as Dart's strings count them.
  int start;

  int length;

  _im1sro4z.ReviewTokenKind kind;

  /// Returns a shallow copy of this [ReviewToken]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewToken copyWith({
    int? line,
    int? start,
    int? length,
    _im1sro4z.ReviewTokenKind? kind,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewToken',
      'line': line,
      'start': start,
      'length': length,
      'kind': kind.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewToken',
      'line': line,
      'start': start,
      'length': length,
      'kind': kind.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewTokenImpl extends ReviewToken {
  _ReviewTokenImpl({
    required int line,
    required int start,
    required int length,
    required _im1sro4z.ReviewTokenKind kind,
  }) : super._(
         line: line,
         start: start,
         length: length,
         kind: kind,
       );

  /// Returns a shallow copy of this [ReviewToken]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewToken copyWith({
    int? line,
    int? start,
    int? length,
    _im1sro4z.ReviewTokenKind? kind,
  }) {
    return ReviewToken(
      line: line ?? this.line,
      start: start ?? this.start,
      length: length ?? this.length,
      kind: kind ?? this.kind,
    );
  }
}
