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
import '../reviews/review_side.dart' as _ixl038y9;
import '../reviews/review_token.dart' as _i1rmwhk5;

/// A file's lines at an end of a review (S117; review.md, Built in
/// Ruddr), as `reviews.lines` gives them: those folded between two changes
/// as they open, or those around a definition for its peek.
abstract class ReviewLines
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewLines._({
    required this.base,
    required this.head,
    required this.path,
    required this.side,
    required this.first,
    required this.lines,
    required this.tokens,
  });

  factory ReviewLines({
    required String base,
    required String head,
    required String path,
    required _ixl038y9.ReviewSide side,
    required int first,
    required List<String> lines,
    required List<_i1rmwhk5.ReviewToken> tokens,
  }) = _ReviewLinesImpl;

  factory ReviewLines.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewLines(
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      path: jsonSerialization['path'] as String,
      side: _ixl038y9.ReviewSide.fromJson(
        (jsonSerialization['side'] as String),
      ),
      first: jsonSerialization['first'] as int,
      lines: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['lines'],
      ),
      tokens: _iiuo4gst.Protocol().deserialize<List<_i1rmwhk5.ReviewToken>>(
        jsonSerialization['tokens'],
      ),
    );
  }

  /// The base and the head it was read at, as [ReviewView]'s: one of
  /// another base's or head's is stale.
  String base;

  String head;

  /// Its file, from the review's repository's top, and the end its text is
  /// at.
  String path;

  _ixl038y9.ReviewSide side;

  /// The number of its first line there, from 1, and its lines from it,
  /// none past the file's end.
  int first;

  List<String> lines;

  /// Their tokens, as [ReviewCode]'s, by their numbers there: none for a
  /// file of no language, or one its server can't read.
  List<_i1rmwhk5.ReviewToken> tokens;

  /// Returns a shallow copy of this [ReviewLines]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewLines copyWith({
    String? base,
    String? head,
    String? path,
    _ixl038y9.ReviewSide? side,
    int? first,
    List<String>? lines,
    List<_i1rmwhk5.ReviewToken>? tokens,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewLines',
      'base': base,
      'head': head,
      'path': path,
      'side': side.toJson(),
      'first': first,
      'lines': lines.toJson(),
      'tokens': tokens.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewLines',
      'base': base,
      'head': head,
      'path': path,
      'side': side.toJson(),
      'first': first,
      'lines': lines.toJson(),
      'tokens': tokens.toJson(valueToJson: (v) => v.toJsonForProtocol()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewLinesImpl extends ReviewLines {
  _ReviewLinesImpl({
    required String base,
    required String head,
    required String path,
    required _ixl038y9.ReviewSide side,
    required int first,
    required List<String> lines,
    required List<_i1rmwhk5.ReviewToken> tokens,
  }) : super._(
         base: base,
         head: head,
         path: path,
         side: side,
         first: first,
         lines: lines,
         tokens: tokens,
       );

  /// Returns a shallow copy of this [ReviewLines]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewLines copyWith({
    String? base,
    String? head,
    String? path,
    _ixl038y9.ReviewSide? side,
    int? first,
    List<String>? lines,
    List<_i1rmwhk5.ReviewToken>? tokens,
  }) {
    return ReviewLines(
      base: base ?? this.base,
      head: head ?? this.head,
      path: path ?? this.path,
      side: side ?? this.side,
      first: first ?? this.first,
      lines: lines ?? this.lines.map((e0) => e0).toList(),
      tokens: tokens ?? this.tokens.map((e0) => e0.copyWith()).toList(),
    );
  }
}
