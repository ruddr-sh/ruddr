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
import '../reviews/review_test_word_change.dart' as _i4o2ywf1;

/// A word of a reworded sentence or a renamed title (S518): kept, added
/// or removed, from its words at the base to those at the head.
abstract class ReviewTestWord
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewTestWord._({
    required this.word,
    required this.change,
  });

  factory ReviewTestWord({
    required String word,
    required _i4o2ywf1.ReviewTestWordChange change,
  }) = _ReviewTestWordImpl;

  factory ReviewTestWord.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewTestWord(
      word: jsonSerialization['word'] as String,
      change: _i4o2ywf1.ReviewTestWordChange.fromJson(
        (jsonSerialization['change'] as String),
      ),
    );
  }

  String word;

  _i4o2ywf1.ReviewTestWordChange change;

  /// Returns a shallow copy of this [ReviewTestWord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewTestWord copyWith({
    String? word,
    _i4o2ywf1.ReviewTestWordChange? change,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewTestWord',
      'word': word,
      'change': change.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewTestWord',
      'word': word,
      'change': change.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewTestWordImpl extends ReviewTestWord {
  _ReviewTestWordImpl({
    required String word,
    required _i4o2ywf1.ReviewTestWordChange change,
  }) : super._(
         word: word,
         change: change,
       );

  /// Returns a shallow copy of this [ReviewTestWord]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewTestWord copyWith({
    String? word,
    _i4o2ywf1.ReviewTestWordChange? change,
  }) {
    return ReviewTestWord(
      word: word ?? this.word,
      change: change ?? this.change,
    );
  }
}
