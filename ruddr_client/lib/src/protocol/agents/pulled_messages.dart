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

/// Your messages Up took back from a chat's queue (S57), for the
/// composer: their words, oldest first, joined with a line break as
/// Claude's box holds them, and the chat's own images they carried, by
/// their ids, in order (S72). An image the server couldn't find stays
/// `[image]` among the words.
abstract class PulledMessages
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PulledMessages._({
    required this.text,
    required this.images,
  });

  factory PulledMessages({
    required String text,
    required List<String> images,
  }) = _PulledMessagesImpl;

  factory PulledMessages.fromJson(Map<String, dynamic> jsonSerialization) {
    return PulledMessages(
      text: jsonSerialization['text'] as String,
      images: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['images'],
      ),
    );
  }

  String text;

  List<String> images;

  /// Returns a shallow copy of this [PulledMessages]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PulledMessages copyWith({
    String? text,
    List<String>? images,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PulledMessages',
      'text': text,
      'images': images.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PulledMessages',
      'text': text,
      'images': images.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PulledMessagesImpl extends PulledMessages {
  _PulledMessagesImpl({
    required String text,
    required List<String> images,
  }) : super._(
         text: text,
         images: images,
       );

  /// Returns a shallow copy of this [PulledMessages]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PulledMessages copyWith({
    String? text,
    List<String>? images,
  }) {
    return PulledMessages(
      text: text ?? this.text,
      images: images ?? this.images.map((e0) => e0).toList(),
    );
  }
}
