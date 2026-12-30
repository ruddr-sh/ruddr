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

/// The words you selected that a note or a thread is on (S409; docs.md,
/// A note on words): a part of its anchor, beside the element of a page
/// or the message of a chat it's in, never a second kind of note or
/// thread. Its agent's line quotes them.
@_isc.immutable
abstract class QuotedWords
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  const QuotedWords._({
    required this.text,
    required this.start,
  });

  const factory QuotedWords({
    required String text,
    required int start,
  }) = _QuotedWordsImpl;

  factory QuotedWords.fromJson(Map<String, dynamic> jsonSerialization) {
    return QuotedWords(
      text: jsonSerialization['text'] as String,
      start: jsonSerialization['start'] as int,
    );
  }

  /// The words, as the selection held them.
  final String text;

  /// Where they start in their element's text, as the note's element
  /// holds it, or in their message's text, as the app showed it: in
  /// UTF-16 code units, a JS and a Dart string's index, so the same words
  /// twice in one element or message stay apart.
  final int start;

  /// Returns a shallow copy of this [QuotedWords]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  QuotedWords copyWith({
    String? text,
    int? start,
  });
  @override
  bool operator ==(Object other) {
    return identical(
          other,
          this,
        ) ||
        other.runtimeType == runtimeType &&
            other is QuotedWords &&
            (identical(
                  other.text,
                  text,
                ) ||
                other.text == text) &&
            (identical(
                  other.start,
                  start,
                ) ||
                other.start == start);
  }

  @override
  int get hashCode {
    return Object.hash(
      runtimeType,
      text,
      start,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'QuotedWords',
      'text': text,
      'start': start,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'QuotedWords',
      'text': text,
      'start': start,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _QuotedWordsImpl extends QuotedWords {
  const _QuotedWordsImpl({
    required String text,
    required int start,
  }) : super._(
         text: text,
         start: start,
       );

  /// Returns a shallow copy of this [QuotedWords]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  QuotedWords copyWith({
    String? text,
    int? start,
  }) {
    return QuotedWords(
      text: text ?? this.text,
      start: start ?? this.start,
    );
  }
}
