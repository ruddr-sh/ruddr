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

/// The decision an item waits on (`ruddr state item --waits`; design
/// page 8, An item that waits on you), shown while it waits: once
/// settled, the item shows none, with no write.
abstract class StateWait
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateWait._({
    required this.decision,
    required this.decisionId,
    this.question,
  });

  factory StateWait({
    required String decision,
    required int decisionId,
    String? question,
  }) = _StateWaitImpl;

  factory StateWait.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateWait(
      decision: jsonSerialization['decision'] as String,
      decisionId: jsonSerialization['decisionId'] as int,
      question: jsonSerialization['question'] as String?,
    );
  }

  /// Its id, as `sync/p3`.
  String decision;

  /// Its row's id, which the app opens it by in Needs you.
  int decisionId;

  /// Its question: its latest version's `#` line; null from a decision
  /// row that didn't carry it.
  String? question;

  /// Returns a shallow copy of this [StateWait]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateWait copyWith({
    String? decision,
    int? decisionId,
    String? question,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateWait',
      'decision': decision,
      'decisionId': decisionId,
      if (question != null) 'question': question,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateWait',
      'decision': decision,
      'decisionId': decisionId,
      if (question != null) 'question': question,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateWaitImpl extends StateWait {
  _StateWaitImpl({
    required String decision,
    required int decisionId,
    String? question,
  }) : super._(
         decision: decision,
         decisionId: decisionId,
         question: question,
       );

  /// Returns a shallow copy of this [StateWait]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateWait copyWith({
    String? decision,
    int? decisionId,
    Object? question = _Undefined,
  }) {
    return StateWait(
      decision: decision ?? this.decision,
      decisionId: decisionId ?? this.decisionId,
      question: question is String? ? question : this.question,
    );
  }
}
