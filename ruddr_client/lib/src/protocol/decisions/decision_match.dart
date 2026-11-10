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
import '../decisions/matched_in.dart' as _ieeinhtm;

/// A decision a find found (S46; the decisions page's find state): where
/// it matched first, and the line it matched on.
abstract class DecisionMatch
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionMatch._({
    required this.decisionId,
    required this.where,
    this.option,
    this.line,
  });

  factory DecisionMatch({
    required int decisionId,
    required _ieeinhtm.MatchedIn where,
    String? option,
    String? line,
  }) = _DecisionMatchImpl;

  factory DecisionMatch.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionMatch(
      decisionId: jsonSerialization['decisionId'] as int,
      where: _ieeinhtm.MatchedIn.fromJson(
        (jsonSerialization['where'] as String),
      ),
      option: jsonSerialization['option'] as String?,
      line: jsonSerialization['line'] as String?,
    );
  }

  /// The decision's row (Decision.id).
  int decisionId;

  _ieeinhtm.MatchedIn where;

  /// The option it matched in, by its id, where it matched in an option.
  String? option;

  /// The line it matched on, as written, its ends trimmed; none for its
  /// code.
  String? line;

  /// Returns a shallow copy of this [DecisionMatch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionMatch copyWith({
    int? decisionId,
    _ieeinhtm.MatchedIn? where,
    String? option,
    String? line,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionMatch',
      'decisionId': decisionId,
      'where': where.toJson(),
      if (option != null) 'option': option,
      if (line != null) 'line': line,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionMatch',
      'decisionId': decisionId,
      'where': where.toJson(),
      if (option != null) 'option': option,
      if (line != null) 'line': line,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DecisionMatchImpl extends DecisionMatch {
  _DecisionMatchImpl({
    required int decisionId,
    required _ieeinhtm.MatchedIn where,
    String? option,
    String? line,
  }) : super._(
         decisionId: decisionId,
         where: where,
         option: option,
         line: line,
       );

  /// Returns a shallow copy of this [DecisionMatch]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionMatch copyWith({
    int? decisionId,
    _ieeinhtm.MatchedIn? where,
    Object? option = _Undefined,
    Object? line = _Undefined,
  }) {
    return DecisionMatch(
      decisionId: decisionId ?? this.decisionId,
      where: where ?? this.where,
      option: option is String? ? option : this.option,
      line: line is String? ? line : this.line,
    );
  }
}
