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

/// One block of a decision's version (decisions.md, Blocks): its question,
/// its context, or one of its options.
abstract class DecisionBlock
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  DecisionBlock._({
    required this.id,
    this.title,
    required this.text,
    required this.recommended,
  });

  factory DecisionBlock({
    required String id,
    String? title,
    required String text,
    required bool recommended,
  }) = _DecisionBlockImpl;

  factory DecisionBlock.fromJson(Map<String, dynamic> jsonSerialization) {
    return DecisionBlock(
      id: jsonSerialization['id'] as String,
      title: jsonSerialization['title'] as String?,
      text: jsonSerialization['text'] as String,
      recommended: _isc.BoolJsonExtension.fromJson(
        jsonSerialization['recommended'],
      ),
    );
  }

  /// `q`, `ctx`, or the option's letter (`A`) or, with several choices,
  /// its number (`1`).
  String id;

  /// An option's title, its heading after the letter or number; null for
  /// `q` and `ctx`.
  String? title;

  /// `q`: the question, its `#` line; `ctx`: the Markdown up to the first
  /// option; an option: the Markdown under its heading. Empty when there's
  /// none.
  String text;

  /// Whether an option is the recommendation, `{rec}` on its heading:
  /// shown as a tag, never preselected.
  bool recommended;

  /// Returns a shallow copy of this [DecisionBlock]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  DecisionBlock copyWith({
    String? id,
    String? title,
    String? text,
    bool? recommended,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'DecisionBlock',
      'id': id,
      if (title != null) 'title': title,
      'text': text,
      'recommended': recommended,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'DecisionBlock',
      'id': id,
      if (title != null) 'title': title,
      'text': text,
      'recommended': recommended,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _DecisionBlockImpl extends DecisionBlock {
  _DecisionBlockImpl({
    required String id,
    String? title,
    required String text,
    required bool recommended,
  }) : super._(
         id: id,
         title: title,
         text: text,
         recommended: recommended,
       );

  /// Returns a shallow copy of this [DecisionBlock]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  DecisionBlock copyWith({
    String? id,
    Object? title = _Undefined,
    String? text,
    bool? recommended,
  }) {
    return DecisionBlock(
      id: id ?? this.id,
      title: title is String? ? title : this.title,
      text: text ?? this.text,
      recommended: recommended ?? this.recommended,
    );
  }
}
