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
import '../reviews/review_code_part.dart' as _ic2qpdis;
import '../reviews/review_symbol.dart' as _it52n749;
import '../reviews/review_token.dart' as _i1rmwhk5;

/// A worktree's file's code in Files (S198), as its language's server
/// reads it, for the text whose hash it was read at ([FilesFile.hash]):
/// its tokens, as `files.tokens` gives them, and the symbols it declares,
/// as a review's file has them ([ReviewCode.newSymbols]).
abstract class FilesCode
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  FilesCode._({
    required this.tokens,
    required this.symbols,
    required this.lacks,
  });

  factory FilesCode({
    required List<_i1rmwhk5.ReviewToken> tokens,
    required List<_it52n749.ReviewSymbol> symbols,
    required List<_ic2qpdis.ReviewCodePart> lacks,
  }) = _FilesCodeImpl;

  factory FilesCode.fromJson(Map<String, dynamic> jsonSerialization) {
    return FilesCode(
      tokens: _iiuo4gst.Protocol().deserialize<List<_i1rmwhk5.ReviewToken>>(
        jsonSerialization['tokens'],
      ),
      symbols: _iiuo4gst.Protocol().deserialize<List<_it52n749.ReviewSymbol>>(
        jsonSerialization['symbols'],
      ),
      lacks: _iiuo4gst.Protocol().deserialize<List<_ic2qpdis.ReviewCodePart>>(
        jsonSerialization['lacks'],
      ),
    );
  }

  /// Its tokens, by their lines' numbers from 1.
  List<_i1rmwhk5.ReviewToken> tokens;

  /// The symbols it declares, as a tree.
  List<_it52n749.ReviewSymbol> symbols;

  /// The parts its language's server lacks, as [ReviewCode.lacks].
  List<_ic2qpdis.ReviewCodePart> lacks;

  /// Returns a shallow copy of this [FilesCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  FilesCode copyWith({
    List<_i1rmwhk5.ReviewToken>? tokens,
    List<_it52n749.ReviewSymbol>? symbols,
    List<_ic2qpdis.ReviewCodePart>? lacks,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'FilesCode',
      'tokens': tokens.toJson(valueToJson: (v) => v.toJson()),
      'symbols': symbols.toJson(valueToJson: (v) => v.toJson()),
      'lacks': lacks.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'FilesCode',
      'tokens': tokens.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'symbols': symbols.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'lacks': lacks.toJson(valueToJson: (v) => v.toJson()),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _FilesCodeImpl extends FilesCode {
  _FilesCodeImpl({
    required List<_i1rmwhk5.ReviewToken> tokens,
    required List<_it52n749.ReviewSymbol> symbols,
    required List<_ic2qpdis.ReviewCodePart> lacks,
  }) : super._(
         tokens: tokens,
         symbols: symbols,
         lacks: lacks,
       );

  /// Returns a shallow copy of this [FilesCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  FilesCode copyWith({
    List<_i1rmwhk5.ReviewToken>? tokens,
    List<_it52n749.ReviewSymbol>? symbols,
    List<_ic2qpdis.ReviewCodePart>? lacks,
  }) {
    return FilesCode(
      tokens: tokens ?? this.tokens.map((e0) => e0.copyWith()).toList(),
      symbols: symbols ?? this.symbols.map((e0) => e0.copyWith()).toList(),
      lacks: lacks ?? this.lacks.map((e0) => e0).toList(),
    );
  }
}
