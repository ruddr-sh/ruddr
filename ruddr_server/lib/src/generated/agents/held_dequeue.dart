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
import 'package:serverpod/serverpod.dart' as _is;

/// A message of yours or another agent's that Claude's queue took (SPEC
/// §21): its enqueue let its held message go, so the line its dequeue
/// records, past its own, lets none go. Kept on its chat, so a
/// restart between the two keeps it.
abstract class HeldDequeue
    implements _is.SerializableModel, _is.ProtocolSerialization {
  HeldDequeue._({
    required this.text,
    required this.at,
    this.place,
  });

  factory HeldDequeue({
    required String text,
    required DateTime at,
    String? place,
  }) = _HeldDequeueImpl;

  factory HeldDequeue.fromJson(Map<String, dynamic> jsonSerialization) {
    return HeldDequeue(
      text: jsonSerialization['text'] as String,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
      place: jsonSerialization['place'] as String?,
    );
  }

  String text;

  /// When its enqueue was recorded.
  DateTime at;

  /// Where that line stands in its transcript (S674;
  /// TranscriptPlace.toString): what tells the dequeued line from one
  /// before it. None for one kept before S674, which goes by [at].
  String? place;

  /// Returns a shallow copy of this [HeldDequeue]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  HeldDequeue copyWith({
    String? text,
    DateTime? at,
    String? place,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'HeldDequeue',
      'text': text,
      'at': at.toJson(),
      if (place != null) 'place': place,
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
    return _is.SerializationManager.encode(this);
  }
}

class _Undefined {}

class _HeldDequeueImpl extends HeldDequeue {
  _HeldDequeueImpl({
    required String text,
    required DateTime at,
    String? place,
  }) : super._(
         text: text,
         at: at,
         place: place,
       );

  /// Returns a shallow copy of this [HeldDequeue]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  HeldDequeue copyWith({
    String? text,
    DateTime? at,
    Object? place = _Undefined,
  }) {
    return HeldDequeue(
      text: text ?? this.text,
      at: at ?? this.at,
      place: place is String? ? place : this.place,
    );
  }
}
