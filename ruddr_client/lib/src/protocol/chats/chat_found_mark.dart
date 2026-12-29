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

/// Where a match stands in a found item's text (S758): from its first
/// character to past its last.
abstract class ChatFoundMark
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  ChatFoundMark._({
    required this.start,
    required this.end,
  });

  factory ChatFoundMark({
    required int start,
    required int end,
  }) = _ChatFoundMarkImpl;

  factory ChatFoundMark.fromJson(Map<String, dynamic> jsonSerialization) {
    return ChatFoundMark(
      start: jsonSerialization['start'] as int,
      end: jsonSerialization['end'] as int,
    );
  }

  int start;

  int end;

  /// Returns a shallow copy of this [ChatFoundMark]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  ChatFoundMark copyWith({
    int? start,
    int? end,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'ChatFoundMark',
      'start': start,
      'end': end,
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'ChatFoundMark',
      'start': start,
      'end': end,
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _ChatFoundMarkImpl extends ChatFoundMark {
  _ChatFoundMarkImpl({
    required int start,
    required int end,
  }) : super._(
         start: start,
         end: end,
       );

  /// Returns a shallow copy of this [ChatFoundMark]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  ChatFoundMark copyWith({
    int? start,
    int? end,
  }) {
    return ChatFoundMark(
      start: start ?? this.start,
      end: end ?? this.end,
    );
  }
}
