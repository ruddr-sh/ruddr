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

/// A message of yours Up took back from a chat's queue into the box it was
/// queued from (S934): its words, as its queued item showed them, and the
/// chat's own images it carried, by their ids, in order (S72). An image the
/// server couldn't find stays `[image]` among the words.
abstract class PulledMessage
    implements _isc.SerializableModel, _isc.ProtocolSerialization {
  PulledMessage._({
    required this.id,
    required this.text,
    required this.images,
    required this.was,
  });

  factory PulledMessage({
    required String id,
    required String text,
    required List<String> images,
    required List<String> was,
  }) = _PulledMessageImpl;

  factory PulledMessage.fromJson(Map<String, dynamic> jsonSerialization) {
    return PulledMessage(
      id: jsonSerialization['id'] as String,
      text: jsonSerialization['text'] as String,
      images: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['images'],
      ),
      was: _iiuo4gst.Protocol().deserialize<List<String>>(
        jsonSerialization['was'],
      ),
    );
  }

  /// Its queued item's id, as its chat and its thread showed it.
  String id;

  String text;

  List<String> images;

  /// Every id it stood under in the queue before [id], the oldest first, for
  /// one put back since it was queued, as ↑ in another box took it out
  /// ([ChatItem.was] names the last of them alone); empty for any other. This
  /// answer may come before the stream tells the last one.
  List<String> was;

  /// Returns a shallow copy of this [PulledMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  PulledMessage copyWith({
    String? id,
    String? text,
    List<String>? images,
    List<String>? was,
  });
  @override
  Map<String, dynamic> toJson() {
    return {
      '__className__': 'PulledMessage',
      'id': id,
      'text': text,
      'images': images.toJson(),
      'was': was.toJson(),
    };
  }

  @override
  Map<String, dynamic> toJsonForProtocol() {
    return {
      '__className__': 'PulledMessage',
      'id': id,
      'text': text,
      'images': images.toJson(),
      'was': was.toJson(),
    };
  }

  @override
  String toString() {
    return _isc.SerializationManager.encode(this);
  }
}

class _PulledMessageImpl extends PulledMessage {
  _PulledMessageImpl({
    required String id,
    required String text,
    required List<String> images,
    required List<String> was,
  }) : super._(
         id: id,
         text: text,
         images: images,
         was: was,
       );

  /// Returns a shallow copy of this [PulledMessage]
  /// with some or all fields replaced by the given arguments.
  @_isc.useResult
  @override
  PulledMessage copyWith({
    String? id,
    String? text,
    List<String>? images,
    List<String>? was,
  }) {
    return PulledMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      images: images ?? this.images.map((e0) => e0).toList(),
      was: was ?? this.was.map((e0) => e0).toList(),
    );
  }
}
