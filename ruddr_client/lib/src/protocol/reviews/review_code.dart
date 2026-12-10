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

/// A file's code in a review (S116; review.md, Built in Ruddr), as its
/// language's server reads it: every line's tokens at both ends, from one
/// read of each (S410; review.md, Round 5), each change's enclosing
/// symbol, and the symbols it declares at each end (S198). `reviews.code`
/// gives one for each file of a language as a device shows it, and for a
/// commit's file as History opens it.
abstract class ReviewCode
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ReviewCode._({
    required this.base,
    required this.head,
    required this.path,
    required this.oldTokens,
    required this.newTokens,
    required this.symbols,
    this.newSymbols,
    this.oldSymbols,
    this.lacks,
    bool? baseResolved,
  }) : baseResolved = baseResolved ?? false;

  factory ReviewCode({
    required String base,
    required String head,
    required String path,
    required List<_i1rmwhk5.ReviewToken> oldTokens,
    required List<_i1rmwhk5.ReviewToken> newTokens,
    required Map<String, String> symbols,
    List<_it52n749.ReviewSymbol>? newSymbols,
    List<_it52n749.ReviewSymbol>? oldSymbols,
    List<_ic2qpdis.ReviewCodePart>? lacks,
    bool? baseResolved,
  }) = _ReviewCodeImpl;

  factory ReviewCode.fromJson(Map<String, dynamic> jsonSerialization) {
    return ReviewCode(
      base: jsonSerialization['base'] as String,
      head: jsonSerialization['head'] as String,
      path: jsonSerialization['path'] as String,
      oldTokens: _iiuo4gst.Protocol().deserialize<List<_i1rmwhk5.ReviewToken>>(
        jsonSerialization['oldTokens'],
      ),
      newTokens: _iiuo4gst.Protocol().deserialize<List<_i1rmwhk5.ReviewToken>>(
        jsonSerialization['newTokens'],
      ),
      symbols: _iiuo4gst.Protocol().deserialize<Map<String, String>>(
        jsonSerialization['symbols'],
      ),
      newSymbols: jsonSerialization['newSymbols'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_it52n749.ReviewSymbol>>(
              jsonSerialization['newSymbols'],
            ),
      oldSymbols: jsonSerialization['oldSymbols'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_it52n749.ReviewSymbol>>(
              jsonSerialization['oldSymbols'],
            ),
      lacks: jsonSerialization['lacks'] == null
          ? null
          : _iiuo4gst.Protocol().deserialize<List<_ic2qpdis.ReviewCodePart>>(
              jsonSerialization['lacks'],
            ),
      baseResolved: jsonSerialization['baseResolved'] == null
          ? null
          : _isc.BoolJsonExtension.fromJson(jsonSerialization['baseResolved']),
    );
  }

  /// The base and the head it was read at, as [ReviewView]'s: one of
  /// another base's or head's is stale. A commit's file's (S410): the
  /// commit's first parent, git's empty tree for one with none, and the
  /// commit itself.
  String base;

  String head;

  /// Its file, as [ReviewFile.path].
  String path;

  /// The tokens of every line at the base, by their numbers there (S410):
  /// none for a base not read ([baseResolved]).
  List<_i1rmwhk5.ReviewToken> oldTokens;

  /// The tokens of every line at the head, by their numbers there
  /// (S410).
  List<_i1rmwhk5.ReviewToken> newTokens;

  /// Each change's enclosing symbol, by the change's id, as
  /// `lockUserClock`: the innermost symbol holding its lines, at the head
  /// for one that adds lines, else at the base. A change in none has
  /// none.
  Map<String, String> symbols;

  /// The symbols the file declares at the head, as a tree, each with
  /// those it holds (S198): none for a file the head removes.
  List<_it52n749.ReviewSymbol>? newSymbols;

  /// The symbols it declares at the base, as [newSymbols]: none for a
  /// file the head adds, or a base not read ([baseResolved]).
  List<_it52n749.ReviewSymbol>? oldSymbols;

  /// The parts its language's server lacks (S198), so the app asks them
  /// no more of this file: as its server said at its start, or all of
  /// them when it can't start. None for one that has them all.
  List<_ic2qpdis.ReviewCodePart>? lacks;

  /// Whether the base it was read against, [base], was exported as its
  /// read began (S161, rule A): its base tokens and symbols are the
  /// base's own only then. The app keeps it as current while the
  /// review's state says the same of that base ([ReviewState.resolvedBases]).
  /// Always true for a commit's file (S410): its parent is read as it
  /// stands, in its head's folder, and waits for nothing.
  bool baseResolved;

  /// Returns a shallow copy of this [ReviewCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ReviewCode copyWith({
    String? base,
    String? head,
    String? path,
    List<_i1rmwhk5.ReviewToken>? oldTokens,
    List<_i1rmwhk5.ReviewToken>? newTokens,
    Map<String, String>? symbols,
    List<_it52n749.ReviewSymbol>? newSymbols =
        const _isc.$UndefinedList<_it52n749.ReviewSymbol>(),
    List<_it52n749.ReviewSymbol>? oldSymbols =
        const _isc.$UndefinedList<_it52n749.ReviewSymbol>(),
    List<_ic2qpdis.ReviewCodePart>? lacks =
        const _isc.$UndefinedList<_ic2qpdis.ReviewCodePart>(),
    bool? baseResolved,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ReviewCode',
      'base': base,
      'head': head,
      'path': path,
      'oldTokens': oldTokens.toJson(valueToJson: (v) => v.toJson()),
      'newTokens': newTokens.toJson(valueToJson: (v) => v.toJson()),
      'symbols': symbols.toJson(),
      if (newSymbols != null)
        'newSymbols': newSymbols?.toJson(valueToJson: (v) => v.toJson()),
      if (oldSymbols != null)
        'oldSymbols': oldSymbols?.toJson(valueToJson: (v) => v.toJson()),
      if (lacks != null) 'lacks': lacks?.toJson(valueToJson: (v) => v.toJson()),
      'baseResolved': baseResolved,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ReviewCode',
      'base': base,
      'head': head,
      'path': path,
      'oldTokens': oldTokens.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'newTokens': newTokens.toJson(valueToJson: (v) => v.toJsonForProtocol()),
      'symbols': symbols.toJson(),
      if (newSymbols != null)
        'newSymbols': newSymbols?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (oldSymbols != null)
        'oldSymbols': oldSymbols?.toJson(
          valueToJson: (v) => v.toJsonForProtocol(),
        ),
      if (lacks != null) 'lacks': lacks?.toJson(valueToJson: (v) => v.toJson()),
      'baseResolved': baseResolved,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ReviewCodeImpl extends ReviewCode {
  _ReviewCodeImpl({
    required String base,
    required String head,
    required String path,
    required List<_i1rmwhk5.ReviewToken> oldTokens,
    required List<_i1rmwhk5.ReviewToken> newTokens,
    required Map<String, String> symbols,
    List<_it52n749.ReviewSymbol>? newSymbols,
    List<_it52n749.ReviewSymbol>? oldSymbols,
    List<_ic2qpdis.ReviewCodePart>? lacks,
    bool? baseResolved,
  }) : super._(
         base: base,
         head: head,
         path: path,
         oldTokens: oldTokens,
         newTokens: newTokens,
         symbols: symbols,
         newSymbols: newSymbols,
         oldSymbols: oldSymbols,
         lacks: lacks,
         baseResolved: baseResolved,
       );

  /// Returns a shallow copy of this [ReviewCode]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ReviewCode copyWith({
    String? base,
    String? head,
    String? path,
    List<_i1rmwhk5.ReviewToken>? oldTokens,
    List<_i1rmwhk5.ReviewToken>? newTokens,
    Map<String, String>? symbols,
    List<_it52n749.ReviewSymbol>? newSymbols =
        const _isc.$UndefinedList<_it52n749.ReviewSymbol>(),
    List<_it52n749.ReviewSymbol>? oldSymbols =
        const _isc.$UndefinedList<_it52n749.ReviewSymbol>(),
    List<_ic2qpdis.ReviewCodePart>? lacks =
        const _isc.$UndefinedList<_ic2qpdis.ReviewCodePart>(),
    bool? baseResolved,
  }) {
    return ReviewCode(
      base: base ?? this.base,
      head: head ?? this.head,
      path: path ?? this.path,
      oldTokens:
          oldTokens ?? this.oldTokens.map((e0) => e0.copyWith()).toList(),
      newTokens:
          newTokens ?? this.newTokens.map((e0) => e0.copyWith()).toList(),
      symbols:
          symbols ??
          this.symbols.map(
            (
              key0,
              value0,
            ) => MapEntry(
              key0,
              value0,
            ),
          ),
      newSymbols: newSymbols is _isc.UndefinedSentinel
          ? this.newSymbols?.map((e0) => e0.copyWith()).toList()
          : newSymbols,
      oldSymbols: oldSymbols is _isc.UndefinedSentinel
          ? this.oldSymbols?.map((e0) => e0.copyWith()).toList()
          : oldSymbols,
      lacks: lacks is _isc.UndefinedSentinel
          ? this.lacks?.map((e0) => e0).toList()
          : lacks,
      baseResolved: baseResolved ?? this.baseResolved,
    );
  }
}
