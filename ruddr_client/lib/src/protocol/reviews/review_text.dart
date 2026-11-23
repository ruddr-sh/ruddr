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

/// A text of a review's file at one of its ends (S172), by its blob, as
/// `reviews.texts` gives it: the app keeps it by its blob, and shows the
/// file's lines from it before their colours come.
abstract class ReviewText
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewText._({
    required this.blob,
    required this.text,
  });

  factory ReviewText({
    required String blob,
    required String text,
  }) = _ReviewTextImpl;

  factory ReviewText.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewText(
      blob: jsonSerialization['blob'] as String,
      text: jsonSerialization['text'] as String,
    );
  }

  /// Its blob, as [ReviewFile.oldBlob] or [ReviewFile.newBlob] names it.
  String blob;

  /// Its text, as git holds it, read as UTF-8, a malformed byte as
  /// U+FFFD.
  String text;

  /// Returns a shallow copy of this [ReviewText]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewText copyWith({
    String? blob,
    String? text,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewText',
      'blob': blob,
      'text': text,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewText',
      'blob': blob,
      'text': text,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewTextImpl extends ReviewText {
  _ReviewTextImpl({
    required String blob,
    required String text,
  }) : super._(
         blob: blob,
         text: text,
       );

  /// Returns a shallow copy of this [ReviewText]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewText copyWith({
    String? blob,
    String? text,
  }) {
    return ReviewText(
      blob: blob ?? this.blob,
      text: text ?? this.text,
    );
  }
}
