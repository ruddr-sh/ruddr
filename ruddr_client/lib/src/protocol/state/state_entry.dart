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
import '../state/state_entry_kind.dart' as _iybxcmq9;

/// An entry of a block's thread (quiet.md, Questions on a block),
/// `thread.jsonl` in its folder: your question on the block, or its
/// agent's answer, written whole, once, in the order the server took it.
abstract class StateEntry
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  StateEntry._({
    required this.id,
    required this.kind,
    this.question,
    required this.text,
    required this.at,
  });

  factory StateEntry({
    required String id,
    required _iybxcmq9.StateEntryKind kind,
    String? question,
    required String text,
    required DateTime at,
  }) = _StateEntryImpl;

  factory StateEntry.fromJson(Map<String, dynamic> jsonSerialization) {
    return StateEntry(
      id: jsonSerialization['id'] as String,
      kind: _iybxcmq9.StateEntryKind.fromJson(
        (jsonSerialization['kind'] as String),
      ),
      question: jsonSerialization['question'] as String?,
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Its id in its block's thread, `q1`, `q2`…, questions and answers
  /// counted together, in the order they came.
  String id;

  _iybxcmq9.StateEntryKind kind;

  /// An answer's question, by its id; null for a question.
  String? question;

  /// Its Markdown, as written.
  String text;

  /// When the server took it, in UTC.
  DateTime at;

  /// Returns a shallow copy of this [StateEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  StateEntry copyWith({
    String? id,
    _iybxcmq9.StateEntryKind? kind,
    String? question,
    String? text,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'StateEntry',
      'id': id,
      'kind': kind.toJson(),
      if (question != null) 'question': question,
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'StateEntry',
      'id': id,
      'kind': kind.toJson(),
      if (question != null) 'question': question,
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _StateEntryImpl extends StateEntry {
  _StateEntryImpl({
    required String id,
    required _iybxcmq9.StateEntryKind kind,
    String? question,
    required String text,
    required DateTime at,
  }) : super._(
         id: id,
         kind: kind,
         question: question,
         text: text,
         at: at,
       );

  /// Returns a shallow copy of this [StateEntry]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  StateEntry copyWith({
    String? id,
    _iybxcmq9.StateEntryKind? kind,
    Object? question = _Undefined,
    String? text,
    DateTime? at,
  }) {
    return StateEntry(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      question: question is String? ? question : this.question,
      text: text ?? this.text,
      at: at ?? this.at,
    );
  }
}
