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

/// A message of yours or another agent's that Claude's queue took (SPEC
/// §21): its enqueue let its held message go, so the line its dequeue
/// records, no earlier than [at], lets none go. Kept on its chat, so a
/// restart between the two keeps it.
abstract class HeldDequeue
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  HeldDequeue._({
    required this.text,
    required this.at,
  });

  factory HeldDequeue({
    required String text,
    required DateTime at,
  }) = _HeldDequeueImpl;

  factory HeldDequeue.fromJson(Map<String, dynamic> jsonSerialization) {
    return HeldDequeue(
      text: jsonSerialization['text'] as String,
      at: _isc.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  String text;

  /// When its enqueue was recorded.
  DateTime at;

  /// Returns a shallow copy of this [HeldDequeue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  HeldDequeue copyWith({
    String? text,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HeldDequeue',
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'HeldDequeue',
      'text': text,
      'at': at.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _HeldDequeueImpl extends HeldDequeue {
  _HeldDequeueImpl({
    required String text,
    required DateTime at,
  }) : super._(
         text: text,
         at: at,
       );

  /// Returns a shallow copy of this [HeldDequeue]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  HeldDequeue copyWith({
    String? text,
    DateTime? at,
  }) {
    return HeldDequeue(
      text: text ?? this.text,
      at: at ?? this.at,
    );
  }
}
