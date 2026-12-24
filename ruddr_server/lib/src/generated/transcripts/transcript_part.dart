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

/// A part of a chat's transcript (S648; ChatTranscript.parts): where it
/// starts in its file, and its time, by which the chat shows it among its
/// other transcripts. It runs to where the next part starts, the last to
/// its file's end.
abstract class TranscriptPart
    implements _is.SerializableModel, _is.ProtocolSerialization {
  TranscriptPart._({
    required this.from,
    required this.at,
  });

  factory TranscriptPart({
    required int from,
    required DateTime at,
  }) = _TranscriptPartImpl;

  factory TranscriptPart.fromJson(Map<String, dynamic> jsonSerialization) {
    return TranscriptPart(
      from: jsonSerialization['from'] as int,
      at: _is.DateTimeJsonExtension.fromJson(jsonSerialization['at']),
    );
  }

  /// Where it starts, a line's start: 0 for the first.
  int from;

  /// The first's, the time its row stood at as its session first went on
  /// after another transcript; each next one's, when it went on from there.
  DateTime at;

  /// Returns a shallow copy of this [TranscriptPart]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  TranscriptPart copyWith({
    int? from,
    DateTime? at,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'TranscriptPart',
      'from': from,
      'at': at.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {};
  }

  @override
  String toString() {
    return _is.SerializationManager.encode(this);
  }
}

class _TranscriptPartImpl extends TranscriptPart {
  _TranscriptPartImpl({
    required int from,
    required DateTime at,
  }) : super._(
         from: from,
         at: at,
       );

  /// Returns a shallow copy of this [TranscriptPart]
  /// with some or all fields replaced by the given arguments.
  @_is.useResult
  @override
  TranscriptPart copyWith({
    int? from,
    DateTime? at,
  }) {
    return TranscriptPart(
      from: from ?? this.from,
      at: at ?? this.at,
    );
  }
}
