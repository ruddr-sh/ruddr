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
import '../reviews/review_line_kind.dart' as _i74ayzuo;

/// A line of a review's change (S115).
abstract class ReviewLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewLine._({
    required this.kind,
    this.oldLine,
    this.newLine,
    required this.text,
    this.commit,
  });

  factory ReviewLine({
    required _i74ayzuo.ReviewLineKind kind,
    int? oldLine,
    int? newLine,
    required String text,
    String? commit,
  }) = _ReviewLineImpl;

  factory ReviewLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewLine(
      kind: _i74ayzuo.ReviewLineKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      oldLine: jsonSerialization['oldLine'] as int?,
      newLine: jsonSerialization['newLine'] as int?,
      text: jsonSerialization['text'] as String,
      commit: jsonSerialization['commit'] as String?,
    );
  }

  _i74ayzuo.ReviewLineKind kind;

  /// Its number at the base: null for an added line.
  int? oldLine;

  /// Its number at the head: null for a removed line.
  int? newLine;

  String text;

  /// The commit that wrote it, an added line's, or removed it, a
  /// removed line's; null for a line around the change, or one blame
  /// gives to none of the review's commits.
  String? commit;

  /// Returns a shallow copy of this [ReviewLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewLine copyWith({
    _i74ayzuo.ReviewLineKind? kind,
    int? oldLine,
    int? newLine,
    String? text,
    String? commit,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewLine',
      'kind': kind.toJson(),
      if (oldLine != null) 'oldLine': oldLine,
      if (newLine != null) 'newLine': newLine,
      'text': text,
      if (commit != null) 'commit': commit,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewLine',
      'kind': kind.toJson(),
      if (oldLine != null) 'oldLine': oldLine,
      if (newLine != null) 'newLine': newLine,
      'text': text,
      if (commit != null) 'commit': commit,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewLineImpl extends ReviewLine {
  _ReviewLineImpl({
    required _i74ayzuo.ReviewLineKind kind,
    int? oldLine,
    int? newLine,
    required String text,
    String? commit,
  }) : super._(
         kind: kind,
         oldLine: oldLine,
         newLine: newLine,
         text: text,
         commit: commit,
       );

  /// Returns a shallow copy of this [ReviewLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewLine copyWith({
    _i74ayzuo.ReviewLineKind? kind,
    Object? oldLine = _Undefined,
    Object? newLine = _Undefined,
    String? text,
    Object? commit = _Undefined,
  }) {
    return ReviewLine(
      kind: kind ?? this.kind,
      oldLine: oldLine is int? ? oldLine : this.oldLine,
      newLine: newLine is int? ? newLine : this.newLine,
      text: text ?? this.text,
      commit: commit is String? ? commit : this.commit,
    );
  }
}
