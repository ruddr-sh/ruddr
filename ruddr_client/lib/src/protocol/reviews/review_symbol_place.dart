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
import '../reviews/review_symbol_use.dart' as _ikh01v1z;

/// A place of the symbol at the cursor in its file (S198; review.md,
/// Round 4, A cursor that reads), as its language's server marks it
/// (`textDocument/documentHighlight`): each is boxed, its writes darker.
abstract class ReviewSymbolPlace
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewSymbolPlace._({
    required this.line,
    required this.start,
    required this.length,
    required this.use,
  });

  factory ReviewSymbolPlace({
    required int line,
    required int start,
    required int length,
    required _ikh01v1z.ReviewSymbolUse use,
  }) = _ReviewSymbolPlaceImpl;

  factory ReviewSymbolPlace.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewSymbolPlace(
      line: jsonSerialization['line'] as int,
      start: jsonSerialization['start'] as int,
      length: jsonSerialization['length'] as int,
      use: _ikh01v1z.ReviewSymbolUse.fromJson(
        (jsonSerialization['use'] as String),
      ),
    );
  }

  /// Its line, from 1, and where it starts in it and how long it is, as
  /// a token's; 0 long for one that runs on to another line.
  int line;

  int start;

  int length;

  _ikh01v1z.ReviewSymbolUse use;

  /// Returns a shallow copy of this [ReviewSymbolPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewSymbolPlace copyWith({
    int? line,
    int? start,
    int? length,
    _ikh01v1z.ReviewSymbolUse? use,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewSymbolPlace',
      'line': line,
      'start': start,
      'length': length,
      'use': use.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewSymbolPlace',
      'line': line,
      'start': start,
      'length': length,
      'use': use.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewSymbolPlaceImpl extends ReviewSymbolPlace {
  _ReviewSymbolPlaceImpl({
    required int line,
    required int start,
    required int length,
    required _ikh01v1z.ReviewSymbolUse use,
  }) : super._(
         line: line,
         start: start,
         length: length,
         use: use,
       );

  /// Returns a shallow copy of this [ReviewSymbolPlace]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewSymbolPlace copyWith({
    int? line,
    int? start,
    int? length,
    _ikh01v1z.ReviewSymbolUse? use,
  }) {
    return ReviewSymbolPlace(
      line: line ?? this.line,
      start: start ?? this.start,
      length: length ?? this.length,
      use: use ?? this.use,
    );
  }
}
