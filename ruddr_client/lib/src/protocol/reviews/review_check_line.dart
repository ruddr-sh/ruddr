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
import '../reviews/review_check_mark.dart' as _iho7ma7u;

/// One line of a check's log (S970).
abstract class ReviewCheckLine
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCheckLine._({
    this.at,
    this.mark,
    required this.text,
  });

  factory ReviewCheckLine({
    DateTime? at,
    _iho7ma7u.ReviewCheckMark? mark,
    required String text,
  }) = _ReviewCheckLineImpl;

  factory ReviewCheckLine.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCheckLine(
      at: jsonSerialization['at'] == null
          ? null
          : _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      mark: jsonSerialization['mark'] == null
          ? null
          : _iho7ma7u.ReviewCheckMark.fromJson(
              (jsonSerialization['mark'] as String),
            ),
      text: jsonSerialization['text'] as String,
    );
  }

  /// When it was written, in UTC, as GitHub puts before it; null for one
  /// GitHub puts none before.
  DateTime? at;

  /// What GitHub marks it as; null for most.
  _iho7ma7u.ReviewCheckMark? mark;

  /// Its words, without its time and its mark, its colours (ANSI) as they
  /// came.
  String text;

  /// Returns a shallow copy of this [ReviewCheckLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCheckLine copyWith({
    DateTime? at = const _isc.$UndefinedDateTime(),
    _iho7ma7u.ReviewCheckMark? mark,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCheckLine',
      if (at != null) 'at': at?.toJson(),
      if (mark != null) 'mark': mark?.toJson(),
      'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCheckLine',
      if (at != null) 'at': at?.toJson(),
      if (mark != null) 'mark': mark?.toJson(),
      'text': text,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _ReviewCheckLineImpl extends ReviewCheckLine {
  _ReviewCheckLineImpl({
    DateTime? at,
    _iho7ma7u.ReviewCheckMark? mark,
    required String text,
  }) : super._(
         at: at,
         mark: mark,
         text: text,
       );

  /// Returns a shallow copy of this [ReviewCheckLine]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCheckLine copyWith({
    DateTime? at = const _isc.$UndefinedDateTime(),
    Object? mark = _Undefined,
    String? text,
  }) {
    return ReviewCheckLine(
      at: at is _isc.UndefinedSentinel ? this.at : at,
      mark: mark is _iho7ma7u.ReviewCheckMark? ? mark : this.mark,
      text: text ?? this.text,
    );
  }
}
